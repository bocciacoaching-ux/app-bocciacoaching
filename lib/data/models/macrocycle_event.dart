/// Evento dentro de un macrociclo (competencias, concentraciones, campus, etc.).
///
/// Ajustado al swagger: macrocycleEventId es String (coincide con
/// MacrocycleEventResponseDto del backend).
class MacrocycleEvent {
  final String id;
  final String? macrocycleEventId;
  final String name;
  final EventType type;
  final DateTime startDate;
  final DateTime endDate;
  final String? location;
  /// Ciudad del catálogo geográfico: municipio DIVIPOLA, ISO 3166-2 o país.
  final String? placeCode;
  final String? notes;
  final String? macrocycleId;

  /// Alcance del evento: local, regional, nacional o internacional.
  final EventLevel? level;

  /// Evento del macrociclo general del equipo del que viene (null = propio del atleta).
  final String? teamEventId;

  const MacrocycleEvent({
    required this.id,
    this.macrocycleEventId,
    required this.name,
    required this.type,
    required this.startDate,
    required this.endDate,
    this.location,
    this.placeCode,
    this.notes,
    this.macrocycleId,
    this.level,
    this.teamEventId,
  });

  /// Duración del evento en días.
  int get durationDays => endDate.difference(startDate).inDays + 1;

  MacrocycleEvent copyWith({
    String? id,
    String? macrocycleEventId,
    String? name,
    EventType? type,
    DateTime? startDate,
    DateTime? endDate,
    String? location,
    String? placeCode,
    String? notes,
    String? macrocycleId,
    EventLevel? level,
    bool clearLevel = false,
  }) {
    return MacrocycleEvent(
      id: id ?? this.id,
      macrocycleEventId: macrocycleEventId ?? this.macrocycleEventId,
      name: name ?? this.name,
      type: type ?? this.type,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      location: location ?? this.location,
      placeCode: placeCode ?? this.placeCode,
      notes: notes ?? this.notes,
      macrocycleId: macrocycleId ?? this.macrocycleId,
      level: clearLevel ? null : (level ?? this.level),
      teamEventId: teamEventId,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'macrocycleEventId': macrocycleEventId,
        'name': name,
        'type': type.name,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate.toIso8601String(),
        'location': location,
        'placeCode': placeCode,
        'notes': notes,
        'macrocycleId': macrocycleId,
        'level': level?.name,
      };

  /// JSON para CreateMacrocycleEventDto (sin id, macrocycleEventId, macrocycleId).
  Map<String, dynamic> toCreateJson() => {
        'name': name,
        'type': type.name,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate.toIso8601String(),
        'location': location,
        'placeCode': placeCode,
        'notes': notes,
        'level': level?.name,
      };

  factory MacrocycleEvent.fromJson(Map<String, dynamic> json) {
    return MacrocycleEvent(
      id: (json['macrocycleEventId'] ?? json['id'] ?? '').toString(),
      macrocycleEventId: json['macrocycleEventId']?.toString(),
      name: json['name'] as String,
      type: EventType.parse(json['type']?.toString()),
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: DateTime.parse(json['endDate'] as String),
      location: json['location'] as String?,
      placeCode: json['placeCode']?.toString(),
      notes: json['notes'] as String?,
      macrocycleId: json['macrocycleId']?.toString(),
      level: EventLevel.parse(json['level']?.toString()),
      teamEventId: json['teamEventId']?.toString(),
    );
  }
}

/// Alcance de un evento.
enum EventLevel {
  local('Local'),
  regional('Regional'),
  nacional('Nacional'),
  internacional('Internacional');

  final String label;
  const EventLevel(this.label);

  /// Nivel a partir del texto de la API (null si no tiene).
  static EventLevel? parse(String? value) {
    final key = (value ?? '')
        .trim()
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o');
    for (final l in EventLevel.values) {
      if (l.name == key) return l;
    }
    return null;
  }
}

/// Tipos de evento en el macrociclo.
enum EventType {
  competencia('Competencia'),
  concentracion('Concentración'),
  campus('Campus'),
  evaluacion('Evaluación'),
  descanso('Descanso'),
  controlTecnico('Control técnico'),
  intercambio('Intercambio'),
  otro('Otro');

  final String label;
  const EventType(this.label);

  /// Tipo a partir del texto de la API; los desconocidos quedan como "otro".
  static EventType parse(String? value) {
    final key = (value ?? '').trim().toLowerCase();
    for (final t in EventType.values) {
      if (t.name.toLowerCase() == key) return t;
    }
    return EventType.otro;
  }
}
