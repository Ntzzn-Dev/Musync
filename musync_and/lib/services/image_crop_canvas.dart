import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:musync_and/utils/image_crop_utils.dart';

class ImageCropCanvas extends StatefulWidget {
  const ImageCropCanvas({
    super.key,
    required this.imageBytes,
    required this.squareAspect,
  });

  final Uint8List imageBytes;
  final bool squareAspect;

  @override
  State<ImageCropCanvas> createState() => ImageCropCanvasState();
}

class ImageCropCanvasState extends State<ImageCropCanvas> {
  ui.Image? _image;
  Rect? _cropRect;
  bool _resizing = false;
  Offset? _lastPointer;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  Future<void> _loadImage() async {
    final image = await ImageCropUtils.decode(widget.imageBytes);

    if (!mounted) {
      image.dispose();
      return;
    }
    setState(() {
      _image = image;
      _cropRect = ImageCropUtils.fullImage(image);
    });
  }

  @override
  void didUpdateWidget(covariant ImageCropCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.squareAspect && !oldWidget.squareAspect && _cropRect != null) {
      _cropRect = ImageCropUtils.centeredSquare(_cropRect!);
    }
  }

  Future<Uint8List?> cropImage() async {
    final image = _image;
    if (image == null) {
      return null;
    }

    return ImageCropUtils.cropToPng(
      image,
      _cropRect ?? ImageCropUtils.fullImage(image),
    );
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    if (image == null) {
      return const SizedBox(
        width: 250,
        height: 150,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return SizedBox(
      width: 250,
      height: 150,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = math.min(
            constraints.maxWidth / image.width,
            constraints.maxHeight / image.height,
          );

          final imageSize = Size(image.width * scale, image.height * scale);
          final imageOrigin = Offset(
            (constraints.maxWidth - imageSize.width) / 2,
            (constraints.maxHeight - imageSize.height) / 2,
          );
          final sourceCrop = _cropRect ?? ImageCropUtils.fullImage(image);

          final canvasCrop = Rect.fromLTWH(
            imageOrigin.dx + sourceCrop.left * scale,
            imageOrigin.dy + sourceCrop.top * scale,
            sourceCrop.width * scale,
            sourceCrop.height * scale,
          );

          return _buildCropSurface(image, imageSize, imageOrigin, canvasCrop, scale);
        },
      ),
    );
  }

  Widget _buildCropSurface(
    ui.Image image,
    Size imageSize,
    Offset imageOrigin,
    Rect canvasCrop,
    double scale,
  ) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: (details) {
          _resizing = (details.localPosition - canvasCrop.bottomRight).distance < 28;
          _lastPointer = details.localPosition;
        },
        onPanUpdate: (details) => _updateCrop(details, image, scale),
        onPanEnd: (_) => _lastPointer = null,
        child: Stack(
          children: [
            const Positioned.fill(child: ColoredBox(color: Colors.black87)),
            Positioned(
              left: imageOrigin.dx,
              top: imageOrigin.dy,
              width: imageSize.width,
              height: imageSize.height,
              child: Image(image: MemoryImage(widget.imageBytes), fit: BoxFit.fill),
            ),
            Positioned.fill(
              child: CustomPaint(painter: _CropOverlayPainter(cropRect: canvasCrop)),
            ),
          ],
        ),
      ),
    );
  }

  void _updateCrop(
    DragUpdateDetails details,
    ui.Image image,
    double scale,
  ) {
    final previous = _lastPointer;
    if (previous == null) {
      return;
    }

    final delta = details.localPosition - previous;
    _lastPointer = details.localPosition;
    final crop = _cropRect ?? ImageCropUtils.fullImage(image);

    if (_resizing) {
      final minWidth = math.min(24.0, image.width - crop.left);
      final minHeight = math.min(24.0, image.height - crop.top);

      if (widget.squareAspect) {
        final availableSide = math.min(image.width - crop.left, image.height - crop.top);
        final side = (crop.width + (delta.dx + delta.dy) / (2 * scale))
            .clamp(math.min(24.0, availableSide), availableSide)
            .toDouble();

        setState(() => _cropRect = Rect.fromLTWH(crop.left, crop.top, side, side));
      } else {
        final width = (crop.width + delta.dx / scale)
            .clamp(minWidth, image.width - crop.left)
            .toDouble();
        final height = (crop.height + delta.dy / scale)
            .clamp(minHeight, image.height - crop.top)
            .toDouble();

        setState(() => _cropRect = Rect.fromLTWH(crop.left, crop.top, width, height));
      }
      return;
    }

    final left = (crop.left + delta.dx / scale)
        .clamp(0.0, image.width - crop.width)
        .toDouble();
    final top = (crop.top + delta.dy / scale)
        .clamp(0.0, image.height - crop.height)
        .toDouble();

    setState(() => _cropRect = Rect.fromLTWH(left, top, crop.width, crop.height));
  }
}

class _CropOverlayPainter extends CustomPainter {
  const _CropOverlayPainter({required this.cropRect});

  final Rect cropRect;

  @override
  void paint(Canvas canvas, Size size) {
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRect(cropRect);

    canvas.drawPath(outside, Paint()..color = Colors.black.withValues(alpha: 0.55));

    canvas.drawRect(
      cropRect,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    canvas.drawCircle(cropRect.bottomRight, 7, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _CropOverlayPainter oldDelegate) =>
      oldDelegate.cropRect != cropRect;
}
