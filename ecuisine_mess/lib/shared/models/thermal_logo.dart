import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Portable, bounded 1-bit logo for a 203 dpi thermal printer.
/// Black pixels are set, white pixels (including transparency) are clear.
/// The API stores only this raster, never an executable or arbitrary upload.
class ThermalLogo {
  ThermalLogo._(this.width, this.height, this._pixels);

  static const maxWidth = 480;
  static const maxHeight = 240;
  static const maxEncodedLength = 19232;

  final int width;
  final int height;
  final Uint8List _pixels;
  int get _stride => (width + 7) ~/ 8;

  bool isBlack(int x, int y) =>
      (_pixels[y * _stride + x ~/ 8] & (0x80 >> (x % 8))) != 0;

  String encode() => 'v1:$width:$height:${base64Encode(_pixels)}';

  /// The persisted format is strict, so corrupt/old data cannot reach a printer.
  static ThermalLogo? tryParse(String? value) {
    if (value == null || value.length > maxEncodedLength) return null;
    final match = RegExp(
      r'^v1:([1-9][0-9]{0,2}):([1-9][0-9]{0,2}):([A-Za-z0-9+/]+={0,2})$',
    ).firstMatch(value);
    if (match == null || match.end != value.length) return null;
    final width = int.parse(match[1]!);
    final height = int.parse(match[2]!);
    if (width > maxWidth || height > maxHeight) return null;
    try {
      final pixels = base64Decode(match[3]!);
      final stride = (width + 7) ~/ 8;
      if (pixels.length != stride * height ||
          base64Encode(pixels) != match[3] ||
          !pixels.any((b) => b != 0)) {
        return null;
      }
      if (width % 8 != 0) {
        final padding = (1 << (8 - width % 8)) - 1;
        for (var y = 0; y < height; y++) {
          if ((pixels[(y + 1) * stride - 1] & padding) != 0) return null;
        }
      }
      return ThermalLogo._(width, height, pixels);
    } on FormatException {
      return null;
    }
  }

  /// Convert decoded straight-alpha RGBA pixels to a thermal-safe raster.
  /// Transparent pixels are composited onto white, not printed as black.
  factory ThermalLogo.fromRgba(Uint8List rgba, int width, int height) {
    if (width < 1 ||
        width > maxWidth ||
        height < 1 ||
        height > maxHeight ||
        rgba.length != width * height * 4) {
      throw const FormatException('Invalid logo dimensions');
    }
    final stride = (width + 7) ~/ 8;
    final pixels = Uint8List(stride * height);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final offset = (y * width + x) * 4;
        final alpha = rgba[offset + 3];
        final luminance = (299 * rgba[offset] +
                587 * rgba[offset + 1] +
                114 * rgba[offset + 2]) ~/
            1000;
        final onWhite = (luminance * alpha + 255 * (255 - alpha)) ~/ 255;
        if (onWhite < 180) {
          pixels[y * stride + x ~/ 8] |= 0x80 >> (x % 8);
        }
      }
    }
    if (!pixels.any((b) => b != 0)) {
      throw const FormatException('The logo is blank after monochrome conversion');
    }
    return ThermalLogo._(width, height, pixels);
  }

  /// Preserve aspect ratio when fitting the narrower 58 mm paper.
  ThermalLogo forPaper(int widthMm) {
    final limitWidth = widthMm == 58 ? 320 : maxWidth;
    final limitHeight = widthMm == 58 ? 160 : maxHeight;
    final scale = math.min(1.0, math.min(limitWidth / width, limitHeight / height));
    if (scale == 1.0) return this;
    final w = math.max(1, (width * scale).floor());
    final h = math.max(1, (height * scale).floor());
    final stride = (w + 7) ~/ 8;
    final pixels = Uint8List(stride * h);
    for (var y = 0; y < h; y++) {
      final top = y * height ~/ h;
      final bottom = ((y + 1) * height / h).ceil();
      for (var x = 0; x < w; x++) {
        final left = x * width ~/ w;
        final right = ((x + 1) * width / w).ceil();
        var black = 0;
        for (var sy = top; sy < bottom; sy++) {
          for (var sx = left; sx < right; sx++) {
            if (isBlack(sx, sy)) black++;
          }
        }
        // Preserve thin strokes in text and logos when reducing resolution.
        if (black * 3 >= (bottom - top) * (right - left)) {
          pixels[y * stride + x ~/ 8] |= 0x80 >> (x % 8);
        }
      }
    }
    // Extremely fine marks may otherwise disappear on smaller paper.
    if (!pixels.any((b) => b != 0)) {
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          if (isBlack(x, y)) {
            final sx = x * w ~/ width;
            final sy = y * h ~/ height;
            pixels[sy * stride + sx ~/ 8] |= 0x80 >> (sx % 8);
          }
        }
      }
    }
    return ThermalLogo._(w, h, pixels);
  }

  /// Render exactly the same monochrome logo for preview and the PDF driver.
  Uint8List toPng() {
    final image = img.Image(width: width, height: height, numChannels: 3);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final shade = isBlack(x, y) ? 0 : 255;
        image.setPixelRgb(x, y, shade, shade, shade);
      }
    }
    return img.encodePng(image);
  }

  /// GS v 0 raster bit-image command. Use the full printable row with explicit
  /// white padding, so the logo remains centered even on printers that ignore
  /// justification for bit images. 32/48 Font-A columns x 12 dots.
  Uint8List escPosRaster(int widthMm) {
    final logo = forPaper(widthMm);
    final paperDots = widthMm == 58 ? 384 : 576;
    final rowBytes = paperDots ~/ 8;
    final left = (paperDots - logo.width) ~/ 2;
    final raster = Uint8List(rowBytes * logo.height);
    for (var y = 0; y < logo.height; y++) {
      for (var x = 0; x < logo.width; x++) {
        if (logo.isBlack(x, y)) {
          final dest = left + x;
          raster[y * rowBytes + dest ~/ 8] |= 0x80 >> (dest % 8);
        }
      }
    }
    return (BytesBuilder()
          ..add([
            0x1D, 0x76, 0x30, 0x00,
            rowBytes & 0xFF, rowBytes >> 8,
            logo.height & 0xFF, logo.height >> 8,
          ])
          ..add(raster))
        .toBytes();
  }
}
