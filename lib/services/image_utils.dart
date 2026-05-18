import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

class ImageUtils {
  static Future<Uint8List> resizeImage(
    Uint8List data, {
    int maxWidth = 400,
  }) async {
    try {
      final codec = await ui.instantiateImageCodec(
        data,
        targetWidth: maxWidth,
      );
      final frame = await codec.getNextFrame();
      final byteData = await frame.image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (byteData == null) return data;
      return byteData.buffer.asUint8List();
    } catch (e) {
      return data;
    }
  }

  static Future<String> encodeResizedBase64(
    Uint8List bytes, {
    int maxWidth = 400,
  }) async {
    final resized = await resizeImage(bytes, maxWidth: maxWidth);
    return base64Encode(resized);
  }
}