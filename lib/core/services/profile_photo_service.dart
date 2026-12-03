import 'dart:convert';
import 'dart:typed_data';

import '../constants/app_config.dart';
import '../network/http_logger.dart';

/// Resultado de subir o quitar la foto de perfil.
class ProfilePhotoResult {
  final bool success;
  final String? message;

  /// Imagen guardada en base64 (sin prefijo). Vacía si se quitó la foto.
  final String? image;

  const ProfilePhotoResult({required this.success, this.message, this.image});
}

/// Foto de perfil del usuario autenticado (`PUT/DELETE /api/v1/me/photo`).
///
/// Trabaja con bytes (no con `dart:io`), por lo que funciona igual en
/// Android, iOS y web.
class ProfilePhotoService {
  ProfilePhotoService._();
  static final ProfilePhotoService instance = ProfilePhotoService._();

  /// Tamaño máximo que acepta la API.
  static const int maxBytes = 2 * 1024 * 1024;

  Uri get _uri => Uri.parse('${AppConfig.baseUrl}/v1/me/photo');

  Future<ProfilePhotoResult> upload(Uint8List bytes, {String? mimeType}) async {
    if (bytes.length > maxBytes) {
      return const ProfilePhotoResult(
          success: false, message: 'La imagen supera el máximo de 2 MB.');
    }
    try {
      final mime = mimeType ?? 'image/jpeg';
      final res = await HttpLogger.put(
        _uri,
        headers: {'Content-Type': 'application/json'},
        showErrorNotices: false,
        body: jsonEncode({'image': 'data:$mime;base64,${base64Encode(bytes)}'}),
      );
      final body = _decode(res.body);
      if (res.statusCode == 200) {
        final data = body['data'];
        final image = data is Map ? data['image']?.toString() : null;
        return ProfilePhotoResult(
          success: true,
          message: body['message']?.toString(),
          image: image ?? base64Encode(bytes),
        );
      }
      return ProfilePhotoResult(
        success: false,
        message: body['message']?.toString() ??
            'No se pudo actualizar la foto de perfil.',
      );
    } catch (_) {
      return const ProfilePhotoResult(
          success: false,
          message: 'No se pudo actualizar la foto. Revisa tu conexión.');
    }
  }

  Future<ProfilePhotoResult> remove() async {
    try {
      final res = await HttpLogger.delete(_uri, showErrorNotices: false);
      final body = _decode(res.body);
      if (res.statusCode == 200) {
        return const ProfilePhotoResult(success: true, image: '');
      }
      return ProfilePhotoResult(
        success: false,
        message:
            body['message']?.toString() ?? 'No se pudo quitar la foto de perfil.',
      );
    } catch (_) {
      return const ProfilePhotoResult(
          success: false,
          message: 'No se pudo quitar la foto. Revisa tu conexión.');
    }
  }

  static Map<String, dynamic> _decode(String body) {
    if (body.isEmpty) return const {};
    try {
      final json = jsonDecode(body);
      return json is Map<String, dynamic> ? json : const {};
    } catch (_) {
      return const {};
    }
  }
}
