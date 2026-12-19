import 'dart:io';

import 'package:audiotags/audiotags.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:musync_and/helpers/artwork_helper.dart';
import 'package:musync_and/widgets/popup/popup_add.dart';
import 'package:musync_and/widgets/popup/popup_image_swapper.dart';
import 'package:musync_and/widgets/popup/popup_modules/input_text_popup_module.dart';
import 'package:musync_and/widgets/popup/popup_modules/popup_module.dart';
import 'package:path_provider/path_provider.dart';

class ImageSelection {
  const ImageSelection(this.bytes, this.mimeType);

  final Uint8List bytes;
  final String? mimeType;
}

class ResolvedImageSelection {
  const ResolvedImageSelection({required this.artUri, required this.bytes, required this.mimeType});

  final Uri artUri;
  final Uint8List bytes;
  final MimeType mimeType;
}

class InputImageModule extends PopupModule<ResolvedImageSelection?> {
  InputImageModule({required this.query, required this.songId, this.initialArtUri});

  final String query;
  final String songId;
  final Uri? initialArtUri;
  ImageSelection? _imageSelection;
  ResolvedImageSelection? _value;
  String? _resolveError;

  @override
  ResolvedImageSelection? get value => _value;

  Future<ResolvedImageSelection?> _resolve(String songId) async {
    final selected = _imageSelection;
    if (selected == null) {
      return null;
    }
    
    final bytes = selected.bytes;
    final contentType = selected.mimeType;
    
    final directory = await getApplicationDocumentsDirectory();
    final extension = contentType?.toLowerCase().contains('png') == true ? 'png' : 'jpg';
    final revision = DateTime.now().microsecondsSinceEpoch;
    final file = File('${directory.path}/cover_${songId.hashCode}_$revision.$extension');
    await file.writeAsBytes(bytes, flush: true);
    
    return ResolvedImageSelection(
      artUri: Uri.file(file.path),
      bytes: bytes,
      mimeType: extension == 'png' ? MimeType.png : MimeType.jpeg,
    );
  }

  @override
  bool validate() => true;

  @override
  Future<bool> validateAsync() async {
    if (!validate()) {
      return false;
    }
    
    try {
      _value = await _resolve(songId);
      _resolveError = null;
      return true;
    } catch (error) {
      _resolveError = error.toString();
      return false;
    }
  }

  @override
  String? get errorMessage => _resolveError ?? 'Informe um link de imagem válido';

  @override
  Widget build(BuildContext context, {required bool hasError}) =>
      _ImageSelectionWidget(module: this, hasError: hasError);
}

class _ImageSelectionWidget extends StatefulWidget {
  const _ImageSelectionWidget({required this.module, required this.hasError});
  final InputImageModule module;
  final bool hasError;
  
  @override
  State<_ImageSelectionWidget> createState() => _ImageSelectionWidgetState();
}

class _ImageSelectionWidgetState extends State<_ImageSelectionWidget> {
  static const _channel = MethodChannel('br.com.nathandv.musync_and/scanfile');
  Uint8List? _bytes;
  String? _error;
  bool imageContain = false;

  Future<void> _pickLocal() async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>('pickImage');
      final data = result?['bytes'];
      if (data is Uint8List && mounted) {
        final selectedBytes = await popupImageSwapper(
          context,
          title: 'Nova imagem carregada do armazenamento',
          currentImage: _currentImageProvider(),
          finalImageBytes: data,
        );
        if (selectedBytes == null || !mounted) {
          return;
        }

        setState(() {
          _bytes = selectedBytes;
          _error = null;
          widget.module._imageSelection = ImageSelection(
            selectedBytes,
            ArtworkHelper.mimeTypeForImage(
              selectedBytes,
              result?['mimeType'] as String?,
            ),
          );
        });
      }
    } on PlatformException catch (error) {
      if (mounted) setState(() => _error = error.message ?? 'Falha ao abrir imagens');
    }
  }

  Future<void> _searchWeb() async {
    try {
      await _channel.invokeMethod('openGoogleImages', {'query': widget.module.query});
      if (mounted) {
        setState(() {
          _bytes = null;
          widget.module._imageSelection = null;
          widget.module._value = null;
        });
      }
    } on PlatformException catch (error) {
      if (mounted) setState(() => _error = error.message ?? 'Falha ao pesquisar imagens');
    }
  }

  Future<void> _putLink() async {
    popupAdd(
      context, 
      title: 'Insira o link da imagem',
      modules: [InputTextModule(title: 'Link da imagem', placeholder: 'https://...')],
        onConfirm: (values) async {
        final link = values[0].trim();
        if (link.isEmpty) {
          return;
        }

        try {
          final response = await http.get(Uri.parse(link));
          if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
            throw Exception('Não foi possível baixar a imagem da capa.');
          }

          final selectedBytes = await popupImageSwapper(
            context,
            title: 'Nova imagem carregada por link',
            currentImage: _currentImageProvider(),
            finalImageBytes: response.bodyBytes,
          );
          if (selectedBytes == null || !mounted) {
            return;
          }

          setState(() {
            _bytes = selectedBytes;
            _error = null;
            widget.module._imageSelection = ImageSelection(
              selectedBytes,
              ArtworkHelper.mimeTypeForImage(
                selectedBytes,
                response.headers['content-type'],
              ),
            );
          });
        } catch (error) {
          if (mounted) setState(() => _error = error.toString());
        }
      }
    );
  }

  ImageProvider<Object>? _currentImageProvider() {
    if (_bytes != null) {
      return MemoryImage(_bytes!);
    }

    final uri = widget.module.initialArtUri;

    if (uri == null) {
      return null;
    }
    if (uri.scheme == 'file') {
      return FileImage(File(uri.toFilePath()));
    }
    if (uri.scheme == 'http' || uri.scheme == 'https') {
      return NetworkImage(uri.toString());
    }

    return null;
  }

  Widget _actionButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    Color? color
  }) {
    final theme = Theme.of(context);
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        shape: const CircleBorder(),
        backgroundColor: color ?? theme.colorScheme.surface,
        foregroundColor: color != null ? theme.colorScheme.onPrimary :theme.colorScheme.onSurface,
        minimumSize: const Size(48, 48),
      ),
      icon: Icon(icon),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentImage = _currentImageProvider();
    final imageFit = imageContain ? BoxFit.contain : BoxFit.cover;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8), 
            child: GestureDetector(
              onTap: () => setState(() => imageContain = !imageContain),
              child: SizedBox(
                width: 170,
                height: 170,
                child: currentImage == null
                    ? const Icon(Icons.music_note, size: 38)
                    : Image(image: currentImage, fit: imageFit),
              ),
            )
          ),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _actionButton(
                    icon: Icons.folder_outlined,
                    tooltip: 'Procurar local',
                    onPressed: _pickLocal,
                  ),
                  const SizedBox(height: 8),
                  _actionButton(
                    icon: Icons.link,
                    tooltip: 'Usar link',
                    onPressed: _putLink,
                  ),
                  const SizedBox(height: 8),
                  _actionButton(
                    icon: Icons.search,
                    tooltip: 'Pesquisar na web',
                    onPressed: _searchWeb,
                    color: Theme.of(context).colorScheme.primary
                  ),
                ],
              ),
            ],
          ),
          if (_error != null)
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          if (widget.hasError)
            Text(widget.module.errorMessage ?? '', style: TextStyle(color: theme.colorScheme.error)),
        ],
      ),
    );
  }
}
