/// Plan de un microciclo (semana) generado por la API y editable en la app
/// (`GET/POST /api/v1/microcycles/{id}/plan`).
///
/// Modelo del formato de la Selección: el VPM (volumen máximo de práctica) es
/// el 100 % de una sesión; cada día toma un % del VPM; ese volumen se reparte
/// entre Propulsión, SAREMAS+, 2x1 y Escenarios de juego, y dentro de cada
/// componente entre sus ejercicios.
library;

import 'package:get/get.dart';

import 'double_load.dart';
import 'section_setup.dart';
import '../../core/i18n/i18n_dates.dart';

double _d(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
int _i(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
String _s(Object? v) => v?.toString() ?? '';
DateTime? _date(Object? v) => v == null ? null : DateTime.tryParse(v.toString());
List<Map<String, dynamic>> _list(Object? v) =>
    v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];
Map<String, dynamic> _map(Object? v) => v is Map<String, dynamic> ? v : const {};

/// Resultado de cambiar una parte sin cambiar el total que la contiene.
enum RebalanceResult {
  /// La diferencia se compensó con las demás partes.
  ok,

  /// Se pidió más de lo que cabe: quedó en el máximo (el total no cambia).
  clamped,

  /// No hay otras partes con qué compensar: cambiarla cambia el total.
  noPeers,
}

/// Reparte [total] según [weights] con el método del mayor resto (la suma es exacta).
List<int> distributeThrows(int total, List<double> weights) {
  final result = List<int>.filled(weights.length, 0);
  if (total <= 0 || weights.isEmpty) return result;
  final sum = weights.where((w) => w > 0).fold<double>(0, (a, b) => a + b);
  if (sum <= 0) {
    result[0] = total;
    return result;
  }
  final raw = [for (final w in weights) w > 0 ? total * w / sum : 0.0];
  for (var i = 0; i < raw.length; i++) {
    result[i] = raw[i].floor();
  }
  var left = total - result.fold<int>(0, (a, b) => a + b);
  final order = [for (var i = 0; i < raw.length; i++) if (weights[i] > 0) i]
    ..sort((a, b) {
      final c = (raw[b] - raw[b].floor()).compareTo(raw[a] - raw[a].floor());
      return c != 0 ? c : a.compareTo(b);
    });
  for (final i in order) {
    if (left <= 0) break;
    result[i]++;
    left--;
  }
  return result;
}

/// Divide [throws] en tandas de hasta [size] repartiendo parejo (igual que la
/// API): 100 de a 10 = 10×10; 32 de a 10 = 4×8; 50 de a 15 = 13, 13, 12, 12.
/// En el 2x1 ([unit] = 2) las tandas quedan pares. [size] 0 = sin dividir.
List<int> splitSets(int throws, int size, {int unit = 1}) {
  if (throws <= 0) return const [];
  if (unit < 1) unit = 1;
  if (size <= 0 || throws <= size) return [throws];
  final units = throws ~/ unit;
  final leftover = throws - units * unit;
  final perSet = size ~/ unit < 1 ? 1 : size ~/ unit;
  final count = (units + perSet - 1) ~/ perSet;
  if (count <= 1) return [throws];
  final base = units ~/ count;
  final extra = units % count;
  final result = [for (var i = 0; i < count; i++) (base + (i < extra ? 1 : 0)) * unit];
  result[0] += leftover;
  return result;
}

/// "5 tandas de 10", "4 tandas de 12–13" o "1 tanda".
String setsLabel(List<int> sets) {
  if (sets.length <= 1) return 'teamTrainingSettings.sinDividir'.tr;
  final sorted = [...sets]..sort();
  final lo = sorted.first, hi = sorted.last;
  return 'mm.tandasDe'.trParams({'a': '${sets.length}', 'b': lo == hi ? '$lo' : '$lo–$hi'});
}

class MicroPlanSection {
  final String code;
  final String name;
  int throws;
  final double weight;
  bool ownDiagonal;

  /// Montaje en la cancha: modalidad, cajón, color, distancia y manos.
  SectionSetup setup;

  /// Lanzamientos por tanda de este ejercicio: null = el del equipo,
  /// 0 = sin dividir (una sola tanda).
  int? throwsPerSet;

  /// Meta: "volumen" (por defecto) o "aciertos" (volumen abierto: [throws] es el tope).
  String? goalMode;

  /// Aciertos mínimos por tanda (modo volumen).
  int? minHitsPerSet;

  /// Aciertos pedidos (modo solo aciertos).
  int? targetHits;

  bool get isOpenGoal => goalMode == 'aciertos' && (targetHits ?? 0) > 0;

  /// Jugada animada (JSON), copiada del banco de ejercicios.
  String? playJson;

  MicroPlanSection({
    required this.code,
    required this.name,
    required this.throws,
    required this.weight,
    required this.ownDiagonal,
    this.setup = SectionSetup.empty,
    this.throwsPerSet,
    this.goalMode,
    this.minHitsPerSet,
    this.targetHits,
    this.playJson,
  });

  /// Tamaño de tanda que se usará: el propio o el del equipo (0 = sin dividir).
  int setSize(int? teamDefault) => isOpenGoal ? 0 : (throwsPerSet ?? teamDefault ?? 0);

  /// Tandas en que queda el ejercicio (mismo reparto que la API).
  List<int> sets(int? teamDefault, {int unit = 1}) => splitSets(throws, setSize(teamDefault), unit: unit);

  factory MicroPlanSection.fromJson(Map<String, dynamic> j) => MicroPlanSection(
        code: _s(j['code']),
        name: _s(j['name']),
        throws: _i(j['throws']),
        weight: _d(j['weight']),
        ownDiagonal: j['ownDiagonal'] == true,
        setup: SectionSetup.fromJson(j),
        throwsPerSet: (j['throwsPerSet'] as num?)?.toInt(),
        goalMode: j['goalMode']?.toString().toLowerCase(),
        minHitsPerSet: (j['minHitsPerSet'] as num?)?.toInt(),
        targetHits: (j['targetHits'] as num?)?.toInt(),
        playJson: j['playJson']?.toString(),
      );

  Map<String, dynamic> toJson() => {
        'code': code,
        'name': name,
        'throws': throws,
        'weight': weight,
        'ownDiagonal': ownDiagonal,
        ...setup.toJson(),
        'throwsPerSet': throwsPerSet,
        'goalMode': goalMode,
        'minHitsPerSet': minHitsPerSet,
        'targetHits': targetHits,
        'playJson': playJson,
      };
}

class MicroPlanComponent {
  final String key;
  final String name;

  /// Parte del día que le corresponde (0..1) en la plantilla.
  double percent;
  final List<MicroPlanSection> sections;

  MicroPlanComponent({required this.key, required this.name, required this.percent, required this.sections});

  int get throws => sections.fold(0, (a, s) => a + s.throws);

  /// En el 2x1 cada repetición son dos lanzamientos: el volumen va en pares.
  bool get isTwoByOne => key == '2x1';

  /// Reparte [total] entre los ejercicios según su peso en la plantilla (o
  /// según lo que ya tenían, si la plantilla no les da peso).
  void setThrows(int total) {
    if (isTwoByOne) {
      // Se reparten pares de lanzamientos para que cada ejercicio quede par.
      _distribute(total ~/ 2, factor: 2);
      return;
    }
    _distribute(total);
  }

  /// Lleva el bloque a [total] manteniendo la proporción que el entrenador
  /// ya les dio a sus ejercicios (si no tienen, la de la plantilla).
  void scaleThrows(int total) {
    if (isTwoByOne) {
      _distribute(total ~/ 2, factor: 2, preferCurrent: true);
      return;
    }
    _distribute(total, preferCurrent: true);
  }

  /// Cambia el ejercicio [s] a [value] sin cambiar el total del bloque: la
  /// diferencia sale de (o va a) los demás ejercicios, en proporción a lo que
  /// tienen. En el 2x1 se mueven pares.
  RebalanceResult rebalanceSection(MicroPlanSection s, int value) {
    final others = sections.where((o) => !identical(o, s)).toList();
    if (others.isEmpty) return RebalanceResult.noPeers;
    final total = throws;
    final step = isTwoByOne ? 2 : 1;
    var result = RebalanceResult.ok;
    var v = value < 0 ? 0 : value;
    if (v > total) {
      v = total;
      result = RebalanceResult.clamped;
    }
    if (step == 2 && v.isOdd) v -= 1;
    final rest = total - v;
    final current = [for (final o in others) o.throws.toDouble()];
    final template = [for (final o in others) o.weight];
    final weights = current.any((w) => w > 0)
        ? current
        : (template.any((w) => w > 0) ? template : List<double>.filled(others.length, 1));
    final parts = distributeThrows(rest ~/ step, weights);
    for (var i = 0; i < others.length; i++) {
      others[i].throws = parts[i] * step;
    }
    s.throws = v + (total - v - parts.fold<int>(0, (a, b) => a + b) * step);
    return result;
  }

  void _distribute(int total, {int factor = 1, bool preferCurrent = false}) {
    final templateWeights = [for (final s in sections) s.weight];
    final current = [for (final s in sections) s.throws.toDouble()];
    final weights = preferCurrent && current.any((w) => w > 0)
        ? current
        : templateWeights.any((w) => w > 0)
            ? templateWeights
            : (current.any((w) => w > 0) ? current : List<double>.filled(sections.length, 1));
    final parts = distributeThrows(total, weights);
    for (var i = 0; i < sections.length; i++) {
      sections[i].throws = parts[i] * factor;
    }
  }

  factory MicroPlanComponent.fromJson(Map<String, dynamic> j) => MicroPlanComponent(
        key: _s(j['key']),
        name: _s(j['name']),
        percent: _d(j['percent']),
        sections: _list(j['sections']).map(MicroPlanSection.fromJson).toList(),
      );

  Map<String, dynamic> toJson() => {
        'key': key,
        'name': name,
        'percent': percent,
        'throws': throws,
        'sections': sections.map((s) => s.toJson()).toList(),
      };
}

class MicroPlanDay {
  final String day;
  final String label;
  final DateTime? date;
  double percent;
  int duration;
  bool ownDiagonal;
  final bool blocked;
  final String? note;
  final List<MicroPlanComponent> components;

  /// Intensidad que el entrenador espera de la sesión (RPE 0-10).
  int? plannedRpe;

  /// Hora programada ("HH:mm"); útil cuando hay varias sesiones el mismo día.
  String? scheduledTime;

  /// Número en la secuencia de la semana (Día 1, Día 2…); null si no lleva sesión.
  final int? sequence;

  /// Marca del día: festivo | partido_simulado | evaluacion (y su nota).
  final String? mark;
  final String? markNote;

  bool get isHoliday => mark == 'festivo';
  bool get isMatchOrEvaluation => mark == 'partido_simulado' || mark == 'evaluacion';

  /// "Festivo", "Partido simulado", "Evaluación" o null.
  String? get markLabel => switch (mark) {
        'festivo' => 'mp.festivo'.tr,
        'partido_simulado' => 'microPlanner.partidoSimulado'.tr,
        'evaluacion' => 'tablero.evaluacion'.tr,
        _ => null,
      };

  MicroPlanDay({
    required this.day,
    required this.label,
    required this.date,
    required this.percent,
    required this.duration,
    required this.ownDiagonal,
    required this.blocked,
    required this.note,
    required this.components,
    this.plannedRpe,
    this.scheduledTime,
    this.sequence,
    this.mark,
    this.markNote,
  });

  int get throws => components.fold(0, (a, c) => a + c.throws);

  /// Cambia el bloque [c] a [value] lanzamientos sin cambiar el total del día
  /// (que viene del macrociclo): la diferencia sale de (o va a) los demás
  /// bloques, en proporción a lo que tienen.
  ///
  /// [keepTotal]: total que debe conservar el día (por omisión, el actual).
  RebalanceResult rebalanceComponent(MicroPlanComponent c, int value, {int? keepTotal}) {
    final others = components.where((o) => !identical(o, c) && o.sections.isNotEmpty).toList();
    if (others.isEmpty || c.sections.isEmpty) return RebalanceResult.noPeers;
    final total = keepTotal ?? throws;
    var result = RebalanceResult.ok;
    var v = value < 0 ? 0 : value;
    if (v > total) {
      v = total;
      result = RebalanceResult.clamped;
    }
    c.scaleThrows(v);
    final rest = total - c.throws;
    final current = [for (final o in others) o.throws.toDouble()];
    final template = [for (final o in others) o.percent];
    final weights = current.any((w) => w > 0)
        ? current
        : (template.any((w) => w > 0) ? template : List<double>.filled(others.length, 1));
    final parts = distributeThrows(rest < 0 ? 0 : rest, weights);
    for (var i = 0; i < others.length; i++) {
      others[i].scaleThrows(parts[i]);
    }
    // El 2x1 va en pares: si sobra o falta un lanzamiento, lo absorbe otro bloque.
    final diff = total - throws;
    if (diff != 0) {
      final absorb = [...others, c].where((o) => !o.isTwoByOne && o.throws + diff >= 0).toList()
        ..sort((a, b) => b.throws.compareTo(a.throws));
      if (absorb.isNotEmpty) absorb.first.scaleThrows(absorb.first.throws + diff);
    }
    return result;
  }

  /// Ajusta el volumen del día a [vpm] × [newPercent] respetando el reparto
  /// actual entre componentes.
  void setVolume(int vpm, double newPercent) {
    percent = newPercent;
    scaleTo((vpm * newPercent).round());
  }

  /// Lleva el día a [target] lanzamientos respetando el reparto actual entre bloques.
  void scaleTo(int target) {
    final current = throws;
    final weights = current > 0
        ? [for (final c in components) c.throws.toDouble()]
        : [for (final c in components) c.percent];
    final parts = distributeThrows(target, weights);
    for (var i = 0; i < components.length; i++) {
      // Conserva el reparto que el entrenador ya hizo entre los ejercicios.
      components[i].scaleThrows(parts[i]);
    }
  }

  factory MicroPlanDay.fromJson(Map<String, dynamic> j) => MicroPlanDay(
        day: _s(j['day']),
        label: _s(j['label']),
        date: _date(j['date']),
        percent: _d(j['percent']),
        duration: _i(j['duration']),
        ownDiagonal: j['ownDiagonal'] == true,
        blocked: j['blocked'] == true,
        note: j['note']?.toString(),
        components: _list(j['components']).map(MicroPlanComponent.fromJson).toList(),
        plannedRpe: (j['plannedRpe'] as num?)?.toInt(),
        scheduledTime: j['scheduledTime']?.toString(),
        sequence: (j['sequence'] as num?)?.toInt(),
        mark: j['mark']?.toString(),
        markNote: j['markNote']?.toString(),
      );
}

class MicroPlanEvent {
  final String name;
  final String type;
  final DateTime? startDate;
  final DateTime? endDate;
  const MicroPlanEvent(this.name, this.type, this.startDate, this.endDate);
}

class MicroPlanContext {
  final int weekNumber;
  final int totalWeeks;
  final DateTime? startDate;
  final DateTime? endDate;
  final String microcycleType;
  final String? periodName;
  final String? periodType;
  final String? mesocycleName;
  final String? mesocycleType;
  final int weekInMesocycle;
  final int mesocycleWeeks;
  final bool hasPeakPerformance;
  final String? focus;
  final List<String> notes;
  final List<MicroPlanEvent> events;

  const MicroPlanContext({
    this.weekNumber = 0,
    this.totalWeeks = 0,
    this.startDate,
    this.endDate,
    this.microcycleType = '',
    this.periodName,
    this.periodType,
    this.mesocycleName,
    this.mesocycleType,
    this.weekInMesocycle = 0,
    this.mesocycleWeeks = 0,
    this.hasPeakPerformance = false,
    this.focus,
    this.notes = const [],
    this.events = const [],
  });

  factory MicroPlanContext.fromJson(Map<String, dynamic> j) => MicroPlanContext(
        weekNumber: _i(j['weekNumber']),
        totalWeeks: _i(j['totalWeeks']),
        startDate: _date(j['startDate']),
        endDate: _date(j['endDate']),
        microcycleType: _s(j['microcycleType']),
        periodName: j['periodName']?.toString(),
        periodType: j['periodType']?.toString(),
        mesocycleName: j['mesocycleName']?.toString(),
        mesocycleType: j['mesocycleType']?.toString(),
        weekInMesocycle: _i(j['weekInMesocycle']),
        mesocycleWeeks: _i(j['mesocycleWeeks']),
        hasPeakPerformance: j['hasPeakPerformance'] == true,
        focus: j['focus']?.toString(),
        notes: (j['notes'] is List) ? (j['notes'] as List).map((e) => '$e').toList() : const [],
        events: _list(j['events'])
            .map((e) => MicroPlanEvent(_s(e['name']), _s(e['type']), _date(e['startDate']), _date(e['endDate'])))
            .toList(),
      );
}

class MicroPlanVpm {
  final int base;
  final bool baseIsSuggested;
  final String baseSource;
  final double stageFactor;
  final String stageLabel;
  final double progressionFactor;
  final int calculated;
  final bool isOverride;

  const MicroPlanVpm({
    this.base = 0,
    this.baseIsSuggested = true,
    this.baseSource = '',
    this.stageFactor = 1,
    this.stageLabel = '',
    this.progressionFactor = 1,
    this.calculated = 0,
    this.isOverride = false,
  });

  factory MicroPlanVpm.fromJson(Map<String, dynamic> j) => MicroPlanVpm(
        base: _i(j['base']),
        baseIsSuggested: j['baseIsSuggested'] == true,
        baseSource: _s(j['baseSource']),
        stageFactor: _d(j['stageFactor']),
        stageLabel: _s(j['stageLabel']),
        progressionFactor: _d(j['progressionFactor']),
        calculated: _i(j['final']),
        isOverride: j['isOverride'] == true,
      );
}

class MicroPlanExisting {
  final String id;
  final String day;
  final String status;
  final int throws;
  /// Número de la sesión en la semana (Día N).
  final int? sequence;
  const MicroPlanExisting(this.id, this.day, this.status, this.throws, [this.sequence]);
  bool get isScheduled => status.trim().toLowerCase() == 'programada';
}

class MicroPlan {
  final String microcycleId;
  final String macrocycleId;
  final String macrocycleName;
  final String athleteId;
  final String athleteName;
  final MicroPlanContext context;
  final MicroPlanVpm vpm;
  final String templateKey;
  final String templateName;
  final bool templateIsCustom;
  final List<MicroPlanDay> days;
  final List<MicroPlanExisting> existing;

  /// Cargas que el macrociclo planificó para la semana (null si no tiene distribución).
  final MicroPlanMacroLoad? macroLoad;

  /// Alertas por el estado de salud y las evaluaciones del atleta.
  final PlanningAlerts? alerts;

  /// VPM de la semana que se usa en la app (puede editarse).
  int weekVpm;

  /// Lanzamientos por tanda por defecto del equipo (null = sin dividir).
  final int? defaultThrowsPerSet;

  /// Sesión que se está editando (su día trae lo que tiene hoy).
  final String? editingSessionId;

  /// Efectividad del atleta por código de ejercicio (0..1), últimos 120 días.
  final Map<String, double> exerciseAverages;

  /// Saldo de la semana: lanzamientos del 100 % (no se debería pasar).
  final int weekTarget;

  /// Avisos de la secuencia (p. ej. una sesión que no cabe por un festivo).
  final List<String> sequenceNotes;

  /// Días con compromiso de la Selección (doble carga) y su autorización.
  List<DoubleLoadDay> doubleLoad;

  /// Compromiso de la Selección del [day] (lunes … domingo), o null.
  DoubleLoadDay? doubleLoadFor(String day) {
    for (final d in doubleLoad) {
      if (d.day == day) return d;
    }
    return null;
  }

  /// El [day] no se puede programar sin autorización de la Selección.
  bool doubleLoadBlocked(String day) => doubleLoadFor(day)?.blocked ?? false;

  MicroPlan({
    required this.microcycleId,
    required this.macrocycleId,
    required this.macrocycleName,
    required this.athleteId,
    required this.athleteName,
    required this.context,
    required this.vpm,
    required this.templateKey,
    required this.templateName,
    required this.templateIsCustom,
    required this.days,
    required this.existing,
    required this.weekVpm,
    this.macroLoad,
    this.alerts,
    this.defaultThrowsPerSet,
    this.editingSessionId,
    this.exerciseAverages = const {},
    this.weekTarget = 0,
    this.sequenceNotes = const [],
    this.doubleLoad = const [],
  });

  int get weekThrows => days.fold(0, (a, d) => a + d.throws);

  /// Cambia el VPM de la semana y escala todos los días.
  void setVpm(int value) {
    weekVpm = value;
    for (final d in days) {
      if (!d.blocked) d.setVolume(value, d.percent);
    }
  }

  factory MicroPlan.fromJson(Map<String, dynamic> j) {
    final vpm = MicroPlanVpm.fromJson(_map(j['vpm']));
    return MicroPlan(
      microcycleId: _s(j['microcycleId']),
      macrocycleId: _s(j['macrocycleId']),
      macrocycleName: _s(j['macrocycleName']),
      athleteId: _s(j['athleteId']),
      athleteName: _s(j['athleteName']),
      context: MicroPlanContext.fromJson(_map(j['context'])),
      vpm: vpm,
      templateKey: _s(j['templateKey']),
      templateName: _s(j['templateName']),
      templateIsCustom: j['templateIsCustom'] == true,
      days: _list(j['days']).map(MicroPlanDay.fromJson).toList(),
      existing: _list(j['existing'])
          .map((e) => MicroPlanExisting(_s(e['trainingSessionId']), _s(e['day']), _s(e['status']), _i(e['throws']),
              (e['sequence'] as num?)?.toInt()))
          .toList(),
      weekVpm: vpm.calculated,
      macroLoad: j['macroLoad'] is Map<String, dynamic> ? MicroPlanMacroLoad.fromJson(_map(j['macroLoad'])) : null,
      alerts: j['alerts'] is Map<String, dynamic> ? PlanningAlerts.fromJson(_map(j['alerts'])) : null,
      defaultThrowsPerSet: (j['defaultThrowsPerSet'] as num?)?.toInt(),
      editingSessionId: j['editingSessionId']?.toString(),
      weekTarget: (j['weekTarget'] as num?)?.toInt() ?? 0,
      sequenceNotes: (j['sequenceNotes'] is List) ? (j['sequenceNotes'] as List).map((e) => '$e').toList() : const [],
      doubleLoad: (j['doubleLoad'] is List)
          ? (j['doubleLoad'] as List).whereType<Map<String, dynamic>>().map(DoubleLoadDay.fromJson).toList()
          : const [],
      exerciseAverages: {
        for (final a in _list(j['exerciseAverages']))
          if (a['code'] != null) a['code'].toString().toUpperCase(): (a['effectiveness'] as num?)?.toDouble() ?? 0,
      },
    );
  }

  /// Plan a guardar. Con [onlyDay] solo se envía ese día (nueva sesión) y
  /// con [append] se agrega aunque el día ya tenga sesiones.
  Map<String, dynamic> toSaveJson({required bool replaceExisting, String? onlyDay, bool append = false}) => {
        'vpm': weekVpm,
        'replaceExisting': replaceExisting,
        'append': append,
        if (editingSessionId != null) 'sessionId': editingSessionId,
        'days': [
          for (final d in days)
            // Los días con la Selección sin autorización no se envían.
            if (!d.blocked && d.throws > 0 && !doubleLoadBlocked(d.day) && (onlyDay == null || d.day == onlyDay))
              {
                'day': d.day,
                'percent': weekVpm <= 0 ? 0 : d.throws / weekVpm,
                'duration': d.duration,
                'plannedRpe': d.plannedRpe,
                'scheduledTime': d.scheduledTime,
                'sequence': d.sequence,
                'components': d.components.map((c) => c.toJson()).toList(),
              },
        ],
      };

  /// Plantilla con lo que el entrenador dejó en esta semana: % de cada día,
  /// reparto por componente y peso de cada ejercicio (suma de la semana).
  Map<String, dynamic> toTemplateJson() {
    final keys = days.isEmpty ? <String>[] : days.first.components.map((c) => c.key).toList();
    return {
      'typeKey': templateKey,
      'name': templateName,
      'days': [
        for (final d in days)
          {
            'day': d.day,
            'percent': d.blocked ? d.percent : (weekVpm <= 0 ? 0 : d.throws / weekVpm),
            'ownDiagonal': d.ownDiagonal,
            'components': [
              for (final c in d.components)
                {'key': c.key, 'percent': d.throws > 0 ? c.throws / d.throws : c.percent},
            ],
          },
      ],
      'components': [
        for (final key in keys)
          () {
            final all = days.expand((d) => d.components.where((c) => c.key == key)).toList();
            final first = all.first;
            return {
              'key': key,
              'name': first.name,
              'sections': [
                for (var i = 0; i < first.sections.length; i++)
                  () {
                    final total = all.fold<int>(0, (a, c) => a + (i < c.sections.length ? c.sections[i].throws : 0));
                    return {
                      'code': first.sections[i].code,
                      'name': first.sections[i].name,
                      'weight': total > 0 ? total.toDouble() : (all.every((c) => c.throws == 0) ? first.sections[i].weight : 0.0),
                    };
                  }(),
              ],
            };
          }(),
      ],
    };
  }
}

class MicroPlanSaveResult {
  final int created;
  final int replaced;
  final List<String> skipped;
  final String? message;
  const MicroPlanSaveResult(this.created, this.replaced, this.skipped, this.message);
}

class AthleteVpmInfo {
  final String athleteId;
  final String athleteName;
  final String? category;
  final int baseVpm;
  final bool isSuggested;
  final String source;
  const AthleteVpmInfo(this.athleteId, this.athleteName, this.category, this.baseVpm, this.isSuggested, this.source);

  factory AthleteVpmInfo.fromJson(Map<String, dynamic> j) => AthleteVpmInfo(
        _s(j['athleteId']),
        _s(j['athleteName']),
        j['category']?.toString(),
        _i(j['baseVpm']),
        j['isSuggested'] == true,
        _s(j['source']),
      );
}

/// Tipos de microciclo con plantilla (clave de la API → nombre).
Map<String, String> get microTemplateTypes => {
      'ordinario': 'mm.ordinario'.tr,
      'choque': 'mm.choque'.tr,
      'activacion': 'mm.activacion'.tr,
      'competitivo': 'mm.competitivo'.tr,
      'recuperacion': 'mm.recuperacion'.tr,
      'descarga': 'mm.descarga'.tr,
      'evaluacion': 'tablero.evaluacion'.tr,
    };

// ── Cargas del macrociclo ────────────────────────────────────────────

/// Distribución del macrociclo para la semana convertida a una sesión al
/// 100 % (lo mismo que muestra el detalle del macrociclo).
class MicroPlanMacroLoad {
  /// true si el VPM y el reparto salen del macrociclo (hay prueba de tiempo).
  final bool matches;
  final int sessionMinutes;
  final double? secondsPerBall;
  final int? throws;
  final int nonThrowMinutes;
  final String? note;
  final List<MicroPlanMacroItem> items;

  const MicroPlanMacroLoad({
    required this.matches,
    required this.sessionMinutes,
    this.secondsPerBall,
    this.throws,
    required this.nonThrowMinutes,
    this.note,
    required this.items,
  });

  factory MicroPlanMacroLoad.fromJson(Map<String, dynamic> j) => MicroPlanMacroLoad(
        matches: j['matches'] == true,
        sessionMinutes: _i(j['sessionMinutes']),
        secondsPerBall: j['secondsPerBall'] == null ? null : _d(j['secondsPerBall']),
        throws: j['throws'] == null ? null : _i(j['throws']),
        nonThrowMinutes: _i(j['nonThrowMinutes']),
        note: j['note']?.toString(),
        items: _list(j['items']).map(MicroPlanMacroItem.fromJson).toList(),
      );

  /// Lanzamientos que el macro asigna a un componente de la sesión al 100 %
  /// (la táctica se reparte entre 2x1 y escenarios en el plan del día).
  MicroPlanMacroItem? itemFor(String componentKey) =>
      items.where((i) => i.components.contains(componentKey)).firstOrNull;
}

class MicroPlanMacroItem {
  final String key;
  final String label;
  final double percent;
  final int? minutes;
  final int? throws;
  final List<String> components;

  const MicroPlanMacroItem({
    required this.key,
    required this.label,
    required this.percent,
    this.minutes,
    this.throws,
    this.components = const [],
  });

  bool get isThrows => components.isNotEmpty;

  factory MicroPlanMacroItem.fromJson(Map<String, dynamic> j) => MicroPlanMacroItem(
        key: _s(j['key']),
        label: _s(j['label']),
        percent: _d(j['percent']),
        minutes: j['minutes'] == null ? null : _i(j['minutes']),
        throws: j['throws'] == null ? null : _i(j['throws']),
        components: (j['components'] is List) ? (j['components'] as List).map((e) => '$e').toList() : const [],
      );
}

// ── Alertas de planificación ─────────────────────────────────────────

enum AlertSeverity { critical, warning, focus, info }

class PlanningAlert {
  final AlertSeverity severity;

  /// salud | evaluacion | datos
  final String category;
  final String title;
  final String message;
  final String? suggestion;
  final String? componentKey;

  const PlanningAlert({
    required this.severity,
    required this.category,
    required this.title,
    required this.message,
    this.suggestion,
    this.componentKey,
  });

  factory PlanningAlert.fromJson(Map<String, dynamic> j) {
    final texts = _planningAlertTexts(_s(j['code']), {
      if (j['args'] is Map)
        for (final e in (j['args'] as Map).entries) '${e.key}': '${e.value}',
    });
    return PlanningAlert(
        severity: switch (_s(j['severity']).toLowerCase()) {
          'critical' => AlertSeverity.critical,
          'warning' => AlertSeverity.warning,
          'focus' => AlertSeverity.focus,
          _ => AlertSeverity.info,
        },
        category: _s(j['category']),
        title: texts?.$1 ?? _s(j['title']),
        message: texts?.$2 ?? _s(j['message']),
        suggestion: texts?.$3 ?? j['suggestion']?.toString(),
        componentKey: j['componentKey']?.toString(),
      );
  }
}

/// Textos de una alerta de planificación en el idioma de la app, armados con su código y valores.
/// Devuelve null si el código no se conoce (servidor viejo): se usan los textos del servidor.
(String, String, String)? _planningAlertTexts(String code, Map<String, String> a) {
  String v(String k) => a[k] ?? '';
  String n(String k) => (Get.locale?.languageCode ?? 'es') == 'en' ? v(k) : v(k).replaceAll('.', ',');
  String fecha(String k, {bool year = false}) {
    final d = DateTime.tryParse(v(k));
    return d == null ? v(k) : fechaCorta(d, year: year);
  }

  String cuando() {
    final d = int.tryParse(v('days')) ?? 0;
    return d == 0 ? 'twb.hoy'.tr : (d == 1 ? 'fd.ayer'.tr : 'pa.haceDias'.trParams({'a': '$d'}));
  }

  String dist() => switch (v('dist')) { 'short' => 'pa.dCorta'.tr, 'medium' => 'pa.dMedia'.tr, _ => 'pa.dLarga'.tr };
  String prueba() => (v('test') == 'strength' ? 'ev.cortoFuerza' : 'ev.cortoDireccion').tr;
  (String, String, String) t(String c, [Map<String, String> m = const {}, Map<String, String> tt = const {}, Map<String, String> s = const {}]) =>
      ('pa.$c.t'.trParams(tt), 'pa.$c.m'.trParams(m), 'pa.$c.s'.trParams(s));

  return switch (code) {
    'wellnessNone' || 'noEvaluations' => t(code),
    'wellnessOld' => t(code, {'a': fecha('date')}),
    'staleEvaluations' => t(code, {'a': fecha('date', year: true)}),
    'wellnessRed' || 'wellnessYellow' => t(code, {'a': cuando(), 'b': v('score')}),
    'itemMusclePain' || 'itemFatigue' || 'itemSleep' || 'itemStress' || 'itemMood' => t(code, {'a': v('value'), 'b': cuando()}),
    'wellnessTrend' => t(code, {'a': n('recent'), 'b': n('before')}),
    'strengthDistance' => t(code, {'a': fecha('date'), 'b': v('pct'), 'c': dist(), 'd': v('general')}, {'a': dist()}, {'a': dist()}),
    'directionSide' => t(code, {'a': fecha('date'), 'b': v('pct'), 'c': (v('side') == 'right' ? 'st.derecha' : 'st.izquierda').tr},
        {'a': (v('side') == 'right' ? 'st.derecha' : 'st.izquierda').tr}),
    'directionDistance' => t(code, {'a': v('pct'), 'b': dist()}, {'a': dist()}, {'a': dist()}),
    'saremasComponent' => t(code, {'a': n('avg'), 'b': v('throws')}, {'a': v('component')}, {'a': v('component')}),
    'saremasDrop' => t(code, {'a': n('from'), 'b': n('to')}),
    'trend' => t(code, {'a': prueba(), 'b': v('from'), 'c': v('to')}, {'a': prueba()}),
    _ => null,
  };
}


class PlanningReadiness {
  final DateTime? date;

  /// Green | Yellow | Red
  final String? level;
  final int totalScore;
  final int daysAgo;

  const PlanningReadiness({this.date, this.level, required this.totalScore, required this.daysAgo});

  factory PlanningReadiness.fromJson(Map<String, dynamic> j) => PlanningReadiness(
        date: _date(j['date']),
        level: j['level']?.toString(),
        totalScore: _i(j['totalScore']),
        daysAgo: _i(j['daysAgo']),
      );
}

/// Alertas al planificar: bienestar del atleta e histórico de evaluaciones.
class PlanningAlerts {
  final PlanningReadiness? readiness;

  /// Factor de volumen sugerido por la salud (1 = sin cambio).
  final double suggestedLoadFactor;

  /// Componentes a reforzar según las evaluaciones.
  final List<String> focusComponents;
  final List<PlanningAlert> alerts;

  const PlanningAlerts({
    this.readiness,
    this.suggestedLoadFactor = 1,
    this.focusComponents = const [],
    this.alerts = const [],
  });

  bool get isEmpty => alerts.isEmpty;

  factory PlanningAlerts.fromJson(Map<String, dynamic> j) => PlanningAlerts(
        readiness: j['readiness'] is Map<String, dynamic> ? PlanningReadiness.fromJson(_map(j['readiness'])) : null,
        suggestedLoadFactor: j['suggestedLoadFactor'] == null ? 1 : _d(j['suggestedLoadFactor']),
        focusComponents:
            (j['focusComponents'] is List) ? (j['focusComponents'] as List).map((e) => '$e').toList() : const [],
        alerts: _list(j['alerts']).map(PlanningAlert.fromJson).toList(),
      );
}
