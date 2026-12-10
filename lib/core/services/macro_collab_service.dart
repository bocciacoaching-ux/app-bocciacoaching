import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../data/models/macro_collab.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';

class CollabResult<T> {
  final T? data;
  final String? error;
  final String? message;
  const CollabResult({this.data, this.error, this.message});
  bool get ok => error == null && data != null;
}

/// Macro compartido: colaboración entre los entrenadores de un atleta.
class MacroCollabService {
  MacroCollabService._();
  static final MacroCollabService instance = MacroCollabService._();

  String get _base => '${AppConfig.baseUrl}/v1/macrocycles';
  static const _json = {'Content-Type': 'application/json'};

  Future<CollabResult<MacroCollab>> get(String macroId) => _call(
        () => HttpLogger.get(Uri.parse('$_base/$macroId/collab'), showErrorNotices: false),
        (d) => MacroCollab.fromJson(d as Map<String, dynamic>),
        'No se pudo cargar el macro compartido.',
      );

  Future<CollabResult<List<ChangeRequest>>> requests(String macroId) => _call(
        () => HttpLogger.get(Uri.parse('$_base/$macroId/change-requests'), showErrorNotices: false),
        (d) => (d as List).whereType<Map<String, dynamic>>().map(ChangeRequest.fromJson).toList(),
        'No se pudieron cargar las solicitudes.',
      );

  Future<CollabResult<ChangeRequest>> createRequest(String macroId, Map<String, dynamic> body) => _call(
        () => HttpLogger.post(Uri.parse('$_base/$macroId/change-requests'),
            headers: _json, showErrorNotices: false, body: jsonEncode(body)),
        (d) => ChangeRequest.fromJson(d as Map<String, dynamic>),
        'No se pudo enviar la solicitud.',
      );

  Future<CollabResult<ChangeRequest>> decide(String requestId, {required bool accept, String? note}) => _call(
        () => HttpLogger.post(Uri.parse('$_base/change-requests/$requestId/decide'),
            headers: _json, showErrorNotices: false, body: jsonEncode({'accept': accept, 'note': note})),
        (d) => ChangeRequest.fromJson(d as Map<String, dynamic>),
        'No se pudo registrar la decisión.',
      );

  Future<CollabResult<bool>> cancelRequest(String requestId) => _call(
        () => HttpLogger.delete(Uri.parse('$_base/change-requests/$requestId'), showErrorNotices: false),
        (_) => true,
        'No se pudo retirar la solicitud.',
      );

  /// Mensajes del chat. Con [after] y [wait] la API espera (hasta 25 s) a que
  /// llegue algo nuevo: así el chat se ve en vivo sin preguntar cada segundo.
  Future<CollabResult<MacroCommentsPage>> comments(String macroId, {DateTime? after, int wait = 0}) {
    final q = <String, String>{
      if (after != null) 'after': after.toUtc().toIso8601String(),
      if (wait > 0) 'wait': '$wait',
    };
    return _call(
      () => HttpLogger.get(Uri.parse('$_base/$macroId/comments').replace(queryParameters: q.isEmpty ? null : q),
          showErrorNotices: false),
      (d) => MacroCommentsPage.fromJson(d as Map<String, dynamic>),
      'No se pudo cargar el chat.',
    );
  }

  Future<CollabResult<MacroComment>> post(String macroId, String text, {String? changeRequestId}) => _call(
        () => HttpLogger.post(Uri.parse('$_base/$macroId/comments'),
            headers: _json,
            showErrorNotices: false,
            body: jsonEncode({'text': text, 'changeRequestId': changeRequestId})),
        (d) => MacroComment.fromJson(d as Map<String, dynamic>),
        'No se pudo enviar el mensaje.',
      );

  Future<CollabResult<MacroCollab>> offerEdit(String macroId, String toCoachId) => _call(
        () => HttpLogger.post(Uri.parse('$_base/$macroId/transfer'),
            headers: _json, showErrorNotices: false, body: jsonEncode({'toCoachId': toCoachId})),
        (d) => MacroCollab.fromJson(d as Map<String, dynamic>),
        'No se pudo ofrecer la edición.',
      );

  Future<CollabResult<MacroCollab>> respondEdit(String macroId, bool accept) => _call(
        () => HttpLogger.post(Uri.parse('$_base/$macroId/transfer/respond'),
            headers: _json, showErrorNotices: false, body: jsonEncode({'accept': accept})),
        (d) => MacroCollab.fromJson(d as Map<String, dynamic>),
        'No se pudo responder.',
      );

  Future<CollabResult<MacroCollab>> setArchived(String macroId, bool archived) => _call(
        () => HttpLogger.post(Uri.parse('$_base/$macroId/${archived ? 'archive' : 'activate'}'),
            headers: _json, showErrorNotices: false),
        (d) => MacroCollab.fromJson(d as Map<String, dynamic>),
        archived ? 'No se pudo archivar.' : 'No se pudo activar.',
      );

  Future<CollabResult<T>> _call<T>(
    Future<http.Response> Function() request,
    T Function(Object? data) parse,
    String fallback,
  ) async {
    try {
      final res = await request();
      final body = res.body.isEmpty ? null : jsonDecode(res.body);
      final message = body is Map ? body['message']?.toString() : null;
      if (res.statusCode >= 200 && res.statusCode < 300 && body is Map && body['success'] != false) {
        return CollabResult(data: parse(body['data']), message: message);
      }
      if ((res.statusCode == 404 && message == null) || res.statusCode == 405) {
        return const CollabResult(error: 'El servidor aún no tiene el macro compartido. Despliega la API.');
      }
      return CollabResult(error: message ?? fallback);
    } catch (_) {
      return const CollabResult(error: 'Sin conexión con el servidor. Revisa tu internet.');
    }
  }
}
