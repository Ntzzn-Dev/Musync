import 'package:flutter/material.dart';
import 'package:audio_service/audio_service.dart';
import 'package:musync_and/helpers/preferences_helper.dart';
import 'package:musync_and/pages/main_page.dart';
import 'package:musync_and/helpers/audio_player_helper.dart';
import 'package:musync_and/audit/app_audit.dart';
import 'package:musync_and/audit/auditor.dart';
import 'themes.dart';
import 'services/audio_player.dart';
import 'package:intl/date_symbol_data_local.dart';
//import 'package:musync_and/helpers/database_helper.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  modoDeEnergia = await PreferencesHelper.getEnergyMode();
  appAuditor.setFlowEnabled(
    AuditFlowIds.images,
    await PreferencesHelper.getAuditImage(),
  );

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
