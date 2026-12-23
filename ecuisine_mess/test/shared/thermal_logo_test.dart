import 'dart:convert';
import 'dart:typed_data';

import 'package:ecuisine_mess/features/organizations/presentation/services/organization_logo_picker.dart';
import 'package:ecuisine_mess/shared/models/thermal_logo.dart';
import 'package:image/image.dart' as img;
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('transparent and white pixels are not printed', () {
    final logo = ThermalLogo.fromRgba(
      Uint8List.fromList([
        0, 0, 0, 255, // black
        0, 0, 0, 0, // transparent black
        255, 255, 255, 255, // white
        255, 0, 0, 255, // dark enough colour
      ]),
      4,
      1,
    );
    expect(logo.encode(), 'v1:4:1:kA==');
    final parsed = ThermalLogo.tryParse(logo.encode())!;
    expect(parsed.isBlack(0, 0), isTrue);
    expect(parsed.isBlack(1, 0), isFalse);
    expect(parsed.isBlack(2, 0), isFalse);
    expect(parsed.isBlack(3, 0), isTrue);
    final png = img.decodePng(parsed.toPng())!;
    expect(png.getPixel(0, 0).r, 0);
    expect(png.getPixel(1, 0).r, 255);
  });

  test('invalid and blank raster values are not accepted', () {
    for (final value in [
      null,
      '',
      'v1:481:1:gA==',
      'v1:8:241:gA==',
      'v1:1:1:fw==',
      'v1:8:1:AA==',
      'v1:8:1:gA==\n',
      'v1:8:1:gAAA',
      'not a raster',
    ]) {
      expect(ThermalLogo.tryParse(value), isNull, reason: value);
    }
    expect(
      () => ThermalLogo.fromRgba(Uint8List(4), 1, 1),
      throwsFormatException,
    );
  });

  test('raster fits and stays centered on both widths', () {
    final logo = ThermalLogo.tryParse('v1:8:1:/w==')!;
    for (final width in [58, 80]) {
      final data = logo.escPosRaster(width);
      final dots = width == 58 ? 384 : 576;
      final rowBytes = dots ~/ 8;
      expect(data.take(8).toList(), [0x1D, 0x76, 0x30, 0, rowBytes, 0, 1, 0]);
      expect(data.length, 8 + rowBytes);
      final left = (dots - 8) ~/ 2;
      for (var x = 0; x < dots; x++) {
        final black = (data[8 + x ~/ 8] & (0x80 >> (x % 8))) != 0;
        expect(black, x >= left && x < left + 8);
      }
    }
    final max = ThermalLogo.tryParse(
      'v1:480:240:${base64Encode(List<int>.filled(60 * 240, 255))}',
    )!;
    final small = max.forPaper(58);
    expect(small.width, 320);
    expect(small.height, 160);
    expect(max.forPaper(80).width, 480);
    expect(max.escPosRaster(58).length, 8 + 48 * 160);
    expect(max.escPosRaster(80).length, 8 + 72 * 240);
  });

  test('PNG and JPEG uploads decode to a bounded raster', () async {
    final original = img.Image(width: 960, height: 480, numChannels: 3);
    final png = img.encodePng(original);
    final jpeg = img.encodeJpg(original);
    for (final bytes in [png, jpeg]) {
      final logo = await decodeOrganizationLogo(bytes);
      expect(logo.width, 480);
      expect(logo.height, 240);
      expect(logo.isBlack(0, 0), isTrue);
    }
    await expectLater(
      decodeOrganizationLogo(Uint8List.fromList([1, 2, 3])),
      throwsFormatException,
    );
    await expectLater(
      decodeOrganizationLogo(Uint8List(maxLogoFileBytes + 1)),
      throwsFormatException,
    );
  });
}
