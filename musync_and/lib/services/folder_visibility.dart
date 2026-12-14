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
    final folderName = p.posix.basename(getFolderPath(fullPath));
    return '/$folderName';
  }

  static String getFolderPath(String fullPath) {
    final normalizedPath = fullPath.replaceAll('\\', '/');
    return p.posix.dirname(normalizedPath);
  }
}
