import 'package:get/get.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../data/models/athlete_training.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';
import 'auth_service.dart';
import 'time_zone_service.dart';

class TrainingResult<T> {
  final T? data;
  final String? error;
  const TrainingResult({this.data, this.error});
  bool get ok => error == null && data != null;
}

/// Modo entrenamiento del atleta autenticado (`/api/v1/me/training`).
class AthleteTrainingService {
  AthleteTrainingService._(this._path);

  /// El atleta autenticado entrena su propia sesión.
  static final AthleteTrainingService instance = AthleteTrainingService._('me/training');

  /// El entrenador conduce la sesión de un atleta desde su dispositivo
  /// (`/api/v1/coach/training`, mismas rutas). El atleta puede retomarla después.
  static final AthleteTrainingService coach = AthleteTrainingService._('coach/training');

  final String _path;

  String get _base => '${AppConfig.baseUrl}/v1/$_path';
  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'X-Time-Zone': TimeZoneService.instance.timeZone,
      };

  Future<TrainingResult<TrainingStreak>> streak() => _call(
        () => HttpLogger.get(Uri.parse('$_base/streak'), headers: _headers, showErrorNotices: false),
        (d) => TrainingStreak.fromJson(d as Map<String, dynamic>),
        'athleteTraining.noPudoCargarTu'.tr,
      );

  Future<TrainingResult<TrainingPlayer>> session(String id) => _call(
        () => HttpLogger.get(Uri.parse('$_base/sessions/$id'), headers: _headers, showErrorNotices: false),
        (d) => TrainingPlayer.fromJson(d as Map<String, dynamic>),
        'trainingPlayer.noPudoCargarSesion'.tr,
      );

  /// Inicia la sesión. Si el equipo exige estar en el escenario, se envía la ubicación.
  /// Inicia la sesión. [fatigueRpe]: fatiga percibida al llegar (0-10).
  Future<TrainingResult<TrainingPlayer>> start(String id,
          {double? latitude,
          double? longitude,
          double? accuracy,
          int? fatigueRpe,
          int? wellbeing,
          int? assistantFatigue,
          int? assistantWellbeing,
          List<String>? partOrder}) =>
      _call(
        () => HttpLogger.post(
          Uri.parse('$_base/sessions/$id/start'),
          headers: _headers,
          showErrorNotices: false,
          body: jsonEncode({
            'latitude': latitude,
            'longitude': longitude,
            'accuracy': accuracy,
            if (fatigueRpe != null) 'fatigueRpe': fatigueRpe,
            if (wellbeing != null) 'wellbeing': wellbeing,
            if (assistantFatigue != null) 'assistantFatigue': assistantFatigue,
            if (assistantWellbeing != null) 'assistantWellbeing': assistantWellbeing,
            if (partOrder != null && partOrder.isNotEmpty) 'partOrder': partOrder,
          }),
        ),
        (d) => TrainingPlayer.fromJson(d as Map<String, dynamic>),
        'athleteTraining.noPudoIniciarSesion'.tr,
      );

  /// [done]: true (la hizo), false (no la hizo), null (deshacer). [hits]: aciertos de la tanda.
  /// [throwsUsed]: en "solo aciertos", los lanzamientos que usó (hasta el tope).
  Future<TrainingResult<TrainingSectionSaved>> setSection(String sectionId, bool? done, {int? hits, int? throwsUsed}) => _call(
        () => HttpLogger.put(
          Uri.parse('$_base/sections/$sectionId'),
          headers: _headers,
          showErrorNotices: false,
          body: jsonEncode({'done': done, 'hits': hits, if (throwsUsed != null) 'throwsUsed': throwsUsed}),
        ),
        (d) => TrainingSectionSaved(
          durationSeconds: d is Map && d['durationSeconds'] is num ? (d['durationSeconds'] as num).toInt() : null,
        ),
        'exerciseBank.noPudoGuardarEjercicio'.tr,
      );

  /// Termina la sesión con la retroalimentación del atleta.
  Future<TrainingResult<TrainingFinishResult>> finish(String id,
          {int? rpe,
          int? satisfaction,
          String? comment,
          int? endFatigue,
          int? endWellbeing,
          int? assistantEndFatigue,
          int? assistantEndWellbeing}) =>
      _call(
        () => HttpLogger.post(
          Uri.parse('$_base/sessions/$id/finish'),
          headers: _headers,
          showErrorNotices: false,
          body: jsonEncode({
            'rpe': rpe,
            'satisfaction': satisfaction,
            'comment': comment,
            'endFatigue': endFatigue,
            'endWellbeing': endWellbeing,
            'assistantEndFatigue': assistantEndFatigue,
            'assistantEndWellbeing': assistantEndWellbeing,
          }),
        ),
        (d) => TrainingFinishResult.fromJson(d as Map<String, dynamic>),
        'athleteTraining.noPudoTerminarSesion'.tr,
      );

  /// Cambia el orden de los bloques (antes de empezar o mientras se hace).
  Future<TrainingResult<TrainingPlayer>> setOrder(String id, List<String> partIds) => _call(
        () => HttpLogger.put(
          Uri.parse('$_base/sessions/$id/order'),
          headers: _headers,
          showErrorNotices: false,
          body: jsonEncode({'partIds': partIds}),
        ),
        (d) => TrainingPlayer.fromJson(d as Map<String, dynamic>),
        'athleteTraining.noPudoCambiarOrden'.tr,
      );

  /// Pausa ([pause] = true) o reanuda el cronómetro de la sesión.
  Future<TrainingResult<TrainingPlayer>> pause(String id, bool pause) => _call(
        () => HttpLogger.post(
          Uri.parse('$_base/sessions/$id/${pause ? 'pause' : 'resume'}'),
          headers: _headers,
          showErrorNotices: false,
          body: jsonEncode({}),
        ),
        (d) => TrainingPlayer.fromJson(d as Map<String, dynamic>),
        pause ? 'athleteTraining.noPudoPausarSesion'.tr : 'athleteTraining.noPudoReanudarSesion'.tr,
      );

  /// Sube una foto de evidencia (multipart). Devuelve la sesión actualizada.
  Future<TrainingResult<TrainingPlayer>> uploadPhoto(String id, Uint8List bytes, String fileName) => _call(
        () async {
          final req = http.MultipartRequest('POST', Uri.parse('$_base/sessions/$id/photos'));
          final token = await AuthService.instance.validAccessToken();
          if (token != null) req.headers['Authorization'] = 'Bearer $token';
          req.headers['X-Time-Zone'] = TimeZoneService.instance.timeZone;
          req.headers['X-App-Language'] = Get.locale?.languageCode ?? 'es';
          req.files.add(http.MultipartFile.fromBytes('file', bytes, filename: fileName.isEmpty ? 'evidencia.jpg' : fileName));
          return http.Response.fromStream(await req.send());
        },
        (d) => TrainingPlayer.fromJson(d as Map<String, dynamic>),
        'athleteTraining.noPudoSubirFoto'.tr,
      );

  /// RPE (0-10) al terminar un bloque.
  /// RPE del bloque (0-10) y, opcional, cómo le salió [score] (1-5).
  Future<TrainingResult<TrainingPlayer>> setPartRpe(String partId, int rpe, {int? score}) => _call(
        () => HttpLogger.put(
          Uri.parse('$_base/parts/$partId/rpe'),
          headers: _headers,
          showErrorNotices: false,
          body: jsonEncode({'rpe': rpe, if (score != null) 'score': score}),
        ),
        (d) => TrainingPlayer.fromJson(d as Map<String, dynamic>),
        'athleteTraining.noPudoGuardarRpe'.tr,
      );

  /// Foto de evidencia de un bloque (una por bloque).
  Future<TrainingResult<TrainingPlayer>> uploadPartPhoto(String partId, Uint8List bytes, String fileName) => _call(
        () async {
          final req = http.MultipartRequest('POST', Uri.parse('$_base/parts/$partId/photo'));
          final token = await AuthService.instance.validAccessToken();
          if (token != null) req.headers['Authorization'] = 'Bearer $token';
          req.headers['X-Time-Zone'] = TimeZoneService.instance.timeZone;
          req.headers['X-App-Language'] = Get.locale?.languageCode ?? 'es';
          req.files.add(http.MultipartFile.fromBytes('file', bytes, filename: fileName.isEmpty ? 'bloque.jpg' : fileName));
          return http.Response.fromStream(await req.send());
        },
        (d) => TrainingPlayer.fromJson(d as Map<String, dynamic>),
        'athleteTraining.noPudoSubirFoto2'.tr,
      );

  Future<TrainingResult<TrainingPlayer>> deletePartPhoto(String partId) => _call(
        () => HttpLogger.delete(Uri.parse('$_base/parts/$partId/photo'), headers: _headers, showErrorNotices: false),
        (d) => TrainingPlayer.fromJson(d as Map<String, dynamic>),
        'athleteTraining.noPudoBorrarFoto'.tr,
      );

  Future<TrainingResult<TrainingPlayer>> deletePhoto(String id, int slot) => _call(
        () => HttpLogger.delete(Uri.parse('$_base/sessions/$id/photos/$slot'), headers: _headers, showErrorNotices: false),
        (d) => TrainingPlayer.fromJson(d as Map<String, dynamic>),
        'athleteTraining.noPudoBorrarFoto2'.tr,
      );

  Future<TrainingResult<T>> _call<T>(
    Future<http.Response> Function() request,
    T Function(Object? data) parse,
    String fallback,
  ) async {
    try {
      final res = await request();
      final body = res.body.isEmpty ? null : jsonDecode(res.body);
      final message = body is Map ? body['message']?.toString() : null;
      if (res.statusCode >= 200 && res.statusCode < 300 && body is Map && body['success'] != false) {
        return TrainingResult(data: parse(body['data']));
      }
      if ((res.statusCode == 404 && message == null) || res.statusCode == 405) {
        return TrainingResult(error: 'athleteTraining.servidorAunNoTiene'.tr);
      }
      return TrainingResult(error: message ?? fallback);
    } catch (_) {
      return TrainingResult(error: 'profileVerification.sinConexionConServidor'.tr);
    }
  }
}

class TrainingSectionSaved {
  final int? durationSeconds;
  const TrainingSectionSaved({this.durationSeconds});
}
