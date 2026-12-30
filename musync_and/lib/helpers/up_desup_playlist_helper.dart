import 'dart:developer';
import 'package:audio_service/audio_service.dart';
import 'package:musync_and/database/database_helper.dart';

class UpDesupPlaylistHelper {
  UpDesupPlaylistHelper._();

  static final DatabaseHelper _database = DatabaseHelper.instance;
  static String? _lastUpedId;
  static String? _upPlaylistTag;
  static int _upRequest = 0;

  static String? get lastUpedId => _lastUpedId;

  static Future<void> refreshUpButton({
    required String playlistId,
    required void Function() onChanged,
  }) async {
    final request = ++_upRequest;
    if (_upPlaylistTag != playlistId) {
      _upPlaylistTag = playlistId;
      if (_lastUpedId != null) {
        _lastUpedId = null;
        onChanged();
      }
    }

    try {
      final id = await _database.lastUpedId(playlistId);
      if (request != _upRequest || id == _lastUpedId) return;
      _lastUpedId = id;
      onChanged();
    } catch (error, stackTrace) {
      log('Erro ao atualizar o botão Upar: $error', stackTrace: stackTrace);
    }
  }

  static Future<void> set({
    required String playlistId,
    required String musicId,
    required String title,
    required bool isUp,
    bool bulk = false,
  }) async {
    if (isUp && bulk) {
      await _database.upInPlaylistForBulk(playlistId, musicId, title);
    } else if (isUp) {
      await _database.upInPlaylist(playlistId, musicId, title);
    } else {
      await _database.desupInPlaylist(playlistId, musicId, title);
    }
  }

  static Future<void> setMany({
    required String playlistId,
    required Iterable<String> musicIds,
    required Iterable<MediaItem> songs,
    required bool isUp,
  }) async {
    final songsById = {for (final song in songs) song.id: song};
    for (final id in musicIds) {
      final song = songsById[id];
      if (song == null) continue;

      await set(
        playlistId: playlistId,
        musicId: song.id,
        title: song.title,
        isUp: isUp,
        bulk: isUp,
      );
    }
  }

  static Future<bool> isLatest({
    required String playlistId,
    required String musicId,
    required bool isUp,
  }) {
    return isUp
        ? _database.isLastUped(idMsc: musicId, idPlaylist: playlistId)
        : _database.isLastDesuped(idMsc: musicId, idPlaylist: playlistId);
  }

  static Future<void> clearPlaylist(String playlistId) => _database.unupInPlaylist(playlistId);

  static Future<void> clearAll() => _database.unupInAllPlaylists();
}
