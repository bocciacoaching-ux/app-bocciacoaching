import 'package:get/get.dart';
import '../../core/services/planning_names_service.dart';

/// Distribución porcentual de entrenamiento para un microciclo.
class TrainingDistribution {
  final double fisicaGeneral;
  final double fisicaEspecial;
  final double tecnica;
  final double tactica;
  final double teorica;
  final double psicologica;

  const TrainingDistribution({
    this.fisicaGeneral = 0.0,
    this.fisicaEspecial = 0.0,
    this.tecnica = 0.0,
    this.tactica = 0.0,
    this.teorica = 0.0,
    this.psicologica = 0.0,
  });

  /// Total debe sumar 1.0 (100%).
  double get total =>
      fisicaGeneral + fisicaEspecial + tecnica + tactica + teorica + psicologica;

  TrainingDistribution copyWith({
    double? fisicaGeneral,
    double? fisicaEspecial,
    double? tecnica,
    double? tactica,
    double? teorica,
    double? psicologica,
  }) {
    return TrainingDistribution(
      fisicaGeneral: fisicaGeneral ?? this.fisicaGeneral,
      fisicaEspecial: fisicaEspecial ?? this.fisicaEspecial,
      tecnica: tecnica ?? this.tecnica,
      tactica: tactica ?? this.tactica,
      teorica: teorica ?? this.teorica,
      psicologica: psicologica ?? this.psicologica,
    );
  }

  Map<String, double> toMap() => {
        'FISICA GENERAL': fisicaGeneral,
        'FISICA ESPECIFICA': fisicaEspecial,
        'TÉCNICA': tecnica,
        'TÁTICA': tactica,
        'TEÓRICA': teorica,
        'PSICOLÓGICA': psicologica,
      };

  Map<String, dynamic> toJson() => {
        'fisicaGeneral': fisicaGeneral,
        'fisicaEspecial': fisicaEspecial,
        'tecnica': tecnica,
        'tactica': tactica,
        'teorica': teorica,
        'psicologica': psicologica,
      };

  factory TrainingDistribution.fromJson(Map<String, dynamic> json) {
    return TrainingDistribution(
      fisicaGeneral: (json['fisicaGeneral'] as num?)?.toDouble() ?? 0.0,
      fisicaEspecial: (json['fisicaEspecial'] as num?)?.toDouble() ?? 0.0,
      tecnica: (json['tecnica'] as num?)?.toDouble() ?? 0.0,
      tactica: (json['tactica'] as num?)?.toDouble() ?? 0.0,
      teorica: (json['teorica'] as num?)?.toDouble() ?? 0.0,
      psicologica: (json['psicologica'] as num?)?.toDouble() ?? 0.0,
    );
  }

  /// Distribuciones por tipo de microciclo, basadas en el formato Macro 2026.
  /// Los porcentajes provienen del Excel de referencia.
  static TrainingDistribution forMicrocycleType(MicrocycleType type) {
    switch (type) {
      case MicrocycleType.ordinario: // μ2 – Ordinario
        return const TrainingDistribution(
          fisicaGeneral: 0.15,
          fisicaEspecial: 0.15,
          tecnica: 0.20,
          tactica: 0.20,
          teorica: 0.20,
          psicologica: 0.10,
        );
      case MicrocycleType.choque: // μ4 – Choque (Volumen)
        return const TrainingDistribution(
          fisicaGeneral: 0.25,
          fisicaEspecial: 0.20,
          tecnica: 0.25,
          tactica: 0.10,
          teorica: 0.10,
          psicologica: 0.10,
        );
      case MicrocycleType.recuperacion: // μ7 – Recuperación
        return const TrainingDistribution(
          fisicaGeneral: 0.05,
          fisicaEspecial: 0.05,
          tecnica: 0.10,
          tactica: 0.15,
          teorica: 0.60,
          psicologica: 0.05,
        );
      case MicrocycleType.activacion: // μ3 – Activación (previa a competencia)
        return const TrainingDistribution(
          fisicaGeneral: 0.10,
          fisicaEspecial: 0.10,
          tecnica: 0.15,
          tactica: 0.25,
          teorica: 0.25,
          psicologica: 0.15,
        );
      case MicrocycleType.competitivo: // μ5 – Competencia
        return const TrainingDistribution(
          fisicaGeneral: 0.05,
          fisicaEspecial: 0.05,
          tecnica: 0.10,
          tactica: 0.30,
          teorica: 0.25,
          psicologica: 0.25,
        );
      case MicrocycleType.estabilizacion: // ES – Estabilización
        return const TrainingDistribution(
          fisicaGeneral: 0.15,
          fisicaEspecial: 0.15,
          tecnica: 0.25,
          tactica: 0.20,
          teorica: 0.15,
          psicologica: 0.10,
        );
      case MicrocycleType.intensidad: // μ6 – Choque de intensidad
        return const TrainingDistribution(
          fisicaGeneral: 0.10,
          fisicaEspecial: 0.20,
          tecnica: 0.20,
          tactica: 0.25,
          teorica: 0.10,
          psicologica: 0.15,
        );
      case MicrocycleType.transitorio: // Transición / TO
        return const TrainingDistribution(
          fisicaGeneral: 0.25,
          fisicaEspecial: 0.15,
          tecnica: 0.30,
          tactica: 0.15,
          teorica: 0.10,
          psicologica: 0.05,
        );
      case MicrocycleType.evaluacion: // Semana de pruebas / tests
        return const TrainingDistribution(
          fisicaGeneral: 0.10,
          fisicaEspecial: 0.10,
          tecnica: 0.25,
          tactica: 0.25,
          teorica: 0.15,
          psicologica: 0.15,
        );
      case MicrocycleType.descarga: // Reducción de volumen
        return const TrainingDistribution(
          fisicaGeneral: 0.25,
          fisicaEspecial: 0.10,
          tecnica: 0.15,
          tactica: 0.10,
          teorica: 0.20,
          psicologica: 0.20,
        );
    }
  }
}

/// Microciclo — unidad mínima de planificación, generalmente 1 semana.
class Microcycle {
  final String? microcycleId;
  final int number;
  final DateTime startDate;
  final DateTime endDate;
  final int weekNumber;
  final MicrocycleType type;
  final String? mesocycleName;
  final String? periodName;
  final String? notes;
  final bool hasPeakPerformance;
  final String? macrocycleId;
  final TrainingDistribution trainingDistribution;

  /// ID del tipo de microciclo definido en el backend
  /// (obtenido desde /api/MicrocycleType/GetAll).
  final String? microcycleTypeId;

  /// Distribución de lanzamientos por día de la semana,
  /// proveniente del tipo de microciclo seleccionado en el backend.
  final List<Map<String, dynamic>> days;

  const Microcycle({
    this.microcycleId,
    required this.number,
    required this.startDate,
    required this.endDate,
    required this.weekNumber,
    required this.type,
    this.mesocycleName,
    this.periodName,
    this.notes,
    this.hasPeakPerformance = false,
    this.macrocycleId,
    this.trainingDistribution = const TrainingDistribution(),
    this.microcycleTypeId,
    this.days = const [],
  });

  /// Nombre descriptivo del microciclo.
  String get label => 'mic.label'.trParams({'a': '$number', 'b': '$weekNumber'});

  Microcycle copyWith({
    String? microcycleId,
    int? number,
    DateTime? startDate,
    DateTime? endDate,
    int? weekNumber,
    MicrocycleType? type,
    String? mesocycleName,
    String? periodName,
    String? notes,
    bool? hasPeakPerformance,
    String? macrocycleId,
    TrainingDistribution? trainingDistribution,
    String? microcycleTypeId,
    List<Map<String, dynamic>>? days,
  }) {
    return Microcycle(
      microcycleId: microcycleId ?? this.microcycleId,
      number: number ?? this.number,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      weekNumber: weekNumber ?? this.weekNumber,
      type: type ?? this.type,
      mesocycleName: mesocycleName ?? this.mesocycleName,
      periodName: periodName ?? this.periodName,
      notes: notes ?? this.notes,
      hasPeakPerformance: hasPeakPerformance ?? this.hasPeakPerformance,
      macrocycleId: macrocycleId ?? this.macrocycleId,
      trainingDistribution: trainingDistribution ?? this.trainingDistribution,
      microcycleTypeId: microcycleTypeId ?? this.microcycleTypeId,
      days: days ?? this.days,
    );
  }

  Map<String, dynamic> toJson() => {
        'microcycleId': microcycleId,
        'number': number,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate.toIso8601String(),
        'weekNumber': weekNumber,
        'type': type.name,
        'mesocycleName': mesocycleName,
        'periodName': periodName,
        'notes': notes,
        'hasPeakPerformance': hasPeakPerformance,
        'macrocycleId': macrocycleId,
        'trainingDistribution': trainingDistribution.toJson(),
        'microcycleTypeId': microcycleTypeId,
        'days': days,
      };

  /// JSON para CreateMicrocycleDto (sin microcycleId, macrocycleId, notes).
  Map<String, dynamic> toCreateJson() => {
        'number': number,
        'weekNumber': weekNumber,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate.toIso8601String(),
        'type': type.name,
        'periodName': periodName,
        'mesocycleName': mesocycleName,
        'hasPeakPerformance': hasPeakPerformance,
        'trainingDistribution': trainingDistribution.toJson(),
        // Solo ids reales (GUID) del catálogo; los tipos por defecto locales
        // usan ids como "ordinario" que la API no acepta.
        if (microcycleTypeId != null && _isGuid(microcycleTypeId!))
          'microcycleTypeId': microcycleTypeId,
      };

  static bool _isGuid(String value) => RegExp(
          r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')
      .hasMatch(value);

  factory Microcycle.fromJson(Map<String, dynamic> json) {
    final type = MicrocycleType.parse(json['type']?.toString());
    return Microcycle(
      microcycleId: json['microcycleId']?.toString(),
      number: (json['number'] as num?)?.toInt() ?? 0,
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: DateTime.parse(json['endDate'] as String),
      weekNumber: (json['weekNumber'] as num?)?.toInt() ?? 0,
      type: type,
      mesocycleName: json['mesocycleName'] as String?,
      periodName: json['periodName'] as String?,
      notes: json['notes'] as String?,
      hasPeakPerformance: json['hasPeakPerformance'] as bool? ?? false,
      macrocycleId: json['macrocycleId']?.toString(),
      trainingDistribution: json['trainingDistribution'] != null
          ? TrainingDistribution.fromJson(
              json['trainingDistribution'] as Map<String, dynamic>)
          : TrainingDistribution.forMicrocycleType(type),
      microcycleTypeId: json['microcycleTypeId']?.toString(),
      days: (json['days'] as List<dynamic>?)
              ?.map((d) => d as Map<String, dynamic>)
              .toList() ??
          [],
    );
  }
}

/// Tipos de microciclo según su carga / enfoque.
enum MicrocycleType {
  ordinario('Ordinario'),
  choque('Choque'),
  recuperacion('Recuperación'),
  activacion('Activación'),
  estabilizacion('Estabilización'),
  intensidad('Intensidad'),
  competitivo('Competitivo'),
  transitorio('Transitorio'),
  evaluacion('Evaluación'),
  descarga('Descarga');

  /// Nombre original del tipo.
  final String defaultLabel;
  const MicrocycleType(this.defaultLabel);

  /// Nombre vigente: el que definió el administrador en el back office, o el original.
  String get label {
    // El nombre que definió el administrador está en español: se usa solo en español.
    final custom = PlanningNamesService.instance.micro(name);
    if (custom != null && (Get.locale?.languageCode ?? 'es') == 'es') return custom;
    final k = 'micro.$name';
    final t = k.tr;
    return t == k ? defaultLabel : t;
  }

  /// Convierte el texto de la API ("activacion", "Activación", "evaluacion"...)
  /// al tipo. Ignora mayúsculas y tildes; si no lo reconoce, devuelve ordinario.
  static MicrocycleType parse(String? value) {
    final key = normalizeKey(value);
    for (final t in MicrocycleType.values) {
      if (t.name.toLowerCase() == key) return t;
    }
    if (key.startsWith('transic')) return MicrocycleType.transitorio;
    return MicrocycleType.ordinario;
  }
}

/// Minúsculas, sin tildes ni espacios (para comparar nombres de tipos).
String normalizeKey(String? value) {
  const from = 'áéíóúüñÁÉÍÓÚÜÑ';
  const to = 'aeiouunAEIOUUN';
  final buffer = StringBuffer();
  for (final ch in (value ?? '').trim().split('')) {
    final i = from.indexOf(ch);
    buffer.write(i >= 0 ? to[i] : ch);
  }
  return buffer.toString().toLowerCase().replaceAll(RegExp(r'\s+'), '');
}
