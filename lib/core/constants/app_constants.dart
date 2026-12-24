/// Constantes globales de la aplicación.
abstract final class AppConstants {
  // ── API ──────────────────────────────────────────────────────────
  static const String baseUrl = 'https://bocciacoachingapi.onrender.com/api';

  // ── Almacenamiento ───────────────────────────────────────────────
  static const String tokenKey = 'auth_token';
  static const String userKey = 'user_data';

  // ── Timeouts ─────────────────────────────────────────────────────
  static const Duration connectTimeout = Duration(seconds: 30);
  static const Duration receiveTimeout = Duration(seconds: 30);

  // ── App Info ─────────────────────────────────────────────────────
  static const String appName = 'Boccia Coaching App';
  static const String appVersion = '1.0.0';

  /// Manual de usuario en PDF (se genera con tool/help/manual_pdf.py y se publica
  /// con la app web, en web/manual/).
  static const String userManualUrl =
      'https://bocciacoaching.com/manual/manual-boccia-coaching.pdf';

  // ── Roles (uuid) ─────────────────────────────────────────────────
  // NOTA: El backend usa GUIDs para los roles. Sustituye estos valores por
  // los identificadores reales devueltos por `/api/Rol/GetAll`.
  static const String roleAdminId = '00000000-0000-0000-0000-000000000001';
  static const String roleCoachId = '00000000-0000-0000-0000-000000000002';
  static const String roleAthleteId = '00000000-0000-0000-0000-000000000003';
  /// Administrador de una entidad (federación, liga, club).
  static const String roleEntityId = '00000000-0000-0000-0000-000000000006';
  /// Profesional del equipo biomédico de una entidad.
  static const String roleBiomedicalId = '00000000-0000-0000-0000-000000000007';
}
