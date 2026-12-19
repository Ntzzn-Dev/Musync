import 'package:flutter/material.dart';
import 'package:musync_and/dtos/exception/install_permission_required.dart';
import 'package:musync_and/services/app_updater.dart';
import 'package:musync_and/widgets/popup/popup_choice.dart';

Future<void> checkForUpdates(
  BuildContext context, {
  bool showUpToDateMessage = true,
}) async {
  try {
    final release = await AppUpdater.checkForUpdate();
    if (!context.mounted) return;

    if (release == null) {
      if (showUpToDateMessage) {
        _alert(context, 'O Musync já está atualizado.');
      }
      return;
    }

    final shouldInstall = await popupChoiceDialog(
      context,
      title: 'Musync ${release.version} disponível',
      message: '${release.notes.trim().isEmpty
          ? 'Uma nova versão está disponível.'
          : release.notes.trim()}\n\nDeseja baixar e instalar?',
      icon: Icons.system_update,
      cancelText: 'Depois',
      confirmText: 'Baixar e instalar',
    );
    if (!shouldInstall || !context.mounted) return;

    _alert(context, 'Baixando atualização…');
    await AppUpdater.downloadAndInstall(release);
  } on InstallPermissionRequired {
    if (!context.mounted) return;
    _alert(context, 'Permita instalações do Musync nas configurações e toque em verificar novamente para instalar.');
  } catch (error) {
    if (!context.mounted) return;
    _alert(context, 'Não foi possível atualizar: $error');
  }
}

void _alert(BuildContext context, String text){
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(text), duration: Duration(seconds: 4)),
  );
}
