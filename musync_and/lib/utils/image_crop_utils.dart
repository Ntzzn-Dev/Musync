import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

class ImageCropUtils {
  static const int maxArtworkDimension = 1200;

  static Future<ui.Image> decode(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final frame = await codec.getNextFrame();
      return frame.image;
    } finally {
      codec.dispose();
    }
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

  static Future<Uint8List> cropToJpeg(ui.Image image, Rect cropRect) async {
    final left = cropRect.left.round().clamp(0, image.width - 1).toInt();
    final top = cropRect.top.round().clamp(0, image.height - 1).toInt();
    final width = cropRect.width.round().clamp(1, image.width - left).toInt();
    final height = cropRect.height.round().clamp(1, image.height - top).toInt();

    final scale = math.min(1.0, maxArtworkDimension / math.max(width, height));
    final outputWidth = math.max(1, (width * scale).round());
    final outputHeight = math.max(1, (height * scale).round());
    final outputRect = Rect.fromLTWH(
      0,
      0,
      outputWidth.toDouble(),
      outputHeight.toDouble(),
    );
    final sourceRect = Rect.fromLTWH(
      left.toDouble(),
      top.toDouble(),
      width.toDouble(),
      height.toDouble(),
    );

    final recorder = ui.PictureRecorder();

    ui.Canvas(recorder).drawImageRect(image, sourceRect, outputRect, Paint());

    final croppedImage = await recorder
        .endRecording()
        .toImage(outputWidth, outputHeight);
    try {
      final data = await croppedImage.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (data == null) {
        throw StateError('Não foi possível ler os pixels da capa.');
      }
      final rgbaImage = img.Image.fromBytes(
        width: outputWidth,
        height: outputHeight,
        bytes: data.buffer,
        bytesOffset: data.offsetInBytes,
        numChannels: 4,
        order: img.ChannelOrder.rgba,
      );
      return img.encodeJpg(rgbaImage, quality: 95);
    } finally {
      croppedImage.dispose();
    }
  }
}
