import 'dart:convert';
import 'dart:typed_data';

import 'package:ecuisine_mess/core/config/constants.dart';
import 'package:ecuisine_mess/shared/models/token_slip_data.dart';
import 'package:image/image.dart' as img;

/// Builds ESC/POS bytes for the token slip. Pure — no I/O, easy to test.
///
/// Text is limited to ASCII (non-ASCII becomes `?`) because thermal code
/// pages vary per printer model.
class EscPosSlipBuilder {
  const EscPosSlipBuilder({this.widthMm = 80});

  final int widthMm;

  /// Characters per line in the normal font (Font A).
  int get columns => widthMm == 58 ? 32 : 48;

  Uint8List build(
    TokenSlipData d, {
    bool duplicate = false,
    Uint8List? logoBytes,
  }) {
    final b = BytesBuilder();
    void raw(List<int> bytes) => b.add(bytes);
    void line(String s) => b.add([...ascii.encode(_clean(s)), 0x0A]);

    raw([0x1B, 0x40]); // initialise
    raw([0x1B, 0x61, 0x01]); // centre
    final logo = logoBytes == null
        ? null
        : escPosRaster(logoBytes, maxWidthDots: widthMm == 58 ? 200 : 280);
    if (logo != null) {
      raw(logo);
      line('');
    }
    raw([0x1B, 0x45, 0x01]); // bold on
    line(AppConstants.appName);
    raw([0x1B, 0x45, 0x00]);
    line('MEAL ENTITLEMENT TOKEN');
    if (duplicate) line('*** DUPLICATE REPRINT ***');
    line(_rule());
    raw([0x1D, 0x21, 0x11]); // double width + height
    raw([0x1B, 0x45, 0x01]);
    line(d.tokenNumber);
    raw([0x1B, 0x45, 0x00]);
    raw([0x1D, 0x21, 0x00]);
    raw([0x1B, 0x61, 0x00]); // left
    line('');
    line(_pair('Member', d.memberName));
    line(_pair('Company', d.companyName));
    line(_pair('Grade', d.gradeLabel));
    line(_pair('Meal', '${d.mealType} - ${d.cuisine}'));
    line(_pair('Date', '${d.date} ${d.time}'));
    line(_rule());
    for (final i in d.items) {
      line(_pair(i.name, 'x${i.quantity}'));
    }
    line(_rule());
    raw([0x1B, 0x64, 0x04]); // feed 4 lines
    raw([0x1D, 0x56, 0x42, 0x00]); // feed to cut position + partial cut
    return b.toBytes();
  }

  Uint8List buildRejection(RejectionSlipData d) {
    final b = BytesBuilder();
    void raw(List<int> bytes) => b.add(bytes);
    void line(String s) => b.add([...ascii.encode(_clean(s)), 0x0A]);

    raw([0x1B, 0x40]);
    raw([0x1B, 0x61, 0x01]);
    raw([0x1B, 0x45, 0x01]);
    line(AppConstants.appName);
    line('TOKEN NOT ISSUED');
    raw([0x1B, 0x45, 0x00]);
    line(_rule());
    if (d.memberName != null) line(d.memberName!);
    line('Card: ${d.tag}');
    line(d.time);
    line('');
    raw([0x1B, 0x45, 0x01]);
    for (final l in _wrap(d.reason)) {
      line(l);
    }
    line('');
    raw([0x1D, 0x21, 0x11]); // double width + height
    // Double width halves the usable columns.
    for (final l in _wrap(RejectionSlipData.action.toUpperCase(),
        width: columns ~/ 2)) {
      line(l);
    }
    raw([0x1D, 0x21, 0x00]);
    raw([0x1B, 0x45, 0x00]);
    raw([0x1B, 0x61, 0x00]);
    line(_rule());
    raw([0x1B, 0x64, 0x04]);
    raw([0x1D, 0x56, 0x42, 0x00]);
    return b.toBytes();
  }

  List<String> _wrap(String text, {int? width}) {
    final w = width ?? columns;
    final lines = <String>[];
    var cur = '';
    for (final word in _clean(text).split(' ')) {
      if (cur.isEmpty) {
        cur = word;
      } else if (cur.length + 1 + word.length <= w) {
        cur = '$cur $word';
      } else {
        lines.add(cur);
        cur = word;
      }
    }
    if (cur.isNotEmpty) lines.add(cur);
    return lines;
  }

  /// GS v 0 raster. Dark pixels print. Returns null when the file is not an image.
  static Uint8List? escPosRaster(
    Uint8List bytes, {
    required int maxWidthDots,
    int maxHeightDots = 120,
  }) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    var image = decoded.width > maxWidthDots
        ? img.copyResize(decoded, width: maxWidthDots)
        : decoded;
    if (image.height > maxHeightDots) {
      image = img.copyResize(image, height: maxHeightDots);
    }
    image = img.grayscale(image);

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
          final lum = image.getPixel(x, y).luminance.toDouble();
          final dark = lum <= 1 ? lum < 0.65 : lum < 160;
          if (dark) byte |= 0x80 >> bit;
        }
        out.addByte(byte);
      }
    }
    return out.toBytes();
  }

  String _rule() => '-' * columns;

  /// Left text and right text on one line; the left is truncated to fit.
  String _pair(String l, String r) {
    final right = _clean(r);
    final maxLeft = columns - right.length - 1;
    var left = _clean(l);
    if (maxLeft < 1) return right.substring(0, columns);
    if (left.length > maxLeft) left = left.substring(0, maxLeft);
    return left + ' ' * (columns - left.length - right.length) + right;
  }

  String _clean(String s) => s.runes
      .map((c) => c >= 0x20 && c < 0x7F ? String.fromCharCode(c) : '?')
      .join();
}
