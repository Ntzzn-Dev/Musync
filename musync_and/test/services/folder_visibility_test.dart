import 'package:flutter_test/flutter_test.dart';
import 'package:musync_and/helpers/preferences_helper.dart';
import 'package:musync_and/services/folder_visibility.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FolderVisibility.show', () {
    test('Deve reexibir só a pasta selecionada', () async {
      SharedPreferences.setMockInitialValues({
        'folders_hidden': ['/Musicas', '/Downloads'],
      });

      await FolderVisibility.show('/Musicas');

      expect(
        await PreferencesHelper.getHiddenFolders(),
        ['/Downloads'],
      );

      await FolderVisibility.show('/Downloads');

      expect(
        await PreferencesHelper.getHiddenFolders(),
        [],
      );
    });
  });

  group('FolderVisibility.hide', () {
    test('Deve ocultar a pasta selecionada', () async {
      SharedPreferences.setMockInitialValues({
        'folders_hidden': [],
      });

      await FolderVisibility.hide('/Musicas');

      expect(
        await PreferencesHelper.getHiddenFolders(),
        ['/Musicas'],
      );

      await FolderVisibility.hide('/Downloads');

      expect(
        await PreferencesHelper.getHiddenFolders(),
        ['/Musicas', '/Downloads'],
      );
    });
  });

  group('FolderVisibility.getFolderName', () {
    test('Deve retornar o nome da pasta que contém o arquivo', () {
      final filePath = p.join('storage', 'Music', 'Album', 'song.mp3');

      expect(FolderVisibility.getFolderName(filePath), '/Album');
    });
  });
}
