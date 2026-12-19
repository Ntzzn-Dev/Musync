import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:musync_and/services/image_crop_canvas.dart';

Future<Uint8List?> popupImageSwapper(
  BuildContext context, {
  required ImageProvider<Object>? currentImage,
  required Uint8List finalImageBytes,
  String title = 'Trocar imagem',
}) {
  return showDialog<Uint8List>(
    context: context,
    builder: (_) => _ImageSwapperDialog(
      title: title,
      currentImage: currentImage,
      finalImageBytes: finalImageBytes,
    ),
  );
}

class _ImageSwapperDialog extends StatefulWidget {
  const _ImageSwapperDialog({
    required this.title,
    required this.currentImage,
    required this.finalImageBytes,
  });

  final String title;
  final ImageProvider<Object>? currentImage;
  final Uint8List finalImageBytes;

  @override
  State<_ImageSwapperDialog> createState() => _ImageSwapperDialogState();
}

class _ImageSwapperDialogState extends State<_ImageSwapperDialog> {
  final _cropCanvasKey = GlobalKey<ImageCropCanvasState>();
  bool _squareCrop = false;
  bool _isProcessing = false;
  String? _processingError;

  Widget _imageFrame(ImageProvider<Object>? image) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child:SizedBox(
        width: 250,
        height: 150,
        child: ColoredBox(
          color: Theme.of(context).colorScheme.primaryContainer,
          child: image == null
              ? const Center(child: Icon(Icons.music_note, size: 38))
              : Image(image: image, fit: BoxFit.contain),
        ),
      ),
    );
  }

  Future<void> _confirm() async {
    if (_isProcessing) {
      return;
    }

    setState(() {
      _isProcessing = true;
      _processingError = null;
    });
    try {
      final imageBytes =
          await _cropCanvasKey.currentState?.cropImage() ?? widget.finalImageBytes;

      if (mounted) {
        Navigator.of(context).pop(imageBytes);
      }
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isProcessing = false;
        _processingError = 'Não foi possível processar a imagem: $error';
      });
    }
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
            ImageCropCanvas(
              key: _cropCanvasKey,
              imageBytes: widget.finalImageBytes,
              squareAspect: _squareCrop,
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Quadricular'),
              value: _squareCrop,
              onChanged: _isProcessing
                  ? null
                  : (value) => setState(() => _squareCrop = value),
            ),
            if (_processingError != null)
              Text(
                _processingError!,
                style: TextStyle(color: theme.colorScheme.error),
              ),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.all(10),
      actionsAlignment: MainAxisAlignment.spaceBetween,
      actions: [
        ElevatedButton(
          onPressed: _isProcessing
              ? null
              : () => Navigator.of(context).pop(null),
          style: TextButton.styleFrom(foregroundColor: Colors.red),
          child: const Text('Reverter'),
        ),
        ElevatedButton(
          onPressed: _isProcessing
              ? null
              : _confirm,
          child: _isProcessing
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Confirmar'),
        ),
      ],
    );
  }
}
