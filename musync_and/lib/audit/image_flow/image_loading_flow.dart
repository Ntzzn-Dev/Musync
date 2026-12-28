import 'dart:io';
import 'dart:typed_data';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/widgets.dart';
import 'package:musync_and/widgets/popup/popup_modules/input_image_popup_module.dart';

import '../auditor.dart';

class ImageLoadingFlow
    implements AuditFlow, AuditEnricher, AuditFindings, AuditExportFilter {
  final _starts = <String, List<DateTime>>{};

  @override
  bool includeInExport(Map<String, dynamic> event) {
    final action = event['action']?.toString() ?? '';
    return action.endsWith('.error') || action.startsWith('investigation.');
  }

  @override
  Object? describe(Object? data) {
    if (data == null || data is num || data is bool) return data;
    if (data is String) return _short(data);
    if (data is Uint8List) return _describeBytes(data);
    if (data is Uri) return _describeUri(data);
    if (data is File) return {'file': describe(data.uri)};
    if (data is ResolvedImageSelection) return _describeSelection(data);
    if (data is MediaItem) return _describeMediaItem(data);
    if (data is AsyncSnapshot) return _describeSnapshot(data);
    if (data is Map) return _describeMap(data);
    if (data is Iterable) return data.take(100).map(describe).toList();
    return _short(data.toString());
  }

  Map<String, Object?> _describeBytes(Uint8List bytes) => {
    'type': 'imageBytes',
    'length': bytes.length,
  };

  String _describeUri(Uri uri) {
    final safe =
        uri.scheme == 'file'
            ? uri
            : uri.replace(query: '', fragment: '', userInfo: '');
    return _short(safe.toString());
  }

  Map<String, Object?> _describeSelection(ResolvedImageSelection selection) => {
    'artUri': describe(selection.artUri),
    'bytes': describe(selection.bytes),
    'mimeType': selection.mimeType.toString(),
  };

  Map<String, Object?> _describeMediaItem(MediaItem item) => {
    'id': describe(item.id),
    'title': describe(item.title),
    'artist': describe(item.artist),
    'album': describe(item.album),
    'durationMs': item.duration?.inMilliseconds,
    'artUri': describe(item.artUri),
    'extras': describe(item.extras),
  };

  Map<String, Object?> _describeSnapshot(AsyncSnapshot snapshot) => {
    'state': snapshot.connectionState.name,
    'data': describe(snapshot.data),
    'error': snapshot.error?.toString(),
    'stack': snapshot.stackTrace?.toString(),
  };

  Map<String, Object?> _describeMap(Map data) =>
      data.map((key, value) => MapEntry(key.toString(), describe(value)));

  @override
  String? repeatKey(String action, Object? data) {
    if (!_isRepeatedImageAction(action)) {
      return null;
    }

    final item = data is Map ? data['item'] : data;
    final identity = item is MediaItem ? '${item.id}|${item.artUri}' : item;

    return 'images:$action:$identity';
  }

  bool _isRepeatedImageAction(String action) =>
      action == 'list.artwork.empty' ||
      action.startsWith('list.image.') ||
      action.startsWith('swipe.image.');

  @override
  Map<String, Object?>? finding(Map<String, dynamic> event) {
    final action = event['action']?.toString() ?? '';

    if (action == 'list.image.error' ||
        action == 'list.artwork.future.error' ||
        action == 'swipe.image.error') {
      return _imageErrorFinding(event);
    }
    if (action == 'investigation.error' || action == 'investigation.skipped') {
      return _warning('investigation_incomplete');
    }
    if (action == 'investigation.notification_unconfirmed') {
      return _warning('notification_unconfirmed_session_bitmap_present');
    }
    if (action != 'investigation.result' || event['data'] is! Map) {
      return null;
    }

    return _investigationFinding(event['data'] as Map);
  }

  Map<String, Object?> _imageErrorFinding(Map<String, dynamic> event) {
    final error = event['error']?.toString() ?? '';
    final missing =
        error.contains('PathNotFoundException') ||
        error.contains('Cannot retrieve length');
    return _failure(missing ? 'image_path_missing' : 'image_render_error');
  }

  Map<String, Object?>? _investigationFinding(Map data) {
    if (data['loaded'] == true) {
      return null;
    }

    final tags = data['tags'];
    if (tags is! Map || tags['status'] != 'read') {
      return _warning('metadata_check_incomplete');
    }
    if (tags['hasPictures'] != true) {
      return null;
    }
    if (data['notification'] != true) {
      return _failure('list_cover_missing_with_embedded_art');
    }

    return _notificationFinding(data['native']);
  }

  Map<String, Object?> _notificationFinding(Object? native) {
    if (native is! Map || native['status'] != 'observed') {
      return _warning('notification_unconfirmed_with_embedded_art');
    }
    if (native['hasSessionBitmap'] == false) {
      return _failure('notification_session_bitmap_missing_with_embedded_art');
    }
    if (native['notificationPresent'] == true &&
        native['hasNotificationLargeIcon'] == false) {
      return _failure('notification_large_icon_missing_with_embedded_art');
    }
    if (native['notificationPresent'] != true ||
        native['hasNotificationLargeIcon'] == null) {
      return _warning('notification_unconfirmed_with_embedded_art');
    }

    return _failure('notification_art_uri_mismatch');
  }

  Map<String, Object?> _failure(String code) => {
    'severity': 'failure',
    'code': code,
  };

  Map<String, Object?> _warning(String code) => {
    'severity': 'warning',
    'code': code,
  };

  @override
  Future<Object?> enrich(
    String action,
    Object? description,
    DateTime time,
  ) async {
    final timing = _trackTiming(action, description, time);
    if (timing != null) {
      return timing;
    }

    return _inspectPublishedFile(action, description);
  }

  Map<String, Object?>? _trackTiming(
    String action,
    Object? description,
    DateTime time,
  ) {
    final identity =
        description is Map
            ? description['songId'] ?? description['path']
            : description;

    final parts = action.split('.');
    if (identity == null || parts.length < 3) {
      return null;
    }

    final key = '${parts.take(parts.length - 1).join('.')}:$identity';
    if (parts.last == 'start') {
      if (_starts.length >= 2048) {
        _starts.clear();
      }

      final times = _starts.putIfAbsent(key, () => []);
      if (times.length < 100) {
        times.add(time);
      }

      return null;
    }
    if (parts.last != 'end' && parts.last != 'error') {
      return null;
    }

    final times = _starts[key];
    if (times == null || times.isEmpty) {
      return null;
    }

    final elapsed = time.difference(times.removeAt(0)).inMilliseconds;
    if (times.isEmpty) {
      _starts.remove(key);
    }

    return {'value': description, 'elapsedMs': elapsed};
  }

  Future<Object?> _inspectPublishedFile(
    String action,
    Object? description,
  ) async {
    if (!action.startsWith('notification.publish.') || description is! Map) {
      return description;
    }

    final uri = Uri.tryParse(description['artUri']?.toString() ?? '');
    if (uri == null || uri.scheme != 'file') {
      return description;
    }

    try {
      final stat = await File.fromUri(uri).stat();
      return {
        ...description,
        'file': {
          'observedAt': DateTime.now().toUtc().toIso8601String(),
          'type': stat.type.toString(),
          'bytes': stat.size,
          'modified': stat.modified.toUtc().toIso8601String(),
        },
      };
    } catch (error) {
      return {...description, 'fileError': _short(error.toString())};
    }
  }

  static String _short(String value) =>
      value.length <= 1500 ? value : '${value.substring(0, 1500)}…';
}
