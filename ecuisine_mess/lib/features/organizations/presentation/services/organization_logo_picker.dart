import 'dart:ffi';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:ecuisine_mess/shared/models/thermal_logo.dart';
import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

const maxLogoFileBytes = 5 * 1024 * 1024;

/// Select a local PNG/JPEG through the existing Windows desktop integration.
Future<ThermalLogo?> pickOrganizationLogo() async {
  if (!Platform.isWindows) {
    throw UnsupportedError('Logo file selection is supported on Windows.');
  }
  final path = _chooseWindowsImage();
  if (path == null) return null;
  final file = await File(path).open();
  try {
    final bytes = await file.read(maxLogoFileBytes + 1);
    return decodeOrganizationLogo(bytes);
  } finally {
    await file.close();
  }
}

/// Decode only supported image formats, bound the dimensions before decoding
/// pixels, and scale down while keeping aspect ratio.
Future<ThermalLogo> decodeOrganizationLogo(Uint8List bytes) async {
  if (bytes.length > maxLogoFileBytes) {
    throw const FormatException('Choose an image no larger than 5 MB');
  }
  final png = bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0D &&
      bytes[5] == 0x0A &&
      bytes[6] == 0x1A &&
      bytes[7] == 0x0A;
  final jpeg = bytes.length >= 3 &&
      bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF;
  if (!png && !jpeg) throw const FormatException('Choose a PNG or JPEG image');

  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  ui.ImageDescriptor? descriptor;
  ui.Codec? codec;
  ui.Image? image;
  try {
    final d = await ui.ImageDescriptor.encoded(buffer);
    descriptor = d;
    if (d.width < 1 || d.height < 1 ||
        d.width > 12000 || d.height > 12000 ||
        d.width * d.height > 16000000) {
      throw const FormatException('Image is too large; choose a smaller logo');
    }
    final scale = math.min(
      1.0,
      math.min(ThermalLogo.maxWidth / d.width, ThermalLogo.maxHeight / d.height),
    );
    final c = await d.instantiateCodec(
      targetWidth: math.max(1, (d.width * scale).floor()),
      targetHeight: math.max(1, (d.height * scale).floor()),
    );
    codec = c;
    if (c.frameCount != 1) {
      throw const FormatException('Choose a static image, not an animation');
    }
    final frame = await c.getNextFrame();
    final decoded = frame.image;
    image = decoded;
    final pixels = await decoded.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    if (pixels == null) throw const FormatException('Cannot decode the logo');
    return ThermalLogo.fromRgba(
      pixels.buffer.asUint8List(pixels.offsetInBytes, pixels.lengthInBytes),
      decoded.width,
      decoded.height,
    );
  } finally {
    image?.dispose();
    codec?.dispose();
    descriptor?.dispose();
    buffer.dispose();
  }
}

String? _chooseWindowsImage() {
  const capacity = 32768;
  final filename = calloc<Uint16>(capacity);
  final filter = 'PNG and JPEG images\u0000*.png;*.jpg;*.jpeg\u0000\u0000'
      .toNativeUtf16();
  final title = 'Select company logo'.toNativeUtf16();
  final dialog = calloc<OPENFILENAME>();
  try {
    dialog.ref
      ..lStructSize = sizeOf<OPENFILENAME>()
      ..hwndOwner = GetForegroundWindow()
      ..lpstrFilter = filter
      ..nFilterIndex = 1
      ..lpstrFile = filename.cast<Utf16>()
      ..nMaxFile = capacity
      ..lpstrTitle = title
      ..Flags = OFN_FILEMUSTEXIST | OFN_PATHMUSTEXIST | OFN_NOCHANGEDIR;
    if (GetOpenFileName(dialog) == 0) {
      final error = DynamicLibrary.open('comdlg32.dll')
          .lookupFunction<Uint32 Function(), int Function()>('CommDlgExtendedError')();
      if (error != 0) throw StateError('Cannot open the file dialog (error $error)');
      return null;
    }
    return filename.cast<Utf16>().toDartString();
  } finally {
    calloc.free(dialog);
    calloc.free(title);
    calloc.free(filter);
    calloc.free(filename);
  }
}
