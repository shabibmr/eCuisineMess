import 'dart:io';
import 'dart:typed_data';

import 'package:ecuisine_mess/shared/services/thermal_logo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  const logo = ThermalLogo(maxWidthDots: 280);

  Uint8List png({
    required int width,
    required int height,
    required img.Color Function(int x, int y) pixel,
  }) {
    final image = img.Image(width: width, height: height, numChannels: 4);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final color = pixel(x, y);
        image.setPixelRgba(x, y, color.r, color.g, color.b, color.a);
      }
    }
    return img.encodePng(image);
  }

  test('transparent black stays paper and the opaque mark prints', () {
    final bytes = png(
      width: 4,
      height: 1,
      pixel: (x, _) => x < 2
          ? img.ColorRgba8(0, 0, 0, 0)
          : img.ColorRgba8(0, 180, 80, 255),
    );

    final raster = logo.toRaster(bytes);

    expect(raster, isNotNull);
    // GS v 0, one byte wide, one row. Bits 0–1 are paper, 2–3 are ink.
    expect(raster!.sublist(0, 8), [0x1D, 0x76, 0x30, 0x00, 1, 0, 1, 0]);
    expect(raster[8], 0x30);
  });

  test('flatten stores transparent black as white and prints the same dots', () {
    final bytes = png(
      width: 4,
      height: 1,
      pixel: (x, _) => x < 2
          ? img.ColorRgba8(0, 0, 0, 0)
          : img.ColorRgba8(0, 180, 80, 255),
    );

    final stored = ThermalLogo.flatten(bytes);
    expect(stored, isNotNull);
    final image = img.decodeImage(stored!)!;
    final paper = image.getPixel(0, 0);
    expect(paper.r.toInt(), greaterThan(240));
    expect(paper.g.toInt(), greaterThan(240));
    expect(paper.b.toInt(), greaterThan(240));
    expect(
      logo.toRaster(stored),
      logo.toRaster(bytes),
    );
  });

  test('the uploaded logo does not print as a solid black block', () {
    final file = File(
      '../backend_api/static/uploads/organizations/'
      '076a536d-9093-4ff9-9a09-c2d3034a7586_1798495466.png',
    );
    expect(file.existsSync(), isTrue, reason: 'uploaded organisation logo');

    final raster = logo.toRaster(file.readAsBytesSync());
    expect(raster, isNotNull);
    final payload = raster!.sublist(8);
    final ink = payload.fold<int>(
      0,
      (count, byte) => count + _setBits(byte),
    );
    final dots = payload.length * 8;

    expect(ink, greaterThan(0));
    expect(ink / dots, lessThan(0.5));
  });

  test('returns null for a file that is not an image', () {
    expect(logo.toRaster(Uint8List.fromList([1, 2, 3, 4])), isNull);
  });
}

int _setBits(int byte) {
  var count = 0;
  for (var bit = 0; bit < 8; bit++) {
    if ((byte & (0x80 >> bit)) != 0) count++;
  }
  return count;
}
