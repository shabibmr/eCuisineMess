import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:ecuisine_mess/core/config/app_config.dart';
import 'package:ecuisine_mess/core/network/api_client.dart';
import 'package:ecuisine_mess/core/network/api_endpoints.dart';

/// Downloads the active organisation logo once and reuses the bytes for slips.
class OrgLogoCache {
  OrgLogoCache(this._client, this._config);

  final ApiClient _client;
  final AppConfig _config;

  String? _url;
  Uint8List? _bytes;

  void invalidate() {
    _url = null;
    _bytes = null;
  }

  Future<Uint8List?> load() async {
    try {
      final res = await _client.dio.get<List<dynamic>>(
        ApiEndpoints.organizations,
        queryParameters: const {'include_inactive': '1'},
      );
      final rows = res.data ?? const <dynamic>[];
      String? url;
      for (final row in rows) {
        if (row is! Map) continue;
        final active = row['is_active'] == 1 || row['is_active'] == true;
        final logo = row['logo_url']?.toString().trim() ?? '';
        if (active && logo.isNotEmpty) {
          url = logo;
          break;
        }
      }
      if (url == null || url.isEmpty) {
        invalidate();
        return null;
      }
      if (url == _url && _bytes != null) return _bytes;

      final absolute = url.startsWith('http') ? url : '${_config.baseUrl}$url';
      final file = await _client.dio.get<List<int>>(
        absolute,
        options: Options(responseType: ResponseType.bytes),
      );
      final data = file.data;
      if (data == null || data.isEmpty) return null;
      _url = url;
      _bytes = Uint8List.fromList(data);
      return _bytes;
    } catch (_) {
      return _bytes;
    }
  }
}
