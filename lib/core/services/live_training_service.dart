import 'package:get/get.dart';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../data/models/live_training.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';
import 'time_zone_service.dart';

class LiveResult<T> {
  final T? data;
  final String? error;
  final String? message;
  const LiveResult({this.data, this.error, this.message});
  bool get ok => error == null && data != null;
}

/// Seguimiento en vivo de los entrenamientos del entrenador, su calificación
/// por bloque y la comparación atleta vs. entrenador (`/api/v1/coach`).
class LiveTrainingService {
  LiveTrainingService._();
  static final LiveTrainingService instance = LiveTrainingService._();

  /// Cada cuánto se consulta el avance mientras hay alguien entrenando.
  static const Duration pollEvery = Duration(seconds: 6);

  /// Ritmo cuando nadie entrena (solo sesiones sin iniciar o terminadas).
  static const Duration pollIdle = Duration(seconds: 30);

  String get _base => '${AppConfig.baseUrl}/v1/coach';
  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'X-Time-Zone': TimeZoneService.instance.timeZone,
      };

  /// Sesiones en curso, las de hoy sin iniciar y las terminadas hace poco.
  Future<LiveResult<List<LiveTrainingSummary>>> board() => _call(
        () => HttpLogger.get(Uri.parse('$_base/live-trainings'), headers: _headers, showErrorNotices: false),
        (d) => (d as List).whereType<Map<String, dynamic>>().map(LiveTrainingSummary.fromJson).toList(),
        'liveTraining.noPudieronCargarEntrenamientos'.tr,
      );

  Future<LiveResult<LiveTraining>> session(String sessionId) => _call(
        () => HttpLogger.get(Uri.parse('$_base/live-trainings/$sessionId'), headers: _headers, showErrorNotices: false),
        (d) => LiveTraining.fromJson(d as Map<String, dynamic>),
        'liveTraining.noPudoCargarEntrenamiento'.tr,
      );

  /// Calificación del entrenador de un bloque. Todo en null la borra.
  Future<LiveResult<LivePart>> rate(String partId, {int? rpe, int? score, String? note}) => _call(
        () => HttpLogger.put(
          Uri.parse('$_base/live-trainings/parts/$partId/rating'),
          headers: _headers,
          showErrorNotices: false,
          body: jsonEncode({'rpe': rpe, 'score': score, 'note': (note ?? '').trim().isEmpty ? null : note!.trim()}),
        ),
        (d) => LivePart.fromJson(d as Map<String, dynamic>),
        'liveTraining.noPudoGuardarCalificacion'.tr,
      );

  /// Hora programada de una sesión ("HH:mm"). Null la borra.
  Future<LiveResult<bool>> setTime(String sessionId, String? time) => _call(
        () => HttpLogger.put(
          Uri.parse('$_base/sessions/$sessionId/time'),
          headers: _headers,
          showErrorNotices: false,
          body: jsonEncode({'time': time}),
        ),
        (_) => true,
        'liveTraining.noPudoGuardarHora'.tr,
      );

  /// Aciertos de una tanda contados por el entrenador. Null los borra.
  Future<LiveResult<bool>> setCoachHits(String sectionId, int? hits) => _call(
        () => HttpLogger.put(
          Uri.parse('$_base/live-trainings/sections/$sectionId/hits'),
          headers: _headers,
          showErrorNotices: false,
          body: jsonEncode({'hits': hits}),
        ),
        (_) => true,
        'liveTraining.noPudieronGuardarAciertos'.tr,
      );

  /// Intensidad que el entrenador espera de una sesión aún no iniciada (RPE 0-10). Null la borra.
  Future<LiveResult<int?>> setPlannedRpe(String sessionId, int? rpe) async {
    final r = await _call(
      () => HttpLogger.put(
        Uri.parse('$_base/sessions/$sessionId/planned-rpe'),
        headers: _headers,
        showErrorNotices: false,
        body: jsonEncode({'rpe': rpe}),
      ),
      (d) => <int?>[d is Map && d['rpe'] is num ? (d['rpe'] as num).toInt() : null],
      'liveTraining.noPudoGuardarIntensidad'.tr,
    );
    return r.ok ? LiveResult(data: r.data!.first, message: r.message) : LiveResult(error: r.error);
  }

  /// Calibración de la intensidad de un atleta o de un equipo (por defecto, 180 días).
  Future<LiveResult<IntensityCalibration>> calibration({String? athleteId, String? teamId, DateTime? from, DateTime? to}) {
    String d(DateTime x) => '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
    final path = athleteId != null ? 'athletes/$athleteId' : 'teams/$teamId';
    final uri = Uri.parse('$_base/$path/intensity-calibration').replace(queryParameters: {
      if (from != null) 'from': d(from),
      if (to != null) 'to': d(to),
    });
    return _call(
      () => HttpLogger.get(uri, headers: _headers, showErrorNotices: false),
      (d) => IntensityCalibration.fromJson(d as Map<String, dynamic>),
      'liveTraining.noPudoCargarCalibracion'.tr,
    );
  }

  /// Atleta vs. entrenador por componente (por defecto, los últimos 90 días).
  Future<LiveResult<RatingComparison>> comparison(String athleteId, {DateTime? from, DateTime? to}) {
    String d(DateTime x) => '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
    final uri = Uri.parse('$_base/athletes/$athleteId/rating-comparison').replace(queryParameters: {
      if (from != null) 'from': d(from),
      if (to != null) 'to': d(to),
    });
    return _call(
      () => HttpLogger.get(uri, headers: _headers, showErrorNotices: false),
      (d) => RatingComparison.fromJson(d as Map<String, dynamic>),
      'liveTraining.noPudoCargarComparacion'.tr,
    );
  }

  Future<LiveResult<T>> _call<T>(
    Future<http.Response> Function() request,
    T Function(Object? data) parse,
    String fallback,
  ) async {
    try {
      final res = await request();
      final body = res.body.isEmpty ? null : jsonDecode(res.body);
      final message = body is Map ? body['message']?.toString() : null;
      if (res.statusCode >= 200 && res.statusCode < 300 && body is Map && body['success'] != false) {
        return LiveResult(data: parse(body['data']), message: message);
      }
      if ((res.statusCode == 404 && message == null) || res.statusCode == 405) {
        return LiveResult(error: 'liveTraining.servidorAunNoTiene'.tr);
      }
      return LiveResult(error: message ?? fallback);
    } catch (_) {
      return LiveResult(error: 'profileVerification.sinConexionConServidor'.tr);
    }
  }
}
