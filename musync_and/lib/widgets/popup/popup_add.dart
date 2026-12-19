import 'dart:async';

import 'package:flutter/material.dart';
import 'package:musync_and/helpers/menu_helper.dart';
import 'package:musync_and/widgets/popup/popup_modules/popup_module.dart';

Future<bool> popupAdd(
  BuildContext context, {
  String title = '',
  required List<PopupModule<dynamic>> modules,
  FutureOr<void> Function(List<dynamic> values)? onConfirm,
}) async {
  final errors = List<bool>.filled(modules.length, false);

  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: title.isEmpty
            ? null
            : Text(title, textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: List.generate(modules.length, (index) =>
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: modules[index].build(context, hasError: errors[index]),
              )
            ),
          ),
        ),
        contentPadding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
        actionsPadding: const EdgeInsets.all(10),
        actionsAlignment: MainAxisAlignment.spaceBetween,
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () async {
              final navigator = Navigator.of(dialogContext);
              var valid = true;

              for (var i = 0; i < modules.length; i++) {
                errors[i] = !await modules[i].validateAsync();
                valid = valid && !errors[i];
              }

              if (!dialogContext.mounted) {
                return;
              }

              setState(() {});

              if (!valid) {
                showSnack('Corrija os campos', dialogContext);
                return;
              }

              final values = modules.map((module) => module.value).toList();
              await onConfirm?.call(values);

              if (dialogContext.mounted && navigator.mounted) {
                navigator.pop(true);
              }
            },
            child: const Text('Confirmar'),
          ),
        ],
      ),
    ),
  );

  return result ?? false;
}
