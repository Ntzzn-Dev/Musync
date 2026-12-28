import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/painting.dart';

import '../app_audit.dart';
import '../auditor.dart';
import 'image_investigator.dart';

abstract final class ImageAudit {
  static const _flow = AuditFlowIds.images;
  static final _active = <String>{};
  static final _decoded = <String, DateTime>{};

  static void observe(
    ImageProvider<Object> provider,
    MediaItem item,
    String source,
  ) {
    if (!appAuditor.isFlowEnabled(_flow)) return;

    final key = '$source:${item.id}:${provider.hashCode}';
    if (_active.length >= 64 && !_active.contains(key)) {
      return;
    }

    final decodedAt = _decoded[key];
    if (decodedAt != null && DateTime.now().difference(decodedAt).inSeconds < 30) {
      return;
    }
    if (!_active.add(key)) return;
    try {
      final stream = provider.resolve(ImageConfiguration.empty);
      Timer? timer;
      late final ImageStreamListener listener;

      void stop() {
        timer?.cancel();
        stream.removeListener(listener);
        _active.remove(key);
      }

      listener = ImageStreamListener(
        (image, synchronous) {
          if (_decoded.length >= 2048) {
            _decoded.clear();
          }

          _decoded[key] = DateTime.now();
          image.dispose();
          stop();
        },
        onError: (error, stack) {
          record('$source.image.error', item, error, stack);
          stop();
        },
      );

      timer = Timer(const Duration(seconds: 15), stop);
      stream.addListener(listener);
    } catch (error, stack) {
      _active.remove(key);
      record('$source.image.error', item, error, stack);
    }
  }

  static void record(
    String action,
    Object? data, [
    Object? error,
    StackTrace? stack,
  ]) {
    if (!appAuditor.isFlowEnabled(_flow)) return;

    if (error != null || action.endsWith('.error')) {
      appAuditor.record(AuditEvent(_flow, action, data, error, stack));
    }
    ImageInvestigator.observe(action, data, appAuditor);
  }
}
