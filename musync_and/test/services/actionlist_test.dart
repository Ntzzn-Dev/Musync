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
}
