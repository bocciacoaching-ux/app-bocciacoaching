import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../constants/app_config.dart';
import '../network/app_messenger.dart';
import '../network/http_logger.dart';
import 'auth_service.dart';

/// Resultado de una llamada a las invitaciones.
class InviteCall<T> {
  final T? data;
  final String? error;
  final String? message;
  const InviteCall({this.data, this.error, this.message});
  bool get ok => error == null;
}

/// Resultado de invitar o reenviar.
class TeamInvitationResult {
  /// `sent` (ya tiene cuenta) o `pending-account` (se le envió el correo para crearla).
  final String status;
  final bool hasAccount;
  final String email;
  final String? athleteName;
  final String invitationId;
  final bool emailSent;

  const TeamInvitationResult({
    required this.status,
    required this.hasAccount,
    required this.email,
    this.athleteName,
    required this.invitationId,
    required this.emailSent,
  });

  factory TeamInvitationResult.fromJson(Map<String, dynamic> j) => TeamInvitationResult(
        status: j['status']?.toString() ?? 'sent',
        hasAccount: j['hasAccount'] == true,
        email: j['email']?.toString() ?? '',
        athleteName: j['athleteName']?.toString(),
        invitationId: j['invitationId']?.toString() ?? '',
        emailSent: j['emailSent'] == true,
      );
}

/// Invitación del equipo sin responder.
class PendingTeamInvitation {
  final String invitationId;
  final String email;
  final String? name;

  /// true = ya tiene cuenta y la invitación está en sus notificaciones.
  final bool hasAccount;
  final DateTime sentAt;
  final DateTime? expiresAt;
  final bool expired;
  final int sentCount;

  const PendingTeamInvitation({
    required this.invitationId,
    required this.email,
    this.name,
    required this.hasAccount,
    required this.sentAt,
    this.expiresAt,
    required this.expired,
    required this.sentCount,
  });

  String get displayName => (name ?? '').trim().isNotEmpty ? name!.trim() : email;

  factory PendingTeamInvitation.fromJson(Map<String, dynamic> j) => PendingTeamInvitation(
        invitationId: j['invitationId']?.toString() ?? '',
        email: j['email']?.toString() ?? '',
        name: j['name']?.toString(),
        hasAccount: j['hasAccount'] == true,
        sentAt: DateTime.tryParse(j['sentAt']?.toString() ?? '')?.toLocal() ?? DateTime.now(),
        expiresAt: DateTime.tryParse(j['expiresAt']?.toString() ?? '')?.toLocal(),
        expired: j['expired'] == true,
        sentCount: (j['sentCount'] as num?)?.toInt() ?? 1,
      );
}

/// Datos del enlace del correo de invitación (sin sesión).
class TeamInviteInfo {
  final String email;
  final String? name;
  final String teamName;
  final String coachName;

  /// `pending`, `claimed`, `cancelled` o `expired`.
  final String status;

  const TeamInviteInfo({
    required this.email,
    this.name,
    required this.teamName,
    required this.coachName,
    required this.status,
  });

  bool get isPending => status == 'pending';

  factory TeamInviteInfo.fromJson(Map<String, dynamic> j) => TeamInviteInfo(
        email: j['email']?.toString() ?? '',
        name: j['name']?.toString(),
        teamName: j['teamName']?.toString() ?? 'un equipo',
        coachName: j['coachName']?.toString() ?? 'Tu entrenador',
        status: j['status']?.toString() ?? 'pending',
      );
}

/// Invitaciones a un equipo por correo (`/api/v1/teams/{teamId}/invitations`).
/// Si el deportista no tiene cuenta, le llega un correo para crearla; al registrarse con ese
/// correo (o con el enlace del correo) la invitación aparece en sus notificaciones.
class TeamInvitationService {
  TeamInvitationService._();
  static final TeamInvitationService instance = TeamInvitationService._();

  static const _json = {'Content-Type': 'application/json'};
  String _team(String teamId) => '${AppConfig.baseUrl}/v1/teams/$teamId/invitations';
  String get _links => '${AppConfig.baseUrl}/v1/team-invitations';

  // ── Enlace del correo (web: ?invite=CÓDIGO) ─────────────────────────

  /// Código de invitación con que se abrió la app web. Se usa en el registro y,
  /// si ya hay sesión, se reclama para que la invitación llegue a sus notificaciones.
  static String? launchToken;
  static bool _listening = false;

  /// Lee `?invite=` del enlace con que se abrió la app (solo web) y, al iniciar sesión,
  /// pasa esa invitación a las notificaciones de la cuenta.
  static void readLaunchToken() {
    if (kIsWeb && launchToken == null) {
      final t = Uri.base.queryParameters['invite'];
      if (t != null && t.length >= 16 && t.length <= 64) launchToken = t;
    }
    if (_listening || launchToken == null) return;
    _listening = true;
    AuthService.events.listen((e) {
      if (e == AuthEvent.loggedIn) claimLaunchToken();
    });
  }

  /// Reclama el código del enlace para la cuenta con sesión. Muestra un aviso si llegó una invitación.
  static void claimLaunchToken() => unawaited(_claimLaunchToken());

  static Future<void> _claimLaunchToken() async {
    final token = launchToken;
    if (token == null || !AuthService.instance.isAuthenticated()) return;
    final r = await instance.claim(token);
    launchToken = null;
    if (r.ok && (r.data ?? 0) > 0) {
      AppMessenger.show(r.message ?? 'Tienes una invitación a un equipo en tus notificaciones.');
    }
  }

  // ── Entrenador ───────────────────────────────────────────────────────

  Future<InviteCall<TeamInvitationResult>> invite({
    required String teamId,
    required String email,
    String? name,
    String? message,
  }) =>
      _call(
        () => HttpLogger.post(Uri.parse(_team(teamId)),
            headers: _json,
            showErrorNotices: false,
            body: jsonEncode({
              'email': email.trim(),
              if ((name ?? '').trim().isNotEmpty) 'name': name!.trim(),
              if ((message ?? '').trim().isNotEmpty) 'message': message!.trim(),
            })),
        (d) => TeamInvitationResult.fromJson(d as Map<String, dynamic>),
        'No se pudo enviar la invitación.',
      );

  Future<InviteCall<List<PendingTeamInvitation>>> pending(String teamId) => _call(
        () => HttpLogger.get(Uri.parse(_team(teamId)), showErrorNotices: false),
        (d) => (d as List).whereType<Map<String, dynamic>>().map(PendingTeamInvitation.fromJson).toList(),
        'No se pudieron cargar las invitaciones pendientes.',
      );

  Future<InviteCall<TeamInvitationResult>> resend(String teamId, String invitationId) => _call(
        () => HttpLogger.post(Uri.parse('${_team(teamId)}/$invitationId/resend'), headers: _json, showErrorNotices: false),
        (d) => TeamInvitationResult.fromJson(d as Map<String, dynamic>),
        'No se pudo reenviar la invitación.',
      );

  Future<InviteCall<bool>> cancel(String teamId, String invitationId) => _call(
        () => HttpLogger.delete(Uri.parse('${_team(teamId)}/$invitationId'), showErrorNotices: false),
        (_) => true,
        'No se pudo cancelar la invitación.',
      );

  // ── Deportista ───────────────────────────────────────────────────────

  Future<InviteCall<TeamInviteInfo>> info(String token) => _call(
        () => HttpLogger.get(Uri.parse('$_links/${Uri.encodeComponent(token)}'), showErrorNotices: false),
        (d) => TeamInviteInfo.fromJson(d as Map<String, dynamic>),
        'La invitación no existe.',
      );

  Future<InviteCall<int>> claim(String token) => _call(
        () => HttpLogger.post(Uri.parse('$_links/${Uri.encodeComponent(token)}/claim'),
            headers: _json, showErrorNotices: false),
        (d) => (d as num?)?.toInt() ?? 0,
        'No se pudo recuperar la invitación.',
      );

  Future<InviteCall<T>> _call<T>(
    Future<http.Response> Function() request,
    T Function(Object? data) parse,
    String fallback,
  ) async {
    try {
      final res = await request();
      final body = res.body.isEmpty ? null : jsonDecode(res.body);
      final message = body is Map ? body['message']?.toString() : null;
      if (res.statusCode >= 200 && res.statusCode < 300 && (body is! Map || body['success'] != false)) {
        return InviteCall(data: parse(body is Map ? body['data'] : null), message: message);
      }
      if ((res.statusCode == 404 && message == null) || res.statusCode == 405) {
        return const InviteCall(error: 'El servidor aún no tiene las invitaciones por correo. Despliega la API.');
      }
      // Errores de validación del modelo (400): { errors: { Email: ["..."] } }
      if (res.statusCode == 400 && body is Map && body['errors'] is Map) {
        final first = (body['errors'] as Map).values.expand((v) => v is List ? v : [v]).whereType<String>().firstOrNull;
        if (first != null) return InviteCall(error: first);
      }
      return InviteCall(error: message ?? fallback);
    } catch (_) {
      return const InviteCall(error: 'Sin conexión con el servidor. Revisa tu internet.');
    }
  }
}
