import 'package:flutter/material.dart';
import 'package:audio_service/audio_service.dart';
import 'package:musync_and/helpers/preferences_helper.dart';
import 'package:musync_and/pages/main_page.dart';
import 'package:musync_and/helpers/audio_player_helper.dart';
import 'package:musync_and/audit/image_flow/image_audit.dart';
import 'themes.dart';
import 'services/audio_player.dart';
import 'package:intl/date_symbol_data_local.dart';
//import 'package:musync_and/helpers/database_helper.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  modoDeEnergia = await PreferencesHelper.getEnergyMode();
  await ImageAudit.initialize();

  final conf = AudioServiceConfig(
    androidNotificationChannelId: 'com.nathandv.musync_and',
    androidNotificationChannelName: 'mediaPlayback',
    androidShowNotificationBadge: true,
    androidNotificationOngoing: false,
    androidStopForegroundOnPause: modoDeEnergia == 0,
  );

  mscAudPl = await AudioService.init(
    builder: () => MusyncAudioHandler(),
    config: conf,
  );

  await initializeDateFormatting('pt_BR', null);
  //await DatabaseHelper.instance.deleteDatabaseFile();
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Musync',
      theme: lighttheme(),
      darkTheme: darktheme(),
      themeMode: ThemeMode.system,
      home: MusicPage(),
    );
  }
}
