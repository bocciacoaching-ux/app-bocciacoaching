import 'package:get/get.dart';
import 'dart:convert';

import '../../data/models/app_feature.dart';
import '../../data/models/local_currency.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';

/// Resultado de `GET /api/v1/features/me`.
class MyFeatures {
  final FeaturePlan? plan;
  final DateTime? planEndDate;
  final bool planIsTrial;
  final List<AppFeature> features;
  final LocalCurrency? local;
  const MyFeatures({
    this.plan,
    this.planEndDate,
    this.planIsTrial = false,
    this.features = const [],
    this.local,
  });
}

/// Funcionalidades por plan (ver `BocciaCoaching/docs/FEATURES.md`).
class FeatureService {
  final String _base = AppConfig.baseUrl;

  /// `null` si no se pudo consultar (sin red, servidor dormido...).
  Future<MyFeatures?> getMine() async {
    try {
      final response = await HttpLogger.get(
        Uri.parse('$_base/v1/features/me'),
        showErrorNotices: false,
      );
      if (response.statusCode != 200) return null;
      final json = jsonDecode(response.body);
      final data = json is Map ? json['data'] : null;
      if (data is! Map) return null;
      final plan = data['plan'];
      final end = data['planEndDate']?.toString();
      return MyFeatures(
        plan: plan is Map
            ? FeaturePlan.fromJson(Map<String, dynamic>.from(plan))
            : null,
        // La API devuelve UTC; si no trae zona se asume UTC.
        planEndDate: end == null || end.isEmpty
            ? null
            : DateTime.tryParse(
                    RegExp(r'(Z|[+-]\d{2}:?\d{2})$').hasMatch(end) ? end : '${end}Z')
                ?.toLocal(),
        planIsTrial: data['planIsTrial'] == true,
        local: LocalCurrency.fromJson(data['localCurrency']),
        features: (data['features'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => AppFeature.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
    } catch (_) {
      return null;
    }
  }

  /// Solicitud de cambio de plan: crea un ticket de soporte (categoria
  /// Suscripcion) que el equipo atiende desde el back office.
  /// Devuelve el mensaje de error o `null` si se creo.
  Future<String?> requestPlanChange({
    required String featureName,
    String? currentPlan,
    String? targetPlan,
  }) async {
    final target = targetPlan ?? 'un plan superior';
    try {
      final response = await HttpLogger.post(
        Uri.parse('$_base/v1/tickets'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({
          'subject': 'Cambio de plan a $target',
          'description': 'Quiero cambiar de plan para usar "$featureName".\n'
              'Plan actual: ${currentPlan ?? 'sin plan'}.\n'
              'Plan solicitado: $target.',
          'category': 'Suscripcion',
          'priority': 'Media',
        }),
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return null;
      }
      final json = jsonDecode(response.body);
      return (json is Map ? json['message']?.toString() : null) ??
          'dataShare.noPudoEnviarSolicitud'.tr;
    } catch (_) {
      return 'feature.sinConexionIntentaloNuevo'.tr;
    }
  }
}
