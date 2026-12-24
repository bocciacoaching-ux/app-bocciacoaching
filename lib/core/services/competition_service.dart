import 'package:get/get.dart';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../constants/app_config.dart';
import '../network/http_logger.dart';

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
int? _intOrNull(Object? v) => v == null ? null : (v is num ? v.toInt() : int.tryParse('$v'));

/// Niveles de competencia (los mismos del palmarés).
const competitionLevels = ['local', 'regional', 'nacional', 'internacional'];

/// Clasificaciones de boccia; una competencia puede ser de una, de varias o de todas.
const competitionClasses = ['BC1', 'BC2', 'BC3', 'BC4'];

/// Categorías guardadas ("BC1,BC3") como lista; vacía si no se indicó o es texto libre.
List<String> competitionCategoryList(String? raw) {
  final parts = (raw ?? '')
      .split(RegExp(r'[,;/·\s]+'))
      .map((p) => p.trim().toUpperCase())
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty || parts.any((p) => !competitionClasses.contains(p))) return const [];
  return competitionClasses.where(parts.contains).toList();
}

/// Texto de las categorías: «Todas las categorías», «BC1 · BC2» o el texto libre anterior.
String? competitionCategoryLabel(String? raw) {
  final list = competitionCategoryList(raw);
  if (list.length == competitionClasses.length) return 'comp.todasCategorias'.tr;
  if (list.isNotEmpty) return list.join(' · ');
  final v = raw?.trim();
  return (v == null || v.isEmpty) ? null : v;
}

/// Resultados posibles de un atleta en una competencia.
const competitionMedals = ['oro', 'plata', 'bronce', 'participacion'];

String competitionLevelLabel(String level) => switch (level) {
      'regional' => 'evLevel.regional'.tr,
      'nacional' => 'evLevel.nacional'.tr,
      'internacional' => 'evLevel.internacional'.tr,
      _ => 'evLevel.local'.tr,
    };

String competitionMedalLabel(String? medal, int? position) => switch (medal) {
      'oro' => 'ih.oro'.tr,
      'plata' => 'ih.plata'.tr,
      'bronce' => 'ih.bronce'.tr,
      'participacion' => position != null ? 'comp.puesto'.trParams({'n': '$position'}) : 'comp.participacion'.tr,
      _ => 'comp.sinResultado'.tr,
    };

String competitionStatusLabel(String status) => switch (status) {
      'done' => 'comp.estado.done'.tr,
      'cancelled' => 'ic.estCancelada'.tr,
      _ => 'ic.estProgramada'.tr,
    };

/// Atleta convocado a una competencia, con su resultado si ya se registró.
class CompetitionAthlete {
  final String athleteId;
  final String name;
  final String? medal;
  final int? position;

  const CompetitionAthlete({required this.athleteId, required this.name, this.medal, this.position});

  factory CompetitionAthlete.fromJson(Map<String, dynamic> j) => CompetitionAthlete(
        athleteId: '${j['athleteId']}',
        name: '${j['name'] ?? ''}',
        medal: j['medal'] as String?,
        position: _intOrNull(j['position']),
      );
}

/// Atleta convocado que todavía no tiene cuenta. Con correo se une solo al
/// registrarse; si no, por nombre, cuando quien gestiona lo confirma.
class CompetitionGuest {
  final String id;
  final String firstName;
  final String lastName;
  final String? category;
  final String? email;

  const CompetitionGuest({required this.id, required this.firstName, required this.lastName, this.category, this.email});

  String get name => '$firstName $lastName'.trim();

  factory CompetitionGuest.fromJson(Map<String, dynamic> j) => CompetitionGuest(
        id: '${j['guestId']}',
        firstName: '${j['firstName'] ?? ''}',
        lastName: '${j['lastName'] ?? ''}',
        category: j['category'] as String?,
        email: j['email'] as String?,
      );
}

/// Persona sin cuenta de la competencia y la cuenta que podría ser suya.
class CompetitionMatch {
  final String id;

  /// guest (convocado sin cuenta) | member (participante de la tabla)
  final String sourceKind;
  final String firstName;
  final String lastName;
  final String? category;
  final String? event;
  final String? delegation;
  final int? position;
  final String candidateId;
  final String candidateFirstName;
  final String candidateLastName;
  final String? candidateCategory;
  final String? candidateTeam;
  final DateTime? candidateSince;
  final bool sameCategory;

  const CompetitionMatch({
    required this.id,
    required this.sourceKind,
    required this.firstName,
    required this.lastName,
    this.category,
    this.event,
    this.delegation,
    this.position,
    required this.candidateId,
    required this.candidateFirstName,
    required this.candidateLastName,
    this.candidateCategory,
    this.candidateTeam,
    this.candidateSince,
    this.sameCategory = false,
  });

  factory CompetitionMatch.fromJson(Map<String, dynamic> j) => CompetitionMatch(
        id: '${j['matchId']}',
        sourceKind: '${j['sourceKind'] ?? 'guest'}',
        firstName: '${j['firstName'] ?? ''}',
        lastName: '${j['lastName'] ?? ''}',
        category: j['category'] as String?,
        event: j['event'] as String?,
        delegation: j['delegation'] as String?,
        position: _intOrNull(j['position']),
        candidateId: '${j['candidateId']}',
        candidateFirstName: '${j['candidateFirstName'] ?? ''}',
        candidateLastName: '${j['candidateLastName'] ?? ''}',
        candidateCategory: j['candidateCategory'] as String?,
        candidateTeam: j['candidateTeam'] as String?,
        candidateSince: _date(j['candidateSince']),
        sameCategory: j['sameCategory'] == true,
      );
}

/// Competencia (torneo) del entrenador o de la entidad.
class Competition {
  final String id;
  final String name;
  final String level;
  final String? category;
  final String? modality;
  final String? location;

  /// Sede en el catálogo de división política (municipio, departamento o país).
  final String? placeCode;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? notes;

  /// scheduled | done | cancelled
  final String status;
  final String? orgId;

  /// Participantes agregados o corregidos sin pasar todavía al palmarés.
  final bool resultsPending;
  final List<CompetitionAthlete> athletes;

  /// Convocados que aún no tienen cuenta.
  final List<CompetitionGuest> guests;

  /// Posibles cuentas por revisar (por el nombre).
  final int pendingMatches;

  const Competition({
    required this.id,
    required this.name,
    required this.level,
    this.category,
    this.modality,
    this.location,
    this.placeCode,
    this.startDate,
    this.endDate,
    this.notes,
    required this.status,
    this.orgId,
    this.resultsPending = false,
    this.athletes = const [],
    this.guests = const [],
    this.pendingMatches = 0,
  });

  factory Competition.fromJson(Map<String, dynamic> j) => Competition(
        id: '${j['competitionId']}',
        name: '${j['name'] ?? ''}',
        level: '${j['level'] ?? 'local'}',
        category: j['category'] as String?,
        modality: j['modality'] as String?,
        location: j['location'] as String?,
        placeCode: j['placeCode'] as String?,
        startDate: _date(j['startDate']),
        endDate: _date(j['endDate']),
        notes: j['notes'] as String?,
        status: '${j['status'] ?? 'scheduled'}',
        orgId: j['organizationId'] as String?,
        resultsPending: j['resultsPending'] == true,
        athletes: [
          for (final e in (j['athletes'] as List?) ?? const []) CompetitionAthlete.fromJson(e as Map<String, dynamic>)
        ],
        guests: [
          for (final e in (j['guests'] as List?) ?? const []) CompetitionGuest.fromJson(e as Map<String, dynamic>)
        ],
        pendingMatches: _intOrNull(j['pendingMatches']) ?? 0,
      );
}

/// Lo que ve el atleta: la competencia a la que lo convocaron y su resultado.
class MyCompetition {
  final String id;
  final String name;
  final String level;
  final String? location;
  final DateTime? startDate;
  final DateTime? endDate;
  final String status;
  final String byName;
  final String? medal;
  final int? position;

  const MyCompetition({
    required this.id,
    required this.name,
    required this.level,
    this.location,
    this.startDate,
    this.endDate,
    required this.status,
    required this.byName,
    this.medal,
    this.position,
  });

  factory MyCompetition.fromJson(Map<String, dynamic> j) => MyCompetition(
        id: '${j['competitionId']}',
        name: '${j['name'] ?? ''}',
        level: '${j['level'] ?? 'local'}',
        location: j['location'] as String?,
        startDate: _date(j['startDate']),
        endDate: _date(j['endDate']),
        status: '${j['status'] ?? 'scheduled'}',
        byName: '${j['byName'] ?? '—'}',
        medal: j['medal'] as String?,
        position: _intOrNull(j['position']),
      );
}

/// Eventos de una competencia, en el orden en que se muestran.
const competitionEvents = ['bc1', 'bc2', 'bc3', 'bc4', 'parejas_bc3', 'parejas_bc4', 'equipos'];

/// Ramas de los eventos individuales; «unica» si el torneo no separa.
const competitionBranches = ['femenina', 'masculina', 'unica'];

/// Personas por participante: 1 en individual, 2 en parejas y 3 en equipos.
int competitionEventSize(String event) => event == 'equipos' ? 3 : (event.startsWith('parejas') ? 2 : 1);

/// «BC2», «Parejas BC3» o «Equipos».
String competitionEventLabel(String event) => switch (event) {
      'parejas_bc3' => '${'comp.parejas'.tr} BC3',
      'parejas_bc4' => '${'comp.parejas'.tr} BC4',
      'equipos' => 'comp.equipos'.tr,
      _ => event.toUpperCase(),
    };

/// Persona de un participante, tenga o no cuenta en Boccia Coaching.
class EntryMember {
  final String? userId;
  final String firstName;
  final String lastName;
  final bool registered;
  final bool mine;

  const EntryMember({this.userId, required this.firstName, required this.lastName, this.registered = false, this.mine = false});

  String get fullName => '$firstName $lastName'.trim();

  factory EntryMember.fromJson(Map<String, dynamic> j) => EntryMember(
        userId: j['userId'] as String?,
        firstName: '${j['firstName'] ?? ''}',
        lastName: '${j['lastName'] ?? ''}',
        registered: j['registered'] == true,
        mine: j['mine'] == true,
      );
}

/// Participante de una categoría: un atleta, una pareja o un equipo.
class CompetitionEntry {
  final String id;
  final String event;
  final String branch;
  final String delegation;
  final int? position;
  final bool mine;
  final List<EntryMember> members;

  const CompetitionEntry({
    required this.id,
    required this.event,
    required this.branch,
    required this.delegation,
    this.position,
    this.mine = false,
    this.members = const [],
  });

  String get names => members.map((m) => m.fullName).join(' · ');

  factory CompetitionEntry.fromJson(Map<String, dynamic> j) => CompetitionEntry(
        id: '${j['entryId']}',
        event: '${j['event'] ?? ''}',
        branch: '${j['branch'] ?? 'unica'}',
        delegation: '${j['delegation'] ?? ''}',
        position: _intOrNull(j['position']),
        mine: j['mine'] == true,
        members: [for (final e in (j['members'] as List?) ?? const []) EntryMember.fromJson(e as Map<String, dynamic>)],
      );
}

/// Tabla de la competencia: participantes de todas las delegaciones y sus puestos.
class CompetitionBoard {
  final Competition competition;
  final bool canEdit;
  final List<CompetitionEntry> entries;

  const CompetitionBoard({required this.competition, this.canEdit = false, this.entries = const []});

  factory CompetitionBoard.fromJson(Map<String, dynamic> j) => CompetitionBoard(
        competition: Competition.fromJson(j['competition'] as Map<String, dynamic>),
        canEdit: j['canEdit'] == true,
        entries: [for (final e in (j['entries'] as List?) ?? const []) CompetitionEntry.fromJson(e as Map<String, dynamic>)],
      );

  List<CompetitionEntry> of(String event, String branch) =>
      entries.where((e) => e.event == event && e.branch == branch).toList();
}

/// Persona registrada que coincide con lo que se escribe.
class ParticipantSuggestion {
  final String userId;
  final String firstName;
  final String lastName;
  final String? category;
  final String? delegation;
  final bool mine;

  const ParticipantSuggestion({
    required this.userId,
    required this.firstName,
    required this.lastName,
    this.category,
    this.delegation,
    this.mine = false,
  });

  String get fullName => '$firstName $lastName'.trim();

  factory ParticipantSuggestion.fromJson(Map<String, dynamic> j) => ParticipantSuggestion(
        userId: '${j['userId']}',
        firstName: '${j['firstName'] ?? ''}',
        lastName: '${j['lastName'] ?? ''}',
        category: j['category'] as String?,
        delegation: j['delegation'] as String?,
        mine: j['mine'] == true,
      );
}

class CompetitionResult<T> {
  final T? data;
  final String? error;
  final String? message;
  const CompetitionResult({this.data, this.error, this.message});
  bool get ok => error == null;
}

/// Competencias: el entrenador para sus atletas y la entidad para su gente.
/// Convocar es informativo (notificación con push) y los resultados alimentan el palmarés.
class CompetitionService {
  CompetitionService._();
  static final CompetitionService instance = CompetitionService._();

  String get _base => '${AppConfig.baseUrl}/v1/competitions';
  static const _json = {'Content-Type': 'application/json'};

  Future<CompetitionResult<List<Competition>>> list({String? orgId}) => _call(
        () => HttpLogger.get(
            Uri.parse(orgId == null ? _base : '$_base?orgId=$orgId'), showErrorNotices: false),
        (d) => [for (final e in (d as List?) ?? const []) Competition.fromJson(e as Map<String, dynamic>)],
        'competition.noPudieronCargarCompetencias'.tr,
      );

  Future<CompetitionResult<Competition>> save({
    String? id,
    required String name,
    required String level,
    String? category,
    String? modality,
    String? location,
    String? placeCode,
    required DateTime startDate,
    DateTime? endDate,
    String? notes,
    String? orgId,
  }) {
    final body = jsonEncode({
      'name': name,
      'level': level,
      'category': category,
      'modality': modality,
      'location': location,
      'placeCode': placeCode,
      'startDate': startDate.toUtc().toIso8601String(),
      'endDate': endDate?.toUtc().toIso8601String(),
      'notes': notes,
      if (id == null && orgId != null) 'organizationId': orgId,
    });
    return _call(
      () => id == null
          ? HttpLogger.post(Uri.parse(_base), headers: _json, showErrorNotices: false, body: body)
          : HttpLogger.put(Uri.parse('$_base/$id'), headers: _json, showErrorNotices: false, body: body),
      (d) => Competition.fromJson(d as Map<String, dynamic>),
      'competition.noPudoGuardarCompetencia'.tr,
    );
  }

  Future<CompetitionResult<Competition>> cancel(String id) => _call(
        () => HttpLogger.post(Uri.parse('$_base/$id/cancel'), headers: _json, showErrorNotices: false),
        (d) => Competition.fromJson(d as Map<String, dynamic>),
        'competition.noPudoCancelarCompetencia'.tr,
      );

  Future<CompetitionResult<Competition>> convoke(String id, List<String> athleteIds) => _call(
        () => HttpLogger.post(Uri.parse('$_base/$id/athletes'),
            headers: _json, showErrorNotices: false, body: jsonEncode({'athleteIds': athleteIds})),
        (d) => Competition.fromJson(d as Map<String, dynamic>),
        'competition.noPudoConvocar'.tr,
      );

  Future<CompetitionResult<Competition>> removeAthlete(String id, String athleteId) => _call(
        () => HttpLogger.delete(Uri.parse('$_base/$id/athletes/$athleteId'), showErrorNotices: false),
        (d) => Competition.fromJson(d as Map<String, dynamic>),
        'competition.noPudoQuitarAtleta'.tr,
      );

  /// Convoca a alguien que todavía no tiene cuenta.
  Future<CompetitionResult<Competition>> addGuest(
    String id, {
    required String firstName,
    required String lastName,
    String? category,
    String? email,
  }) =>
      _call(
        () => HttpLogger.post(Uri.parse('$_base/$id/guests'),
            headers: _json,
            showErrorNotices: false,
            body: jsonEncode({
              'firstName': firstName.trim(),
              'lastName': lastName.trim(),
              'category': category,
              'email': (email ?? '').trim().isEmpty ? null : email!.trim(),
            })),
        (d) => Competition.fromJson(d as Map<String, dynamic>),
        'competition.noPudoConvocar'.tr,
      );

  Future<CompetitionResult<Competition>> removeGuest(String id, String guestId) => _call(
        () => HttpLogger.delete(Uri.parse('$_base/$id/guests/$guestId'), showErrorNotices: false),
        (d) => Competition.fromJson(d as Map<String, dynamic>),
        'competition.noPudoQuitarAtleta'.tr,
      );

  /// Posibles cuentas (por el nombre) de quienes no tenían cuenta.
  Future<CompetitionResult<List<CompetitionMatch>>> matches(String id) => _call(
        () => HttpLogger.get(Uri.parse('$_base/$id/matches'), showErrorNotices: false),
        _matches,
        'comp.vin.noCargo'.tr,
      );

  /// [same]: «Es la misma persona» (une) o «No es» (descarta la sugerencia).
  Future<CompetitionResult<List<CompetitionMatch>>> decideMatch(String id, String matchId, {required bool same}) => _call(
        () => HttpLogger.post(Uri.parse('$_base/$id/matches/$matchId/${same ? 'link' : 'dismiss'}'),
            headers: _json, showErrorNotices: false, body: '{}'),
        _matches,
        'comp.vin.noGuardo'.tr,
      );

  static List<CompetitionMatch> _matches(dynamic d) =>
      [for (final e in (d as List?) ?? const []) CompetitionMatch.fromJson(e as Map<String, dynamic>)];

  /// Participantes por categoría con sus puestos.
  Future<CompetitionResult<CompetitionBoard>> board(String id) => _call(
        () => HttpLogger.get(Uri.parse('$_base/$id/board'), showErrorNotices: false),
        _board,
        'comp.res.noCargo'.tr,
      );

  /// Personas registradas que coinciden con [query]; sin texto, los propios
  /// atletas que faltan en esa categoría.
  Future<List<ParticipantSuggestion>> suggest(String id, String query, String event) async {
    final r = await _call(
      () => HttpLogger.get(
          Uri.parse('$_base/$id/participant-suggestions').replace(queryParameters: {'q': query, 'event': event}),
          showErrorNotices: false),
      (d) => [for (final e in (d as List?) ?? const []) ParticipantSuggestion.fromJson(e as Map<String, dynamic>)],
      '',
    );
    // Sin sugerencias se puede seguir escribiendo a mano: no se muestra error.
    return r.data ?? const [];
  }

  /// Agrega un participante, o corrige el de [entryId].
  Future<CompetitionResult<CompetitionBoard>> saveEntry(
    String id, {
    String? entryId,
    required String event,
    required String branch,
    required String delegation,
    int? position,
    required List<({String? userId, String firstName, String lastName})> members,
  }) {
    final body = jsonEncode({
      'event': event,
      'branch': branch,
      'delegation': delegation,
      'position': position,
      'members': [
        for (final m in members) {'userId': m.userId, 'firstName': m.firstName, 'lastName': m.lastName},
      ],
    });
    return _call(
      () => entryId == null
          ? HttpLogger.post(Uri.parse('$_base/$id/entries'), headers: _json, showErrorNotices: false, body: body)
          : HttpLogger.put(Uri.parse('$_base/$id/entries/$entryId'), headers: _json, showErrorNotices: false, body: body),
      _board,
      'comp.res.noGuardo'.tr,
    );
  }

  Future<CompetitionResult<CompetitionBoard>> removeEntry(String id, String entryId) => _call(
        () => HttpLogger.delete(Uri.parse('$_base/$id/entries/$entryId'), showErrorNotices: false),
        _board,
        'comp.res.noQuito'.tr,
      );

  /// Pasa los puestos al palmarés de los propios atletas y les avisa.
  Future<CompetitionResult<CompetitionBoard>> publishEntries(String id) => _call(
        () => HttpLogger.post(Uri.parse('$_base/$id/entries/publish'), headers: _json, showErrorNotices: false),
        _board,
        'competition.noPudieronRegistrarResultados'.tr,
      );

  static CompetitionBoard _board(Object? d) => CompetitionBoard.fromJson(d as Map<String, dynamic>);

  /// Competencias programadas a las que está convocado el atleta (de su
  /// entrenador o de su entidad) entre [from] y [to], para su macrociclo.
  Future<CompetitionResult<List<Competition>>> convocations(String athleteId, {DateTime? from, DateTime? to}) {
    String d(DateTime x) =>
        '${x.year.toString().padLeft(4, '0')}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
    final q = [if (from != null) 'from=${d(from)}', if (to != null) 'to=${d(to)}'].join('&');
    return _call(
      () => HttpLogger.get(Uri.parse('$_base/athletes/$athleteId/convocations${q.isEmpty ? '' : '?$q'}'),
          showErrorNotices: false),
      (d) => [for (final e in (d as List?) ?? const []) Competition.fromJson(e as Map<String, dynamic>)],
      'competition.noPudieronCargarConvocatorias'.tr,
    );
  }

  Future<CompetitionResult<List<MyCompetition>>> mine() => _call(
        () => HttpLogger.get(Uri.parse('${AppConfig.baseUrl}/v1/me/competitions'), showErrorNotices: false),
        (d) => [for (final e in (d as List?) ?? const []) MyCompetition.fromJson(e as Map<String, dynamic>)],
        'competition.noPudieronCargarTus'.tr,
      );

  Future<CompetitionResult<T>> _call<T>(
      Future<http.Response> Function() request, T Function(Object? data) parse, String fallback) async {
    try {
      final res = await request();
      final body = res.body.isEmpty ? null : jsonDecode(res.body);
      final message = body is Map ? body['message']?.toString() : null;
      if (res.statusCode >= 200 && res.statusCode < 300 && body is Map && body['success'] != false) {
        return CompetitionResult(data: parse(body['data']), message: message);
      }
      if ((res.statusCode == 404 && message == null) || res.statusCode == 405) {
        return CompetitionResult(error: 'competition.servidorAunNoTiene'.tr);
      }
      return CompetitionResult(error: message ?? fallback);
    } catch (_) {
      return CompetitionResult(error: 'profileVerification.sinConexionConServidor'.tr);
    }
  }
}
