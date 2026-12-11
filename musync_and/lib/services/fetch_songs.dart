import 'package:audio_service/audio_service.dart';
import 'package:musync_and/helpers/preferences_helper.dart';
import 'package:musync_and/services/folder_visibility.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';

OnAudioQuery onAudioQuery = OnAudioQuery();

Future<void> accessStorage() async {
  final status = await Permission.audio.status;

  if (!status.isGranted) {
    final result = await Permission.audio.request();

    if (result.isPermanentlyDenied) {
      await openAppSettings();
    }
  }
}

class FetchSongs {
  static Future<List<MediaItem>> execute() async {
    List<MediaItem> items = [];

    await accessStorage().then((_) async {
      final hiddenFolders = await PreferencesHelper.getHiddenFolders();
      final songs =
          (await onAudioQuery.querySongs())
              .where(
                (song) =>
                    !hiddenFolders.contains(
                      FolderVisibility.getFolderName(song.data),
                    ),
              )
              .toList();

      final futures =
          songs.map((song) async {
            if (song.isMusic == true) {
              final date = DateTime.fromMillisecondsSinceEpoch(
                song.dateAdded! * 1000,
              );
              String album = song.album ?? '';

              return MediaItem(
                id: song.uri!,
                title: song.title,
                artist: song.artist,
                album: (album.isEmpty) ? '' : song.album,
                genre: song.genre,
                duration: Duration(milliseconds: song.duration!),
                artUri: null,
                extras: {
                  'lastModified': date.toIso8601String(),
                  'path': song.data,
                  'songId': song.id,
                },
              );
            }
            return null;
          }).toList();

      final results = await Future.wait(futures);
      items = results.whereType<MediaItem>().toList();
    });

    return items;
  }
}
