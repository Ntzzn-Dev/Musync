import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:musync_and/helpers/audio_player_helper.dart';
import 'package:musync_and/helpers/up_desup_playlist_helper.dart';
import 'package:musync_and/helpers/preferences_helper.dart';
import 'package:musync_and/helpers/update_helper.dart';
import 'package:musync_and/services/app_updater.dart';
import 'package:musync_and/services/folder_visibility.dart';
import 'package:musync_and/themes.dart';
import 'package:musync_and/audit/app_audit.dart';
import 'package:musync_and/audit/auditor.dart';
import 'package:musync_and/widgets/popup/popup_confirm.dart';
import 'package:musync_and/widgets/popup/popup_info.dart' as info;
import 'package:intl/intl.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final TextEditingController _playlistDefault = TextEditingController();
  final TextEditingController _dirDownload = TextEditingController();
  final ValueNotifier<List<bool>> _modeBattery = ValueNotifier([false, false, true]);
  bool _checkingUpdates = false;
  bool _exportingImageLog = false;
  bool _checkUpdatesOnLaunch = false;
  bool _auditImage = false;
  List<String> _hiddenFolders = [];

  @override
  void initState() {
    super.initState();
    carregarPreferencias();

    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }

  @override
  void dispose() {
    super.dispose();
  }

  void carregarPreferencias() async {
    final plDefault = await PreferencesHelper.getDefaultYtbPlaylist();
    final dirDownload = await PreferencesHelper.getDownloadDirectory();
    final modoEnergia = await PreferencesHelper.getEnergyMode();
    final hiddenFolders = await PreferencesHelper.getHiddenFolders();
    final checkUpdatesOnLaunch =
        await PreferencesHelper.getCheckUpdatesOnLaunch();
    final auditImage =
        await PreferencesHelper.getAuditImage();

    if (!mounted) return;


    setState(() {
      _playlistDefault.text = plDefault;
      _dirDownload.text = dirDownload;
      _hiddenFolders = hiddenFolders.toList()..sort();
      _checkUpdatesOnLaunch = checkUpdatesOnLaunch;
      _modeBattery.value = List.generate(3, (index) => index == modoEnergia);
      _auditImage = auditImage;
    });
  }

  Future<void> _restoreHiddenFolder(String folder) async {
    await FolderVisibility.show(folder);
    if (!mounted) return;
    setState(() {
      _hiddenFolders.remove(folder);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('A pasta $folder será carregada na próxima inicialização.')),
    );
  }

  Future<void> save() async {
    await PreferencesHelper.setDefaultYtbPlaylist(_playlistDefault.text);
    await PreferencesHelper.setDownloadDirectory(_dirDownload.text);
    await PreferencesHelper.setEnergyMode(_modeBattery.value.indexWhere((v) => v));

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Preferências salvas.')),
    );
  }

  Future<void> _pickDownloadDirectory() async {
    try {
      final selectedDirectory = await FilePicker.getDirectoryPath();
      if (selectedDirectory == null || !mounted) return;

      setState(() => _dirDownload.text = selectedDirectory);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível selecionar a pasta.')),
      );
    }
  }

  Future<void> _checkForUpdates() async {
    if (_checkingUpdates) return;
    setState(() => _checkingUpdates = true);
    try {
      await checkForUpdates(context);
    } finally {
      if (mounted) setState(() => _checkingUpdates = false);
    }
  }

  Future<void> _exportImageLog() async {
    if (_exportingImageLog) {
      return;
    }
    setState(() => _exportingImageLog = true);

    try {
      final text = await appAuditor.exportText();

      if (!mounted) {
        return;
      }

      await SharePlus.instance.share(
        ShareParams(
          title: "Auditoria musync",
          files: [XFile.fromData(utf8.encode(text), mimeType: 'text/plain')],
          fileNameOverrides: ['musync-audit.txt']
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível exportar o diagnóstico.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _exportingImageLog = false);
      }
    }
  }

  Future<void> _setCheckUpdatesOnLaunch(bool enabled) async {
    setState(() => _checkUpdatesOnLaunch = enabled);
    await PreferencesHelper.setCheckUpdatesOnLaunch(enabled);
  }

  Future<void> _setAudit(bool enabled) async {
    setState(() => _auditImage = enabled);
    appAuditor.setFlowEnabled(AuditFlowIds.images, enabled);
    await PreferencesHelper.setAuditImage(enabled);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'CONFIGURAÇÕES',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
              child: Column(
              children: [
                Text(
                  'SISTEMA',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Card(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  surfaceTintColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    leading: Icon(
                      Icons.system_update,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    title: Text(
                      'Atualização do Musync',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    subtitle: Text(
                      'Verificar novas versões no GitHub',
                      style: Theme.of(context).inputDecorationTheme.hintStyle
                    ),
                    onTap: _checkingUpdates ? null : _checkForUpdates,
                  ),
                ),
                Card(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  surfaceTintColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: FutureBuilder<
                    ({String version, int buildNumber, DateTime installedAt})
                  >(
                    future: AppUpdater.getInstalledVersion(),
                    builder: (context, snapshot) {
                      final textColor = Theme.of(
                        context,
                      ).extension<CustomColors>()?.textForce;
                      final subtextColor = Theme.of(
                        context,
                      ).extension<CustomColors>()?.subtextForce;

                      final String title;
                      final String subtitle;

                      if (snapshot.hasData) {
                        final app = snapshot.data!;
                        title = 'Versão ${app.version}';
                        subtitle =
                          'Build ${app.buildNumber}\n'
                          'Atualizada em '
                          '${DateFormat('dd/MM/yyyy HH:mm').format(app.installedAt)}';
                      } else if (snapshot.hasError) {
                        title = 'Versão instalada';
                        subtitle = 'Não foi possível carregar os dados.';
                      } else {
                        title = 'Versão instalada';
                        subtitle = 'Carregando…';
                      }

                      return ListTile(
                        leading: Icon(
                          Icons.info_outline_rounded,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        title: Text(
                          title,
                          style: TextStyle(color: textColor),
                        ),
                        subtitle: Text(
                          subtitle,
                          style: TextStyle(color: subtextColor),
                        ),
                        onTap: _checkingUpdates ? null : _checkForUpdates,
                      );
                    },
                  ),
                ),
                Card(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  surfaceTintColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: SwitchListTile(
                    secondary: Icon(
                      Icons.update_rounded,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    title: Text('Verificar atualizações ao iniciar'),
                    value: _checkUpdatesOnLaunch,
                    onChanged: _setCheckUpdatesOnLaunch,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'PREDEFINIÇÕES',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _playlistDefault,
                  style: TextStyle(
                    fontSize: 13,
                    color:
                      Theme.of(context).extension<CustomColors>()?.textForce,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Playlist padrão',
                    contentPadding: EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _dirDownload,
                  style: TextStyle(
                    fontSize: 13,
                    color:
                        Theme.of(
                          context,
                        ).extension<CustomColors>()?.textForce,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Diretório para downloads',
                    contentPadding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 12,
                    ),
                    suffixIcon: IconButton(
                      tooltip: 'Buscar pasta',
                      onPressed: _pickDownloadDirectory,
                      icon: const Icon(Icons.folder_open_outlined),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'PASTAS OCULTAS',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 20),
                if (_hiddenFolders.isEmpty)
                  Card(
                    color: Theme.of(context).colorScheme.surfaceContainerLow,
                    surfaceTintColor: Colors.transparent,
                    child: const ListTile(
                      title: Text('Nenhuma pasta oculta'),
                    ),
                  )
                else
                  Column(
                    children: _hiddenFolders.map((folder) {
                      return Container(
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surfaceContainerLow,
                          borderRadius: const BorderRadius.all(
                            Radius.circular(20),
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              child: Text(folder),
                            ),
                            ElevatedButton(
                              onPressed: () => _restoreHiddenFolder(folder),
                              child: const Icon(Icons.visibility),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerLow,
                    borderRadius: const BorderRadius.all(
                      Radius.circular(20),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                          ),
                          child: Text("Remover Ups totais"),
                        ),
                        ElevatedButton(
                          onPressed: () async {
                            bool pode = await popupConfirm(
                              context,
                              message: "Deseja remover os ups de todas as playlists?",
                            );
                            if (pode) {
                              await UpDesupPlaylistHelper.clearAll();
                              await mscAudPl.refreshUpButton();
                            }
                          },
                          child: Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerLow,
                    borderRadius: const BorderRadius.all(
                      Radius.circular(20),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                          ),
                          child: Text("Remover Ups da playlist atual"),
                        ),
                        ElevatedButton(
                          onPressed: () async {
                            bool pode = await popupConfirm(
                              context,
                              message: "Deseja remover todos os ups de \"${mscAudPl.actlist.atualPlaylist.value.title}\"",
                            );
                            if (pode) {
                              await UpDesupPlaylistHelper.clearPlaylist(mscAudPl.actlist.atualPlaylist.value.tag);
                              await mscAudPl.refreshUpButton();
                            }
                          },
                          child: Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Modos de energia",
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 152,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: ValueListenableBuilder(
                                valueListenable: _modeBattery,
                                builder: (_, value, s) {
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceAround,
                                    children: [
                                      Text(
                                        'Modo Economia.............................',
                                        style: TextStyle(
                                          color:
                                              value[0]
                                                  ? Theme.of(context).colorScheme.primary
                                                  : Theme.of(context).colorScheme.onSurface,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        'Modo Balanceado..........................',
                                        style: TextStyle(
                                          color:
                                              value[1]
                                                  ? Theme.of(context).colorScheme.primary
                                                  : Theme.of(context).colorScheme.onSurface,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        'Modo Performance........................',
                                        style: TextStyle(
                                          color:
                                              value[2]
                                                  ? Theme.of(context).colorScheme.primary
                                                  : Theme.of(context).colorScheme.onSurface,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ),
                            Column(
                              children: [
                                ValueListenableBuilder<List<bool>>(
                                  valueListenable: _modeBattery,
                                  builder: (context, selectedModes, child) {
                                    return ToggleButtons(
                                      direction: Axis.vertical,
                                      isSelected: selectedModes,
                                      onPressed: (index) async {
                                        _modeBattery.value = List.generate(
                                          3,
                                          (i) => i == index,
                                        );
                                        switch (index) {
                                          case 0:
                                            await info.popupInfo(
                                              context,
                                              title: 'Modo Economia!',
                                              message:
                                                  'Enquanto a música toca, o serviço permanece ativo. Ao pausar, ele sai do primeiro plano e o Android pode encerrar o aplicativo para economizar bateria.',
                                              icon: Icons.battery_saver_outlined,
                                              iconBackground: Theme.of(context).colorScheme.tertiary,
                                            );
                                            break;
                                          case 1:
                                            await info.popupInfo(
                                              context,
                                              title: 'Modo Balanceado!',
                                              message:
                                                  'Enquanto a música toca, o serviço permanece ativo. Ao pausar, ele continua em primeiro plano por até 1 hora; depois, o Musync encerra o serviço.',
                                              icon: Icons.battery_full_outlined,
                                            );
                                            break;
                                          case 2:
                                            await info.popupInfo(
                                              context,
                                              title: 'Modo Performance!',
                                              message:
                                                  'O serviço continua em primeiro plano mesmo com a reprodução pausada, até você encerrá-lo. Isso pode consumir mais bateria.',
                                              icon: Icons.battery_charging_full_outlined,
                                              iconBackground: Theme.of(context).colorScheme.error,
                                            );
                                            break;
                                        }
                                        if (!context.mounted) return;
                                        await info.popupInfo(
                                          context,
                                          title: 'Aviso!',
                                          message:
                                              'É recomendado salvar e reiniciar o aplicativo para que o modo funcione corretamente.',
                                          icon: Icons.info_outline,
                                        );
                                      },
                                      children: const [
                                        Icon(Icons.battery_saver_outlined),
                                        Icon(Icons.battery_full_outlined),
                                        Icon(Icons.battery_charging_full_outlined),
                                      ],
                                    );
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  'AUDITORIA',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Card(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  surfaceTintColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: SwitchListTile(
                    secondary: Icon(
                      Icons.update_rounded,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    title: Text('Auditorar imagens'),
                    value: _auditImage,
                    onChanged: _setAudit,
                  ),
                ),
                Card(
                  child: ListTile(
                    leading: Icon(
                      Icons.description_outlined,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    title: const Text('Exportar diagnóstico'),
                    subtitle: const Text(
                      'Exporta um txt com a auditoria dos ultimos possíveis erros',
                    ),
                    onTap: _exportingImageLog ? null : _exportImageLog,
                  ),
                ),
              ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  ElevatedButton(
                    onPressed: carregarPreferencias,
                    child: Text(
                      'Reverter',
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: save,
                    child: const Text('Salvar'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
