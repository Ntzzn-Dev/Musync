import 'package:musync_and/database/database_helper.dart';

class UpDbUtils {
  UpDbUtils();

  Future<void> upInPlaylist(String idPlaylist, String idMusic, String title) =>
      DatabaseHelper.instance.setPlaylistMarker(
      markerTable: 'up_musics',
      otherTable: 'desup_musics',
      idPlaylist: idPlaylist,
      idMusic: idMusic,
      title: title,
      toggleLatest: true,
    );

  Future<void> upInPlaylistForBulk(String idPlaylist, String idMusic, String title) =>
    DatabaseHelper.instance.setPlaylistMarker(
      markerTable: 'up_musics',
      otherTable: 'desup_musics',
      idPlaylist: idPlaylist,
      idMusic: idMusic,
      title: title,
      toggleLatest: false,
    );

  Future<bool> isLastUped({required String idMsc, required String idPlaylist}) async =>
      await lastUpedId(idPlaylist) == idMsc;

  Future<String?> lastUpedId(String idPlaylist) async {
    final db = await DatabaseHelper.instance.database;
    final result = await db.query(
      'up_musics',
      columns: ['id_music'],
      where: 'id_playlist = ?',
      whereArgs: [idPlaylist],
      orderBy: 'added_at DESC, rowid DESC',
      limit: 1,
    );
    return result.isEmpty ? null : result.first['id_music'] as String;
  }

  Future<List<String>> loadUpMusics(String idPlaylist) async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query(
      'up_musics',
      columns: ['id_music'],
      where: 'id_playlist = ?',
      whereArgs: [idPlaylist],
      orderBy: 'added_at DESC, rowid DESC',
    );
    return rows.map((row) => row['id_music'] as String).toList();
  }
}
