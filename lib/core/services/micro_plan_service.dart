import 'package:get/get.dart';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../data/models/double_load.dart';
import '../../data/models/micro_plan.dart';
import '../../data/models/throw_time.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';

/// Resultado genérico: dato o mensaje de error.
class MicroPlanResult<T> {
  final T? data;
  final String? error;
  final String? message;
  const MicroPlanResult({this.data, this.error, this.message});
  bool get ok => error == null;
}

/// Planificación del microciclo (`/api/v1/microcycles/{id}/plan`,
/// `/api/v1/micro-templates`, `/api/v1/athletes/{id}/vpm`).
class MicroPlanService {
  MicroPlanService._();
  static final MicroPlanService instance = MicroPlanService._();

  String get _base => '${AppConfig.baseUrl}/v1';
  static const _json = {'Content-Type': 'application/json'};

  /// Plan sugerido de la semana. [vpm] reemplaza el calculado y [type] usa
  /// la plantilla de otro tipo de microciclo.
  /// Plan sugerido. Con [day] = "domingo" se incluye también ese día (nueva sesión).
  /// Con [sessionId] el día de esa sesión viene con lo que tiene hoy (para editarla).
  Future<MicroPlanResult<MicroPlan>> preview(String microcycleId,
      {int? vpm, String? type, String? day, String? sessionId}) {
    final query = {
      if (vpm != null) 'vpm': '$vpm',
      if (type != null && type.isNotEmpty) 'type': type,
      if (day != null && day.isNotEmpty) 'day': day,
      if (sessionId != null && sessionId.isNotEmpty) 'sessionId': sessionId,
    };
    final uri = Uri.parse('$_base/microcycles/$microcycleId/plan').replace(queryParameters: query.isEmpty ? null : query);
    return _call(() => HttpLogger.get(uri, showErrorNotices: false),
        (d) => MicroPlan.fromJson(d as Map<String, dynamic>), 'microPlan.noPudoGenerarPlan'.tr);
  }

  Future<MicroPlanResult<MicroPlanSaveResult>> save(MicroPlan plan,
      {required bool replaceExisting, String? onlyDay, bool append = false}) {
    return _call(
      () => HttpLogger.post(
        Uri.parse('$_base/microcycles/${plan.microcycleId}/plan'),
        headers: _json,
        showErrorNotices: false,
        body: jsonEncode(plan.toSaveJson(replaceExisting: replaceExisting, onlyDay: onlyDay, append: append)),
      ),
      (d) {
        final m = d as Map<String, dynamic>;
        return MicroPlanSaveResult(
          (m['created'] as num?)?.toInt() ?? 0,
          (m['replaced'] as num?)?.toInt() ?? 0,
          (m['skipped'] is List) ? (m['skipped'] as List).map((e) => '$e').toList() : const [],
          null,
        );
      },
      'microPlan.noPudieronCrearSesiones'.tr,
    );
  }

  /// Marca un día ([kind]: festivo | partido_simulado | evaluacion) o quita la marca (null).
  /// Con festivo, las sesiones programadas desde ese día corren al siguiente día de entrenamiento.
  /// Devuelve el mensaje y los avisos (sesiones que no tuvieron otro día).
  Future<MicroPlanResult<List<String>>> setDayMark(String microcycleId, String day, String? kind, {String? note}) {
    final uri = Uri.parse('$_base/microcycles/$microcycleId/marks/$day');
    return _call(
      () => kind == null
          ? HttpLogger.delete(uri, headers: _json, showErrorNotices: false)
          : HttpLogger.put(uri, headers: _json, showErrorNotices: false, body: jsonEncode({'kind': kind, 'note': note})),
      (d) => d is Map && d['notes'] is List ? (d['notes'] as List).map((e) => '$e').toList() : const <String>[],
      'microPlan.noPudoMarcarDia'.tr,
    );
  }

  // ── Doble carga (Selección) ───────────────────────────────────────

  /// Pide a la Selección autorización para programar el [day] (lunes … domingo) de la semana.
  Future<MicroPlanResult<DoubleLoadRequest>> requestDoubleLoad(String microcycleId, String day, {String? reason}) =>
      _call(
        () => HttpLogger.post(
          Uri.parse('$_base/double-load/requests'),
          headers: _json,
          showErrorNotices: false,
          body: jsonEncode({'microcycleId': microcycleId, 'day': day, 'reason': reason}),
        ),
        (d) => DoubleLoadRequest.fromJson(d as Map<String, dynamic>),
        'dataShare.noPudoEnviarSolicitud'.tr,
      );

  /// Solicitudes recibidas (mis equipos de Selección) y enviadas por mí.
  Future<MicroPlanResult<DoubleLoadInbox>> doubleLoadInbox() => _call(
        () => HttpLogger.get(Uri.parse('$_base/double-load/requests'), showErrorNotices: false),
        (d) => DoubleLoadInbox.fromJson(d as Map<String, dynamic>),
        'microPlan.noPudieronCargarAutorizaciones'.tr,
      );

  /// La Selección autoriza o rechaza (el rechazo lleva [note]).
  Future<MicroPlanResult<DoubleLoadRequest>> decideDoubleLoad(String requestId, {required bool approve, String? note}) =>
      _call(
        () => HttpLogger.put(
          Uri.parse('$_base/double-load/requests/$requestId/decision'),
          headers: _json,
          showErrorNotices: false,
          body: jsonEncode({'approve': approve, 'note': note}),
        ),
        (d) => DoubleLoadRequest.fromJson(d as Map<String, dynamic>),
        'microPlan.noPudoGuardarDecision'.tr,
      );

  Future<MicroPlanResult<bool>> cancelDoubleLoad(String requestId) => _call(
        () => HttpLogger.delete(Uri.parse('$_base/double-load/requests/$requestId'), headers: _json, showErrorNotices: false),
        (_) => true,
        'profileVerification.noPudoCancelarSolicitud'.tr,
      );

  /// Guarda lo que quedó en esta semana como plantilla propia de su tipo.
  Future<MicroPlanResult<bool>> saveAsTemplate(MicroPlan plan) {
    return _call(
      () => HttpLogger.put(
        Uri.parse('$_base/micro-templates/${plan.templateKey}'),
        headers: _json,
        showErrorNotices: false,
        body: jsonEncode(plan.toTemplateJson()),
      ),
      (_) => true,
      'microPlan.noPudoGuardarPlantilla'.tr,
    );
  }

  Future<MicroPlanResult<bool>> resetTemplate(String typeKey) {
    return _call(
      () => HttpLogger.delete(Uri.parse('$_base/micro-templates/$typeKey'), showErrorNotices: false),
      (_) => true,
      'microPlan.noPudoRestaurarPlantilla'.tr,
    );
  }

  Future<MicroPlanResult<AthleteVpmInfo>> getVpm(String athleteId) {
    return _call(() => HttpLogger.get(Uri.parse('$_base/athletes/$athleteId/vpm'), showErrorNotices: false),
        (d) => AthleteVpmInfo.fromJson(d as Map<String, dynamic>), 'microPlan.noPudoConsultarVpm'.tr);
  }

  Future<MicroPlanResult<AthleteVpmInfo>> setVpm(String athleteId, int baseVpm) {
    return _call(
      () => HttpLogger.put(
        Uri.parse('$_base/athletes/$athleteId/vpm'),
        headers: _json,
        showErrorNotices: false,
        body: jsonEncode({'baseVpm': baseVpm}),
      ),
      (d) => AthleteVpmInfo.fromJson(d as Map<String, dynamic>),
      'microPlan.noPudoGuardarVpm'.tr,
    );
  }

  Future<MicroPlanResult<List<AthleteVpmInfo>>> teamVpm(String teamId) {
    return _call(
      () => HttpLogger.get(Uri.parse('$_base/teams/$teamId/vpm'), showErrorNotices: false),
      (d) => (d as List).whereType<Map<String, dynamic>>().map(AthleteVpmInfo.fromJson).toList(),
      'microPlan.noPudoConsultarVpm2'.tr,
    );
  }

  // ── Prueba de tiempo (10 bolas) y VPM ─────────────────────────────

  Future<MicroPlanResult<AthleteThrowTime>> throwTime(String athleteId) => _call(
        () => HttpLogger.get(Uri.parse('$_base/athletes/$athleteId/throw-time'), showErrorNotices: false),
        (d) => AthleteThrowTime.fromJson(d as Map<String, dynamic>),
        'microPlan.noPudoConsultarPrueba'.tr,
      );

  Future<MicroPlanResult<AthleteThrowTime>> saveThrowTimeTest(
    String athleteId,
    List<ThrowTime> throws, {
    String? notes,
    bool applyToVpm = true,
  }) =>
      _call(
        () => HttpLogger.post(
          Uri.parse('$_base/athletes/$athleteId/throw-time/tests'),
          headers: _json,
          showErrorNotices: false,
          body: jsonEncode({
            'throws': throws.map((t) => t.toJson()).toList(),
            'notes': notes,
            'applyToVpm': applyToVpm,
          }),
        ),
        (d) => AthleteThrowTime.fromJson(d as Map<String, dynamic>),
        'microPlan.noPudoGuardarPrueba'.tr,
      );

  Future<MicroPlanResult<AthleteThrowTime>> saveSessionReference(
    String athleteId, {
    required int sessionMinutes,
    required int physicalMinutes,
    required int theoryMinutes,
    required int psychologyMinutes,
    bool applyToVpm = true,
  }) =>
      _call(
        () => HttpLogger.put(
          Uri.parse('$_base/athletes/$athleteId/throw-time/session'),
          headers: _json,
          showErrorNotices: false,
          body: jsonEncode({
            'sessionMinutes': sessionMinutes,
            'physicalMinutes': physicalMinutes,
            'theoryMinutes': theoryMinutes,
            'psychologyMinutes': psychologyMinutes,
            'applyToVpm': applyToVpm,
          }),
        ),
        (d) => AthleteThrowTime.fromJson(d as Map<String, dynamic>),
        'microPlan.noPudoGuardarSesion'.tr,
      );

  Future<MicroPlanResult<T>> _call<T>(
    Future<http.Response> Function() request,
    T Function(Object? data) parse,
    String fallback,
  ) async {
    try {
      final res = await request();
      final body = res.body.isEmpty ? null : jsonDecode(res.body);
      final message = body is Map ? body['message']?.toString() : null;
      if (res.statusCode >= 200 && res.statusCode < 300 && body is Map && body['success'] != false) {
        return MicroPlanResult(data: parse(body['data']), message: message);
      }
      if (res.statusCode == 404 && message == null || res.statusCode == 405) {
        return MicroPlanResult(error: 'microPlan.servidorAunNoTiene'.tr);
      }
      return MicroPlanResult(error: message ?? fallback);
    } catch (_) {
      return MicroPlanResult(error: 'teamHome.noPudoConectarCon'.tr);
    }
  }
}
