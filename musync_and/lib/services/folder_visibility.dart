import 'package:musync_and/helpers/preferences_helper.dart';
import 'package:path/path.dart' as p;

class FolderVisibility {
  static Future<void> hide(String folder) async {
    final folders = await PreferencesHelper.getHiddenFolders();
    if (!folders.contains(folder)) {
      folders.add(folder);
      await PreferencesHelper.setHiddenFolders(folders);
    }
  }

  static Future<void> show(String folder) async {
    final folders = await PreferencesHelper.getHiddenFolders();
    folders.remove(folder);
    await PreferencesHelper.setHiddenFolders(folders);
  }

  static String getFolderName(String fullPath) {
    final normalizedPath = fullPath.replaceAll('\\', '/');
    final folderName = p.posix.basename(p.posix.dirname(normalizedPath));
    return '/$folderName';
  }
}
