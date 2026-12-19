import 'package:flutter/material.dart';

Future<bool> popupConfirm(
  BuildContext context,{
  required String message,
  String? summary,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 30, vertical: 10),
      actionsPadding: const EdgeInsets.all(10),
      actionsAlignment: MainAxisAlignment.spaceBetween,
      content: summary == null || summary.trim().isEmpty
          ? null
          : Text(
              summary,
              textAlign: TextAlign.center,
              style: TextStyle(fontStyle: FontStyle.italic, color: Theme.of(context).colorScheme.onSurface),
          ),
      actions: [
        ElevatedButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          style: TextButton.styleFrom(foregroundColor: Colors.red),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Confirmar'),
        ),
      ],
    ),
  );

  return result ?? false;
}
