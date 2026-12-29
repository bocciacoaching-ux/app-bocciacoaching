import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import '../../core/i18n/i18n_dates.dart';

import '../../core/network/http_logger.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/feature_service.dart';
import '../models/app_feature.dart';
import '../models/local_currency.dart';

/// Funcionalidades habilitadas segun el plan del usuario.
///
/// - Se cargan al iniciar sesion y al abrir la app con sesion.
/// - Si no se pudieron cargar (sin red), NO se bloquea nada: el backend
///   igual valida con `[RequireFeature]` y responde 403 + `X-Feature-Locked`,
///   que marca la funcionalidad como bloqueada aqui.
class FeatureProvider extends ChangeNotifier {
  FeatureProvider({FeatureService? service})
      : _service = service ?? FeatureService() {
    _current = this;
    _authSubscription = AuthService.events.listen((event) {
      switch (event) {
        case AuthEvent.loggedIn:
        case AuthEvent.loggedInElsewhere:
          unawaited(load());
        case AuthEvent.loggedOut:
          clear();
        case AuthEvent.tokensRefreshed:
          // Cada ~15 min: aprovecha para traer un plan recien asignado.
          unawaited(load(maxAge: const Duration(minutes: 2)));
      }
    });
    HttpLogger.onFeatureLocked = markLocked;
    // Al volver a la app (otra pestana, segundo plano) se revisa si el
    // administrador cambio el plan.
    try {
      _lifecycle = AppLifecycleListener(
        onResume: () => unawaited(load(maxAge: const Duration(seconds: 30))),
      );
    } catch (_) {
      // Sin binding (pruebas unitarias): no hay ciclo de vida que escuchar.
    }
  }

  AppLifecycleListener? _lifecycle;
  DateTime? _loadedAt;

  static FeatureProvider? _current;

  /// Instancia en uso (la usan los guards de ruta, sin `BuildContext`).
  static FeatureProvider? get current => _current;

  final FeatureService _service;
  StreamSubscription<AuthEvent>? _authSubscription;
  final Map<String, AppFeature> _features = {};
  FeaturePlan? _plan;
  LocalCurrency? _local;
  DateTime? _planEndDate;
  bool _planIsTrial = false;
  bool _loaded = false;
  Future<void>? _loading;

  bool get loaded => _loaded;
  FeaturePlan? get plan => _plan;

  /// Moneda del país del usuario, como referencia de los precios en dólares.
  LocalCurrency? get local => _local;

  /// Vencimiento del plan (hora local). `null` = sin vencimiento.
  DateTime? get planEndDate => _planEndDate;
  bool get planIsTrial => _planIsTrial;

  /// "Prueba · vence el 31/01/2027", "Válido hasta 31/01/2027", "Sin vencimiento".
  String get planValidityLabel {
    final end = _planEndDate;
    if (end == null) return _plan?.monthlyPrice == 0 ? 'nav.planGratuito'.tr : 'nav.sinVencimiento'.tr;
    final date = fechaCorta(end);
    return _planIsTrial
        ? 'nav.pruebaVence'.trParams({'fecha': date})
        : 'nav.validoHasta'.trParams({'fecha': date});
  }

  AppFeature? feature(String key) => _features[key];

  /// `true` si se puede usar. Mientras no se haya cargado, o si la clave no
  /// existe para el usuario, se permite (el servidor tiene la ultima
  /// palabra).
  bool isEnabled(String key) => _features[key]?.enabled ?? true;

  bool isLocked(String key) => !isEnabled(key);

  /// Apagada para toda la app (back office → Funciones por rol): no se
  /// muestra en ningún lado, ni con candado.
  bool isHidden(String key) => _features[key]?.hidden ?? false;

  /// Consulta `GET /v1/features/me`. Varias llamadas a la vez comparten la
  /// misma peticion. Con [maxAge] no consulta si los datos son mas recientes.
  Future<void> load({Duration? maxAge}) {
    if (!AuthService.instance.isAuthenticated()) return Future.value();
    final loadedAt = _loadedAt;
    if (maxAge != null &&
        loadedAt != null &&
        DateTime.now().difference(loadedAt) < maxAge) {
      return Future.value();
    }
    return _loading ??= _doLoad().whenComplete(() => _loading = null);
  }

  /// Funcionalidades del rol (Coach / Athlete), en el orden del catalogo.
  List<AppFeature> featuresForRole(String role) => _features.values
      .where((f) => !f.hidden && f.role.toLowerCase() == role.toLowerCase())
      .toList();

  Future<void> _doLoad() async {
    final result = await _service.getMine();
    if (result == null) return;
    _features
      ..clear()
      ..addEntries(result.features.map((f) => MapEntry(f.key, f)));
    _plan = result.plan;
    _local = result.local;
    _planEndDate = result.planEndDate;
    _planIsTrial = result.planIsTrial;
    _loaded = true;
    _loadedAt = DateTime.now();
    notifyListeners();
  }

  /// El backend rechazo una accion por plan (403 + `X-Feature-Locked`).
  void markLocked(String key) {
    final current = _features[key];
    if (current != null && !current.enabled) return;
    if (current != null) _features[key] = current.locked();
    notifyListeners();
    // Recarga para traer los planes que la incluyen.
    unawaited(load());
  }

  void clear() {
    _features.clear();
    _plan = null;
    _local = null;
    _planEndDate = null;
    _planIsTrial = false;
    _loaded = false;
    _loadedAt = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _lifecycle?.dispose();
    if (identical(_current, this)) _current = null;
    if (HttpLogger.onFeatureLocked == markLocked) {
      HttpLogger.onFeatureLocked = null;
    }
    super.dispose();
  }
}
