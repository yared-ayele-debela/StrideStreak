import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Captures a [RepaintBoundary] into a high-resolution PNG at `pixelRatio: 3`,
/// shares it via `share_plus`, or saves it to the device gallery via `gal`.
class ShareCardExporter {
  Future<Uint8List> captureHighResPng(
    GlobalKey boundaryKey, {
    double pixelRatio = 3.0,
  }) async {
    final renderObject = boundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) {
      throw StateError('Streak card is not ready to capture yet.');
    }

    final ui.Image image = await renderObject.toImage(pixelRatio: pixelRatio);
    try {
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('Failed to encode streak card PNG.');
      }
      return byteData.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  Future<File> writeTempPng(Uint8List bytes, String fileName) async {
    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/$fileName.png');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Future<void> sharePng(
    Uint8List bytes, {
    required int streakDays,
  }) async {
    final file = await writeTempPng(
      bytes,
      'stridestreak_${streakDays}day_${DateTime.now().millisecondsSinceEpoch}',
    );
    await SharePlus.instance.share(
      ShareParams(
        text: '$streakDays DAY STREAK on StrideStreak! Every step counts.',
        files: [XFile(file.path, mimeType: 'image/png')],
      ),
    );
  }

  Future<void> saveToGallery(Uint8List bytes) async {
    final hasAccess = await Gal.hasAccess(toAlbum: true);
    if (!hasAccess) {
      final granted = await Gal.requestAccess(toAlbum: true);
      if (!granted) {
        throw StateError(
          'Photo library permission was denied. Enable photo access in Settings.',
        );
      }
    }
    await Gal.putImageBytes(
      bytes,
      album: 'StrideStreak',
      name: 'stridestreak_${DateTime.now().millisecondsSinceEpoch}',
    );
  }
}

final shareCardExporterProvider = Provider<ShareCardExporter>(
  (ref) => ShareCardExporter(),
);
