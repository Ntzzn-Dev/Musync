import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/painting.dart';
import 'package:http/http.dart' as http;
import 'package:mime/mime.dart' show lookupMimeType;
import 'package:on_audio_query/on_audio_query.dart';
import 'package:path_provider/path_provider.dart';
import 'package:musync_and/audit/image_flow/image_audit.dart';

class ArtworkHelper {
  static final OnAudioQuery _onAudioQuery = OnAudioQuery();
  static final Map<int, Future<Uint8List?>> _artworkCache = {};
  static final Map<int, Future<Uri?>> _artUriCache = {};
  static final Map<String, Future<Uint8List?>> _uriArtworkCache = {};

  static String? mimeTypeForImage(Uint8List bytes, [String? fallback]) =>
      lookupMimeType('', headerBytes: bytes) ?? fallback;

  static Future<Uint8List?> loadArtwork(int songId) async {
    try {
      final cached = await _artworkCache.putIfAbsent(
        songId,
        () async => _onAudioQuery.queryArtwork(
          songId,
          ArtworkType.AUDIO,
          size: 1000,
          quality: 100,
        ),
      );

      if (cached == null || cached.isEmpty) {
        _artworkCache.remove(songId);
        _artUriCache.remove(songId);
      }
      return cached;
    } catch (error, stack) {
      ImageAudit.record('artwork.load.error', songId, error, stack);
      _artworkCache.remove(songId);
      _artUriCache.remove(songId);
      rethrow;
    }
  }

  static Future<Uint8List?> loadForItem(MediaItem item) async {
    final artUri = item.artUri;
    Uint8List? bytes;

    try {
      if (artUri != null && artUri.scheme == 'file') {
        final path = artUri.toFilePath();
        bytes = await _uriArtworkCache.putIfAbsent(path, () async {
          final file = File(path);
          return await file.exists() ? file.readAsBytes() : null;
        });
      } else {
        final songId = item.extras?['songId'];
        if (songId is int) {
          bytes = await loadArtwork(songId);
        }
      }

      if (bytes == null || bytes.isEmpty) {
        ImageAudit.record('list.artwork.empty', item);
        return null;
      }

      ImageAudit.observe(MemoryImage(bytes), item, 'list');
      return bytes;
    } catch (error, stack) {
      ImageAudit.record('list.artwork.load.error', item, error, stack);
      rethrow;
    }
  }

  static Future<Uri?> resolveArtUri(int songId) async {
    try {
      final uri = await _artUriCache.putIfAbsent(songId, () async {
        final bytes = await loadArtwork(songId);
        if (bytes == null || bytes.isEmpty) {
          _artUriCache.remove(songId);
          return null;
        }

        final path = '${(await getTemporaryDirectory()).path}/$songId.jpg';
        final file = File(path);

        if (!await file.exists() || await file.length() != bytes.length) {
          await file.writeAsBytes(bytes, flush: true);
        }

        return Uri.file(path);
      });
      return uri;
    } catch (error, stack) {
      ImageAudit.record('artwork.resolve.error', songId, error, stack);
      _artUriCache.remove(songId);
      rethrow;
    }
  }

  static Future<MediaItem> withArtUri(MediaItem item) async {
    final songId = item.extras?['songId'];
    if (item.artUri == null && songId is int) {
      return item.copyWith(artUri: await resolveArtUri(songId));
    }
    return item;
  }

  static Future<String?> toBase64(MediaItem item) async {
    final artUri = item.artUri;
    if (artUri != null) {
      try {
        if (artUri.scheme == 'file') {
          final file = File(artUri.toFilePath());
          if (await file.exists()) return base64Encode(await file.readAsBytes());
        } else if (artUri.scheme == 'http' || artUri.scheme == 'https') {
          final response = await http.get(artUri);
          if (response.statusCode == 200) {
            return base64Encode(response.bodyBytes);
          }
        }
      } catch (error, stack) {
        ImageAudit.record('artwork.base64.error', item, error, stack);
      }
      return null;
    }

    final songId = item.extras?['songId'];
    if (songId is! int) return null;
    final artwork = await loadArtwork(songId);
    return artwork == null ? null : base64Encode(artwork);
  }
}
