import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:ecuisine_mess/core/config/app_config.dart';
import 'package:ecuisine_mess/core/network/api_client.dart';
import 'package:ecuisine_mess/core/network/api_endpoints.dart';
import 'package:ecuisine_mess/shared/services/thermal_logo.dart';

/// Keeps the active organisation logo for slips.
///
/// The first download is painted onto white and written to disk. Later slips
/// read that file. The thermal dot rows are kept in memory for the paper
/// width, because 58 mm and 80 mm need different sizes.
class OrgLogoCache {
  OrgLogoCache(
    this._client,
    this._config, {
    Future<Directory> Function()? directory,
  }) : _directory = directory ?? _appSupportLogoDir;

  final ApiClient _client;
  final AppConfig _config;
  final Future<Directory> Function() _directory;

  String? _url;
  Uint8List? _bytes;
  Uint8List? _raster;
  int? _rasterWidth;

  void invalidate() {
    _url = null;
    _bytes = null;
    _raster = null;
    _rasterWidth = null;
  }

  /// White-backed logo PNG. Null when the organisation has no logo.
  Future<Uint8List?> load() async {
    try {
      final url = await _activeLogoUrl();
      if (url == null) {
        invalidate();
        return null;
      }
      if (url == _url && _bytes != null) return _bytes;

      final stored = await _readStored(url);
      if (stored != null) {
        _remember(url, stored);
        return stored;
      }

      final downloaded = await _download(url);
      if (downloaded == null) return _bytes;
      final flattened = ThermalLogo.flatten(downloaded);
      if (flattened == null) return null;
      await _writeStored(url, flattened);
      _remember(url, flattened);
      return _bytes;
    } catch (_) {
      return _bytes;
    }
  }

  /// ESC/POS raster for [maxWidthDots]. Built once per logo and width.
  Future<Uint8List?> loadRaster(int maxWidthDots) async {
    final bytes = await load();
    if (bytes == null) return null;
    if (_raster != null && _rasterWidth == maxWidthDots) return _raster;
    final raster = ThermalLogo(maxWidthDots: maxWidthDots).toRaster(bytes);
    _raster = raster;
    _rasterWidth = maxWidthDots;
    return raster;
  }

  void _remember(String url, Uint8List bytes) {
    if (_url != url) {
      _raster = null;
      _rasterWidth = null;
    }
    _url = url;
    _bytes = bytes;
  }

  Future<String?> _activeLogoUrl() async {
    final res = await _client.dio.get<List<dynamic>>(
      ApiEndpoints.organizations,
      queryParameters: const {'include_inactive': '1'},
    );
    for (final row in res.data ?? const <dynamic>[]) {
      if (row is! Map) continue;
      final active = row['is_active'] == 1 || row['is_active'] == true;
      final logo = row['logo_url']?.toString().trim() ?? '';
      if (active && logo.isNotEmpty) return logo;
    }
    return null;
  }

  Future<Uint8List?> _download(String url) async {
    final absolute = url.startsWith('http') ? url : '${_config.baseUrl}$url';
    final file = await _client.dio.get<List<int>>(
      absolute,
      options: Options(responseType: ResponseType.bytes),
    );
    final data = file.data;
    if (data == null || data.isEmpty) return null;
    return Uint8List.fromList(data);
  }

  Future<Uint8List?> _readStored(String url) async {
    final dir = await _openDir();
    if (dir == null) return null;
    final urlFile = File(p.join(dir.path, 'logo.url'));
    final png = File(p.join(dir.path, 'logo.png'));
    if (!urlFile.existsSync() || !png.existsSync()) return null;
    if (urlFile.readAsStringSync().trim() != url) return null;
    final bytes = png.readAsBytesSync();
    if (bytes.isEmpty) return null;
    return bytes;
  }

  Future<void> _writeStored(String url, Uint8List bytes) async {
    final dir = await _openDir();
    if (dir == null) return;
    final png = File(p.join(dir.path, 'logo.png'));
    final urlFile = File(p.join(dir.path, 'logo.url'));
    await png.writeAsBytes(bytes, flush: true);
    await urlFile.writeAsString(url, flush: true);
  }

  Future<Directory?> _openDir() async {
    try {
      final dir = await _directory();
      if (!dir.existsSync()) dir.createSync(recursive: true);
      return dir;
    } catch (_) {
      return null;
    }
  }

  static Future<Directory> _appSupportLogoDir() async {
    final root = await getApplicationSupportDirectory();
    return Directory(p.join(root.path, 'org_logo'));
  }
}
