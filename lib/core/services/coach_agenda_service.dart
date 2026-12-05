import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../data/models/coach_agenda.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';

class AgendaResult<T> {
  final T? data;
  final String? error;
  const AgendaResult({this.data, this.error});
  bool get ok => error == null;
}

/// Agenda del entrenador: actividades propias y sesiones de sus atletas.
class CoachAgendaService {
  CoachAgendaService._();
  static final CoachAgendaService instance = CoachAgendaService._();

  String get _base => '${AppConfig.baseUrl}/v1/coach';
  static const _json = {'Content-Type': 'application/json'};

  static String _d(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<AgendaResult<CoachAgenda>> agenda(DateTime from, DateTime to, {String? teamId}) => _call(
        () => HttpLogger.get(
          Uri.parse('$_base/agenda').replace(queryParameters: {
            'from': _d(from),
            'to': _d(to),
            if (teamId != null) 'teamId': teamId,
          }),
          headers: _json,
          showErrorNotices: false,
        ),
        (d) => CoachAgenda.fromJson(d as Map<String, dynamic>),
        'No se pudo cargar la agenda.',
      );

  Future<AgendaResult<CoachActivity>> save(CoachActivity a) => _call(
        () => a.id == null
            ? HttpLogger.post(Uri.parse('$_base/activities'), headers: _json, body: jsonEncode(a.toJson()), showErrorNotices: false)
            : HttpLogger.put(Uri.parse('$_base/activities/${a.id}'),
                headers: _json, body: jsonEncode(a.toJson()), showErrorNotices: false),
        (d) => CoachActivity.fromJson(d as Map<String, dynamic>),
        'No se pudo guardar la actividad.',
      );

  Future<AgendaResult<bool>> delete(String id) => _call(
        () => HttpLogger.delete(Uri.parse('$_base/activities/$id'), headers: _json, showErrorNotices: false),
        (_) => true,
        'No se pudo eliminar la actividad.',
      );

  Future<AgendaResult<T>> _call<T>(
    Future<http.Response> Function() request,
    T Function(Object? data) parse,
    String fallback,
  ) async {
    try {
      final res = await request();
      final body = res.body.isEmpty ? null : jsonDecode(res.body);
      final message = body is Map ? body['message']?.toString() : null;
      if (res.statusCode >= 200 && res.statusCode < 300 && body is Map && body['success'] != false) {
        return AgendaResult(data: parse(body['data']));
      }
      if ((res.statusCode == 404 && message == null) || res.statusCode == 405) {
        return const AgendaResult(error: 'El servidor aún no tiene la agenda del entrenador. Despliega la API.');
      }
      return AgendaResult(error: message ?? fallback);
    } catch (_) {
      return const AgendaResult(error: 'Sin conexión con el servidor. Revisa tu internet.');
    }
  }
}
