import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

/// Compresses avatar images to a max dimension of 512px JPEG before upload.
abstract final class AvatarCompressor {
  static const int maxDimensionPx = 512;
  static const int jpegQuality = 85;

  /// Compresses [bytes] to at most 512×512 JPEG. Falls back safely to the
  /// original bytes on unsupported platforms (e.g. headless Linux tests).
  static Future<Uint8List> compress(Uint8List bytes) async {
    if (bytes.isEmpty) return bytes;
    try {
      final compressed = await FlutterImageCompress.compressWithList(
        bytes,
        minWidth: maxDimensionPx,
        minHeight: maxDimensionPx,
        quality: jpegQuality,
        format: CompressFormat.jpeg,
      );
      return compressed.isNotEmpty ? compressed : bytes;
    } on MissingPluginException {
      return bytes;
    } on UnimplementedError {
      return bytes;
    } catch (e) {
      debugPrint('AvatarCompressor fallback to original bytes: $e');
      return bytes;
    }
  }
}
