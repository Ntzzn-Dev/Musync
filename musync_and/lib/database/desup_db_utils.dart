import 'package:musync_and/database/database_helper.dart';

class DesupDbUtils {
  DesupDbUtils();

  Future<void> desupInPlaylist(String idPlaylist, String idMusic, String title) =>
    DatabaseHelper.instance.setPlaylistMarker(
      markerTable: 'desup_musics',
      otherTable: 'up_musics',
      idPlaylist: idPlaylist,
      idMusic: idMusic,
      title: title,
      toggleLatest: true,
    );

  Future<bool> isLastDesuped({required String idMsc, required String idPlaylist}) async {
    final db = await DatabaseHelper.instance.database;
    final result = await db.query(
      'desup_musics',
      columns: ['id_music'],
      where: 'id_playlist = ?',
      whereArgs: [idPlaylist],
      orderBy: 'added_at DESC, rowid DESC',
      limit: 1,
    );

    return result.isNotEmpty && result.first['id_music'] == idMsc;
  }

  Future<List<String>> loadDesupMusics(String idPlaylist) async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query(
      'desup_musics',
      columns: ['id_music'],
      where: 'id_playlist = ?',
      whereArgs: [idPlaylist],
      orderBy: 'added_at ASC, rowid ASC',
    );

    return rows.map((row) => row['id_music'] as String).toList();
  }

  Future<void> unupInPlaylist(String idPlaylist) async {
    final db = await DatabaseHelper.instance.database;
    await db.transaction((txn) async {
      await txn.delete(
        'up_musics',
        where: 'id_playlist = ?',
        whereArgs: [idPlaylist],
      );
      await txn.delete(
        'desup_musics',
        where: 'id_playlist = ?',
        whereArgs: [idPlaylist],
      );
    });
  }

  Future<void> unupInAllPlaylists() async {
    final db = await DatabaseHelper.instance.database;
    await db.transaction((txn) async {
      await txn.delete('up_musics');
      await txn.delete('desup_musics');
    });
  }
}
