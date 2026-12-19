import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

class ImageCropUtils {
  static Future<ui.Image> decode(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }

  static Rect fullImage(ui.Image image) => Rect.fromLTWH(
        0,
        0,
        image.width.toDouble(),
        image.height.toDouble(),
      );

  static Rect centeredSquare(Rect bounds) {
    final side = math.min(bounds.width, bounds.height);
    return Rect.fromLTWH(
      bounds.center.dx - side / 2,
      bounds.center.dy - side / 2,
      side,
      side,
    );
  }

  static Future<Uint8List> cropToPng(ui.Image image, Rect cropRect) async {
    final left = cropRect.left.round().clamp(0, image.width - 1).toInt();
    final top = cropRect.top.round().clamp(0, image.height - 1).toInt();
    final width = cropRect.width.round().clamp(1, image.width - left).toInt();
    final height = cropRect.height.round().clamp(1, image.height - top).toInt();

    final outputRect = Rect.fromLTWH(
        0,
        0,
        width.toDouble(),
        height.toDouble()
    );
    final sourceRect = Rect.fromLTWH(
      left.toDouble(),
      top.toDouble(),
      width.toDouble(),
      height.toDouble(),
    );

    final recorder = ui.PictureRecorder();

    ui.Canvas(recorder).drawImageRect(image, sourceRect, outputRect, Paint());

    final croppedImage = await recorder.endRecording().toImage(width, height);
    final data = await croppedImage.toByteData(format: ui.ImageByteFormat.png);

    croppedImage.dispose();

    return data!.buffer.asUint8List();
  }
}
