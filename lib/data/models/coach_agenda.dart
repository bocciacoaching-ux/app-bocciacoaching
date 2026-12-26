/// Agenda del entrenador (`/api/v1/coach/agenda`): sus actividades propias y
/// las sesiones que programó a sus atletas.
library;

import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';

String _s(Object? v) => v?.toString() ?? '';
int _i(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
DateTime? _date(Object? v) => v == null ? null : DateTime.tryParse(v.toString());
List<Map<String, dynamic>> _list(Object? v) => v is List ? v.whereType<Map<String, dynamic>>().toList() : [];

DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Tipos de actividad del entrenador.
enum ActivityType {
  reunion('reunion', Symbols.groups_2_rounded),
  viaje('viaje', Symbols.flight_takeoff_rounded),
  competencia('competencia', Symbols.emoji_events_rounded),
  administrativo('administrativo', Symbols.folder_open_rounded),
  formacion('formacion', Symbols.school_rounded),
  personal('personal', Symbols.person_outline_rounded),
  otro('otro', Symbols.event_note_rounded);

  final String key;
  final IconData icon;
  const ActivityType(this.key, this.icon);

  /// Nombre en el idioma de la app.
  String get label => 'actType.$key'.tr;

  Color get color => switch (this) {
        ActivityType.reunion => AppColors.primary,
        ActivityType.viaje => AppColors.chart6,
        ActivityType.competencia => AppColors.planCompetition,
        ActivityType.administrativo => AppColors.iconMuted,
        ActivityType.formacion => AppColors.chart4,
        ActivityType.personal => AppColors.chart2,
        ActivityType.otro => AppColors.primaryStrong,
      };

  static ActivityType parse(String? k) => ActivityType.values.firstWhere((t) => t.key == k, orElse: () => ActivityType.otro);
}

class CoachActivity {
  String? id;
  String? teamId;
  String title;
  ActivityType type;
  DateTime startAt;
  DateTime endAt;
  bool allDay;
  String? location;
  String? notes;

  CoachActivity({
    this.id,
    this.teamId,
    required this.title,
    required this.type,
    required this.startAt,
    required this.endAt,
    this.allDay = false,
    this.location,
    this.notes,
  });

  /// ¿Ocupa este día?
  bool onDay(DateTime day) {
    final d = dayOnly(day);
    return !dayOnly(startAt).isAfter(d) && !dayOnly(endAt).isBefore(d);
  }

  factory CoachActivity.fromJson(Map<String, dynamic> j) => CoachActivity(
        id: j['activityId']?.toString(),
        teamId: j['teamId']?.toString(),
        title: _s(j['title']),
        type: ActivityType.parse(j['type']?.toString()),
        startAt: _date(j['startAt']) ?? DateTime.now(),
        endAt: _date(j['endAt']) ?? DateTime.now(),
        allDay: j['allDay'] == true,
        location: j['location']?.toString(),
        notes: j['notes']?.toString(),
      );

  Map<String, dynamic> toJson() {
    String iso(DateTime d) => DateTime(d.year, d.month, d.day, d.hour, d.minute).toIso8601String();
    return {
      'teamId': teamId,
      'title': title,
      'type': type.key,
      'startAt': iso(startAt),
      'endAt': iso(endAt),
      'allDay': allDay,
      'location': location,
      'notes': notes,
    };
  }
}

class AgendaSession {
  final String id;
  final String microcycleId;
  final String macrocycleId;
  final String athleteId;
  final String athleteName;
  final String macrocycleName;
  final int microcycleNumber;
  final String microcycleType;
  final DateTime date;
  final String dayOfWeek;
  final String status;
  final int duration;
  final int throws;
  final int parts;
  final bool hasTheory;

  /// Hora programada ("HH:mm"); puede haber varias sesiones el mismo día.
  final String? scheduledTime;

  /// Lanzamientos de las tandas ya hechas.
  final int doneThrows;

  /// Bloques en orden con sus lanzamientos (barra de reparto).
  final List<AgendaBlock> blocks;

  const AgendaSession({
    required this.id,
    required this.microcycleId,
    required this.macrocycleId,
    required this.athleteId,
    required this.athleteName,
    required this.macrocycleName,
    required this.microcycleNumber,
    required this.microcycleType,
    required this.date,
    required this.dayOfWeek,
    required this.status,
    required this.duration,
    required this.throws,
    required this.parts,
    required this.hasTheory,
    this.scheduledTime,
    this.doneThrows = 0,
    this.blocks = const [],
  });

  /// Aún no se inicia: se puede mover de día.
  bool get canMove => !isDone && !inProgress && !cancelled;

  String get statusKey => status.trim().toLowerCase();
  bool get isDone => statusKey == 'terminada' || statusKey == 'finalizada';
  bool get inProgress => statusKey == 'en_proceso';
  bool get cancelled => statusKey == 'cancelada';

  (String, Color, IconData) get statusInfo => isDone
      ? ('comp.estado.done'.tr, AppColors.success, Symbols.check_circle_rounded)
      : inProgress
          ? ('ic.enCurso'.tr, AppColors.inProgress, Symbols.timelapse_rounded)
          : cancelled
              ? ('ic.estCancelada'.tr, AppColors.error, Symbols.cancel_rounded)
              : ('ic.estProgramada'.tr, AppColors.primary, Symbols.event_available_rounded);

  factory AgendaSession.fromJson(Map<String, dynamic> j) => AgendaSession(
        id: _s(j['trainingSessionId']),
        microcycleId: _s(j['microcycleId']),
        macrocycleId: _s(j['macrocycleId']),
        athleteId: _s(j['athleteId']),
        athleteName: _s(j['athleteName']),
        macrocycleName: _s(j['macrocycleName']),
        microcycleNumber: _i(j['microcycleNumber']),
        microcycleType: _s(j['microcycleType']),
        date: dayOnly(_date(j['date']) ?? DateTime.now()),
        dayOfWeek: _s(j['dayOfWeek']),
        status: _s(j['status']),
        duration: _i(j['duration']),
        throws: _i(j['throws']),
        parts: _i(j['parts']),
        hasTheory: j['hasTheory'] == true,
        scheduledTime: (j['scheduledTime']?.toString() ?? '').isEmpty ? null : j['scheduledTime'].toString(),
        doneThrows: _i(j['doneThrows']),
        blocks: [
          for (final b in (j['blocks'] as List? ?? const []).whereType<Map>())
            AgendaBlock(_s(b['name']), _i(b['throws']), isTheory: b['isTheory'] == true),
        ],
      );
}

/// Bloque de una sesión en la agenda.
class AgendaBlock {
  final String name;
  final int throws;
  final bool isTheory;
  const AgendaBlock(this.name, this.throws, {this.isTheory = false});
}

class AgendaMicro {
  final String microcycleId;
  final String macrocycleId;
  final String athleteId;
  final String athleteName;
  final String macrocycleName;
  final int number;
  final String type;
  final DateTime startDate;
  final DateTime endDate;

  /// Días (1 = lunes … 7 = domingo) en que el atleta dijo que no puede entrenar.
  final List<int> unavailableDays;

  /// Máximo de sesiones por día que indicó el atleta (índice 0 = lunes). Vacío si no la definió.
  final List<int> maxSessionsPerDay;

  bool isUnavailable(int dayOfWeek) => unavailableDays.contains(dayOfWeek);

  /// Máximo de sesiones ese día (null si el atleta no definió su disponibilidad).
  int? maxSessionsOn(int dayOfWeek) =>
      maxSessionsPerDay.length == 7 && dayOfWeek >= 1 && dayOfWeek <= 7 ? maxSessionsPerDay[dayOfWeek - 1] : null;

  const AgendaMicro({
    required this.microcycleId,
    required this.macrocycleId,
    required this.athleteId,
    required this.athleteName,
    required this.macrocycleName,
    required this.number,
    required this.type,
    required this.startDate,
    required this.endDate,
    this.unavailableDays = const [],
    this.maxSessionsPerDay = const [],
  });

  bool contains(DateTime day) {
    final d = dayOnly(day);
    return !dayOnly(startDate).isAfter(d) && !dayOnly(endDate).isBefore(d);
  }

  factory AgendaMicro.fromJson(Map<String, dynamic> j) => AgendaMicro(
        microcycleId: _s(j['microcycleId']),
        macrocycleId: _s(j['macrocycleId']),
        athleteId: _s(j['athleteId']),
        athleteName: _s(j['athleteName']),
        macrocycleName: _s(j['macrocycleName']),
        number: _i(j['number']),
        type: _s(j['type']),
        startDate: dayOnly(_date(j['startDate']) ?? DateTime.now()),
        endDate: dayOnly(_date(j['endDate']) ?? DateTime.now()),
        unavailableDays: (j['unavailableDays'] as List? ?? const []).map((e) => (e as num).toInt()).toList(),
        maxSessionsPerDay: (j['maxSessionsPerDay'] as List? ?? const []).map((e) => (e as num).toInt()).toList(),
      );
}

class CoachAgenda {
  final List<CoachActivity> activities;
  final List<AgendaSession> sessions;
  final List<AgendaMicro> microcycles;
  const CoachAgenda({this.activities = const [], this.sessions = const [], this.microcycles = const []});

  factory CoachAgenda.fromJson(Map<String, dynamic> j) => CoachAgenda(
        activities: _list(j['activities']).map(CoachActivity.fromJson).toList(),
        sessions: _list(j['sessions']).map(AgendaSession.fromJson).toList(),
        microcycles: _list(j['microcycles']).map(AgendaMicro.fromJson).toList(),
      );
}
