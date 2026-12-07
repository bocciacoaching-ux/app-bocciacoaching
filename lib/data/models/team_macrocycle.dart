/// Macrociclo general del equipo (`/api/v1/team-macrocycles`): el calendario
/// de la temporada con todos los eventos y los atletas que van a cada uno. A
/// partir de él se generan los macrociclos individuales.
library;

import 'macrocycle_event.dart';

String _s(Object? v) => v?.toString() ?? '';
int _i(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
DateTime? _date(Object? v) => v == null ? null : DateTime.tryParse(v.toString());
DateTime _day(Object? v) {
  final d = _date(v) ?? DateTime.now();
  return DateTime(d.year, d.month, d.day);
}

List<Map<String, dynamic>> _list(Object? v) =>
    v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];
String _iso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}T00:00:00';

class TeamMacroAthlete {
  final String athleteId;
  final String name;
  final String? category;
  final String? macrocycleId;
  final DateTime? syncedAt;
  final int eventCount;

  const TeamMacroAthlete({
    required this.athleteId,
    required this.name,
    this.category,
    this.macrocycleId,
    this.syncedAt,
    this.eventCount = 0,
  });

  bool get generated => macrocycleId != null && macrocycleId!.isNotEmpty;

  factory TeamMacroAthlete.fromJson(Map<String, dynamic> j) => TeamMacroAthlete(
        athleteId: _s(j['athleteId']),
        name: _s(j['athleteName']),
        category: j['category']?.toString(),
        macrocycleId: j['macrocycleId']?.toString(),
        syncedAt: _date(j['syncedAt']),
        eventCount: _i(j['eventCount']),
      );
}

class TeamMacroEvent {
  /// null = evento nuevo (aún sin guardar).
  final String? id;
  final String name;
  final EventType type;
  final EventLevel? level;
  final DateTime startDate;
  final DateTime endDate;
  final String? location;
  /// Ciudad del catálogo geográfico: municipio DIVIPOLA, ISO 3166-2 o país.
  final String? placeCode;
  final String? notes;

  /// Atletas que van. Vacío = todos los del macrociclo general.
  final List<String> athleteIds;

  const TeamMacroEvent({
    this.id,
    required this.name,
    required this.type,
    this.level,
    required this.startDate,
    required this.endDate,
    this.location,
    this.placeCode,
    this.notes,
    this.athleteIds = const [],
  });

  bool get allAthletes => athleteIds.isEmpty;
  int get durationDays => endDate.difference(startDate).inDays + 1;

  /// ¿Va el atleta [id] a este evento?
  bool includes(String athleteId) => athleteIds.isEmpty || athleteIds.contains(athleteId);

  factory TeamMacroEvent.fromJson(Map<String, dynamic> j) => TeamMacroEvent(
        id: j['teamMacrocycleEventId']?.toString(),
        name: _s(j['name']),
        type: EventType.parse(j['type']?.toString()),
        level: EventLevel.parse(j['level']?.toString()),
        startDate: _day(j['startDate']),
        endDate: _day(j['endDate']),
        location: j['location']?.toString(),
        placeCode: j['placeCode']?.toString(),
        notes: j['notes']?.toString(),
        athleteIds: (j['athleteIds'] is List) ? (j['athleteIds'] as List).map((e) => '$e').toList() : const [],
      );

  Map<String, dynamic> toJson() => {
        if (id != null) 'teamMacrocycleEventId': id,
        'name': name,
        'type': type.name,
        'level': level?.name,
        'startDate': _iso(startDate),
        'endDate': _iso(endDate),
        'location': location,
        'placeCode': placeCode,
        'notes': notes,
        'athleteIds': athleteIds,
      };

  TeamMacroEvent copyWith({List<String>? athleteIds}) => TeamMacroEvent(
        id: id,
        name: name,
        type: type,
        level: level,
        startDate: startDate,
        endDate: endDate,
        location: location,
        placeCode: placeCode,
        notes: notes,
        athleteIds: athleteIds ?? this.athleteIds,
      );
}

class TeamMacrocycle {
  final String? id;
  final String teamId;
  final String name;
  final DateTime startDate;
  final DateTime endDate;
  final String? notes;
  final String? planningModel;
  final DateTime? generatedAt;
  final List<TeamMacroAthlete> athletes;
  final List<TeamMacroEvent> events;

  const TeamMacrocycle({
    this.id,
    required this.teamId,
    required this.name,
    required this.startDate,
    required this.endDate,
    this.notes,
    this.planningModel,
    this.generatedAt,
    this.athletes = const [],
    this.events = const [],
  });

  factory TeamMacrocycle.fromJson(Map<String, dynamic> j) => TeamMacrocycle(
        id: j['teamMacrocycleId']?.toString(),
        teamId: _s(j['teamId']),
        name: _s(j['name']),
        startDate: _day(j['startDate']),
        endDate: _day(j['endDate']),
        notes: j['notes']?.toString(),
        planningModel: j['planningModel']?.toString(),
        generatedAt: _date(j['generatedAt']),
        athletes: _list(j['athletes']).map(TeamMacroAthlete.fromJson).toList(),
        events: _list(j['events']).map(TeamMacroEvent.fromJson).toList()
          ..sort((a, b) => a.startDate.compareTo(b.startDate)),
      );

  /// Cuerpo de `POST` / `PUT` (macrociclo completo).
  Map<String, dynamic> toSaveJson({required List<String> athleteIds}) => {
        'teamId': teamId,
        'name': name,
        'startDate': _iso(startDate),
        'endDate': _iso(endDate),
        'notes': notes,
        'planningModel': planningModel,
        'athleteIds': athleteIds,
        'events': events.map((e) => e.toJson()).toList(),
      };
}

class TeamMacrocycleSummary {
  final String id;
  final String name;
  final DateTime startDate;
  final DateTime endDate;
  final int athleteCount;
  final int eventCount;
  final int generatedCount;
  final DateTime? generatedAt;

  const TeamMacrocycleSummary({
    required this.id,
    required this.name,
    required this.startDate,
    required this.endDate,
    this.athleteCount = 0,
    this.eventCount = 0,
    this.generatedCount = 0,
    this.generatedAt,
  });

  factory TeamMacrocycleSummary.fromJson(Map<String, dynamic> j) => TeamMacrocycleSummary(
        id: _s(j['teamMacrocycleId']),
        name: _s(j['name']),
        startDate: _day(j['startDate']),
        endDate: _day(j['endDate']),
        athleteCount: _i(j['athleteCount']),
        eventCount: _i(j['eventCount']),
        generatedCount: _i(j['generatedCount']),
        generatedAt: _date(j['generatedAt']),
      );
}

class TeamMacroGenerateItem {
  final String athleteId;
  final String athleteName;
  final String? macrocycleId;

  /// creado | actualizado | sin_cambios | omitido
  final String action;
  final String message;

  const TeamMacroGenerateItem(this.athleteId, this.athleteName, this.macrocycleId, this.action, this.message);

  factory TeamMacroGenerateItem.fromJson(Map<String, dynamic> j) => TeamMacroGenerateItem(
        _s(j['athleteId']),
        _s(j['athleteName']),
        j['macrocycleId']?.toString(),
        _s(j['action']),
        _s(j['message']),
      );
}

class TeamMacroGenerateResult {
  final int created;
  final int updated;
  final int skipped;
  final List<TeamMacroGenerateItem> items;

  const TeamMacroGenerateResult(this.created, this.updated, this.skipped, this.items);

  factory TeamMacroGenerateResult.fromJson(Map<String, dynamic> j) => TeamMacroGenerateResult(
        _i(j['created']),
        _i(j['updated']),
        _i(j['skipped']),
        _list(j['items']).map(TeamMacroGenerateItem.fromJson).toList(),
      );
}
