import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musync_and/services/actionlist.dart';

void main() {
  group('ActionList.getMusicAtual', () {
    test('Deve retornar null quando a fila está vazia', () {
      final actionList = ActionList();

      expect(actionList.getMusicAtual(0), isNull);
    });

    test('Deve retornar null para um índice fora da fila', () {
      final music = MediaItem(id: 'song-1', title: 'Música 1');
      final actionList = ActionList()..setMusicListAtual([music]);

      expect(actionList.getMusicAtual(-1), isNull);
      expect(actionList.getMusicAtual(1), isNull);
    });

    test('Deve retornar a música no índice válido', () {
      final music = MediaItem(id: 'song-1', title: 'Música 1');
      final actionList = ActionList()..setMusicListAtual([music]);

      expect(actionList.getMusicAtual(0)?.id, music.id);
    });
  });

  group('ActionList.addDownloadedSong', () {
    const filePath = '/storage/emulated/0/Music/song.mp3';
    final song = MediaItem(
      id: 'content://media/song-1',
      title: 'Song',
      extras: {'path': filePath},
    );

    test('Deve adicionar à lista total e à principal quando a pasta corresponde', () {
      final actionList = ActionList()
        ..mainPlaylist = SetList(tag: '/Music')
        ..viewingPlaylist = SetList(tag: 'artist:Prince Royce');

      actionList.addDownloadedSong(song, filePath);

      expect(actionList.songsAll, [song]);
      expect(actionList.songsAllPlaylist, [song]);
    });

    test('Não deve adicionar à principal quando ela aponta para outra pasta', () {
      final actionList = ActionList()
        ..mainPlaylist = SetList(tag: '/RingTones')
        ..viewingPlaylist = SetList(tag: 'artist:Prince Royce');

      actionList.addDownloadedSong(song, filePath);

      expect(actionList.songsAll, [song]);
      expect(actionList.songsAllPlaylist, isEmpty);
    });

    test('Não deve duplicar a música nas listas', () {
      final actionList = ActionList()
        ..mainPlaylist = SetList(tag: '/Music')
        ..songsAll = [song]
        ..songsAllPlaylist = [song];

      actionList.addDownloadedSong(song, filePath);

      expect(actionList.songsAll, hasLength(1));
      expect(actionList.songsAllPlaylist, hasLength(1));
    });
  });
}
