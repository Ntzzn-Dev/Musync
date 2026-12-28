import 'package:shared_preferences/shared_preferences.dart';

class PreferencesHelper {
  static final Future<SharedPreferences> _prefs =
  SharedPreferences.getInstance();

  static Future<String> getMainPlaylist() async {
    final prefs = await _prefs;
    return prefs.getString('playlist_main') ?? '/Todas';
  }

  static Future<void> setMainPlaylist(String playlist) async {
    final prefs = await _prefs;
    await prefs.setString('playlist_main', playlist);
  }

  static Future<String> getDefaultYtbPlaylist() async {
    final prefs = await _prefs;
    return prefs.getString('default_ytb_playlist') ?? '';
  }

  static Future<void> setDefaultYtbPlaylist(String urlPlaylist) async {
    final prefs = await _prefs;
    await prefs.setString('default_ytb_playlist', urlPlaylist);
  }

  static Future<String> getDownloadDirectory() async {
    final prefs = await _prefs;
    return prefs.getString('dir_download') ?? '';
  }

  static Future<void> setDownloadDirectory(String dirDownload) async {
    final prefs = await _prefs;
    await prefs.setString('dir_download', dirDownload);
  }

  static Future<int> getEnergyMode() async {
    final prefs = await _prefs;
    return prefs.getInt('energy_mode') ?? 2;
  }

  static Future<void> setEnergyMode(int energyMode) async {
    final prefs = await _prefs;
    await prefs.setInt('energy_mode', energyMode);
  }

  static Future<bool> getCheckUpdatesOnLaunch() async {
    final prefs = await _prefs;
    return prefs.getBool('check_updates_on_launch') ?? true;
  }

  static Future<void> setCheckUpdatesOnLaunch(bool enabled) async {
    final prefs = await _prefs;
    await prefs.setBool('check_updates_on_launch', enabled);
  }

  static Future<bool> getAuditImage() async {
    final prefs = await _prefs;
    return prefs.getBool('audit_image') ?? true;
  }

  static Future<void> setAuditImage(bool enabled) async {
    final prefs = await _prefs;
    await prefs.setBool('audit_image', enabled);
  }

  static Future<String?> getLastPlaylist() async {
    final prefs = await _prefs;
    return prefs.getString('pl_last');
  }

  static Future<void> setLastPlaylist(String lastPlaylist) async {
    final prefs = await _prefs;
    await prefs.setString('pl_last', lastPlaylist);
  }

  static Future<int> getLastMusic() async {
    final prefs = await _prefs;
    return prefs.getInt('msc_last') ?? 0;
  }

  static Future<void> setLastMusic(int lastMusic) async {
    final prefs = await _prefs;
    await prefs.setInt('msc_last', lastMusic);
  }

  static Future<List<String>> getHiddenFolders() async {
    final prefs = await _prefs;
    return prefs.getStringList('folders_hidden') ?? <String>[];
  }

  static Future<void> setHiddenFolders(List<String> hiddenFolders) async {
    final prefs = await _prefs;
    await prefs.setStringList('folders_hidden', hiddenFolders);
  }

}
