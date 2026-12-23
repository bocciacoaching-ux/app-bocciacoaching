import 'package:get/get.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_config.dart';
import '../network/http_logger.dart';

/// Firma del entrenador para los informes en PDF
/// (`GET/PUT/DELETE /api/v1/me/signature`).
///
/// Además guarda en el dispositivo si el usuario quiere incluirla por
/// defecto al exportar.
class SignatureService {
  SignatureService._();
  static final SignatureService instance = SignatureService._();

  final String _base = AppConfig.baseUrl;
  Uri get _uri => Uri.parse('$_base/v1/me/signature');

  Uint8List? _cache;
  String? _cacheUserId;

  /// Firma guardada (bytes de la imagen) o `null` si no hay.
  Future<Uint8List?> get(String userId, {bool refresh = false}) async {
    if (!refresh && _cacheUserId == userId && _cache != null) return _cache;
    try {
      final res = await HttpLogger.get(_uri, showErrorNotices: false);
      if (res.statusCode != 200) {
        _setCache(userId, null);
        return null;
      }
      final body = jsonDecode(res.body);
      final data = body is Map ? body['data'] : null;
      final dataUrl = data is Map ? data['imageDataUrl']?.toString() : null;
      final bytes = dataUrl == null ? null : decodeDataUrl(dataUrl);
      _setCache(userId, bytes);
      return bytes;
    } catch (e) {
      debugPrint('[Signature] Error leyendo la firma: $e');
      return null;
    }
  }

  /// Guarda la firma. Devuelve `null` si salió bien o el mensaje de error.
  Future<String?> save(String userId, Uint8List bytes, {String mimeType = 'image/png'}) async {
    try {
      final res = await HttpLogger.put(
        _uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'imageDataUrl': 'data:$mimeType;base64,${base64Encode(bytes)}'}),
      );
      if (res.statusCode == 200) {
        _setCache(userId, bytes);
        return null;
      }
      final body = jsonDecode(res.body);
      return body is Map && body['message'] is String
          ? body['message'] as String
          : 'signature.noPudoGuardarFirma'.tr;
    } catch (e) {
      return 'signature.noPudoGuardarFirma2'.tr;
    }
  }

  Future<bool> delete(String userId) async {
    try {
      final res = await HttpLogger.delete(_uri);
      if (res.statusCode == 200) {
        _setCache(userId, null);
        return true;
      }
    } catch (_) {}
    return false;
  }

  void _setCache(String userId, Uint8List? bytes) {
    _cacheUserId = userId;
    _cache = bytes;
  }

  static Uint8List? decodeDataUrl(String dataUrl) {
    final comma = dataUrl.indexOf(',');
    if (comma < 0) return null;
    try {
      return base64Decode(dataUrl.substring(comma + 1));
    } catch (_) {
      return null;
    }
  }

  // ── Preferencia "incluir firma en los informes" ──────────────────
  static String _prefKey(String userId) => 'pdf.includeSignature.$userId';

  Future<bool> includeByDefault(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefKey(userId)) ?? true;
  }

  Future<void> setIncludeByDefault(String userId, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey(userId), value);
  }
}
