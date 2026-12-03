import 'dart:convert';

import '../../data/models/my_evaluations.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';

/// Resultado de pedir las evaluaciones del atleta.
class MyEvaluationsResult {
  final MyEvaluations? data;
  final String? error;
  const MyEvaluationsResult({this.data, this.error});
  bool get ok => data != null;
}

/// Evaluaciones terminadas del atleta autenticado (`GET /api/v1/me/evaluations`).
/// Solo lectura: el atleta no crea evaluaciones, solo ve sus resultados.
class MyEvaluationsService {
  MyEvaluationsService._();
  static final MyEvaluationsService instance = MyEvaluationsService._();

  Future<MyEvaluationsResult> fetch() async {
    try {
      final res = await HttpLogger.get(
        Uri.parse('${AppConfig.baseUrl}/v1/me/evaluations'),
        showErrorNotices: false,
      );
      final body = res.body.isEmpty ? null : jsonDecode(res.body);
      if (res.statusCode == 200 && body is Map<String, dynamic>) {
        final data = body['data'];
        if (data is Map<String, dynamic>) {
          return MyEvaluationsResult(data: MyEvaluations.fromJson(data));
        }
        return const MyEvaluationsResult(data: MyEvaluations());
      }
      if (res.statusCode == 404 || res.statusCode == 405) {
        return const MyEvaluationsResult(
            error: 'El servidor aún no tiene esta sección. Intenta más tarde.');
      }
      final message = body is Map ? body['message']?.toString() : null;
      return MyEvaluationsResult(error: message ?? 'No se pudieron cargar tus evaluaciones.');
    } catch (_) {
      return const MyEvaluationsResult(
          error: 'No se pudo conectar con el servidor. Revisa tu conexión.');
    }
  }
}
