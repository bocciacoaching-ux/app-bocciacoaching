import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/auth_service.dart';
import '../models/user_session.dart';
import '../models/geo.dart';

class SessionProvider extends ChangeNotifier {
  static const _kSessionKey = 'user_session';
  static const _kEmailKey = 'user_email';

  /// Clave de la versión anterior, que guardaba la contraseña: ya no se usa y
  /// se borra al iniciar (ver [purgeLegacyPassword]).
  static const _kLegacyPasswordKey = 'user_password';

  /// Rol que el usuario eligio usar (por usuario), para recordarlo entre
  /// sesiones.
  static const _kPreferredRolePrefix = 'preferred_role_';

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  UserSession? _session;
  StreamSubscription<AuthEvent>? _authSubscription;

  /// Los tokens los gestiona [AuthService]; aqui solo se guardan los datos
  /// del usuario. Cuando la sesion se cierra (logout, refresh rechazado o
  /// logout en otra pestana) se borran tambien los datos del usuario.
  SessionProvider() {
    _authSubscription = AuthService.events.listen(_onAuthEvent);
    _current = this;
    purgeLegacyPassword();
  }

  /// La app ya no guarda la contraseña: borra la que dejó la versión anterior.
  Future<void> purgeLegacyPassword() async {
    try {
      await _secureStorage.delete(key: _kLegacyPasswordKey);
    } catch (_) {
      // Sin almacenamiento seguro disponible: no hay nada que borrar.
    }
  }

  /// Instancia en uso (la que se crea en `main`). La usan los guards de
  /// ruta, que no tienen `BuildContext`.
  static SessionProvider? _current;
  static SessionProvider? get current => _current;

  Future<void> _onAuthEvent(AuthEvent event) async {
    switch (event) {
      case AuthEvent.loggedOut:
        await clearSession();
      case AuthEvent.loggedInElsewhere:
        // Otra pestana inicio sesion: recargar el usuario que guardo.
        final prefs = await SharedPreferences.getInstance();
        await prefs.reload();
        await loadSession();
      case AuthEvent.loggedIn:
      case AuthEvent.tokensRefreshed:
        break;
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    if (identical(_current, this)) _current = null;
    super.dispose();
  }

  UserSession? get session => _session;
  bool get isLoggedIn => _session != null;

  /// Carga la sesión guardada en disco. Se llama en `main` antes de
  /// `runApp`, para que cualquier ruta (incluida una URL abierta o recargada
  /// directamente en web, que no pasa por el splash) tenga el usuario.
  Future<void> loadSession() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kSessionKey);
    UserSession? loaded;
    if (raw != null) {
      try {
        loaded =
            UserSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (e) {
        debugPrint('[SessionProvider] sesión guardada inválida: $e');
        await prefs.remove(_kSessionKey);
      }
    }
    if (loaded?.toJson().toString() != _session?.toJson().toString()) {
      _session = loaded;
      notifyListeners();
    }
  }

  /// Guarda la sesión a partir del campo "data" del response de la API.
  Future<void> saveSession(Map<String, dynamic> data) async {
    // Los tokens nunca se guardan junto al usuario.
    final user = Map<String, dynamic>.from(data)..remove('tokens');
    var session = UserSession.fromJson(user);
    final prefs = await SharedPreferences.getInstance();

    // Si el usuario tiene varios roles y la ultima vez eligio otro, se
    // vuelve a abrir con ese (si todavia lo tiene asignado).
    final preferred =
        prefs.getString('$_kPreferredRolePrefix${session.userId}');
    if (preferred != null &&
        preferred != session.rolId &&
        _tokenRoleIds().contains(preferred)) {
      session = session.copyWith(rolId: preferred);
    }

    _session = session;
    await prefs.setString(_kSessionKey, jsonEncode(session.toJson()));
    notifyListeners();
  }

  // ── Roles ───────────────────────────────────────────────────────

  /// Roles con interfaz propia en la app y el orden en que se muestran.
  static const List<String> appRoleIds = [
    AppConstants.roleCoachId,
    AppConstants.roleAthleteId,
    AppConstants.roleEntityId,
    AppConstants.roleBiomedicalId,
  ];

  /// GUID del rol a partir del nombre que viaja en el token (`role`).
  static String? roleIdFromName(String name) =>
      switch (name.trim().toLowerCase()) {
        'admin' => AppConstants.roleAdminId,
        'coach' => AppConstants.roleCoachId,
        'athlete' => AppConstants.roleAthleteId,
        'entity' => AppConstants.roleEntityId,
        'biomedical' => AppConstants.roleBiomedicalId,
        _ => null,
      };

  /// Roles del usuario segun el access token (todos los que tiene
  /// asignados en el backend).
  static Set<String> _tokenRoleIds() => AuthService.instance
      .getRoles()
      .map(roleIdFromName)
      .whereType<String>()
      .toSet();

  /// Roles entre los que el usuario puede cambiar: entrenador y/o
  /// deportista (segun el token) mas el rol activo. Si el token aun se esta
  /// renovando, al menos aparece el rol activo.
  List<String> get availableRoleIds {
    final current = _session;
    if (current == null) return const [];
    final owned = {current.rolId, ..._tokenRoleIds()};
    return [
      ...appRoleIds.where(owned.contains),
      if (!appRoleIds.contains(current.rolId)) current.rolId,
    ];
  }

  /// `true` si el usuario puede alternar entre mas de un rol.
  bool get canSwitchRole => availableRoleIds.length > 1;

  /// Cambia el rol activo (entrenador / deportista). Solo cambia la
  /// interfaz: los permisos los da el backend segun TODOS los roles del
  /// token. Se recuerda para los siguientes inicios de sesion.
  Future<bool> switchRole(String rolId) async {
    final current = _session;
    if (current == null || current.rolId == rolId) return false;
    if (!availableRoleIds.contains(rolId)) return false;
    await updateSession(current.copyWith(rolId: rolId));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_kPreferredRolePrefix${current.userId}', rolId);
    return true;
  }

  /// Reemplaza la sesión actual por una nueva instancia (ya construida)
  /// y la persiste en disco. Útil al actualizar el perfil del usuario.
  Future<void> updateSession(UserSession updated) async {
    _session = updated;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kSessionKey, jsonEncode(updated.toJson()));
    notifyListeners();
  }

  /// Actualiza únicamente los campos indicados de la sesión actual y
  /// persiste el resultado en disco. Si no hay sesión activa no hace nada.
  Future<void> patchSession({
    String? dni,
    String? firstName,
    String? lastName,
    String? email,
    String? address,
    String? country,
    String? image,
    String? category,
    String? seniority,
    bool? status,
    String? updatedAt,
    GeoLocation? location,
  }) async {
    var current = _session;
    if (current == null) return;
    if (location != null) current = current.withLocation(location);
    final updated = current.copyWith(
      dni: dni,
      firstName: firstName,
      lastName: lastName,
      email: email,
      address: address,
      country: country,
      image: image,
      category: category,
      seniority: seniority,
      status: status,
      updatedAt: updatedAt,
    );
    await updateSession(updated);
  }

  /// Aplica un cambio a la sesión actual y la guarda (p. ej. `withPersonal`).
  Future<void> patchWith(UserSession Function(UserSession current) change) async {
    final current = _session;
    if (current == null) return;
    await updateSession(change(current));
  }

  /// Cierra la sesión y elimina los datos persistidos.
  Future<void> clearSession() async {
    _session = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kSessionKey);
    await _secureStorage.delete(key: _kEmailKey);
    await _secureStorage.delete(key: _kLegacyPasswordKey);
    notifyListeners();
  }

  // ── Correo recordado ───────────────────────────────────────────

  /// Recuerda el correo del último inicio de sesión. La contraseña nunca se
  /// guarda: al volver a entrar (o con la huella) se usa la sesión (refresh
  /// token); si venció, se pide iniciar sesión otra vez.
  Future<void> rememberEmail(String email) async {
    await _secureStorage.write(key: _kEmailKey, value: email);
  }
}
