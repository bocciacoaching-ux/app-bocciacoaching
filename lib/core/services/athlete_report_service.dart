import 'dart:convert';
import 'dart:typed_data';

import '../constants/app_config.dart';
import '../network/http_logger.dart';

/// Descarga el informe PDF del atleta (`/api/v1/athletes/{id}/report.pdf`).
/// El servidor lo arma con la plantilla estándar definida en el back office.
/// Lo pueden pedir el propio atleta, sus entrenadores actuales y su entidad.
class AthleteReportService {
  AthleteReportService._();
  static final AthleteReportService instance = AthleteReportService._();

  /// Devuelve los bytes del PDF, o un mensaje de error.
  Future<(Uint8List?, String?)> download(String athleteId, {DateTime? from, DateTime? to}) async {
    try {
      final query = <String, String>{
        if (from != null) 'from': from.toIso8601String(),
        if (to != null) 'to': to.toIso8601String(),
      };
      final uri = Uri.parse('${AppConfig.baseUrl}/v1/athletes/$athleteId/report.pdf')
          .replace(queryParameters: query.isEmpty ? null : query);
      final response = await HttpLogger.get(uri);
      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        return (response.bodyBytes, null);
      }
      String message = 'No se pudo generar el informe. Intenta de nuevo.';
      try {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
        if (decoded['message'] is String && (decoded['message'] as String).isNotEmpty) {
          message = decoded['message'] as String;
        }
      } catch (_) {}
      return (null, message);
    } catch (_) {
      return (null, 'Sin conexión: el informe se genera en el servidor. Inténtalo cuando vuelva la señal.');
    }
  }
}
