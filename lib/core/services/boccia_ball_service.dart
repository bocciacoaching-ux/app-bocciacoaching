import 'package:get/get.dart';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../data/models/boccia_ball.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';

class BallResult<T> {
  final T? data;
  final String? error;
  final String? message;
  const BallResult({this.data, this.error, this.message});
  bool get ok => error == null && data != null;
}

/// Bocias del atleta (`/api/v1/me/boccia-balls`): ficha de cada bola, la
/// selección de las 6 por color, el rendimiento con cada cambio de bolas y,
/// en BC3, las mediciones de calibración.
class BocciaBallService {
  BocciaBallService._();
  static final BocciaBallService instance = BocciaBallService._();

  String get _base => '${AppConfig.baseUrl}/v1/me/boccia-balls';
  static const _json = {'Content-Type': 'application/json'};

  /// Bolas del atleta autenticado o, con [athleteId], las de un atleta del
  /// entrenador (solo lectura).
  Future<BallResult<List<BocciaBall>>> list({String? athleteId}) => _call(
        () => HttpLogger.get(
            Uri.parse(athleteId == null ? _base : '${AppConfig.baseUrl}/v1/coach/athletes/$athleteId/boccia-balls'),
            showErrorNotices: false),
        (d) => (d as List).whereType<Map<String, dynamic>>().map(BocciaBall.fromJson).toList(),
        'bocciaBall.noPudieronCargarBocias'.tr,
      );

  Future<BallResult<BocciaBall>> save({
    String? ballId,
    required String color,
    required String name,
    String? notes,
    String? brand,
    String? model,
    BallHardness? hardness,
    double? weightG,
    String? cover,
  }) {
    final body = jsonEncode({
      'color': color,
      'name': name,
      'notes': notes,
      'brand': brand,
      'model': model,
      'hardness': hardness?.key,
      'weightG': weightG,
      'cover': cover,
    });
    return _call(
        () => ballId == null
            ? HttpLogger.post(Uri.parse(_base), headers: _json, showErrorNotices: false, body: body)
            : HttpLogger.put(Uri.parse('$_base/$ballId'), headers: _json, showErrorNotices: false, body: body),
        (d) => BocciaBall.fromJson(d as Map<String, dynamic>),
        'bocciaBall.noPudoGuardarBola'.tr,
      );
  }

  /// Rendimiento en evaluaciones con cada juego de bolas (propio o, con
  /// [athleteId], de un atleta del entrenador).
  Future<BallResult<BallPerformance>> performance({String? athleteId}) => _call(
        () => HttpLogger.get(
            Uri.parse(athleteId == null
                ? '$_base/performance'
                : '${AppConfig.baseUrl}/v1/coach/athletes/$athleteId/boccia-balls/performance'),
            showErrorNotices: false),
        (d) => BallPerformance.fromJson(d as Map<String, dynamic>),
        'organization.noPudoCargarRendimiento'.tr,
      );

  Future<BallResult<bool>> delete(String ballId) => _call(
        () => HttpLogger.delete(Uri.parse('$_base/$ballId'), showErrorNotices: false),
        (_) => true,
        'bocciaBall.noPudoEliminarBola'.tr,
      );

  Future<BallResult<BocciaBall>> setSelected(String ballId, bool selected) => _call(
        () => HttpLogger.put(Uri.parse('$_base/$ballId/selected'),
            headers: _json, showErrorNotices: false, body: jsonEncode({'selected': selected})),
        (d) => BocciaBall.fromJson(d as Map<String, dynamic>),
        'bocciaBall.noPudoCambiarSeleccion'.tr,
      );

  Future<BallResult<BocciaBall>> addPoint(String ballId,
          {required double heightCm,
          required double distanceCm,
          BallFloor floor = BallFloor.baldosa,
          bool isOut = false}) =>
      _call(
        () => HttpLogger.post(Uri.parse('$_base/$ballId/points'),
            headers: _json, showErrorNotices: false, body: _pointBody(heightCm, distanceCm, floor, isOut)),
        (d) => BocciaBall.fromJson(d as Map<String, dynamic>),
        'bocciaBall.noPudoGuardarMedicion'.tr,
      );

  /// Corrige una medición sin borrarla.
  Future<BallResult<BocciaBall>> updatePoint(String pointId,
          {required double heightCm, required double distanceCm, required BallFloor floor, bool isOut = false}) =>
      _call(
        () => HttpLogger.put(Uri.parse('$_base/points/$pointId'),
            headers: _json, showErrorNotices: false, body: _pointBody(heightCm, distanceCm, floor, isOut)),
        (d) => BocciaBall.fromJson(d as Map<String, dynamic>),
        'bocciaBall.noPudoActualizarMedicion'.tr,
      );

  static String _pointBody(double heightCm, double distanceCm, BallFloor floor, bool isOut) => jsonEncode(
      {'rampHeightCm': heightCm, 'distanceCm': distanceCm, 'floor': floor.key, 'isOut': isOut});

  Future<BallResult<BocciaBall>> deletePoint(String pointId) => _call(
        () => HttpLogger.delete(Uri.parse('$_base/points/$pointId'), showErrorNotices: false),
        (d) => BocciaBall.fromJson(d as Map<String, dynamic>),
        'bocciaBall.noPudoEliminarMedicion'.tr,
      );

  Future<BallResult<T>> _call<T>(
    Future<http.Response> Function() request,
    T Function(Object? data) parse,
    String fallback,
  ) async {
    try {
      final res = await request();
      final body = res.body.isEmpty ? null : jsonDecode(res.body);
      final message = body is Map ? body['message']?.toString() : null;
      if (res.statusCode >= 200 && res.statusCode < 300 && body is Map && body['success'] != false) {
        return BallResult(data: parse(body['data']), message: message);
      }
      if ((res.statusCode == 404 && message == null) || res.statusCode == 405) {
        return BallResult(error: 'bocciaBall.servidorAunNoTiene'.tr);
      }
      return BallResult(error: message ?? fallback);
    } catch (_) {
      return BallResult(error: 'profileVerification.sinConexionConServidor'.tr);
    }
  }
}
