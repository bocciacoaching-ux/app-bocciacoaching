import 'dart:convert';

import '../../data/models/effectiveness.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';

/// Efectividad actual del atleta por ejercicio técnico (se guarda en memoria
/// unos minutos para no repetir la consulta en cada popup).
class EffectivenessService {
  EffectivenessService._();
  static final EffectivenessService instance = EffectivenessService._();

  static const _ttl = Duration(minutes: 5);
  final _cache = <String, (DateTime, AthleteEffectiveness)>{};

  String get _base => '${AppConfig.baseUrl}/v1';

  Future<AthleteEffectiveness?> forAthlete(String athleteId, {bool refresh = false}) =>
      _get('a:$athleteId', Uri.parse('$_base/athletes/$athleteId/effectiveness'), refresh);

  Future<AthleteEffectiveness?> forSessionPart(String sessionPartId, {bool refresh = false}) =>
      _get('p:$sessionPartId', Uri.parse('$_base/session-parts/$sessionPartId/effectiveness'), refresh);

  final _profiles = <String, (DateTime, DistanceProfile)>{};

  /// Rendimiento por distancia del atleta (para sortear la blanca donde rinde menos).
  Future<DistanceProfile?> distanceProfile(String athleteId, {bool refresh = false}) async {
    final cached = _profiles[athleteId];
    if (!refresh && cached != null && DateTime.now().difference(cached.$1) < _ttl) return cached.$2;
    try {
      final res = await HttpLogger.get(Uri.parse('$_base/athletes/$athleteId/distance-profile'), showErrorNotices: false);
      if (res.statusCode < 200 || res.statusCode >= 300 || res.body.isEmpty) return null;
      final body = jsonDecode(res.body);
      if (body is! Map || body['success'] == false || body['data'] is! Map<String, dynamic>) return null;
      final data = DistanceProfile.fromJson(body['data'] as Map<String, dynamic>);
      _profiles[athleteId] = (DateTime.now(), data);
      return data;
    } catch (_) {
      return null;
    }
  }

  Future<AthleteEffectiveness?> _get(String key, Uri uri, bool refresh) async {
    final cached = _cache[key];
    if (!refresh && cached != null && DateTime.now().difference(cached.$1) < _ttl) return cached.$2;
    try {
      final res = await HttpLogger.get(uri, showErrorNotices: false);
      if (res.statusCode < 200 || res.statusCode >= 300 || res.body.isEmpty) return null;
      final body = jsonDecode(res.body);
      if (body is! Map || body['success'] == false || body['data'] is! Map<String, dynamic>) return null;
      final data = AthleteEffectiveness.fromJson(body['data'] as Map<String, dynamic>);
      _cache[key] = (DateTime.now(), data);
      return data;
    } catch (_) {
      return null;
    }
  }
}
