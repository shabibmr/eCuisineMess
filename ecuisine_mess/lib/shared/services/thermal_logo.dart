import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Turns an organisation logo into ESC/POS raster bytes.
///
/// The uploaded mark is an RGBA PNG. Its empty pixels are stored as black
/// with alpha 0. A thermal printer burns every dark pixel and has no alpha,
/// so those pixels are painted onto white first. Only the opaque green and
/// gray shapes remain dark enough to print.
class ThermalLogo {
  const ThermalLogo({
    required this.maxWidthDots,
    this.maxHeightDots = 120,
  });

  final int maxWidthDots;
  final int maxHeightDots;

  /// White-backed PNG of [bytes]. This is the image to store.
  ///
  /// Null when [bytes] is not an image. Later prints reuse the result
  /// instead of painting the transparent black onto white again.
  static Uint8List? flatten(Uint8List bytes) {
    final decoded = _decode(bytes);
    if (decoded == null) return null;
    return img.encodePng(_onWhite(decoded));
  }

  /// GS v 0 raster. Null when [bytes] is not an image.
  Uint8List? toRaster(Uint8List bytes) {
    final decoded = _decode(bytes);
    if (decoded == null) return null;
    final image = img.grayscale(_onWhite(_fit(decoded)));

    final widthBytes = (image.width + 7) ~/ 8;
    final out = BytesBuilder()
      ..add([
        0x1D,
        0x76,
        0x30,
        0x00,
        widthBytes & 0xFF,
        (widthBytes >> 8) & 0xFF,
        image.height & 0xFF,
        (image.height >> 8) & 0xFF,
      ]);
    for (var y = 0; y < image.height; y++) {
      for (var xb = 0; xb < widthBytes; xb++) {
        var byte = 0;
        for (var bit = 0; bit < 8; bit++) {
          final x = xb * 8 + bit;
          if (x >= image.width) continue;
          if (printsInk(image.getPixel(x, y))) byte |= 0x80 >> bit;
        }
        out.addByte(byte);
      }
    }
    return out.toBytes();
  }

  /// Dark pixels burn. Luminance is 0–1 or 0–255 depending on the decoder.
  bool printsInk(img.Pixel pixel) {
    final lum = pixel.luminance.toDouble();
    return lum <= 1 ? lum < 0.65 : lum < 160;
  }

  img.Image _fit(img.Image source) {
    var image = source;
    if (image.width > maxWidthDots) {
      image = img.copyResize(image, width: maxWidthDots);
    }
    if (image.height > maxHeightDots) {
      image = img.copyResize(image, height: maxHeightDots);
    }
    return image;
  }

  static img.Image? _decode(Uint8List bytes) {
    try {
      return img.decodeImage(bytes);
    } catch (_) {
      return null;
    }
  }

  /// Transparent black becomes white paper. Opaque pixels keep their color.
  static img.Image _onWhite(img.Image source) {
    final canvas = img.Image(
      width: source.width,
      height: source.height,
      numChannels: 3,
    );
    img.fill(canvas, color: img.ColorRgb8(255, 255, 255));
    img.compositeImage(canvas, source);
    return canvas;
  }
}
