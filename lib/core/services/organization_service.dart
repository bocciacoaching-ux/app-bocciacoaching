import 'package:get/get.dart';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../data/models/geo.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
double? _double(Object? v) => v is num ? v.toDouble() : double.tryParse('$v');
List<String> _strings(Object? v) => (v as List? ?? const []).map((e) => '$e').toList();

String orgKindLabel(String kind) => switch (kind) {
      'federacion' => 'ent.kind.federacion'.tr,
      'liga' => 'teamLevel.liga'.tr,
      'club' => 'ent.kind.club'.tr,
      _ => 'ent.entidad'.tr,
    };

String orgRoleLabel(String role) => switch (role) {
      'coach' => 'nav.entrenador'.tr,
      'admin' => 'ent.rolAdminM'.tr,
      'biomed' => 'bio.equipoBiomedico'.tr,
      _ => 'bc.atleta'.tr,
    };

/// Entidad (federación, liga, club) con su paquete de cupos.
class OrgSummary {
  final String id;
  final String name;
  final String kind;
  final String? country;
  final String? planName;
  final int coachSeats;
  final int athleteSeats;
  final int coachesUsed;
  final int athletesUsed;

  /// Cupos del equipo biomédico y cuántos están ocupados.
  final int biomedSeats;
  final int biomedUsed;
  final DateTime? endsAt;
  final bool isCurrent;
  final String? shortName;

  /// Logo (data URL) — solo en las entidades que administro.
  final String? logo;

  const OrgSummary({
    required this.id,
    required this.name,
    required this.kind,
    this.country,
    this.planName,
    required this.coachSeats,
    required this.athleteSeats,
    required this.coachesUsed,
    required this.athletesUsed,
    this.biomedSeats = 0,
    this.biomedUsed = 0,
    this.endsAt,
    required this.isCurrent,
    this.shortName,
    this.logo,
  });

  int get coachesLeft => (coachSeats - coachesUsed).clamp(0, 1 << 30);
  int get athletesLeft => (athleteSeats - athletesUsed).clamp(0, 1 << 30);
  int get biomedLeft => (biomedSeats - biomedUsed).clamp(0, 1 << 30);

  factory OrgSummary.fromJson(Map<String, dynamic> j) => OrgSummary(
        id: '${j['organizationId']}',
        name: '${j['name'] ?? ''}',
        kind: '${j['kind'] ?? 'liga'}',
        country: j['country'] as String?,
        planName: j['planName'] as String?,
        coachSeats: _int(j['coachSeats']),
        athleteSeats: _int(j['athleteSeats']),
        coachesUsed: _int(j['coachesUsed']),
        athletesUsed: _int(j['athletesUsed']),
        biomedSeats: _int(j['biomedSeats']),
        biomedUsed: _int(j['biomedUsed']),
        endsAt: _date(j['endsAt']),
        isCurrent: j['isCurrent'] == true,
        shortName: j['shortName'] as String?,
        logo: j['logo'] as String?,
      );
}

class OrgKpis {
  final int days;
  final int evaluations;
  final int evaluationsPrevious;
  final int sessionsDone;
  final int sessionsPlanned;
  final int sessionsDonePrevious;
  final double? averageEffectiveness;
  final double? averageEffectivenessPrevious;
  final int inactiveAthletes;

  const OrgKpis({
    this.days = 30,
    this.evaluations = 0,
    this.evaluationsPrevious = 0,
    this.sessionsDone = 0,
    this.sessionsPlanned = 0,
    this.sessionsDonePrevious = 0,
    this.averageEffectiveness,
    this.averageEffectivenessPrevious,
    this.inactiveAthletes = 0,
  });

  factory OrgKpis.fromJson(Map<String, dynamic>? j) => j == null
      ? const OrgKpis()
      : OrgKpis(
          days: _int(j['days']),
          evaluations: _int(j['evaluations']),
          evaluationsPrevious: _int(j['evaluationsPrevious']),
          sessionsDone: _int(j['sessionsDone']),
          sessionsPlanned: _int(j['sessionsPlanned']),
          sessionsDonePrevious: _int(j['sessionsDonePrevious']),
          averageEffectiveness: _double(j['averageEffectiveness']),
          averageEffectivenessPrevious: _double(j['averageEffectivenessPrevious']),
          inactiveAthletes: _int(j['inactiveAthletes']),
        );
}

class OrgTeamAthlete {
  final String userId;
  final String name;
  final String? category;
  const OrgTeamAthlete({required this.userId, required this.name, this.category});
  factory OrgTeamAthlete.fromJson(Map<String, dynamic> j) =>
      OrgTeamAthlete(userId: '${j['userId']}', name: '${j['name'] ?? ''}', category: j['category'] as String?);
}

class OrgTeam {
  final String id;
  final String name;
  final List<String> categories;
  final String? coachUserId;
  final String? coachName;
  final int athleteCount;
  final List<OrgTeamAthlete> athletes;

  const OrgTeam({
    required this.id,
    required this.name,
    this.categories = const [],
    this.coachUserId,
    this.coachName,
    this.athleteCount = 0,
    this.athletes = const [],
  });

  factory OrgTeam.fromJson(Map<String, dynamic> j) {
    final athletes = (j['athletes'] is List)
        ? (j['athletes'] as List).whereType<Map<String, dynamic>>().map(OrgTeamAthlete.fromJson).toList()
        : const <OrgTeamAthlete>[];
    return OrgTeam(
      id: '${j['teamId']}',
      name: '${j['name'] ?? ''}',
      categories: _strings(j['categories']),
      coachUserId: j['coachUserId']?.toString(),
      coachName: j['coachName'] as String?,
      athleteCount: j['athletes'] is num ? _int(j['athletes']) : athletes.length,
      athletes: athletes,
    );
  }
}

class OrgHome {
  final OrgSummary organization;
  final OrgKpis kpis;
  final List<OrgTeam> teams;
  final int athletesWithoutTeam;
  final int pendingInvitations;

  const OrgHome({
    required this.organization,
    required this.kpis,
    this.teams = const [],
    this.athletesWithoutTeam = 0,
    this.pendingInvitations = 0,
  });

  factory OrgHome.fromJson(Map<String, dynamic> j) => OrgHome(
        organization: OrgSummary.fromJson(Map<String, dynamic>.from(j['organization'] as Map)),
        kpis: OrgKpis.fromJson(j['kpis'] as Map<String, dynamic>?),
        teams: (j['teams'] as List? ?? const []).whereType<Map<String, dynamic>>().map(OrgTeam.fromJson).toList(),
        athletesWithoutTeam: _int(j['athletesWithoutTeam']),
        pendingInvitations: _int(j['pendingInvitations']),
      );
}

class OrgMember {
  final String memberId;
  final String? userId;
  final String name;
  final String? email;
  final String role;
  final String status;
  final String? category;
  final List<String> teams;
  final DateTime? invitedAt;

  /// Antiguos atletas: cuándo salieron. La entidad ve su historial hasta esta fecha.
  final DateTime? endedAt;

  /// Equipo biomédico: especialidad, si atiende a todos los atletas y cuántos lo autorizaron.
  final String? specialty;
  final bool scopeAllAthletes;
  final int? athletesInScope;
  final int? athletesAuthorized;

  const OrgMember({
    required this.memberId,
    this.userId,
    required this.name,
    this.email,
    required this.role,
    required this.status,
    this.category,
    this.teams = const [],
    this.invitedAt,
    this.endedAt,
    this.specialty,
    this.scopeAllAthletes = true,
    this.athletesInScope,
    this.athletesAuthorized,
  });

  bool get isPending => status == 'invited';

  /// Salió de la entidad: `removed` (lo retiró la entidad) o `left` (se fue).
  bool get isFormer => status == 'removed' || status == 'left';

  factory OrgMember.fromJson(Map<String, dynamic> j) => OrgMember(
        memberId: '${j['memberId']}',
        userId: j['userId']?.toString(),
        name: '${j['name'] ?? ''}',
        email: j['email'] as String?,
        role: '${j['role'] ?? 'athlete'}',
        status: '${j['status'] ?? 'active'}',
        category: j['category'] as String?,
        teams: _strings(j['teams']),
        invitedAt: _date(j['invitedAt']),
        endedAt: _date(j['endedAt']),
        specialty: j['specialty'] as String?,
        scopeAllAthletes: j['scopeAllAthletes'] != false,
        athletesInScope: j['athletesInScope'] is num ? _int(j['athletesInScope']) : null,
        athletesAuthorized: j['athletesAuthorized'] is num ? _int(j['athletesAuthorized']) : null,
      );
}

class OrgPerformanceRow {
  final String userId;
  final String name;
  final String? category;
  final List<String> teams;
  final List<String> coaches;
  final DateTime? lastEvaluationDate;
  final String? lastEvaluationKind;
  final double? lastEffectiveness;
  final List<double> trend;
  final int evaluations;
  final int sessionsDone;
  final int sessionsPlanned;

  const OrgPerformanceRow({
    required this.userId,
    required this.name,
    this.category,
    this.teams = const [],
    this.coaches = const [],
    this.lastEvaluationDate,
    this.lastEvaluationKind,
    this.lastEffectiveness,
    this.trend = const [],
    this.evaluations = 0,
    this.sessionsDone = 0,
    this.sessionsPlanned = 0,
  });

  factory OrgPerformanceRow.fromJson(Map<String, dynamic> j) => OrgPerformanceRow(
        userId: '${j['userId']}',
        name: '${j['name'] ?? ''}',
        category: j['category'] as String?,
        teams: _strings(j['teams']),
        coaches: _strings(j['coaches']),
        lastEvaluationDate: _date(j['lastEvaluationDate']),
        lastEvaluationKind: j['lastEvaluationKind'] as String?,
        lastEffectiveness: _double(j['lastEffectiveness']),
        trend: (j['trend'] as List? ?? const []).map((e) => _double(e) ?? 0).toList(),
        evaluations: _int(j['evaluations']),
        sessionsDone: _int(j['sessionsDone']),
        sessionsPlanned: _int(j['sessionsPlanned']),
      );
}

class OrgPerformance {
  final OrgKpis kpis;
  final List<OrgPerformanceRow> athletes;
  const OrgPerformance({required this.kpis, this.athletes = const []});
  factory OrgPerformance.fromJson(Map<String, dynamic> j) => OrgPerformance(
        kpis: OrgKpis.fromJson(j['kpis'] as Map<String, dynamic>?),
        athletes: (j['athletes'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(OrgPerformanceRow.fromJson)
            .toList(),
      );
}

/// Invitación o membresía del usuario (entrenador o atleta) en una entidad.
class MyOrgMembership {
  final String memberId;
  final String organizationId;
  final String organizationName;
  final String kind;
  final String role;
  final String status;
  final String? invitedBy;
  final String? teamName;
  final String? planName;
  final DateTime? invitedAt;
  final DateTime? joinedAt;
  final String? cannotAcceptReason;
  final String? organizationLogo;
  final String? organizationDescription;

  /// Equipo biomédico: physio | doctor | trainer | psych.
  final String? specialty;

  const MyOrgMembership({
    required this.memberId,
    required this.organizationId,
    required this.organizationName,
    required this.kind,
    required this.role,
    required this.status,
    this.invitedBy,
    this.teamName,
    this.planName,
    this.invitedAt,
    this.joinedAt,
    this.cannotAcceptReason,
    this.organizationLogo,
    this.organizationDescription,
    this.specialty,
  });

  factory MyOrgMembership.fromJson(Map<String, dynamic> j) => MyOrgMembership(
        memberId: '${j['memberId']}',
        organizationId: '${j['organizationId']}',
        organizationName: '${j['organizationName'] ?? ''}',
        kind: '${j['kind'] ?? 'liga'}',
        role: '${j['role'] ?? 'athlete'}',
        status: '${j['status'] ?? 'invited'}',
        invitedBy: j['invitedBy'] as String?,
        teamName: j['teamName'] as String?,
        planName: j['planName'] as String?,
        invitedAt: _date(j['invitedAt']),
        joinedAt: _date(j['joinedAt']),
        cannotAcceptReason: j['cannotAcceptReason'] as String?,
        organizationLogo: j['organizationLogo'] as String?,
        organizationDescription: j['organizationDescription'] as String?,
        specialty: j['specialty'] as String?,
      );
}

class MyOrganizations {
  final List<MyOrgMembership> invitations;
  final List<MyOrgMembership> memberships;
  const MyOrganizations({this.invitations = const [], this.memberships = const []});
  factory MyOrganizations.fromJson(Map<String, dynamic> j) => MyOrganizations(
        invitations: (j['invitations'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(MyOrgMembership.fromJson)
            .toList(),
        memberships: (j['memberships'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(MyOrgMembership.fromJson)
            .toList(),
      );
}

class OrgAffiliation {
  final String name;
  final String? kind;
  final String? code;
  const OrgAffiliation({required this.name, this.kind, this.code});
  factory OrgAffiliation.fromJson(Map<String, dynamic> j) =>
      OrgAffiliation(name: '${j['name'] ?? ''}', kind: j['kind'] as String?, code: j['code'] as String?);
  Map<String, dynamic> toJson() => {'name': name, 'kind': kind, 'code': code};
}

/// Perfil de la entidad: identidad, ubicación y contacto, datos legales, representante y afiliaciones.
class OrgProfile {
  final String organizationId;
  final String name;
  final String kind;
  final String? shortName;
  final String? description;
  final String? logo;
  final String? website;
  final String? social;
  final GeoLocation location;
  final String? postalCode;
  final String? address;
  final String? contactEmail;
  final String? phone;
  final String? legalName;
  final String? taxIdType;
  final String? taxId;
  final String? registryNumber;
  final String? registryIssuer;
  final DateTime? foundedOn;
  final String? repName;
  final String? repTitle;
  final String? repDocType;
  final String? repDocNumber;
  final List<OrgAffiliation> affiliations;
  final bool legalComplete;

  const OrgProfile({
    required this.organizationId,
    required this.name,
    required this.kind,
    this.shortName,
    this.description,
    this.logo,
    this.website,
    this.social,
    this.location = GeoLocation.empty,
    this.postalCode,
    this.address,
    this.contactEmail,
    this.phone,
    this.legalName,
    this.taxIdType,
    this.taxId,
    this.registryNumber,
    this.registryIssuer,
    this.foundedOn,
    this.repName,
    this.repTitle,
    this.repDocType,
    this.repDocNumber,
    this.affiliations = const [],
    this.legalComplete = false,
  });

  factory OrgProfile.fromJson(Map<String, dynamic> j) {
    String? s(String k) {
      final v = j[k]?.toString();
      return v == null || v.trim().isEmpty ? null : v;
    }

    final founded = s('foundedOn');
    return OrgProfile(
      organizationId: '${j['organizationId']}',
      name: '${j['name'] ?? ''}',
      kind: '${j['kind'] ?? 'liga'}',
      shortName: s('shortName'),
      description: s('description'),
      logo: s('logo'),
      website: s('website'),
      social: s('social'),
      location: GeoLocation.fromJson(j),
      postalCode: s('postalCode'),
      address: s('address'),
      contactEmail: s('contactEmail'),
      phone: s('phone'),
      legalName: s('legalName'),
      taxIdType: s('taxIdType'),
      taxId: s('taxId'),
      registryNumber: s('registryNumber'),
      registryIssuer: s('registryIssuer'),
      // Solo fecha: se toma el día tal cual (sin pasar a hora local).
      foundedOn: founded == null ? null : DateTime.tryParse(founded.length >= 10 ? founded.substring(0, 10) : founded),
      repName: s('repName'),
      repTitle: s('repTitle'),
      repDocType: s('repDocType'),
      repDocNumber: s('repDocNumber'),
      affiliations: (j['affiliations'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(OrgAffiliation.fromJson)
          .toList(),
      legalComplete: j['legalComplete'] == true,
    );
  }
}

/// Tipos de identificación fiscal sugeridos según el país (ISO 3166-1 alfa-2).
List<String> taxIdTypesFor(String? countryCode) => switch ((countryCode ?? '').toUpperCase()) {
      'CO' => ['NIT'],
      'CL' => ['RUT'],
      'MX' => ['RFC'],
      'AR' => ['CUIT'],
      'PE' || 'EC' || 'PY' || 'PA' || 'NI' => ['RUC'],
      'BR' => ['CNPJ'],
      'ES' => ['NIF', 'CIF'],
      'US' || 'PR' => ['EIN'],
      'VE' => ['RIF'],
      'UY' => ['RUT'],
      'BO' || 'GT' || 'SV' || 'CU' => ['NIT'],
      'CR' => ['Cédula jurídica'],
      'HN' => ['RTN'],
      'DO' => ['RNC'],
      'PT' => ['NIPC'],
      'FR' => ['SIREN', 'SIRET'],
      'IT' => ['Codice fiscale', 'Partita IVA'],
      'DE' => ['Steuernummer', 'USt-IdNr.'],
      'GB' => ['Company number', 'VAT'],
      'CA' => ['Business Number (BN)'],
      _ => ['organization.identificacionFiscal'.tr, 'VAT'],
    };

/// Documentos de identidad comunes para el representante legal.
const representativeDocTypes = [
  'Cédula de ciudadanía',
  'Cédula de identidad',
  'DNI',
  'Pasaporte',
  'Cédula de extranjería',
  'Documento nacional de identidad',
];

/// Un aviso que la entidad envió a sus miembros.
class OrgAnnouncement {
  final String id;
  final String title;
  final String message;

  /// all | coaches | athletes
  final String audience;
  final String sentByName;
  final int recipients;
  final DateTime? createdAt;

  const OrgAnnouncement({
    required this.id,
    required this.title,
    required this.message,
    required this.audience,
    required this.sentByName,
    required this.recipients,
    this.createdAt,
  });

  factory OrgAnnouncement.fromJson(Map<String, dynamic> j) => OrgAnnouncement(
        id: '${j['announcementId']}',
        title: '${j['title'] ?? ''}',
        message: '${j['message'] ?? ''}',
        audience: '${j['audience'] ?? 'all'}',
        sentByName: '${j['sentByName'] ?? '—'}',
        recipients: _int(j['recipients']),
        createdAt: _date(j['createdAt']),
      );
}

class OrgResult<T> {
  final T? data;
  final String? error;
  final String? message;
  const OrgResult({this.data, this.error, this.message});
  bool get ok => error == null;
}

/// Entidades: administración (rol Entidad) e invitaciones de entrenadores y atletas.
class OrganizationService {
  OrganizationService._();
  static final OrganizationService instance = OrganizationService._();

  String get _base => '${AppConfig.baseUrl}/v1/organizations';
  String get _me => '${AppConfig.baseUrl}/v1/me/organizations';
  static const _json = {'Content-Type': 'application/json'};

  // ── Administrador ──
  Future<OrgResult<List<OrgSummary>>> mine() => _call(
        () => HttpLogger.get(Uri.parse('$_base/mine'), showErrorNotices: false),
        (d) => (d as List).whereType<Map<String, dynamic>>().map(OrgSummary.fromJson).toList(),
        'organization.noPudieronCargarTus'.tr,
      );

  Future<OrgResult<OrgHome>> home(String orgId) => _call(
        () => HttpLogger.get(Uri.parse('$_base/$orgId/home'), showErrorNotices: false),
        (d) => OrgHome.fromJson(d as Map<String, dynamic>),
        'organization.noPudoCargarInicio'.tr,
      );

  /// Atletas que salieron de la entidad (su historial queda visible hasta la salida).
  Future<OrgResult<List<OrgMember>>> formerAthletes(String orgId) => _call(
        () => HttpLogger.get(Uri.parse('$_base/$orgId/former-athletes'), showErrorNotices: false),
        (d) => (d as List).whereType<Map<String, dynamic>>().map(OrgMember.fromJson).toList(),
        'organization.noPudieronCargarAntiguos'.tr,
      );

  Future<OrgResult<List<OrgMember>>> members(String orgId) => _call(
        () => HttpLogger.get(Uri.parse('$_base/$orgId/members'), showErrorNotices: false),
        (d) => (d as List).whereType<Map<String, dynamic>>().map(OrgMember.fromJson).toList(),
        'organization.noPudieronCargarMiembros'.tr,
      );

  Future<OrgResult<OrgMember>> invite(String orgId,
          {required String email, required String role, String? teamId, String? specialty, List<String>? teamIds}) =>
      _call(
        () => HttpLogger.post(Uri.parse('$_base/$orgId/invitations'),
            headers: _json,
            showErrorNotices: false,
            body: jsonEncode({
              'email': email,
              'role': role,
              'teamId': teamId,
              if (specialty != null) 'specialty': specialty,
              if (teamIds != null) 'teamIds': teamIds,
            })),
        (d) => OrgMember.fromJson(d as Map<String, dynamic>),
        'athleteAddDialogs.noPudoEnviarInvitacion'.tr,
      );

  Future<OrgResult<bool>> resend(String orgId, String memberId) => _call(
        () => HttpLogger.post(Uri.parse('$_base/$orgId/invitations/$memberId/resend'), headers: _json, showErrorNotices: false),
        (_) => true,
        'organization.noPudoReenviar'.tr,
      );

  Future<OrgResult<bool>> removeMember(String orgId, String memberId) => _call(
        () => HttpLogger.delete(Uri.parse('$_base/$orgId/members/$memberId'), showErrorNotices: false),
        (_) => true,
        'organization.noPudoRetirar'.tr,
      );

  Future<OrgResult<List<OrgTeam>>> teams(String orgId) => _call(
        () => HttpLogger.get(Uri.parse('$_base/$orgId/teams'), showErrorNotices: false),
        (d) => (d as List).whereType<Map<String, dynamic>>().map(OrgTeam.fromJson).toList(),
        'organization.noPudieronCargarEquipos'.tr,
      );

  Future<OrgResult<OrgTeam>> saveTeam(String orgId,
          {String? teamId, required String name, required List<String> categories, String? coachUserId}) =>
      _call(
        () {
          final body = jsonEncode({'name': name, 'categories': categories, 'coachUserId': coachUserId});
          return teamId == null
              ? HttpLogger.post(Uri.parse('$_base/$orgId/teams'), headers: _json, showErrorNotices: false, body: body)
              : HttpLogger.put(Uri.parse('$_base/$orgId/teams/$teamId'), headers: _json, showErrorNotices: false, body: body);
        },
        (d) => OrgTeam.fromJson(d as Map<String, dynamic>),
        'organization.noPudoGuardarEquipo'.tr,
      );

  Future<OrgResult<OrgTeam>> addAthletes(String orgId, String teamId, List<String> userIds) => _call(
        () => HttpLogger.post(Uri.parse('$_base/$orgId/teams/$teamId/athletes'),
            headers: _json, showErrorNotices: false, body: jsonEncode({'userIds': userIds})),
        (d) => OrgTeam.fromJson(d as Map<String, dynamic>),
        'organization.noPudieronAgregarAtletas'.tr,
      );

  Future<OrgResult<OrgTeam>> removeAthlete(String orgId, String teamId, String athleteId) => _call(
        () => HttpLogger.delete(Uri.parse('$_base/$orgId/teams/$teamId/athletes/$athleteId'), showErrorNotices: false),
        (d) => OrgTeam.fromJson(d as Map<String, dynamic>),
        'organization.noPudoRetirarAtleta'.tr,
      );

  Future<OrgResult<OrgPerformance>> performance(String orgId, {String? teamId, String? category, int days = 30}) {
    final q = <String, String>{'days': '$days'};
    if (teamId != null) q['teamId'] = teamId;
    if (category != null) q['category'] = category;
    return _call(
      () => HttpLogger.get(Uri.parse('$_base/$orgId/performance').replace(queryParameters: q), showErrorNotices: false),
      (d) => OrgPerformance.fromJson(d as Map<String, dynamic>),
      'organization.noPudoCargarRendimiento'.tr,
    );
  }

  Future<OrgResult<OrgProfile>> profile(String orgId) => _call(
        () => HttpLogger.get(Uri.parse('$_base/$orgId/profile'), showErrorNotices: false),
        (d) => OrgProfile.fromJson(d as Map<String, dynamic>),
        'organization.noPudoCargarPerfil'.tr,
      );

  Future<OrgResult<OrgProfile>> saveProfile(String orgId, Map<String, dynamic> body) => _call(
        () => HttpLogger.put(Uri.parse('$_base/$orgId/profile'), headers: _json, showErrorNotices: false, body: jsonEncode(body)),
        (d) => OrgProfile.fromJson(d as Map<String, dynamic>),
        'organization.noPudoGuardarPerfil'.tr,
      );

  // ── Entrenadores y atletas ──
  Future<OrgResult<MyOrganizations>> myOrganizations() => _call(
        () => HttpLogger.get(Uri.parse(_me), showErrorNotices: false),
        (d) => MyOrganizations.fromJson(d as Map<String, dynamic>),
        'organization.noPudieronCargarTus'.tr,
      );

  Future<OrgResult<MyOrganizations>> accept(String memberId) => _call(
        () => HttpLogger.post(Uri.parse('$_me/invitations/$memberId/accept'), headers: _json, showErrorNotices: false),
        (d) => MyOrganizations.fromJson(d as Map<String, dynamic>),
        'organization.noPudoAceptarInvitacion'.tr,
      );

  Future<OrgResult<MyOrganizations>> decline(String memberId) => _call(
        () => HttpLogger.post(Uri.parse('$_me/invitations/$memberId/decline'), headers: _json, showErrorNotices: false),
        (d) => MyOrganizations.fromJson(d as Map<String, dynamic>),
        'notificationUi.noPudoRechazarInvitacion'.tr,
      );

  Future<OrgResult<MyOrganizations>> leave(String orgId) => _call(
        () => HttpLogger.delete(Uri.parse('$_me/$orgId'), showErrorNotices: false),
        (d) => MyOrganizations.fromJson(d as Map<String, dynamic>),
        'organization.noPudoSalirEntidad'.tr,
      );

  // ── Avisos a los miembros ──
  Future<OrgResult<List<OrgAnnouncement>>> announcements(String orgId) => _call(
        () => HttpLogger.get(Uri.parse('$_base/$orgId/announcements'), showErrorNotices: false),
        (d) => [for (final e in (d as List?) ?? const []) OrgAnnouncement.fromJson(e as Map<String, dynamic>)],
        'organization.noPudieronCargarAvisos'.tr,
      );

  Future<OrgResult<int>> announcementRecipients(String orgId, String audience) => _call(
        () => HttpLogger.get(Uri.parse('$_base/$orgId/announcements/recipients?audience=$audience'), showErrorNotices: false),
        (d) => _int(d),
        'organization.noPudoContarDestinatarios'.tr,
      );

  Future<OrgResult<OrgAnnouncement>> sendAnnouncement(String orgId,
          {required String title, required String message, required String audience}) =>
      _call(
        () => HttpLogger.post(Uri.parse('$_base/$orgId/announcements'),
            headers: _json,
            showErrorNotices: false,
            body: jsonEncode({'title': title, 'message': message, 'audience': audience})),
        (d) => OrgAnnouncement.fromJson(d as Map<String, dynamic>),
        'organization.noPudoEnviarAviso'.tr,
      );

  Future<OrgResult<T>> _call<T>(Future<http.Response> Function() request, T Function(Object? data) parse, String fallback) async {
    try {
      final res = await request();
      final body = res.body.isEmpty ? null : jsonDecode(res.body);
      final message = body is Map ? body['message']?.toString() : null;
      if (res.statusCode >= 200 && res.statusCode < 300 && body is Map && body['success'] != false) {
        return OrgResult(data: parse(body['data']), message: message);
      }
      if ((res.statusCode == 404 && message == null) || res.statusCode == 405) {
        return OrgResult(error: 'organization.servidorAunNoTiene'.tr);
      }
      return OrgResult(error: message ?? fallback);
    } catch (_) {
      return OrgResult(error: 'profileVerification.sinConexionConServidor'.tr);
    }
  }
}
