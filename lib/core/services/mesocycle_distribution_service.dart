import 'package:get/get.dart';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../data/models/mesocycle.dart';
import '../../data/models/microcycle.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';

/// Distribución del entrenamiento de un tipo de mesociclo.
class MesocycleDistributionConfig {
  final MesocycleType type;
  final String label;

  /// `true` si el entrenador la definió; `false` = valores sugeridos (no se aplican).
  final bool isCustom;
  final TrainingDistribution distribution;

  const MesocycleDistributionConfig({
    required this.type,
    required this.label,
    required this.isCustom,
    required this.distribution,
  });

  factory MesocycleDistributionConfig.fromJson(Map<String, dynamic> j) {
    final name = j['mesocycleType']?.toString() ?? '';
    final type = MesocycleType.values.firstWhere(
      (t) => t.name.toLowerCase() == name.toLowerCase(),
      orElse: () => MesocycleType.desarrollador,
    );
    final dist = j['distribution'];
    return MesocycleDistributionConfig(
      type: type,
      label: j['label']?.toString() ?? type.label,
      isCustom: j['isCustom'] == true,
      distribution: dist is Map<String, dynamic>
          ? TrainingDistribution.fromJson(dist)
          : const TrainingDistribution(),
    );
  }
}

/// Resultado de una operación con mensaje de error legible.
class MesoDistributionResult<T> {
  final T? data;
  final String? error;
  final String? message;
  const MesoDistributionResult.ok(this.data, {this.message}) : error = null;
  const MesoDistributionResult.fail(this.error)
      : data = null,
        message = null;
  bool get ok => error == null;
}

/// Porcentajes de entrenamiento por tipo de mesociclo del entrenador
/// (`/api/v1/me/mesocycle-distributions`).
class MesocycleDistributionService {
  MesocycleDistributionService._();
  static final MesocycleDistributionService instance = MesocycleDistributionService._();

  String get _base => '${AppConfig.baseUrl}/v1/me/mesocycle-distributions';
  static const _json = {'Content-Type': 'application/json'};

  /// Los 6 tipos con su distribución (definida o sugerida).
  Future<MesoDistributionResult<List<MesocycleDistributionConfig>>> getAll() =>
      _listCall(() => HttpLogger.get(Uri.parse(_base), showErrorNotices: false));

  /// Solo las distribuciones definidas por el entrenador (las que se aplican).
  /// Si la API no responde devuelve un mapa vacío.
  Future<Map<MesocycleType, TrainingDistribution>> customMap() async {
    final result = await getAll();
    return {
      for (final c in result.data ?? const <MesocycleDistributionConfig>[])
        if (c.isCustom) c.type: c.distribution,
    };
  }

  Future<MesoDistributionResult<List<MesocycleDistributionConfig>>> save(
    Map<MesocycleType, TrainingDistribution> items, {
    List<String> applyToMacrocycleIds = const [],
  }) =>
      _listCall(() => HttpLogger.put(
            Uri.parse(_base),
            headers: _json,
            showErrorNotices: false,
            body: jsonEncode({
              'items': [
                for (final e in items.entries)
                  {'mesocycleType': e.key.name, 'distribution': e.value.toJson()},
              ],
              if (applyToMacrocycleIds.isNotEmpty) 'applyToMacrocycleIds': applyToMacrocycleIds,
            }),
          ));

  /// Vuelve a los valores sugeridos ([type] null = todos).
  Future<MesoDistributionResult<List<MesocycleDistributionConfig>>> reset([MesocycleType? type]) =>
      _listCall(() => HttpLogger.delete(
            Uri.parse('$_base/${type?.name ?? 'all'}'),
            showErrorNotices: false,
          ));

  /// Aplica la distribución por tipo de mesociclo a todas las semanas de un macrociclo.
  Future<MesoDistributionResult<int>> applyTo(String macrocycleId) async {
    try {
      final res = await HttpLogger.post(Uri.parse('$_base/apply/$macrocycleId'),
          showErrorNotices: false);
      final body = _decode(res.body);
      if (res.statusCode == 200 && body['success'] == true) {
        final data = body['data'];
        return MesoDistributionResult.ok(
          data is Map ? (data['weeksUpdated'] as num?)?.toInt() ?? 0 : 0,
          message: body['message']?.toString(),
        );
      }
      return MesoDistributionResult.fail(_error(body, 'mesocycleDistribution.noPudoAplicarDistribucion'.tr));
    } catch (e) {
      return MesoDistributionResult.fail('mesocycleDistribution.noPudoConectarCon'.tr);
    }
  }

  Future<MesoDistributionResult<List<MesocycleDistributionConfig>>> _listCall(
      Future<dynamic> Function() call) async {
    try {
      final res = await call();
      final body = _decode(res.body as String);
      if (res.statusCode == 200 && body['success'] == true && body['data'] is List) {
        return MesoDistributionResult.ok(
          (body['data'] as List)
              .whereType<Map<String, dynamic>>()
              .map(MesocycleDistributionConfig.fromJson)
              .toList(),
          message: body['message']?.toString(),
        );
      }
      return MesoDistributionResult.fail(_error(body, 'supportTicket.noPudoCompletarOperacion2'.tr));
    } catch (e) {
      debugPrint('[MesoDistribution] $e');
      return MesoDistributionResult.fail(
          'teamHome.noPudoConectarCon'.tr);
    }
  }

  static Map<String, dynamic> _decode(String body) {
    if (body.isEmpty) return const {};
    try {
      final json = jsonDecode(body);
      return json is Map<String, dynamic> ? json : const {};
    } catch (_) {
      return const {};
    }
  }

  static String _error(Map<String, dynamic> body, String fallback) {
    final errors = body['errors'];
    if (errors is Map && errors.isNotEmpty) {
      final first = errors.values.first;
      if (first is List && first.isNotEmpty) return first.first.toString();
    }
    final msg = body['message']?.toString();
    return (msg == null || msg.isEmpty) ? fallback : msg;
  }
}
