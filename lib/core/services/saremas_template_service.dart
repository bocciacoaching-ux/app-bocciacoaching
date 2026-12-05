import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../data/models/saremas_plan.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';

class SaremasResult<T> {
  final T? data;
  final String? error;
  const SaremasResult({this.data, this.error});
  bool get ok => error == null;
}

/// Pruebas SAREMAS+ diseñadas por el entrenador (api/v1/saremas/templates).
class SaremasTemplateService {
  SaremasTemplateService._();
  static final SaremasTemplateService instance = SaremasTemplateService._();

  String get _base => '${AppConfig.baseUrl}/v1/saremas/templates';
  static const _json = {'Content-Type': 'application/json'};

  /// La estándar siempre va primero; si el servidor no responde se devuelve solo esa.
  Future<SaremasResult<List<SaremasTemplate>>> list() async {
    final r = await _call(
      () => HttpLogger.get(Uri.parse(_base), headers: _json, showErrorNotices: false),
      (d) => (d as List<dynamic>).map((e) => SaremasTemplate.fromJson(e as Map<String, dynamic>)).toList(),
      'No se pudieron cargar las pruebas.',
    );
    if (r.ok && (r.data?.isNotEmpty ?? false)) return r;
    return SaremasResult(data: [SaremasTemplate.standard()], error: r.error);
  }

  Future<SaremasResult<SaremasTemplate>> save(SaremasTemplate t) => _call(
        () => t.id == null
            ? HttpLogger.post(Uri.parse(_base), headers: _json, body: jsonEncode(t.toJson()), showErrorNotices: false)
            : HttpLogger.put(Uri.parse('$_base/${t.id}'),
                headers: _json, body: jsonEncode(t.toJson()), showErrorNotices: false),
        (d) => SaremasTemplate.fromJson(d as Map<String, dynamic>),
        'No se pudo guardar la prueba.',
      );

  Future<SaremasResult<bool>> delete(String id) => _call(
        () => HttpLogger.delete(Uri.parse('$_base/$id'), headers: _json, showErrorNotices: false),
        (_) => true,
        'No se pudo eliminar la prueba.',
      );

  Future<SaremasResult<T>> _call<T>(
    Future<http.Response> Function() request,
    T Function(Object? data) parse,
    String fallback,
  ) async {
    try {
      final res = await request();
      final body = res.body.isEmpty ? null : jsonDecode(res.body);
      final message = body is Map ? body['message']?.toString() : null;
      if (res.statusCode >= 200 && res.statusCode < 300 && body is Map && body['success'] != false) {
        return SaremasResult(data: parse(body['data']));
      }
      if ((res.statusCode == 404 && message == null) || res.statusCode == 405) {
        return const SaremasResult(error: 'El servidor aún no tiene el diseño de pruebas SAREMAS+. Despliega la API.');
      }
      return SaremasResult(error: message ?? fallback);
    } catch (_) {
      return const SaremasResult(error: 'Sin conexión con el servidor. Revisa tu internet.');
    }
  }
}
