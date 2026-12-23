import 'package:get/get.dart';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../constants/app_config.dart';
import '../network/http_logger.dart';
import 'time_zone_service.dart';

DateTime? _date(Object? v) {
  final d = DateTime.tryParse('${v ?? ''}');
  return d == null ? null : DateTime(d.year, d.month, d.day);
}

/// Atleta del equipo con semanas planificadas desde hoy.
class ScheduleAthlete {
  final String id;
  final String name;
  final DateTime from;
  final DateTime to;
  const ScheduleAthlete(this.id, this.name, this.from, this.to);

  bool covers(DateTime d) => !d.isBefore(from) && !d.isAfter(to);
}

/// Datos para copiar o mover una sesión.
class SessionScheduleOptions {
  final String sessionId;
  final DateTime date;
  final String? scheduledTime;
  final String athleteId;
  final String athleteName;
  final bool canMove;
  final DateTime today;
  final List<ScheduleAthlete> athletes;

  const SessionScheduleOptions({
    required this.sessionId,
    required this.date,
    this.scheduledTime,
    required this.athleteId,
    required this.athleteName,
    required this.canMove,
    required this.today,
    this.athletes = const [],
  });

  factory SessionScheduleOptions.fromJson(Map<String, dynamic> j) {
    final now = DateTime.now();
    final today = _date(j['today']) ?? DateTime(now.year, now.month, now.day);
    return SessionScheduleOptions(
      sessionId: '${j['trainingSessionId'] ?? ''}',
      date: _date(j['date']) ?? today,
      scheduledTime: (j['scheduledTime'] as String?)?.trim().isEmpty ?? true ? null : j['scheduledTime'] as String,
      athleteId: '${j['athleteId'] ?? ''}',
      athleteName: '${j['athleteName'] ?? 'Atleta'}',
      canMove: j['canMove'] == true,
      today: today,
      athletes: [
        for (final a in (j['athletes'] as List? ?? const []).whereType<Map>())
          ScheduleAthlete('${a['athleteId']}', '${a['name'] ?? 'Atleta'}', _date(a['from']) ?? today, _date(a['to']) ?? today),
      ],
    );
  }

  /// Último día con semana planificada entre los atletas indicados (o todos).
  DateTime lastDay([Iterable<String>? ids]) {
    final list = ids == null ? athletes : athletes.where((a) => ids.contains(a.id));
    return list.fold<DateTime>(today, (m, a) => a.to.isAfter(m) ? a.to : m);
  }
}

class ScheduleResult<T> {
  final T? data;
  final String? error;
  final String? message;
  const ScheduleResult({this.data, this.error, this.message});
  bool get ok => error == null;
}

/// Copia o movimiento hecho: cuántas sesiones se crearon y a quién no se pudo copiar.
class SessionCopyResult {
  final int created;
  final List<String> skipped;
  const SessionCopyResult(this.created, this.skipped);
}

/// Copiar una sesión a otra fecha (o a otros atletas) y moverla mientras no se haya iniciado
/// (`/api/v1/coach/training/sessions/{id}/...`).
class SessionScheduleService {
  SessionScheduleService._();
  static final instance = SessionScheduleService._();

  String _base(String id) => '${AppConfig.baseUrl}/v1/coach/training/sessions/$id';
  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'X-Time-Zone': TimeZoneService.instance.timeZone,
      };

  static String day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<ScheduleResult<T>> _call<T>(Future<http.Response> Function() send, T Function(Object? data) parse, String fallback) async {
    try {
      final r = await send();
      Map<String, dynamic>? body;
      try {
        body = jsonDecode(r.body) as Map<String, dynamic>?;
      } catch (_) {}
      if (r.statusCode >= 200 && r.statusCode < 300 && body?['success'] != false) {
        return ScheduleResult(data: parse(body?['data']), message: body?['message'] as String?);
      }
      final msg = (body?['message'] as String?)?.trim();
      return ScheduleResult(error: msg == null || msg.isEmpty ? fallback : msg);
    } catch (e) {
      debugPrint('[SessionScheduleService] $e');
      return ScheduleResult(error: fallback);
    }
  }

  Future<ScheduleResult<SessionScheduleOptions>> options(String sessionId) => _call(
        () => HttpLogger.get(Uri.parse('${_base(sessionId)}/schedule-options'), headers: _headers, showErrorNotices: false),
        (d) => SessionScheduleOptions.fromJson(d as Map<String, dynamic>),
        'trainingPlayer.noPudoCargarSesion'.tr,
      );

  Future<ScheduleResult<SessionCopyResult>> copy(String sessionId,
          {required DateTime date, String? time, List<String>? athleteIds}) =>
      _call(
        () => HttpLogger.post(Uri.parse('${_base(sessionId)}/copy'),
            headers: _headers,
            body: jsonEncode({
              'date': day(date),
              if (time != null) 'scheduledTime': time,
              if (athleteIds != null && athleteIds.isNotEmpty) 'athleteIds': athleteIds,
            }),
            showErrorNotices: false),
        (d) {
          final m = d as Map<String, dynamic>;
          return SessionCopyResult(
            (m['created'] as List? ?? const []).length,
            [for (final s in (m['skipped'] as List? ?? const [])) '$s'],
          );
        },
        'sessionSchedule.noPudoCopiarSesion'.tr,
      );

  Future<ScheduleResult<bool>> move(String sessionId, {required DateTime date, String? time}) => _call(
        () => HttpLogger.post(Uri.parse('${_base(sessionId)}/move'),
            headers: _headers, body: jsonEncode({'date': day(date), if (time != null) 'scheduledTime': time}), showErrorNotices: false),
        (_) => true,
        'sessionSchedule.noPudoMoverSesion'.tr,
      );
}
