import 'dart:convert';

import '../constants/app_config.dart';
import '../network/http_logger.dart';

/// Nombres vigentes de los microciclos base y de los mesociclos.
///
/// El administrador puede cambiarlos en el back office
/// (`/api/v1/admin/planning-names`); la app los consulta en
/// `GET /api/v1/planning-names` y los enums `MicrocycleType` y
/// `MesocycleType` los usan en su `label`. Sin conexión se usan los nombres
/// originales.
class PlanningNamesService {
  PlanningNamesService._();
  static final PlanningNamesService instance = PlanningNamesService._();

  static const _ttl = Duration(minutes: 10);

  final Map<String, String> _micro = {};
  final Map<String, String> _meso = {};
  final Map<String, String> _microDescription = {};
  final Map<String, String> _mesoDescription = {};
  DateTime? _loadedAt;
  Future<void>? _loading;

  /// Nombre personalizado del tipo de microciclo [key] (null = el original).
  String? micro(String key) => _micro[key];

  /// Nombre personalizado del tipo de mesociclo [key] (null = el original).
  String? meso(String key) => _meso[key];

  String? microDescription(String key) => _microDescription[key];
  String? mesoDescription(String key) => _mesoDescription[key];

  /// Carga los nombres (como mucho una vez cada 10 minutos, salvo [force]).
  Future<void> load({bool force = false}) {
    if (!force && _loadedAt != null && DateTime.now().difference(_loadedAt!) < _ttl) {
      return Future.value();
    }
    return _loading ??= _fetch().whenComplete(() => _loading = null);
  }

  Future<void> _fetch() async {
    try {
      final res = await HttpLogger.get(Uri.parse('${AppConfig.baseUrl}/v1/planning-names'), showErrorNotices: false);
      if (res.statusCode < 200 || res.statusCode >= 300 || res.body.isEmpty) return;
      final body = jsonDecode(res.body);
      final data = body is Map ? body['data'] : null;
      if (data is! Map) return;

      void fill(Object? list, Map<String, String> names, Map<String, String> descriptions) {
        names.clear();
        descriptions.clear();
        if (list is! List) return;
        for (final item in list.whereType<Map>()) {
          final key = item['key']?.toString() ?? '';
          if (key.isEmpty) continue;
          final name = item['name']?.toString() ?? '';
          final defaultName = item['defaultName']?.toString() ?? '';
          if (name.isNotEmpty && name != defaultName) names[key] = name;
          final description = item['description']?.toString() ?? '';
          if (description.isNotEmpty) descriptions[key] = description;
        }
      }

      fill(data['microcycles'], _micro, _microDescription);
      fill(data['mesocycles'], _meso, _mesoDescription);
      _loadedAt = DateTime.now();
    } catch (_) {
      // Sin conexión: se quedan los nombres que ya había (o los originales).
    }
  }
}
