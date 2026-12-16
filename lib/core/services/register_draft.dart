import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Registro a medio camino: el correo al que se envió el código. En el
/// teléfono, al salir al correo a copiar el código el navegador puede recargar
/// la app; con esto se vuelve directo a "Verifica tu correo".
class RegisterDraft {
  final String email;
  final String? role;
  final String? inviteToken;
  final DateTime sentAt;

  const RegisterDraft({required this.email, this.role, this.inviteToken, required this.sentAt});

  static const _key = 'register_draft_v1';

  /// Lo que dura vigente (el código vence a los 10 minutos; se deja margen para reenviar).
  static const maxAge = Duration(minutes: 30);

  static RegisterDraft? _cached;
  static bool _loaded = false;

  Map<String, dynamic> toJson() => {
        'email': email,
        if (role != null) 'role': role,
        if (inviteToken != null) 'invite': inviteToken,
        'sentAt': sentAt.toUtc().toIso8601String(),
      };

  static RegisterDraft? fromJson(Map<String, dynamic> j) {
    final email = (j['email'] as String? ?? '').trim();
    final sent = DateTime.tryParse(j['sentAt'] as String? ?? '');
    if (email.isEmpty || sent == null) return null;
    return RegisterDraft(email: email, role: j['role'] as String?, inviteToken: j['invite'] as String?, sentAt: sent);
  }

  bool isFresh([DateTime? now]) => (now ?? DateTime.now()).toUtc().difference(sentAt.toUtc()) < maxAge;

  /// Borrador vigente, o null (si venció lo borra).
  static Future<RegisterDraft?> load() async {
    if (_loaded) return _cached;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      final d = raw == null ? null : fromJson(jsonDecode(raw) as Map<String, dynamic>);
      if (d == null || !d.isFresh()) {
        if (raw != null) await prefs.remove(_key);
        return _cached = null;
      }
      return _cached = d;
    } catch (_) {
      return _cached = null;
    }
  }

  static Future<void> save(RegisterDraft d) async {
    _cached = d;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(d.toJson()));
    } catch (_) {}
  }

  static Future<void> clear() async {
    _cached = null;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (_) {}
  }
}
