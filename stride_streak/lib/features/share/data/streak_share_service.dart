import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class StreakShareService {
  Future<Uint8List> capturePng(
    GlobalKey boundaryKey, {
    double pixelRatio = 1,
  }) async {
    final boundary =
        boundaryKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) {
      throw StateError('Card is not ready to capture');
    }
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw StateError('PNG encoding failed');
    }
    image.dispose();
    return byteData.buffer.asUint8List();
  }

  Future<File> writeTemporaryPng(Uint8List bytes, String fileName) async {
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/$fileName.png');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Future<void> share(File file, {String text = 'My StrideStreak'}) async {
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        files: [XFile(file.path, mimeType: 'image/png')],
      ),
    );
  }

  Future<void> saveToGallery(Uint8List bytes) async {
    if (!await Gal.hasAccess(toAlbum: true)) {
      final granted = await Gal.requestAccess(toAlbum: true);
      if (!granted) {
        throw StateError('Photo library permission was denied');
      }
    }
    await Gal.putImageBytes(
      bytes,
      album: 'StrideStreak',
      name: 'stridestreak-${DateTime.now().millisecondsSinceEpoch}',
    );
  }
}
