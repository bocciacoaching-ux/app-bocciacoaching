import 'package:get/get.dart';
import 'macrocycle_event.dart';
import 'mesocycle.dart';
import 'microcycle.dart';

/// Modelo principal del macrociclo de entrenamiento.
///
/// Un macrociclo está asociado a un atleta y define un período de
/// planificación deportiva con fecha de inicio y fin, eventos,
/// etapas (períodos), mesociclos y microciclos calculados.
///
/// Ajustado al swagger: macrocycleId es String.
class Macrocycle {
  final String id;
  final String? macrocycleId;
  final String athleteId;
  final String athleteName;
  final String name;
  final DateTime startDate;
  final DateTime endDate;
  final String? coachId;
  final String? teamId;
  final List<MacrocycleEvent> events;
  final List<MacrocyclePeriod> periods;
  final List<Mesocycle> mesocycles;
  final List<Microcycle> microcycles;
  final String? notes;
  final DateTime createdAt;
  final DateTime? updatedAt;

  /// "bloques" (ATR) o "clasico". Si es null se deduce de los mesociclos.
  final String? planningModel;

  /// Conteos que trae la lista liviana (GetTeamOverview), donde no vienen
  /// las semanas ni los mesociclos.
  final int? summaryWeekCount;
  final int? summaryMesocycleCount;

  /// Archivado (historial por temporada). Un atleta tiene un solo macro activo.
  final DateTime? archivedAt;

  /// Entrenador que edita el macro (los demás entrenadores del atleta lo ven).
  final String? editorName;

  bool get isArchived => archivedAt != null;

  const Macrocycle({
    required this.id,
    this.macrocycleId,
    required this.athleteId,
    required this.athleteName,
    required this.name,
    required this.startDate,
    required this.endDate,
    this.coachId,
    this.teamId,
    this.events = const [],
    this.periods = const [],
    this.mesocycles = const [],
    this.microcycles = const [],
    this.notes,
    required this.createdAt,
    this.updatedAt,
    this.planningModel,
    this.summaryWeekCount,
    this.summaryMesocycleCount,
    this.archivedAt,
    this.editorName,
  });

  static const blockModel = 'bloques';
  static const classicModel = 'clasico';

  /// `true` si solo tiene el resumen (falta pedir el detalle completo).
  bool get isSummary => microcycles.isEmpty && summaryWeekCount != null;

  /// Semanas (microciclos) del macrociclo.
  int get weekCount => microcycles.isNotEmpty ? microcycles.length : (summaryWeekCount ?? totalWeeks);

  int get mesocycleCount => mesocycles.isNotEmpty ? mesocycles.length : (summaryMesocycleCount ?? 0);

  /// Planificación por bloques (acumulación, transformación, realización).
  bool get isBlockModel {
    if (mesocycles.isNotEmpty) {
      return mesocycles.any((m) =>
          m.type == MesocycleType.acumulacion ||
          m.type == MesocycleType.transformacion ||
          m.type == MesocycleType.realizacion);
    }
    return planningModel == blockModel;
  }

  /// Número total de semanas del macrociclo.
  int get totalWeeks =>
      endDate.difference(startDate).inDays ~/ 7 +
      (endDate.difference(startDate).inDays % 7 > 0 ? 1 : 0);

  /// Duración total en días.
  int get totalDays => endDate.difference(startDate).inDays + 1;

  Macrocycle copyWith({
    String? id,
    String? macrocycleId,
    String? athleteId,
    String? athleteName,
    String? name,
    DateTime? startDate,
    DateTime? endDate,
    String? coachId,
    String? teamId,
    List<MacrocycleEvent>? events,
    List<MacrocyclePeriod>? periods,
    List<Mesocycle>? mesocycles,
    List<Microcycle>? microcycles,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? planningModel,
  }) {
    return Macrocycle(
      id: id ?? this.id,
      macrocycleId: macrocycleId ?? this.macrocycleId,
      athleteId: athleteId ?? this.athleteId,
      athleteName: athleteName ?? this.athleteName,
      name: name ?? this.name,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      coachId: coachId ?? this.coachId,
      teamId: teamId ?? this.teamId,
      events: events ?? this.events,
      periods: periods ?? this.periods,
      mesocycles: mesocycles ?? this.mesocycles,
      microcycles: microcycles ?? this.microcycles,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      planningModel: planningModel ?? this.planningModel,
      summaryWeekCount: summaryWeekCount,
      summaryMesocycleCount: summaryMesocycleCount,
      archivedAt: archivedAt,
      editorName: editorName,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'macrocycleId': macrocycleId,
        'athleteId': athleteId,
        'athleteName': athleteName,
        'name': name,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate.toIso8601String(),
        'coachId': coachId,
        'teamId': teamId,
        'events': events.map((e) => e.toJson()).toList(),
        'periods': periods.map((p) => p.toJson()).toList(),
        'mesocycles': mesocycles.map((m) => m.toJson()).toList(),
        'microcycles': microcycles.map((m) => m.toJson()).toList(),
        'notes': notes,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt?.toIso8601String(),
        if (planningModel != null) 'planningModel': planningModel,
        if (summaryWeekCount != null) 'weekCount': summaryWeekCount,
        if (summaryMesocycleCount != null) 'mesocycleCount': summaryMesocycleCount,
        if (archivedAt != null) 'archivedAt': archivedAt!.toIso8601String(),
        if (editorName != null) 'editorName': editorName,
      };

  factory Macrocycle.fromJson(Map<String, dynamic> json) {
    return Macrocycle(
      id: (json['macrocycleId'] ?? json['id'] ?? '').toString(),
      macrocycleId: json['macrocycleId']?.toString(),
      athleteId: json['athleteId']?.toString() ?? '',
      athleteName: json['athleteName'] as String? ?? '',
      name: json['name'] as String,
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: DateTime.parse(json['endDate'] as String),
      coachId: json['coachId']?.toString(),
      teamId: json['teamId']?.toString(),
      events: (json['events'] as List<dynamic>?)
              ?.map((e) =>
                  MacrocycleEvent.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      periods: (json['periods'] as List<dynamic>?)
              ?.map((p) =>
                  MacrocyclePeriod.fromJson(p as Map<String, dynamic>))
              .toList() ??
          [],
      mesocycles: (json['mesocycles'] as List<dynamic>?)
              ?.map(
                  (m) => Mesocycle.fromJson(m as Map<String, dynamic>))
              .toList() ??
          [],
      microcycles: (json['microcycles'] as List<dynamic>?)
              ?.map(
                  (m) => Microcycle.fromJson(m as Map<String, dynamic>))
              .toList() ??
          [],
      notes: json['notes'] as String?,
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ?? DateTime.now(),
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'] as String)
          : null,
      planningModel: json['planningModel']?.toString(),
      summaryWeekCount: (json['weekCount'] as num?)?.toInt(),
      summaryMesocycleCount: (json['mesocycleCount'] as num?)?.toInt(),
      archivedAt: DateTime.tryParse(json['archivedAt']?.toString() ?? ''),
      editorName: json['editorName']?.toString(),
    );
  }
}

/// Período / etapa del macrociclo (Preparatorio General, Preparatorio
/// Especial, Competitivo, Transición).
class MacrocyclePeriod {
  final String? macrocyclePeriodId;
  final String name;
  final PeriodType type;
  final DateTime startDate;
  final DateTime endDate;
  final int weeks;
  final String? macrocycleId;

  const MacrocyclePeriod({
    this.macrocyclePeriodId,
    required this.name,
    required this.type,
    required this.startDate,
    required this.endDate,
    required this.weeks,
    this.macrocycleId,
  });

  MacrocyclePeriod copyWith({
    String? macrocyclePeriodId,
    String? name,
    PeriodType? type,
    DateTime? startDate,
    DateTime? endDate,
    int? weeks,
    String? macrocycleId,
  }) {
    return MacrocyclePeriod(
      macrocyclePeriodId: macrocyclePeriodId ?? this.macrocyclePeriodId,
      name: name ?? this.name,
      type: type ?? this.type,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      weeks: weeks ?? this.weeks,
      macrocycleId: macrocycleId ?? this.macrocycleId,
    );
  }

  Map<String, dynamic> toJson() => {
        'macrocyclePeriodId': macrocyclePeriodId,
        'name': name,
        'type': type.name,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate.toIso8601String(),
        'weeks': weeks,
        'macrocycleId': macrocycleId,
      };

  factory MacrocyclePeriod.fromJson(Map<String, dynamic> json) {
    return MacrocyclePeriod(
      macrocyclePeriodId: json['macrocyclePeriodId']?.toString(),
      name: json['name'] as String,
      type: PeriodType.parse(json['type']?.toString()),
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: DateTime.parse(json['endDate'] as String),
      weeks: (json['weeks'] as num?)?.toInt() ?? 0,
      macrocycleId: json['macrocycleId']?.toString(),
    );
  }
}

/// Tipos de períodos del macrociclo.
enum PeriodType {
  preparatorioGeneral('Preparatorio General'),
  preparatorioEspecial('Preparatorio Especial'),
  competitivo('Competitivo'),
  transicion('Transición'),

  /// Etapa de la planificación por bloques (acumulación → transformación → realización).
  etapa('Etapa ATR');

  final String defaultLabel;
  const PeriodType(this.defaultLabel);

  /// Nombre en el idioma de la app.
  String get label => 'period.$name'.tr;

  /// Tipo a partir del texto de la API. El backend guarda la etapa
  /// "Preparatorio Especial" como `precompetitivo`.
  static PeriodType parse(String? value) {
    switch ((value ?? '').trim().toLowerCase()) {
      case 'preparatorioespecial':
      case 'precompetitivo':
        return PeriodType.preparatorioEspecial;
      case 'competitivo':
        return PeriodType.competitivo;
      case 'transicion':
      case 'transición':
        return PeriodType.transicion;
      case 'etapa':
        return PeriodType.etapa;
      default:
        return PeriodType.preparatorioGeneral;
    }
  }
}
