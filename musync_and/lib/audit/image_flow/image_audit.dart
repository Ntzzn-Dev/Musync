import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/painting.dart';
import 'package:musync_and/helpers/preferences_helper.dart';

import '../app_audit.dart';
import '../auditor.dart';
import 'image_investigator.dart';

abstract final class ImageAudit {
  static bool _enabled = true;
  static final _active = <String>{};
  static final _cancelActive = <String, void Function()>{};
  static final _decoded = <String, DateTime>{};

  static bool get enabled => _enabled;

  static Future<void> initialize() async {
    _enabled = await PreferencesHelper.getAuditImage();
    ImageInvestigator.setEnabled(_enabled);
  }

  static Future<void> setEnabled(bool enabled) async {
    _enabled = enabled;
    ImageInvestigator.setEnabled(enabled);
    if (!enabled) {
      for (final cancel in List<void Function()>.of(_cancelActive.values)) {
        cancel();
      }
    }
    await PreferencesHelper.setAuditImage(enabled);
  }

  static void observe(
    ImageProvider<Object> provider,
    MediaItem item,
    String source,
  ) {
    if (!_enabled) return;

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
        _cancelActive.remove(key);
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
      _cancelActive[key] = stop;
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
    if (!_enabled) return;

    if (error != null || action.endsWith('.error')) {
      appAuditor.record(AuditEvent('images', action, data, error, stack));
    }
    ImageInvestigator.observe(action, data, appAuditor.record);
  }
}
