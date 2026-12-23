import 'package:get/get.dart';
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

  /// `athlete` o `coach`.
  final String role;
  bool get asCoach => role == 'coach';

  const PendingTeamInvitation({
    required this.invitationId,
    required this.email,
    this.name,
    required this.hasAccount,
    required this.sentAt,
    this.expiresAt,
    required this.expired,
    required this.sentCount,
    this.role = 'athlete',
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
        role: j['role']?.toString() ?? 'athlete',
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

  /// `athlete` o `coach` (crear la cuenta como entrenador).
  final String role;
  bool get asCoach => role == 'coach';

  const TeamInviteInfo({
    required this.email,
    this.name,
    required this.teamName,
    required this.coachName,
    required this.status,
    this.role = 'athlete',
  });

  bool get isPending => status == 'pending';

  factory TeamInviteInfo.fromJson(Map<String, dynamic> j) => TeamInviteInfo(
        email: j['email']?.toString() ?? '',
        name: j['name']?.toString(),
        teamName: j['teamName']?.toString() ?? 'teamInvitation.equipo'.tr,
        coachName: j['coachName']?.toString() ?? 'teamInvitation.tuEntrenador'.tr,
        status: j['status']?.toString() ?? 'pending',
        role: j['role']?.toString() ?? 'athlete',
      );
}

/// Entrenador de un equipo.
class TeamCoach {
  final String userId;
  final String name;
  final String? email;
  final String? image;

  /// Responsable del equipo (lo creó): invita y quita entrenadores.
  final bool isOwner;
  final DateTime? since;

  const TeamCoach({required this.userId, required this.name, this.email, this.image, this.isOwner = false, this.since});

  factory TeamCoach.fromJson(Map<String, dynamic> j) => TeamCoach(
        userId: j['userId']?.toString() ?? '',
        name: j['name']?.toString() ?? 'nav.entrenador'.tr,
        email: j['email']?.toString(),
        image: j['image']?.toString(),
        isOwner: j['isOwner'] == true,
        since: DateTime.tryParse(j['since']?.toString() ?? '')?.toLocal(),
      );
}

/// Entrenadores de un equipo y si quien consulta es el responsable.
class TeamCoaches {
  final String teamId;
  final String teamName;
  final int athleteCount;
  final bool canManage;
  final List<TeamCoach> coaches;

  const TeamCoaches({
    required this.teamId,
    required this.teamName,
    this.athleteCount = 0,
    this.canManage = false,
    this.coaches = const [],
  });

  factory TeamCoaches.fromJson(Map<String, dynamic> j) => TeamCoaches(
        teamId: j['teamId']?.toString() ?? '',
        teamName: j['teamName']?.toString() ?? 'Equipo',
        athleteCount: (j['athleteCount'] as num?)?.toInt() ?? 0,
        canManage: j['canManage'] == true,
        coaches: [
          for (final c in (j['coaches'] as List? ?? const []).whereType<Map>())
            TeamCoach.fromJson(Map<String, dynamic>.from(c)),
        ],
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
      AppMessenger.show(r.message ?? 'teamInvitation.tienesInvitacionEquipoTus'.tr);
    }
  }

  // ── Entrenador ───────────────────────────────────────────────────────

  Future<InviteCall<TeamInvitationResult>> invite({
    required String teamId,
    required String email,
    String? name,
    String? message,
    bool asCoach = false,
  }) =>
      _call(
        () => HttpLogger.post(Uri.parse(_team(teamId)),
            headers: _json,
            showErrorNotices: false,
            body: jsonEncode({
              'email': email.trim(),
              if ((name ?? '').trim().isNotEmpty) 'name': name!.trim(),
              if ((message ?? '').trim().isNotEmpty) 'message': message!.trim(),
              'role': asCoach ? 'coach' : 'athlete',
            })),
        (d) => TeamInvitationResult.fromJson(d as Map<String, dynamic>),
        'athleteAddDialogs.noPudoEnviarInvitacion'.tr,
      );

  Future<InviteCall<List<PendingTeamInvitation>>> pending(String teamId) => _call(
        () => HttpLogger.get(Uri.parse(_team(teamId)), showErrorNotices: false),
        (d) => (d as List).whereType<Map<String, dynamic>>().map(PendingTeamInvitation.fromJson).toList(),
        'teamInvitation.noPudieronCargarInvitaciones'.tr,
      );

  Future<InviteCall<TeamInvitationResult>> resend(String teamId, String invitationId) => _call(
        () => HttpLogger.post(Uri.parse('${_team(teamId)}/$invitationId/resend'), headers: _json, showErrorNotices: false),
        (d) => TeamInvitationResult.fromJson(d as Map<String, dynamic>),
        'teamInvitation.noPudoReenviarInvitacion'.tr,
      );

  Future<InviteCall<bool>> cancel(String teamId, String invitationId) => _call(
        () => HttpLogger.delete(Uri.parse('${_team(teamId)}/$invitationId'), showErrorNotices: false),
        (_) => true,
        'teamInvitation.noPudoCancelarInvitacion'.tr,
      );

  // ── Deportista ───────────────────────────────────────────────────────

  Future<InviteCall<TeamInviteInfo>> info(String token) => _call(
        () => HttpLogger.get(Uri.parse('$_links/${Uri.encodeComponent(token)}'), showErrorNotices: false),
        (d) => TeamInviteInfo.fromJson(d as Map<String, dynamic>),
        'teamInvitation.invitacionNoExiste'.tr,
      );

  Future<InviteCall<int>> claim(String token) => _call(
        () => HttpLogger.post(Uri.parse('$_links/${Uri.encodeComponent(token)}/claim'),
            headers: _json, showErrorNotices: false),
        (d) => (d as num?)?.toInt() ?? 0,
        'teamInvitation.noPudoRecuperarInvitacion'.tr,
      );

  // ── Entrenadores del equipo ─────────────────────────────────────────

  /// Responsable y entrenadores del equipo (`GET /v1/teams/{id}/coaches`).
  Future<InviteCall<TeamCoaches>> coaches(String teamId) => _call(
        () => HttpLogger.get(Uri.parse('${AppConfig.baseUrl}/v1/teams/$teamId/coaches'), showErrorNotices: false),
        (d) => TeamCoaches.fromJson(d as Map<String, dynamic>),
        'teamInvitation.noPudieronCargarEntrenadores'.tr,
      );

  /// El responsable quita a un entrenador; con el propio id, el entrenador sale del equipo.
  Future<InviteCall<bool>> removeCoach(String teamId, String coachId) => _call(
        () => HttpLogger.delete(Uri.parse('${AppConfig.baseUrl}/v1/teams/$teamId/coaches/$coachId'),
            showErrorNotices: false),
        (_) => true,
        'teamInvitation.noPudoQuitarEntrenador'.tr,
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
        return InviteCall(error: 'teamInvitation.servidorAunNoTiene'.tr);
      }
      // Errores de validación del modelo (400): { errors: { Email: ["..."] } }
      if (res.statusCode == 400 && body is Map && body['errors'] is Map) {
        final first = (body['errors'] as Map).values.expand((v) => v is List ? v : [v]).whereType<String>().firstOrNull;
        if (first != null) return InviteCall(error: first);
      }
      return InviteCall(error: message ?? fallback);
    } catch (_) {
      return InviteCall(error: 'profileVerification.sinConexionConServidor'.tr);
    }
  }
}
