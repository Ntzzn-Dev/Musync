import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audiotags/audiotags.dart';
import 'package:flutter/services.dart';

import '../auditor.dart';

abstract final class ImageInvestigator {
  static bool enabled = true;
  static const _channel = MethodChannel('musync/image_audit');
  static final _tasks = <Future<void>>{};
  static final _recent = <String, DateTime>{};
  static Future<void> _tagsQueue = Future.value();
  static Timer? _notificationTimer;
  static (MediaItem, String, void Function(AuditEvent))? _pendingNotification;
  static DateTime? _lastEmptyCheck;

  static void setEnabled(bool value) {
    enabled = value;
    if (value) return;

    _notificationTimer?.cancel();
    _notificationTimer = null;
    _pendingNotification = null;
  }

  static void observe(
    String action,
    Object? data,
    void Function(AuditEvent) record,
  ) {
    if (!enabled) return;

    if (data is! MediaItem) {
      return;
    }
    if (_isNotification(action)) {
      _queueNotification(data, action, record);
      return;
    }
    if (!_needsInvestigation(action) || !_allowListCheck(action)) {
      return;
    }
    if (_recentlyInvestigated(data, false) || _tasks.length >= 2) {
      return;
    }

    _schedule(data, false, action, record);
  }

  static bool _allowListCheck(String action) {
    if (action != 'list.artwork.empty') {
      return true;
    }

    final now = DateTime.now();
    if (_lastEmptyCheck != null && now.difference(_lastEmptyCheck!).inSeconds < 15) {
      return false;
    }

    _lastEmptyCheck = now;
    return true;
  }

  static void _queueNotification(
    MediaItem item,
    String action,
    void Function(AuditEvent) record,
  ) {
    _pendingNotification = (item, action, record);
    _notificationTimer?.cancel();
    _notificationTimer = Timer(
      const Duration(milliseconds: 900),
      _checkPendingNotification,
    );
  }

  static void _checkPendingNotification() {
    _notificationTimer?.cancel();
    _notificationTimer = null;
    final pending = _pendingNotification;

    _pendingNotification = null;
    if (!enabled || pending == null) {
      return;
    }

    final (item, action, record) = pending;
    if (_tasks.length >= 2) {
      _pendingNotification = pending;
      _notificationTimer = Timer(
        const Duration(milliseconds: 250),
        _checkPendingNotification,
      );
      return;
    }
    if (_recentlyInvestigated(item, true)) {
      return;
    }

    _schedule(item, true, action, record);
  }

  static bool _isNotification(String action) =>
      action.startsWith('notification.publish.') ||
      action == 'notification.resolve.error' ||
      action == 'notification.batch.error' ||
      action == 'notification.resolve.skipped';

  static bool _needsInvestigation(String action) =>
      action == 'list.image.error' ||
      action == 'list.artwork.future.error' ||
      action == 'list.artwork.empty';

  static bool _recentlyInvestigated(MediaItem item, bool notification) {
    final key = '${notification ? 'notification' : 'list'}:${item.id}:${item.artUri}';
    final now = DateTime.now();
    final previous = _recent[key];

    if (previous != null && now.difference(previous).inSeconds < 5) {
      return true;
    }
    if (_recent.length >= 2048) {
      _recent.clear();
    }

    _recent[key] = now;
    return false;
  }

  static void _schedule(
    MediaItem item,
    bool notification,
    String action,
    void Function(AuditEvent) record,
  ) {
    late final Future<void> task;
    task = _inspect(
      item,
      notification,
      action,
      record,
    ).whenComplete(() => _tasks.remove(task));
    _tasks.add(task);
    unawaited(task);
  }

  static Future<void> _inspect(
    MediaItem item,
    bool notification,
    String action,
    void Function(AuditEvent) record,
  ) async {
    try {
      if (!enabled) return;
      final native = notification ? await _inspectNotification(item) : null;
      if (!enabled) return;

      // Only inspect the audio file after Android confirms that the active
      // notification has no large icon. The normal publish path stays cheap.
      if (notification && !_notificationConfirmedMissingArtwork(native)) {
        return;
      }
      final tags = await _readTags(item);
      if (!enabled) return;
      if (!notification &&
          tags['status'] == 'read' &&
          tags['hasPictures'] != true) {
        return;
      }

      final file = await _inspectCoverFile(item.artUri);
      if (!enabled) return;
      record(
        AuditEvent('images', 'investigation.result', {
          'item': item,
          'source': action,
          'native': native,
          'tags': tags,
          'coverFile': file,
          'notification': notification,
          'loaded': false,
        }),
      );
    } catch (error, stack) {
      if (enabled) {
        record(AuditEvent('images', 'investigation.error', item, error, stack));
      }
    }
  }

  static bool _notificationConfirmedMissingArtwork(
    Map<String, Object?>? native,
  ) =>
      native?['status'] == 'observed' &&
      native?['notificationPresent'] == true &&
      native?['hasNotificationLargeIcon'] == false;

  static Future<Map<String, Object?>> _inspectNotification(
    MediaItem item,
  ) async {
    try {
      final response = await _channel
          .invokeMapMethod<String, Object?>('inspect', {'mediaId': item.id})
          .timeout(const Duration(seconds: 6));

      return response ?? {'status': 'empty_response'};
    } catch (error) {
      return {'status': 'unavailable', 'error': error.toString()};
    }
  }

  static Future<Map<String, Object?>?> _inspectCoverFile(Uri? uri) async {
    if (uri == null || uri.scheme != 'file') {
      return null;
    }

    try {
      final stat = await File.fromUri(uri).stat();

      return {
        'observedAt': DateTime.now().toUtc().toIso8601String(),
        'type': stat.type.toString(),
        'bytes': stat.size,
        'modified': stat.modified.toUtc().toIso8601String(),
      };
    } catch (error) {
      return {'error': error.toString()};
    }
  }

  static Future<Map<String, Object?>> _readTags(MediaItem item) {
    final path = item.extras?['path'];
    if (path is! String || path.isEmpty) {
      return Future.value({'status': 'no_path'});
    }

    final result = Completer<Map<String, Object?>>();

    _tagsQueue = _tagsQueue.then((_) async {
      result.complete(await _inspectTagsAtPath(path));
    });

    return result.future;
  }

  static Future<Map<String, Object?>> _inspectTagsAtPath(String path) async {
    try {
      final stat = await File(path).stat();

      if (stat.type != FileSystemEntityType.file) {
        return {'status': 'file_missing', 'path': path};
      }

      final tag = await AudioTags.read(
        path,
      ).timeout(const Duration(seconds: 10));

      return {
        'status': 'read',
        'path': path,
        'hasPictures': tag?.pictures.isNotEmpty ?? false,
        'pictureCount': tag?.pictures.length ?? 0,
        'firstPictureBytes': tag?.pictures.firstOrNull?.bytes.length ?? 0,
        'fileBytes': stat.size,
      };
    } catch (error, stack) {
      return {
        'status': 'error',
        'path': path,
        'error': error.toString(),
        'stack': stack.toString(),
      };
    }
  }

  /// Wait for already scheduled checks before taking an export snapshot.
  static Future<void> drain() async {
    _checkPendingNotification();
    await Future.wait(
      List<Future<void>>.of(_tasks),
    ).timeout(const Duration(seconds: 15), onTimeout: () => <void>[]);
  }
}
