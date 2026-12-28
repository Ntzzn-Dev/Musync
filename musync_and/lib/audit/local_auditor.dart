import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:path_provider/path_provider.dart';

import 'auditor.dart';

typedef _WireEvent =
    ({
      String flow,
      String action,
      DateTime time,
      Object? data,
      String? error,
      String? stack,
    });

/// Keeps at most 100 events per flow. Serialization and disk I/O run in a
/// dedicated isolate, with at most one batch in flight.
class LocalAuditor implements Auditor {
  static const maxEventsPerFlow = 100;
  static const maxStoredEventBytes = 16384;
  final Map<String, AuditFlow> flows;
  final Future<Directory> Function()? directoryProvider;
  final Future<void> Function()? beforeExport;
  final _disabledFlows = <String>{};
  LocalAuditor(this.flows, {this.directoryProvider, this.beforeExport});

  final _pending = <String, Queue<_WireEvent>>{};
  final _session = DateTime.now().toUtc().toIso8601String();
  final _responses = <int, Completer<Object?>>{};
  ReceivePort? _receive;
  Isolate? _isolate;
  SendPort? _worker;
  Future<void>? _starting;
  Future<void>? _sending;
  Timer? _timer;
  int _requestId = 0;
  int _failures = 0;

  @override
  bool isFlowEnabled(String flow) =>
      flows.containsKey(flow) && !_disabledFlows.contains(flow);

  @override
  void setFlowEnabled(String flow, bool enabled) {
    if (!flows.containsKey(flow)) return;
    if (enabled) {
      _disabledFlows.remove(flow);
    } else {
      _disabledFlows.add(flow);
      _pending.remove(flow);
    }
  }

  @override
  void record(AuditEvent event) {
    if (!isFlowEnabled(event.flow)) return;
    try {
      final queue = _pending.putIfAbsent(event.flow, Queue.new);
      if (queue.length >= maxEventsPerFlow) queue.removeFirst();
      queue.add((
        flow: event.flow,
        action: event.action,
        time: event.time,
        data: event.data,
        error: event.error?.toString(),
        stack: event.stackTrace?.toString(),
      ));
      _timer ??= Timer(const Duration(seconds: 2), () {
        _timer = null;
        unawaited(_flush());
      });
    } catch (_) {
      _failures++;
    }
  }

  Future<void> _start() async {
    final start = _starting ??= _startWorker();
    try {
      await start;
    } catch (_) {
      if (identical(_starting, start)) _starting = null;
      rethrow;
    }
  }

  Future<void> _startWorker() async {
    final base =
        directoryProvider == null
            ? Directory(
              '${(await getApplicationSupportDirectory()).path}/audit',
            )
            : await directoryProvider!();
    final ready = Completer<void>();
    final receive = _receive = ReceivePort();
    receive.listen((message) {
      if (message is SendPort) {
        _worker = message;
        if (!ready.isCompleted) ready.complete();
      } else if (message is (int, Object?)) {
        _responses.remove(message.$1)?.complete(message.$2);
      } else {
        final error = StateError('Audit worker stopped');
        if (!ready.isCompleted) ready.completeError(error);
        for (final response in _responses.values) {
          response.completeError(error);
        }
        _responses.clear();
        _worker = null;
        _starting = null;
        _isolate = null;
        _receive?.close();
        _receive = null;
      }
    });
    try {
      _isolate = await Isolate.spawn(
        _auditWorker,
        (receive.sendPort, flows, base.path, _session),
        onError: receive.sendPort,
        onExit: receive.sendPort,
      );
      await ready.future;
    } catch (_) {
      receive.close();
      rethrow;
    }
  }

  Future<Object?> _request(String command, Object? data) async {
    await _start();
    final id = ++_requestId;
    final response = _responses[id] = Completer<Object?>();
    try {
      _worker!.send((id, command, data));
      return await response.future.timeout(const Duration(seconds: 30));
    } finally {
      _responses.remove(id);
    }
  }

  Future<void> _flush() async {
    _timer?.cancel();
    _timer = null;
    if (_sending != null) {
      await _sending;
      if (_pending.values.any((q) => q.isNotEmpty)) await _flush();
      return;
    }
    if (_pending.isEmpty) return;
    final batch = [for (final queue in _pending.values) ...queue];
    _pending.clear();
    final sending = _sendBatch(batch);
    _sending = sending;
    await sending;
    _sending = null;
    if (_pending.isNotEmpty) {
      _timer ??= Timer(const Duration(seconds: 2), () {
        _timer = null;
        unawaited(_flush());
      });
    }
  }

  Future<void> _sendBatch(List<_WireEvent> batch) async {
    try {
      final result = await _request('append', batch);
      if (result != true) _failures++;
    } catch (_) {
      _failures++;
    }
  }

  @override
  Future<String> exportText() async {
    await beforeExport?.call();
    await _flush();
    final result = await _request('export', _failures);
    if (result is! String) throw StateError('Could not export audit: $result');
    return result;
  }

  Future<void> dispose() async {
    _timer?.cancel();
    await _flush();
    _isolate?.kill(priority: Isolate.immediate);
    _receive?.close();
    _isolate = null;
    _receive = null;
    _worker = null;
    _starting = null;
  }
}

/// All event conversion, retention and file operations happen here.
Future<void> _auditWorker(
  (SendPort, Map<String, AuditFlow>, String, String) config,
) async {
  final (reply, flows, path, session) = config;
  final commands = ReceivePort();
  final store = _AuditStore(flows, Directory(path), session);
  reply.send(commands.sendPort);
  await for (final message in commands) {
    if (message is! (int, String, Object?)) continue;
    final (id, command, data) = message;
    try {
      final result = switch (command) {
        'append' => await store.append(data as List<_WireEvent>),
        'export' => await store.export(data as int),
        _ => false,
      };
      reply.send((id, result));
    } catch (error) {
      reply.send((id, error.toString()));
    }
  }
}

class _AuditStore {
  final Map<String, AuditFlow> flows;
  final Directory directory;
  final String session;
  final _events = <String, Queue<Map<String, dynamic>>>{};
  final _recent = <String, DateTime>{};
  bool _initialized = false;
  int _sequence = 0;

  _AuditStore(this.flows, this.directory, this.session);

  File get _file => File('${directory.path}/events.json');

  Future<void> _initialize() async {
    if (_initialized) return;
    await directory.create(recursive: true);
    if (await _file.exists()) {
      final saved = jsonDecode(await _file.readAsString()) as Map;
      for (final entry in saved.entries) {
        if (entry.value is! List) continue;
        for (final value in entry.value as List) {
          if (value is Map<String, dynamic>) _retain(value);
        }
      }
    } else {
      await _migrateLegacy();
    }
    _initialized = true;
  }

  void _retain(Map<String, dynamic> event) {
    final flow = event['flow'];
    if (flow is! String) return;
    final queue = _events.putIfAbsent(flow, Queue.new);
    if (queue.length == LocalAuditor.maxEventsPerFlow) queue.removeFirst();
    queue.add(event);
  }

  Future<void> _migrateLegacy() async {
    final sources = [
      for (var i = 2; i >= 0; i--) File('${directory.path}/audit.$i.log'),
      for (var i = 1; i >= 0; i--) File('${directory.path}/findings.$i.log'),
      for (var i = 2; i >= 0; i--)
        File('${directory.parent.path}/image_diagnostics/images.$i.log'),
    ];
    final latest = <String, Map<String, dynamic>>{};
    final existing = <File>[];
    for (final file in sources) {
      if (!await file.exists()) continue;
      existing.add(file);
      await for (final line in file
          .openRead()
          .transform(utf8.decoder)
          .transform(const LineSplitter())) {
        try {
          final raw = jsonDecode(line);
          if (raw is! Map<String, dynamic>) continue;
          final event =
              raw['event'] is Map<String, dynamic>
                  ? raw['event'] as Map<String, dynamic>
                  : raw;
          if (event['flow'] is! String || event['time'] is! String) continue;
          latest['${event['session']}:${event['seq']}'] = event;
        } catch (_) {}
      }
    }
    final ordered =
        latest.values.toList()..sort(
          (a, b) => a['time'].toString().compareTo(b['time'].toString()),
        );
    for (final event in ordered) {
      _retain(event);
    }
    if (existing.isNotEmpty) {
      await _save();
      for (final file in existing) {
        await file.delete();
      }
    }
  }

  Future<bool> append(List<_WireEvent> batch) async {
    await _initialize();
    for (final event in batch) {
      final flow = flows[event.flow];
      if (flow == null) continue;
      try {
        final key = flow.repeatKey(event.action, event.data);
        if (key != null) {
          final last = _recent[key];
          if (last != null && event.time.difference(last).inSeconds < 3) {
            continue;
          }
          if (_recent.length >= 256) _recent.clear();
          _recent[key] = event.time;
        }
        final description = flow.describe(event.data);
        final data =
            flow is AuditEnricher
                ? await (flow as AuditEnricher).enrich(
                  event.action,
                  description,
                  event.time,
                )
                : description;
        final entry = <String, dynamic>{
          'time': event.time.toIso8601String(),
          'session': session,
          'seq': ++_sequence,
          'flow': event.flow,
          'action': event.action,
          'data': data,
          if (event.error != null) 'error': _short(event.error!),
          if (event.stack != null) 'stack': _short(event.stack!),
        };
        if (utf8.encode(jsonEncode(entry)).length >
            LocalAuditor.maxStoredEventBytes) {
          entry['data'] = {'status': 'omitted_oversized_data'};
        }
        _retain(entry);
      } catch (_) {
        // An unserializable diagnostic must not interrupt the worker.
      }
    }
    await _save();
    return true;
  }

  static String _short(String text) =>
      text.length <= 1500 ? text : text.substring(0, 1500);

  Future<void> _save() async {
    final temp = File('${directory.path}/events.tmp');
    await temp.writeAsString(
      jsonEncode({
        for (final entry in _events.entries) entry.key: entry.value.toList(),
      }),
      flush: true,
    );
    try {
      await temp.rename(_file.path);
    } on FileSystemException {
      if (await _file.exists()) await _file.delete();
      await temp.rename(_file.path);
    }
  }

  Future<String> export(int failures) async {
    await _initialize();
    final findings = <Map<String, Object?>>[];
    final raw = <Map<String, dynamic>>[];
    for (final entry in _events.entries) {
      final flow = flows[entry.key];
      for (final event in entry.value) {
        if (flow is AuditFindings) {
          final finding = (flow as AuditFindings).finding(event);
          if (finding != null) findings.add({...finding, 'event': event});
        }
        if (flow is! AuditExportFilter ||
            (flow as AuditExportFilter).includeInExport(event)) {
          raw.add(event);
        }
      }
    }
    findings.sort(
      (a, b) => (b['event'] as Map)['time'].toString().compareTo(
        (a['event'] as Map)['time'].toString(),
      ),
    );
    final out = StringBuffer(
      'Musync • Auditoria\n'
      'Limite: 100 eventos por fluxo\nFalhas internas nesta execução: $failures\n\n'
      '=== FALHAS E AVISOS ===\n',
    );
    if (findings.isEmpty) out.writeln('Nenhuma ocorrência classificada.');
    for (final finding in findings) {
      out.writeln(jsonEncode(finding));
    }
    out.writeln('\n=== EVENTOS (JSON por linha) ===');
    for (final event in raw) {
      out.writeln(jsonEncode(event));
    }
    return out.toString();
  }
}
