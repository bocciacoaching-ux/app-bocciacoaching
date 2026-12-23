import 'package:get/get.dart';
import 'dart:convert';

import '../../data/models/training_indicators.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';

class TrainingIndicatorsResult {
  final TrainingIndicators? data;
  final String? error;
  const TrainingIndicatorsResult({this.data, this.error});
  bool get ok => error == null;
}

/// Indicadores de entrenamiento por componente técnico.
class TrainingIndicatorsService {
  TrainingIndicatorsService._();
  static final TrainingIndicatorsService instance = TrainingIndicatorsService._();

  static String _d(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<TrainingIndicatorsResult> fetch({
    String? teamId,
    String? athleteId,
    required DateTime from,
    required DateTime to,
  }) async {
    try {
      final uri = Uri.parse('${AppConfig.baseUrl}/v1/statistics/training').replace(queryParameters: {
        if (teamId != null) 'teamId': teamId,
        if (athleteId != null) 'athleteId': athleteId,
        'from': _d(from),
        'to': _d(to),
      });
      final res = await HttpLogger.get(uri, showErrorNotices: false);
      final body = res.body.isEmpty ? null : jsonDecode(res.body);
      if (res.statusCode >= 200 && res.statusCode < 300 && body is Map && body['success'] != false) {
        return TrainingIndicatorsResult(data: TrainingIndicators.fromJson(body['data'] as Map<String, dynamic>));
      }
      final msg = body is Map ? body['message']?.toString() : null;
      if (res.statusCode == 404 && msg == null) {
        return TrainingIndicatorsResult(error: 'trainingIndicators.servidorAunNoTiene'.tr);
      }
      return TrainingIndicatorsResult(error: msg ?? 'trainingIndicators.noPudieronCargarIndicadores'.tr);
    } catch (_) {
      return TrainingIndicatorsResult(error: 'profileVerification.sinConexionConServidor'.tr);
    }
  }
}
