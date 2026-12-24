import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:get/get.dart';
import 'package:http/http.dart' as http;

import '../../data/models/wellness.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';
import 'organization_service.dart' show OrgResult;
import 'time_zone_service.dart';

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;

/// Fecha sin hora (los días del registro clínico no dependen de la zona horaria).
DateTime? _day(Object? v) {
  if (v is! String || v.length < 10) return null;
  return DateTime.tryParse(v.substring(0, 10));
}

int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
int? _intOrNull(Object? v) => v == null ? null : (v is num ? v.toInt() : int.tryParse('$v'));
String? _str(Object? v) {
  final s = v?.toString().trim();
  return s == null || s.isEmpty ? null : s;
}

List<String> _strings(Object? v) => (v as List? ?? const []).map((e) => '$e').toList();
List<T> _list<T>(Object? v, T Function(Map<String, dynamic>) f) =>
    [for (final e in (v as List?) ?? const []) if (e is Map) f(Map<String, dynamic>.from(e))];

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

// ── Catálogo (consenso del COI 2020 y su versión para para-deporte) ─────────

abstract final class BiomedCatalog {
  static const specialties = ['physio', 'doctor', 'trainer', 'psych'];
  static const kinds = ['injury', 'illness'];
  static const regions = [
    'head', 'neck', 'shoulder', 'upper_arm', 'elbow', 'forearm', 'wrist', 'hand', //
    'chest', 'upper_back', 'lower_back', 'abdomen', 'pelvis', 'hip', 'thigh', 'knee', //
    'lower_leg', 'ankle', 'foot', 'multiple', 'other',
  ];
  static const sides = ['left', 'right', 'both', 'na'];
  static const tissues = [
    'muscle', 'tendon', 'ligament', 'cartilage', 'bone', 'nerve', 'skin', 'vessel', 'stump', 'organ', 'other',
  ];
  static const mechanisms = ['overuse', 'non_contact', 'contact', 'fall', 'transfer', 'equipment', 'other'];
  static const onsets = ['sudden', 'gradual'];
  static const contexts = ['training', 'competition', 'other'];
  static const availabilities = ['available', 'restricted', 'unavailable'];
  static const noteTypes = ['initial', 'followup', 'discharge', 'general'];
}

String specialtyLabel(String? s) => switch (s) {
      'doctor' => 'bio.esp.doctor'.tr,
      'trainer' => 'bio.esp.trainer'.tr,
      'psych' => 'bio.esp.psych'.tr,
      _ => 'bio.esp.physio'.tr,
    };

String regionLabel(String? r) => r == null ? '—' : 'bio.reg.$r'.tr;
String sideLabel(String? s) => s == null ? '—' : 'bio.lado.$s'.tr;
String tissueLabel(String? t) => t == null ? '—' : 'bio.tej.$t'.tr;
String mechanismLabel(String? m) => m == null ? '—' : 'bio.mec.$m'.tr;
String onsetLabel(String o) => 'bio.apar.$o'.tr;
String contextLabel(String c) => 'bio.ctx.$c'.tr;
String availabilityLabel(String a) => 'bio.disp.$a'.tr;
String severityLabel(String s) => 'bio.grav.$s'.tr;
String noteTypeLabel(String t) => 'bio.nota.$t'.tr;

// ── Modelos ─────────────────────────────────────────────────────────────────

class BiomedMembership {
  final String memberId;
  final String organizationId;
  final String organizationName;
  final String? organizationLogo;
  final String specialty;
  final List<String> scopeTeams;

  const BiomedMembership({
    required this.memberId,
    required this.organizationId,
    required this.organizationName,
    this.organizationLogo,
    required this.specialty,
    this.scopeTeams = const [],
  });

  factory BiomedMembership.fromJson(Map<String, dynamic> j) => BiomedMembership(
        memberId: '${j['memberId']}',
        organizationId: '${j['organizationId']}',
        organizationName: '${j['organizationName'] ?? ''}',
        organizationLogo: _str(j['organizationLogo']),
        specialty: '${j['specialty'] ?? 'physio'}',
        scopeTeams: _strings(j['scopeTeams']),
      );
}

class HealthProblemBrief {
  final String id;
  final String kind;
  final String? region;
  final String? side;
  final String diagnosis;
  final String availability;

  const HealthProblemBrief({
    required this.id,
    required this.kind,
    this.region,
    this.side,
    required this.diagnosis,
    required this.availability,
  });

  factory HealthProblemBrief.fromJson(Map<String, dynamic> j) => HealthProblemBrief(
        id: '${j['healthProblemId']}',
        kind: '${j['kind'] ?? 'injury'}',
        region: _str(j['region']),
        side: _str(j['side']),
        diagnosis: '${j['diagnosis'] ?? ''}',
        availability: '${j['availability'] ?? 'restricted'}',
      );

  String get title => problemTitle(kind, region, side, diagnosis);
}

/// «Hombro derecho», «Zona lumbar» o, en una enfermedad, su diagnóstico.
String problemTitle(String kind, String? region, String? side, String diagnosis) {
  if (kind != 'injury' || region == null) return diagnosis;
  final r = regionLabel(region);
  return side == null || side == 'na' ? r : '$r · ${sideLabel(side).toLowerCase()}';
}

class BiomedAthleteRow {
  final String athleteId;
  final String name;
  final String? category;
  final List<String> teams;
  final String consent;
  final DateTime? lastWellnessDate;
  final bool answeredToday;
  final int? totalScore;
  final String? readinessLevel;
  final int? fatigue;
  final int? sleep;
  final int? musclePain;
  final int? stress;
  final int? mood;
  final WellnessFollowUp? followUp;
  final List<HealthProblemBrief> activeProblems;

  const BiomedAthleteRow({
    required this.athleteId,
    required this.name,
    this.category,
    this.teams = const [],
    this.consent = 'pending',
    this.lastWellnessDate,
    this.answeredToday = false,
    this.totalScore,
    this.readinessLevel,
    this.fatigue,
    this.sleep,
    this.musclePain,
    this.stress,
    this.mood,
    this.followUp,
    this.activeProblems = const [],
  });

  bool get granted => consent == 'granted';

  factory BiomedAthleteRow.fromJson(Map<String, dynamic> j) => BiomedAthleteRow(
        athleteId: '${j['athleteId']}',
        name: '${j['name'] ?? ''}',
        category: _str(j['category']),
        teams: _strings(j['teams']),
        consent: '${j['consent'] ?? 'pending'}',
        lastWellnessDate: _day(j['lastWellnessDate']),
        answeredToday: j['answeredToday'] == true,
        totalScore: _intOrNull(j['totalScore']),
        readinessLevel: _str(j['readinessLevel']),
        fatigue: _intOrNull(j['fatigue']),
        sleep: _intOrNull(j['sleep']),
        musclePain: _intOrNull(j['musclePain']),
        stress: _intOrNull(j['stress']),
        mood: _intOrNull(j['mood']),
        followUp: WellnessFollowUp.tryParse(j['followUp']),
        activeProblems: _list(j['activeProblems'], HealthProblemBrief.fromJson),
      );
}

class BiomedWellnessDay {
  final DateTime date;
  final int totalScore;
  final String? readinessLevel;
  final int fatigue;
  final int sleep;
  final int musclePain;
  final int stress;
  final int mood;
  final String? observations;
  final WellnessFollowUp? followUp;

  const BiomedWellnessDay({
    required this.date,
    required this.totalScore,
    this.readinessLevel,
    required this.fatigue,
    required this.sleep,
    required this.musclePain,
    required this.stress,
    required this.mood,
    this.observations,
    this.followUp,
  });

  factory BiomedWellnessDay.fromJson(Map<String, dynamic> j) => BiomedWellnessDay(
        date: _day(j['date']) ?? DateTime.now(),
        totalScore: _int(j['totalScore']),
        readinessLevel: _str(j['readinessLevel']),
        fatigue: _int(j['fatigue']),
        sleep: _int(j['sleep']),
        musclePain: _int(j['musclePain']),
        stress: _int(j['stress']),
        mood: _int(j['mood']),
        observations: _str(j['observations']),
        followUp: WellnessFollowUp.tryParse(j['followUp']),
      );
}

class HealthProblem {
  final String id;
  final String kind;
  final String? region;
  final String? side;
  final String? tissue;
  final String? mechanism;
  final String diagnosis;
  final String onset;
  final String context;
  final bool adaptiveEquipment;
  final DateTime startDate;
  final DateTime? expectedReturn;
  final String availability;
  final String? restriction;
  final String status;
  final DateTime? closedAt;
  final int timeLossDays;
  final String severity;
  final int day;
  final String specialty;
  final String? createdByName;
  final int notes;

  const HealthProblem({
    required this.id,
    required this.kind,
    this.region,
    this.side,
    this.tissue,
    this.mechanism,
    required this.diagnosis,
    required this.onset,
    required this.context,
    this.adaptiveEquipment = false,
    required this.startDate,
    this.expectedReturn,
    required this.availability,
    this.restriction,
    required this.status,
    this.closedAt,
    this.timeLossDays = 0,
    this.severity = 'none',
    this.day = 1,
    this.specialty = 'physio',
    this.createdByName,
    this.notes = 0,
  });

  bool get isActive => status == 'active';
  bool get isInjury => kind == 'injury';
  String get title => problemTitle(kind, region, side, diagnosis);

  factory HealthProblem.fromJson(Map<String, dynamic> j) => HealthProblem(
        id: '${j['healthProblemId']}',
        kind: '${j['kind'] ?? 'injury'}',
        region: _str(j['region']),
        side: _str(j['side']),
        tissue: _str(j['tissue']),
        mechanism: _str(j['mechanism']),
        diagnosis: '${j['diagnosis'] ?? ''}',
        onset: '${j['onset'] ?? 'sudden'}',
        context: '${j['context'] ?? 'training'}',
        adaptiveEquipment: j['adaptiveEquipment'] == true,
        startDate: _day(j['startDate']) ?? DateTime.now(),
        expectedReturn: _day(j['expectedReturn']),
        availability: '${j['availability'] ?? 'restricted'}',
        restriction: _str(j['restriction']),
        status: '${j['status'] ?? 'active'}',
        closedAt: _day(j['closedAt']),
        timeLossDays: _int(j['timeLossDays']),
        severity: '${j['severity'] ?? 'none'}',
        day: _int(j['day']),
        specialty: '${j['specialty'] ?? 'physio'}',
        createdByName: _str(j['createdByName']),
        notes: _int(j['notes']),
      );
}

/// Campos del formulario de un problema de salud.
class HealthProblemDraft {
  String kind;
  String? region;
  String? side;
  String? tissue;
  String? mechanism;
  String diagnosis;
  String onset;
  String context;
  bool adaptiveEquipment;
  DateTime startDate;
  DateTime? expectedReturn;
  String availability;
  String restriction;

  HealthProblemDraft({
    this.kind = 'injury',
    this.region,
    this.side,
    this.tissue,
    this.mechanism,
    this.diagnosis = '',
    this.onset = 'sudden',
    this.context = 'training',
    this.adaptiveEquipment = false,
    required this.startDate,
    this.expectedReturn,
    this.availability = 'restricted',
    this.restriction = '',
  });

  factory HealthProblemDraft.from(HealthProblem p) => HealthProblemDraft(
        kind: p.kind,
        region: p.region,
        side: p.side,
        tissue: p.tissue,
        mechanism: p.mechanism,
        diagnosis: p.diagnosis,
        onset: p.onset,
        context: p.context,
        adaptiveEquipment: p.adaptiveEquipment,
        startDate: p.startDate,
        expectedReturn: p.expectedReturn,
        availability: p.availability,
        restriction: p.restriction ?? '',
      );

  Map<String, dynamic> toJson() => {
        'kind': kind,
        'region': region,
        'side': side,
        'tissue': tissue,
        'mechanism': mechanism,
        'diagnosis': diagnosis.trim(),
        'onset': onset,
        'context': context,
        'adaptiveEquipment': adaptiveEquipment,
        'startDate': _ymd(startDate),
        'expectedReturn': expectedReturn == null ? null : _ymd(expectedReturn!),
        'availability': availability,
        'restriction': restriction.trim().isEmpty ? null : restriction.trim(),
      };
}

class ClinicalNote {
  final String id;
  final String type;
  final String specialty;
  final String? authorName;
  final bool mine;
  final String? problemId;
  final String? subjective;
  final String? objective;
  final String? plan;
  final DateTime? nextControl;
  final String visibility;
  final DateTime? createdAt;

  const ClinicalNote({
    required this.id,
    required this.type,
    required this.specialty,
    this.authorName,
    this.mine = false,
    this.problemId,
    this.subjective,
    this.objective,
    this.plan,
    this.nextControl,
    this.visibility = 'team',
    this.createdAt,
  });

  bool get isPrivate => visibility == 'private';

  factory ClinicalNote.fromJson(Map<String, dynamic> j) => ClinicalNote(
        id: '${j['clinicalNoteId']}',
        type: '${j['type'] ?? 'general'}',
        specialty: '${j['specialty'] ?? 'physio'}',
        authorName: _str(j['authorName']),
        mine: j['mine'] == true,
        problemId: _str(j['healthProblemId']),
        subjective: _str(j['subjective']),
        objective: _str(j['objective']),
        plan: _str(j['plan']),
        nextControl: _day(j['nextControl']),
        visibility: '${j['visibility'] ?? 'team'}',
        createdAt: _date(j['createdAt']),
      );
}

class ClinicalBackground {
  final String? conditions;
  final String? surgeries;
  final String? allergies;
  final String? medications;
  final String? notes;
  final String? updatedByName;
  final DateTime? updatedAt;

  const ClinicalBackground({
    this.conditions,
    this.surgeries,
    this.allergies,
    this.medications,
    this.notes,
    this.updatedByName,
    this.updatedAt,
  });

  bool get isEmpty => [conditions, surgeries, allergies, medications, notes].every((e) => e == null);

  /// Cuántos apartados tienen algo escrito.
  int get filled => [conditions, surgeries, allergies, medications, notes].where((e) => e != null).length;

  factory ClinicalBackground.fromJson(Map<String, dynamic>? j) => j == null
      ? const ClinicalBackground()
      : ClinicalBackground(
          conditions: _str(j['conditions']),
          surgeries: _str(j['surgeries']),
          allergies: _str(j['allergies']),
          medications: _str(j['medications']),
          notes: _str(j['notes']),
          updatedByName: _str(j['updatedByName']),
          updatedAt: _date(j['updatedAt']),
        );
}

class BiomedAthleteDetail {
  final String athleteId;
  final String organizationId;
  final String name;
  final String? category;
  final int? age;
  final String? dominantHand;
  final List<String> teams;
  final String mySpecialty;
  final String consent;
  final List<BiomedWellnessDay> wellness;
  final ClinicalBackground background;
  final List<HealthProblem> problems;
  final List<ClinicalNote> notes;

  const BiomedAthleteDetail({
    required this.athleteId,
    required this.organizationId,
    required this.name,
    this.category,
    this.age,
    this.dominantHand,
    this.teams = const [],
    this.mySpecialty = 'physio',
    this.consent = 'pending',
    this.wellness = const [],
    this.background = const ClinicalBackground(),
    this.problems = const [],
    this.notes = const [],
  });

  bool get granted => consent == 'granted';
  List<HealthProblem> get activeProblems => problems.where((p) => p.isActive).toList();
  List<HealthProblem> get closedProblems => problems.where((p) => !p.isActive).toList();

  BiomedWellnessDay? get latestWellness => wellness.isEmpty ? null : wellness.last;

  HealthProblem? problem(String? id) {
    for (final p in problems) {
      if (p.id == id) return p;
    }
    return null;
  }

  factory BiomedAthleteDetail.fromJson(Map<String, dynamic> j) => BiomedAthleteDetail(
        athleteId: '${j['athleteId']}',
        organizationId: '${j['organizationId']}',
        name: '${j['name'] ?? ''}',
        category: _str(j['category']),
        age: _intOrNull(j['age']),
        dominantHand: _str(j['dominantHand']),
        teams: _strings(j['teams']),
        mySpecialty: '${j['mySpecialty'] ?? 'physio'}',
        consent: '${j['consent'] ?? 'pending'}',
        wellness: _list(j['wellness'], BiomedWellnessDay.fromJson),
        background: ClinicalBackground.fromJson(j['background'] as Map<String, dynamic>?),
        problems: _list(j['problems'], HealthProblem.fromJson),
        notes: _list(j['notes'], ClinicalNote.fromJson),
      );
}

/// Profesional del equipo biomédico y si el atleta lo autorizó.
class MyBiomedConsent {
  final String organizationId;
  final String organizationName;
  final String professionalId;
  final String professionalName;
  final String specialty;
  final String status;
  final DateTime? decidedAt;

  const MyBiomedConsent({
    required this.organizationId,
    required this.organizationName,
    required this.professionalId,
    required this.professionalName,
    required this.specialty,
    required this.status,
    this.decidedAt,
  });

  bool get pending => status == 'pending';
  bool get granted => status == 'granted';

  factory MyBiomedConsent.fromJson(Map<String, dynamic> j) => MyBiomedConsent(
        organizationId: '${j['organizationId']}',
        organizationName: '${j['organizationName'] ?? ''}',
        professionalId: '${j['professionalId']}',
        professionalName: '${j['professionalName'] ?? ''}',
        specialty: '${j['specialty'] ?? 'physio'}',
        status: '${j['status'] ?? 'pending'}',
        decidedAt: _date(j['decidedAt']),
      );
}

/// Lo que ve el entrenador: disponibilidad e indicación, sin diagnóstico.
class AthleteRestriction {
  final String athleteId;
  final String? athleteName;
  final String kind;
  final String? region;
  final String? side;
  final String availability;
  final String? restriction;
  final DateTime? startDate;
  final DateTime? expectedReturn;
  final String specialty;

  const AthleteRestriction({
    required this.athleteId,
    this.athleteName,
    required this.kind,
    this.region,
    this.side,
    required this.availability,
    this.restriction,
    this.startDate,
    this.expectedReturn,
    this.specialty = 'physio',
  });

  /// La zona si es una lesión; en una enfermedad no se dice cuál.
  String get title => kind == 'injury' && region != null
      ? problemTitle(kind, region, side, '')
      : 'bio.problemaDeSalud'.tr;

  factory AthleteRestriction.fromJson(Map<String, dynamic> j) => AthleteRestriction(
        athleteId: '${j['athleteId']}',
        athleteName: _str(j['athleteName']),
        kind: '${j['kind'] ?? 'injury'}',
        region: _str(j['region']),
        side: _str(j['side']),
        availability: '${j['availability'] ?? 'restricted'}',
        restriction: _str(j['restriction']),
        startDate: _day(j['startDate']),
        expectedReturn: _day(j['expectedReturn']),
        specialty: '${j['specialty'] ?? 'physio'}',
      );
}

// ── Servicio ────────────────────────────────────────────────────────────────

/// Equipo biomédico: profesional (atletas, ficha, lesiones, notas), atleta
/// (autorizaciones) y entrenador (restricciones de sus atletas).
class BiomedService {
  BiomedService._();
  static final BiomedService instance = BiomedService._();

  String get _base => '${AppConfig.baseUrl}/v1/biomed';
  String get _me => '${AppConfig.baseUrl}/v1/me/biomed';

  /// "Hoy" lo decide el backend con la zona horaria del dispositivo.
  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'X-Time-Zone': TimeZoneService.instance.timeZone,
      };

  Future<OrgResult<List<BiomedMembership>>> myMemberships() => _call(
        () => HttpLogger.get(Uri.parse('$_base/me'), headers: _headers, showErrorNotices: false),
        (d) => _list(d, BiomedMembership.fromJson),
        'bio.err.cargar'.tr,
      );

  Future<OrgResult<List<BiomedAthleteRow>>> athletes(String orgId) => _call(
        () => HttpLogger.get(Uri.parse('$_base/organizations/$orgId/athletes'), headers: _headers, showErrorNotices: false),
        (d) => _list(d, BiomedAthleteRow.fromJson),
        'bio.err.cargar'.tr,
      );

  Future<OrgResult<BiomedAthleteDetail>> athlete(String orgId, String athleteId) => _call(
        () => HttpLogger.get(Uri.parse('$_base/organizations/$orgId/athletes/$athleteId'),
            headers: _headers, showErrorNotices: false),
        (d) => BiomedAthleteDetail.fromJson(d as Map<String, dynamic>),
        'bio.err.cargar'.tr,
      );

  Future<OrgResult<HealthProblem>> saveProblem(String orgId, String athleteId, HealthProblemDraft draft,
          {String? problemId}) =>
      _call(
        () {
          final body = jsonEncode(draft.toJson());
          return problemId == null
              ? HttpLogger.post(Uri.parse('$_base/organizations/$orgId/athletes/$athleteId/problems'),
                  headers: _headers, body: body, showErrorNotices: false)
              : HttpLogger.put(Uri.parse('$_base/problems/$problemId'),
                  headers: _headers, body: body, showErrorNotices: false);
        },
        (d) => HealthProblem.fromJson(d as Map<String, dynamic>),
        'bio.err.guardar'.tr,
      );

  Future<OrgResult<HealthProblem>> closeProblem(String problemId, {DateTime? date}) => _call(
        () => HttpLogger.post(Uri.parse('$_base/problems/$problemId/close'),
            headers: _headers,
            body: jsonEncode({'date': date == null ? null : _ymd(date)}),
            showErrorNotices: false),
        (d) => HealthProblem.fromJson(d as Map<String, dynamic>),
        'bio.err.guardar'.tr,
      );

  Future<OrgResult<ClinicalNote>> saveNote(
    String orgId,
    String athleteId, {
    String? noteId,
    required String type,
    String? problemId,
    String? subjective,
    String? objective,
    String? plan,
    DateTime? nextControl,
    required String visibility,
  }) =>
      _call(
        () {
          final body = jsonEncode({
            'type': type,
            'healthProblemId': problemId,
            'subjective': subjective,
            'objective': objective,
            'plan': plan,
            'nextControl': nextControl == null ? null : _ymd(nextControl),
            'visibility': visibility,
          });
          return noteId == null
              ? HttpLogger.post(Uri.parse('$_base/organizations/$orgId/athletes/$athleteId/notes'),
                  headers: _headers, body: body, showErrorNotices: false)
              : HttpLogger.put(Uri.parse('$_base/notes/$noteId'), headers: _headers, body: body, showErrorNotices: false);
        },
        (d) => ClinicalNote.fromJson(d as Map<String, dynamic>),
        'bio.err.guardar'.tr,
      );

  Future<OrgResult<ClinicalBackground>> saveBackground(String orgId, String athleteId, Map<String, String?> fields) =>
      _call(
        () => HttpLogger.put(Uri.parse('$_base/organizations/$orgId/athletes/$athleteId/background'),
            headers: _headers, body: jsonEncode(fields), showErrorNotices: false),
        (d) => ClinicalBackground.fromJson(d as Map<String, dynamic>),
        'bio.err.guardar'.tr,
      );

  // ── Atleta ──
  Future<OrgResult<List<MyBiomedConsent>>> myConsents() => _call(
        () => HttpLogger.get(Uri.parse('$_me/consents'), headers: _headers, showErrorNotices: false),
        (d) => _list(d, MyBiomedConsent.fromJson),
        'bio.err.cargar'.tr,
      );

  Future<OrgResult<List<MyBiomedConsent>>> decide(MyBiomedConsent c, {required bool grant}) => _call(
        () => HttpLogger.put(Uri.parse('$_me/consents'),
            headers: _headers,
            body: jsonEncode({'organizationId': c.organizationId, 'professionalId': c.professionalId, 'grant': grant}),
            showErrorNotices: false),
        (d) => _list(d, MyBiomedConsent.fromJson),
        'bio.err.guardar'.tr,
      );

  // ── Entrenador ──
  Future<OrgResult<List<AthleteRestriction>>> athleteRestrictions(String athleteId) => _call(
        () => HttpLogger.get(Uri.parse('${AppConfig.baseUrl}/v1/athletes/$athleteId/health-restrictions'),
            headers: _headers, showErrorNotices: false),
        (d) => _list(d, AthleteRestriction.fromJson),
        'bio.err.cargar'.tr,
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

/// Enlace del correo de invitación al equipo biomédico para quien aún no tiene
/// cuenta (web: `?equipo=biomedico&email=...`): abre el registro con el correo
/// y el rol de profesional de la salud ya elegidos.
abstract final class BiomedLaunch {
  static bool pending = false;
  static String? email;

  static void read() {
    if (!kIsWeb || pending) return;
    final q = Uri.base.queryParameters;
    if (q['equipo'] != 'biomedico') return;
    pending = true;
    final e = q['email']?.trim();
    email = e == null || e.isEmpty || e.length > 200 ? null : e;
  }

  static void clear() {
    pending = false;
    email = null;
  }
}
