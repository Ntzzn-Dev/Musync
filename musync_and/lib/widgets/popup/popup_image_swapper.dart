import 'package:flutter/material.dart';

Future<bool> popupImageSwapper(
  BuildContext context, {
  required ImageProvider<Object>? currentImage,
  required ImageProvider<Object> finalImage,
  String title = 'Trocar imagem',
}) async {
  return await showDialog<bool>(
    context: context,
    builder: (dialogContext) => _ImageSwapperDialog(
      title: title,
      currentImage: currentImage,
      finalImage: finalImage,
    ),
  ) ?? false;
}

class _ImageSwapperDialog extends StatefulWidget {
  const _ImageSwapperDialog({
    required this.title,
    required this.currentImage,
    required this.finalImage,
  });

  final String title;
  final ImageProvider<Object>? currentImage;
  final ImageProvider<Object> finalImage;

  @override
  State<_ImageSwapperDialog> createState() => _ImageSwapperDialogState();
}

class _ImageSwapperDialogState extends State<_ImageSwapperDialog> {
  late bool _compress = false;
  late bool _pixelate = false;
  bool imageContain = false;

  Widget _imageFrame(ImageProvider<Object>? image) {
    final fit = imageContain ? BoxFit.contain : BoxFit.cover;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: GestureDetector(
        onTap: () => setState(() => imageContain = !imageContain),
        child: SizedBox(
          width: 250,
          height: 150,
          child: ColoredBox(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: image == null
                ? const Center(child: Icon(Icons.music_note, size: 38))
                : Image(image: image, fit: fit),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(
        widget.title,
        textAlign: TextAlign.center,
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _imageFrame(widget.currentImage),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Icon(Icons.arrow_downward, color: theme.colorScheme.primary),
            ),
            _imageFrame(widget.finalImage),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Compactar'),
              value: _compress,
              onChanged: (value) => setState(() => _compress = value),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Quadricular'),
              value: _pixelate,
              onChanged: (value) => setState(() => _pixelate = value),
            ),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.all(10),
      actionsAlignment: MainAxisAlignment.spaceBetween,
      actions: [
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(foregroundColor: Colors.red),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Confirmar'),
        ),
      ],
    );
  }
}
