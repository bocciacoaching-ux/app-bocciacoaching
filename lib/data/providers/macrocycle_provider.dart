import 'dart:math';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/macrocycle_service.dart';
import '../models/macrocycle.dart';
import '../models/macrocycle_event.dart';
import '../models/mesocycle.dart';
import '../models/microcycle.dart';

/// Estado de los macrociclos del equipo seleccionado.
///
/// La API es la fuente de verdad: lo que se crea o edita se envía al
/// servidor y la lista se actualiza con lo que este responde. Se guarda una
/// copia local por equipo solo para mostrar algo si no hay conexión
/// ([isOffline]); en ese modo no se permite crear ni editar.
class MacrocycleProvider extends ChangeNotifier {
  static const _kStoragePrefix = 'macrocycles_data';

  final MacrocycleService _service = MacrocycleService();

  List<Macrocycle> _macrocycles = [];
  bool _isLoading = false;
  bool _isOffline = false;
  String? _errorMessage;
  String? _teamId;

  // ── Getters ────────────────────────────────────────────────────────

  List<Macrocycle> get macrocycles => List.unmodifiable(_macrocycles);
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get hasMacrocycles => _macrocycles.isNotEmpty;

  /// `true` si la lista viene de la copia local porque la API no respondió.
  bool get isOffline => _isOffline;

  /// Equipo de la última carga.
  String? get teamId => _teamId;

  /// Retorna macrociclos filtrados por atleta.
  List<Macrocycle> macrocyclesForAthlete(String athleteId) =>
      _macrocycles.where((m) => m.athleteId == athleteId).toList();

  // ── Carga ──────────────────────────────────────────────────────────

  /// Carga los macrociclos del equipo desde la API (en paralelo). Si la API
  /// no responde, muestra la última copia local de ese mismo equipo.
  ///
  /// Usa la lista liviana del servidor (GetTeamOverview: sin semanas ni
  /// días), que es una sola consulta. El detalle completo se pide al abrir un
  /// macrociclo ([getFull]). Con [loadFullWhere] se piden de una vez los
  /// completos que cumplan la condición (p. ej. los vigentes).
  Future<void> loadMacrocycles({
    String? teamId,
    bool Function(Macrocycle macro)? loadFullWhere,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _teamId = teamId;
    notifyListeners();

    if (teamId == null || teamId.isEmpty) {
      _macrocycles = [];
      _isOffline = false;
      _isLoading = false;
      _errorMessage = 'Selecciona un equipo para ver sus macrociclos.';
      notifyListeners();
      return;
    }

    try {
      final overview = await _service.getTeamOverview(teamId);
      List<Macrocycle>? items = overview.items;

      if (items == null && overview.unsupported) {
        // API anterior sin GetTeamOverview: resumen + detalle de cada uno.
        final summaries = await _service.getByTeam(teamId);
        if (summaries != null) {
          final ids = summaries
              .map((s) => s.macrocycleId)
              .whereType<String>()
              .where((id) => id.isNotEmpty)
              .toList();
          items = (await Future.wait(ids.map(_service.getById))).whereType<Macrocycle>().toList();
        }
      }

      if (items == null) {
        await _loadFromCache(teamId);
      } else {
        // Se conservan los completos ya cargados si no cambiaron.
        _macrocycles = items.map((m) {
          final cached = _full[m.macrocycleId];
          return cached != null && cached.updatedAt == m.updatedAt ? cached : m;
        }).toList()
          ..sort((a, b) => b.startDate.compareTo(a.startDate));
        _isOffline = false;

        if (loadFullWhere != null) {
          final pending = _macrocycles.where((m) => m.isSummary && loadFullWhere(m)).toList();
          await Future.wait(pending.map((m) => getFull(m, notify: false)));
        }
        await _saveCache();
      }
    } catch (e) {
      debugPrint('[MacrocycleProvider] loadMacrocycles error: $e');
      await _loadFromCache(teamId);
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Macrociclos completos ya pedidos en esta sesión (por macrocycleId).
  final Map<String?, Macrocycle> _full = {};

  /// Devuelve el macrociclo completo (con semanas). Si [macro] es solo el
  /// resumen, lo pide a la API y lo guarda en la lista.
  Future<Macrocycle> getFull(Macrocycle macro, {bool notify = true}) async {
    if (!macro.isSummary) return macro;
    final cached = _full[macro.macrocycleId];
    if (cached != null && cached.updatedAt == macro.updatedAt) return cached;
    final id = macro.macrocycleId;
    if (id == null || id.isEmpty) return macro;
    final fresh = await _service.getById(id);
    if (fresh == null) return macro;
    _full[id] = fresh;
    _replace(fresh);
    if (notify) notifyListeners();
    return fresh;
  }

  /// Replanifica un macrociclo con [model] ("bloques" o "clasico").
  /// Devuelve `null` si salió bien o el mensaje de error.
  Future<String?> changePlanningModel(Macrocycle macro, String model) async {
    final id = macro.macrocycleId;
    if (id == null || id.isEmpty) return 'Este macrociclo no está guardado en el servidor.';
    final result = await _service.changePlanningModel(macrocycleId: id, planningModel: model);
    final error = _errorOf(result, 'No se pudo cambiar el modelo de planificación.');
    if (error != null) return error;
    final data = result!['data'];
    if (data is Map<String, dynamic>) {
      final fresh = Macrocycle.fromJson(data);
      _full[id] = fresh;
      _replace(fresh);
      await _saveCache();
      notifyListeners();
    }
    return null;
  }

  /// Vuelve a pedir un macrociclo a la API y lo reemplaza en la lista.
  Future<Macrocycle?> refreshOne(String macrocycleId) async {
    final fresh = await _service.getById(macrocycleId);
    if (fresh != null) {
      _full[macrocycleId] = fresh;
      _replace(fresh);
      await _saveCache();
      notifyListeners();
    }
    return fresh;
  }

  Future<void> _loadFromCache(String teamId) async {
    _isOffline = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey(teamId));
      _macrocycles = raw == null
          ? []
          : (jsonDecode(raw) as List<dynamic>)
              .map((e) => Macrocycle.fromJson(e as Map<String, dynamic>))
              .toList();
      _errorMessage = _macrocycles.isEmpty
          ? 'No se pudieron cargar los macrociclos. Revisa tu conexión.'
          : null;
    } catch (e) {
      _macrocycles = [];
      _errorMessage = 'No se pudieron cargar los macrociclos. Revisa tu conexión.';
    }
  }

  String _cacheKey(String teamId) => '${_kStoragePrefix}_$teamId';

  Future<void> _saveCache() async {
    final team = _teamId;
    if (team == null || team.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _cacheKey(team),
        jsonEncode(_macrocycles.map((m) => m.toJson()).toList()),
      );
    } catch (_) {
      // La copia local es solo de respaldo.
    }
  }

  void _replace(Macrocycle updated) {
    final index = _macrocycles.indexWhere((m) =>
        m.id == updated.id ||
        (m.macrocycleId != null && m.macrocycleId == updated.macrocycleId));
    if (index >= 0) {
      _macrocycles[index] = updated;
    } else {
      _macrocycles.insert(0, updated);
    }
  }

  // ── Crear / editar / eliminar ──────────────────────────────────────

  static const _offlineMessage =
      'No se pudo conectar con el servidor. Revisa tu conexión e intenta de nuevo.';

  /// Mensaje de error de una respuesta de la API, o `null` si salió bien.
  static String? _errorOf(Map<String, dynamic>? response, String fallback) {
    if (response == null) return _offlineMessage;
    if (response['success'] == true) return null;
    final message = response['message']?.toString();
    return (message == null || message.isEmpty) ? fallback : message;
  }

  /// Crea el macrociclo en la API. Devuelve `null` si salió bien o el
  /// mensaje de error. Ya no se guarda "solo en local": un macrociclo que no
  /// existe en el servidor no se puede editar ni tener sesiones.
  Future<String?> addMacrocycle(Macrocycle macrocycle) async {
    final result = await _service.create(
      name: macrocycle.name,
      athleteId: macrocycle.athleteId,
      athleteName: macrocycle.athleteName,
      coachId: macrocycle.coachId ?? '',
      teamId: macrocycle.teamId ?? '',
      startDate: macrocycle.startDate,
      endDate: macrocycle.endDate,
      notes: macrocycle.notes,
      events: macrocycle.events.map((e) => e.toCreateJson()).toList(),
      microcycles: macrocycle.microcycles.map((m) => m.toCreateJson()).toList(),
      planningModel: macrocycle.planningModel ?? (macrocycle.isBlockModel ? Macrocycle.blockModel : Macrocycle.classicModel),
    );
    final error = _errorOf(result, 'No se pudo crear el macrociclo.');
    if (error != null) return error;

    final data = result!['data'];
    Macrocycle? created;
    if (data is Map<String, dynamic>) {
      try {
        created = Macrocycle.fromJson(data);
      } catch (e) {
        debugPrint('[MacrocycleProvider] respuesta de Create no legible: $e');
      }
    }
    final id = data is Map ? data['macrocycleId']?.toString() : null;
    created ??= id == null ? null : await _service.getById(id);
    if (created != null) {
      _full[created.macrocycleId] = created;
      _replace(created);
      _macrocycles.sort((a, b) => b.startDate.compareTo(a.startDate));
      await _saveCache();
      notifyListeners();
    }
    return null;
  }

  /// Guarda en la API los cambios hechos en el detalle comparando [original]
  /// con [edited]: etapas, mesociclos y microciclos editados, eventos nuevos,
  /// modificados o eliminados y los datos generales. Al final recarga el
  /// macrociclo desde el servidor (que recalcula la estructura).
  ///
  /// Devuelve `null` si todo salió bien o el primer error.
  Future<String?> saveChanges(Macrocycle original, Macrocycle edited) async {
    final macroId = original.macrocycleId;
    if (macroId == null || macroId.isEmpty) {
      return 'Este macrociclo no está guardado en el servidor. Vuelve a crearlo.';
    }
    final errors = <String>[];
    void check(Map<String, dynamic>? r, String fallback) {
      final e = _errorOf(r, fallback);
      if (e != null) errors.add(e);
    }

    // 1-3. Etapas, mesociclos y semanas van en paralelo (antes de cambiar
    // fechas o eventos, que recalculan la estructura).
    final pending = <Future<void>>[];

    // 1. Etapas.
    for (final p in edited.periods) {
      final before = original.periods
          .where((o) => o.macrocyclePeriodId == p.macrocyclePeriodId)
          .firstOrNull;
      if (p.macrocyclePeriodId == null || before == null) continue;
      if (before.name != p.name || before.type != p.type) {
        pending.add(
          _service.updatePeriod(
            macrocyclePeriodId: p.macrocyclePeriodId!,
            name: p.name,
            type: p.type.name,
          ).then((r) => check(r, 'No se pudo actualizar la etapa ${p.name}.')),
        );
      }
    }

    // 2. Mesociclos.
    for (final m in edited.mesocycles) {
      final before = original.mesocycles
          .where((o) => o.mesocycleId == m.mesocycleId)
          .firstOrNull;
      if (m.mesocycleId == null || before == null) continue;
      if (before.name != m.name ||
          before.type != m.type ||
          (before.objective ?? '') != (m.objective ?? '')) {
        pending.add(
          _service.updateMesocycle(
            mesocycleId: m.mesocycleId!,
            name: m.name,
            type: m.type.name,
            objective: m.objective ?? '',
          ).then((r) => check(r, 'No se pudo actualizar ${m.name}.')),
        );
      }
    }

    // 3. Microciclos (tipo, distribución y pico de rendimiento).
    for (final micro in edited.microcycles) {
      final before = original.microcycles
          .where((o) => o.microcycleId == micro.microcycleId)
          .firstOrNull;
      if (micro.microcycleId == null || before == null) continue;
      final typeChanged = before.type != micro.type;
      final distChanged = jsonEncode(before.trainingDistribution.toJson()) !=
          jsonEncode(micro.trainingDistribution.toJson());
      final peakChanged = before.hasPeakPerformance != micro.hasPeakPerformance;
      if (typeChanged || distChanged || peakChanged) {
        pending.add(
          _service.updateMicrocycle(
            microcycleId: micro.microcycleId!,
            macrocycleId: macroId,
            type: typeChanged ? micro.type.name : null,
            hasPeakPerformance: peakChanged ? micro.hasPeakPerformance : null,
            trainingDistribution:
                distChanged || typeChanged ? micro.trainingDistribution.toJson() : null,
          ).then((r) => check(r, 'No se pudo actualizar la semana ${micro.number}.')),
        );
      }
    }
    await Future.wait(pending);

    // 4. Eventos.
    final originalById = {
      for (final e in original.events)
        if (e.macrocycleEventId != null) e.macrocycleEventId!: e,
    };
    final keptIds = <String>{};
    for (final e in edited.events) {
      final serverId = e.macrocycleEventId;
      if (serverId == null) {
        check(
          await _service.addEvent(
            macrocycleId: macroId,
            name: e.name,
            type: e.type.name,
            startDate: e.startDate,
            endDate: e.endDate,
            location: e.location,
            placeCode: e.placeCode,
            notes: e.notes,
            level: e.level?.name,
          ),
          'No se pudo agregar el evento ${e.name}.',
        );
        continue;
      }
      keptIds.add(serverId);
      final before = originalById[serverId];
      if (before != null && !_sameEvent(before, e)) {
        check(
          await _service.updateEvent(
            macrocycleEventId: serverId,
            macrocycleId: macroId,
            name: e.name,
            type: e.type.name,
            startDate: e.startDate,
            endDate: e.endDate,
            location: e.location,
            placeCode: e.placeCode,
            notes: e.notes,
            level: e.level?.name,
          ),
          'No se pudo actualizar el evento ${e.name}.',
        );
      }
    }
    for (final id in originalById.keys.where((id) => !keptIds.contains(id))) {
      check(await _service.deleteEvent(id),
          'No se pudo eliminar el evento ${originalById[id]!.name}.');
    }

    // 5. Datos generales.
    if (original.name != edited.name ||
        (original.notes ?? '') != (edited.notes ?? '') ||
        !_sameDay(original.startDate, edited.startDate) ||
        !_sameDay(original.endDate, edited.endDate)) {
      check(
        await _service.update(
          macrocycleId: macroId,
          name: edited.name,
          athleteId: edited.athleteId,
          athleteName: edited.athleteName,
          coachId: edited.coachId ?? original.coachId ?? '',
          teamId: edited.teamId ?? original.teamId ?? '',
          startDate: edited.startDate,
          endDate: edited.endDate,
          notes: edited.notes,
        ),
        'No se pudieron guardar los datos del macrociclo.',
      );
    }

    await refreshOne(macroId);
    return errors.isEmpty ? null : errors.first;
  }

  /// Elimina el macrociclo en la API. Devuelve `null` si salió bien.
  Future<String?> deleteMacrocycle(Macrocycle macrocycle) async {
    final macroId = macrocycle.macrocycleId;
    if (macroId != null && macroId.isNotEmpty) {
      final error = _errorOf(
          await _service.delete(macroId), 'No se pudo eliminar el macrociclo.');
      if (error != null) return error;
    }
    _macrocycles.removeWhere((m) => m.id == macrocycle.id);
    await _saveCache();
    notifyListeners();
    return null;
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static bool _sameEvent(MacrocycleEvent a, MacrocycleEvent b) =>
      a.name == b.name &&
      a.type == b.type &&
      _sameDay(a.startDate, b.startDate) &&
      _sameDay(a.endDate, b.endDate) &&
      (a.location ?? '') == (b.location ?? '') &&
      (a.placeCode ?? '') == (b.placeCode ?? '') &&
      (a.notes ?? '') == (b.notes ?? '') &&
      a.level == b.level;

  // ══════════════════════════════════════════════════════════════════
  // VISTA PREVIA DEL MACROCICLO
  // ══════════════════════════════════════════════════════════════════
  //
  // Mismas reglas que el servidor (MacrocycleService.cs): así lo que el
  // entrenador ve antes de guardar es lo que queda guardado.

  /// Construye la vista previa de un macrociclo a partir de los datos base.
  static Macrocycle buildMacrocycle({
    required String id,
    required String athleteId,
    required String athleteName,
    required String name,
    required DateTime startDate,
    required DateTime endDate,
    required List<MacrocycleEvent> events,
    String? coachId,
    String? teamId,
    String? notes,
    Map<MesocycleType, TrainingDistribution> mesoDistributions = const {},
    String planningModel = Macrocycle.blockModel,
  }) {
    final start = _startOfWeek(startDate);
    final end = DateTime(endDate.year, endDate.month, endDate.day);

    final List<Microcycle> microcycles;
    final List<MacrocyclePeriod> periods;
    final List<Mesocycle> mesocycles;
    if (planningModel == Macrocycle.blockModel) {
      final weeks = _weeks(start, end);
      final plan = _BlockPlanner.build(weeks, events);
      microcycles = _blockMicrocycles(weeks, plan, events);
      periods = _blockPeriods(weeks, plan);
      mesocycles = _blockMesocycles(weeks, plan);
    } else {
      microcycles = _calculateMicrocycles(start, end, events);
      periods = _calculatePeriods(start, end, events);
      mesocycles = _calculateMesocycles(microcycles, periods);
    }
    final enriched = _enrichMicrocycles(microcycles, periods, mesocycles, mesoDistributions);

    return Macrocycle(
      id: id,
      athleteId: athleteId,
      athleteName: athleteName,
      name: name,
      startDate: start,
      endDate: end,
      coachId: coachId,
      teamId: teamId,
      events: events,
      periods: periods,
      mesocycles: mesocycles,
      microcycles: enriched,
      notes: notes,
      createdAt: DateTime.now(),
      planningModel: planningModel,
    );
  }

  // ── Planificación por bloques (ATR) ────────────────────────────────

  static List<(DateTime, DateTime)> _weeks(DateTime start, DateTime end) {
    final weeks = <(DateTime, DateTime)>[];
    var current = start;
    while (current.isBefore(end)) {
      var weekEnd = DateTime(current.year, current.month, current.day + 6);
      if (weekEnd.isAfter(end)) weekEnd = end;
      weeks.add((current, weekEnd));
      current = DateTime(current.year, current.month, current.day + 7);
    }
    return weeks;
  }

  /// Tipo que impone un evento en la semana, o null (igual que el servidor).
  static MicrocycleType? _eventOverride(DateTime start, DateTime end, List<MacrocycleEvent> events) {
    final week = events.where((e) => _overlaps(e, start, end)).toList();
    bool has(EventType t) => week.any((e) => e.type == t);
    if (has(EventType.competencia)) return MicrocycleType.competitivo;
    if (has(EventType.evaluacion)) return MicrocycleType.evaluacion;
    if (has(EventType.descanso)) return MicrocycleType.recuperacion;
    if (has(EventType.campus)) return MicrocycleType.choque;
    if (has(EventType.concentracion)) return MicrocycleType.activacion;
    return null;
  }

  static List<Microcycle> _blockMicrocycles(
    List<(DateTime, DateTime)> weeks,
    _BlockPlan plan,
    List<MacrocycleEvent> events,
  ) {
    return [
      for (var i = 0; i < weeks.length; i++)
        Microcycle(
          number: i + 1,
          startDate: weeks[i].$1,
          endDate: weeks[i].$2,
          weekNumber: _isoWeek(weeks[i].$1),
          type: _eventOverride(weeks[i].$1, weeks[i].$2, events) ?? plan.weeks[i].microType,
          hasPeakPerformance: events.any((e) =>
              e.type == EventType.competencia && _overlaps(e, weeks[i].$1, weeks[i].$2)),
        ),
    ];
  }

  static List<MacrocyclePeriod> _blockPeriods(List<(DateTime, DateTime)> weeks, _BlockPlan plan) {
    var index = 0;
    return [
      for (final stage in plan.stages)
        () {
          final start = weeks[stage.firstWeek].$1;
          final end = weeks[stage.lastWeek].$2;
          final count = stage.lastWeek - stage.firstWeek + 1;
          if (stage.isRecovery) {
            return MacrocyclePeriod(
                name: stage.name, type: PeriodType.transicion, startDate: start, endDate: end, weeks: count);
          }
          index++;
          final name = stage.name == _BlockPlanner.controlStage
              ? 'Etapa $index · Control'
              : 'Etapa $index · ${stage.name}';
          return MacrocyclePeriod(name: name, type: PeriodType.etapa, startDate: start, endDate: end, weeks: count);
        }(),
    ];
  }

  /// Semanas por mesociclo (igual que el servidor): bloques de 4, el último
  /// puede ser menor.
  static const weeksPerMesocycle = 4;

  /// Índices de semanas de cada mesociclo de 4 semanas.
  static List<List<int>> _fourWeekBlocks(int weekCount) => [
        for (var i = 0; i < weekCount; i += weeksPerMesocycle)
          [for (var w = i; w < (i + weeksPerMesocycle).clamp(0, weekCount); w++) w],
      ];

  /// El valor que más se repite (si empatan, el primero que aparece).
  static T _predominant<T>(List<T> values) {
    final counts = <T, int>{};
    for (final v in values) {
      counts[v] = (counts[v] ?? 0) + 1;
    }
    var best = values.first;
    for (final v in values) {
      if (counts[v]! > counts[best]!) best = v;
    }
    return best;
  }

  static List<Mesocycle> _blockMesocycles(List<(DateTime, DateTime)> weeks, _BlockPlan plan) {
    final blocks = _fourWeekBlocks(weeks.length);
    return [
      for (var n = 0; n < blocks.length; n++)
        () {
          final idx = blocks[n];
          final type = _predominant([for (final w in idx) plan.weeks[w].block]);
          return Mesocycle(
            number: n + 1,
            name: 'Meso ${n + 1} – ${type.label}',
            type: type,
            startDate: weeks[idx.first].$1,
            endDate: weeks[idx.last].$2,
            weeks: idx.length,
            objective: _defaultObjective(type),
          );
        }(),
    ];
  }

  /// Lunes de la semana (o el mismo día si ya es lunes).
  static DateTime _startOfWeek(DateTime date) =>
      DateTime(date.year, date.month, date.day - (date.weekday - DateTime.monday));

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  static bool _overlaps(MacrocycleEvent e, DateTime start, DateTime end) =>
      !_day(e.startDate).isAfter(end) && !_day(e.endDate).isBefore(start);

  /// Un microciclo por semana (lunes a domingo) entre las dos fechas.
  static List<Microcycle> _calculateMicrocycles(
    DateTime start,
    DateTime end,
    List<MacrocycleEvent> events,
  ) {
    final microcycles = <Microcycle>[];
    var current = start;
    var number = 1;
    while (current.isBefore(end)) {
      var weekEnd = DateTime(current.year, current.month, current.day + 6);
      if (weekEnd.isAfter(end)) weekEnd = end;
      final type = _microcycleTypeForWeek(current, weekEnd, events);
      microcycles.add(Microcycle(
        number: number,
        startDate: current,
        endDate: weekEnd,
        weekNumber: _isoWeek(current),
        type: type,
        hasPeakPerformance: events.any((e) =>
            e.type == EventType.competencia && _overlaps(e, current, weekEnd)),
      ));
      current = DateTime(current.year, current.month, current.day + 7);
      number++;
    }
    return microcycles;
  }

  /// Tipo de la semana según los eventos (misma prioridad que el servidor).
  static MicrocycleType _microcycleTypeForWeek(
    DateTime weekStart,
    DateTime weekEnd,
    List<MacrocycleEvent> events,
  ) {
    final week = events.where((e) => _overlaps(e, weekStart, weekEnd)).toList();
    bool has(EventType t) => week.any((e) => e.type == t);
    if (has(EventType.competencia)) return MicrocycleType.competitivo;
    if (has(EventType.evaluacion)) return MicrocycleType.evaluacion;
    if (has(EventType.descanso)) return MicrocycleType.recuperacion;
    if (has(EventType.campus)) return MicrocycleType.choque;
    if (has(EventType.concentracion)) return MicrocycleType.activacion;

    final next = events
        .where((e) =>
            e.type == EventType.competencia && _day(e.startDate).isAfter(weekEnd))
        .toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));
    if (next.isNotEmpty &&
        _day(next.first.startDate).difference(weekStart).inDays <= 14) {
      return MicrocycleType.activacion;
    }
    return MicrocycleType.ordinario;
  }

  static int _weeksBetween(DateTime a, DateTime b) =>
      (b.difference(a).inDays / 7).ceil();

  /// Etapas: Preparatorio General, Preparatorio Especial (2 semanas antes de
  /// la primera competencia), Competitivo (de la primera a la última
  /// competencia) y Transición.
  static List<MacrocyclePeriod> _calculatePeriods(
    DateTime start,
    DateTime end,
    List<MacrocycleEvent> events,
  ) {
    final comps = events.where((e) => e.type == EventType.competencia).toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));

    if (comps.isEmpty) {
      return [
        MacrocyclePeriod(
          name: PeriodType.preparatorioGeneral.label,
          type: PeriodType.preparatorioGeneral,
          startDate: start,
          endDate: end,
          weeks: _weeksBetween(start, end),
        ),
      ];
    }

    final periods = <MacrocyclePeriod>[];
    final firstStart = _day(comps.first.startDate);
    final lastEnd = comps.map((c) => _day(c.endDate)).reduce((a, b) => a.isAfter(b) ? a : b);
    final twoWeeksBefore = DateTime(firstStart.year, firstStart.month, firstStart.day - 14);

    if (twoWeeksBefore.isAfter(start)) {
      periods.add(MacrocyclePeriod(
        name: PeriodType.preparatorioGeneral.label,
        type: PeriodType.preparatorioGeneral,
        startDate: start,
        endDate: twoWeeksBefore.subtract(const Duration(days: 1)),
        weeks: _weeksBetween(start, twoWeeksBefore).clamp(1, 999),
      ));
      periods.add(MacrocyclePeriod(
        name: PeriodType.preparatorioEspecial.label,
        type: PeriodType.preparatorioEspecial,
        startDate: twoWeeksBefore,
        endDate: firstStart.subtract(const Duration(days: 1)),
        weeks: 2,
      ));
    }

    periods.add(MacrocyclePeriod(
      name: PeriodType.competitivo.label,
      type: PeriodType.competitivo,
      startDate: firstStart,
      endDate: lastEnd,
      weeks: _weeksBetween(firstStart, lastEnd).clamp(1, 999),
    ));

    if (lastEnd.isBefore(end)) {
      final transStart = lastEnd.add(const Duration(days: 1));
      periods.add(MacrocyclePeriod(
        name: PeriodType.transicion.label,
        type: PeriodType.transicion,
        startDate: transStart,
        endDate: end,
        weeks: _weeksBetween(transStart, end).clamp(1, 999),
      ));
    }
    return periods;
  }

  /// Mesociclos consecutivos de 4 semanas (el último puede ser menor). El tipo
  /// sale de la etapa que predomina en esas semanas (igual que el servidor).
  static List<Mesocycle> _calculateMesocycles(
    List<Microcycle> microcycles,
    List<MacrocyclePeriod> periods,
  ) {
    final ordered = [...microcycles]..sort((a, b) => a.startDate.compareTo(b.startDate));
    if (ordered.isEmpty) return [];
    final periodOfWeek = [
      for (final m in ordered)
        periods
                .where((p) => !_day(m.startDate).isBefore(_day(p.startDate)) && !_day(m.startDate).isAfter(_day(p.endDate)))
                .firstOrNull
                ?.type ??
            (periods.isEmpty ? PeriodType.preparatorioGeneral : periods.last.type),
    ];
    final seen = <PeriodType>{};
    final blocks = _fourWeekBlocks(ordered.length);
    return [
      for (var n = 0; n < blocks.length; n++)
        () {
          final idx = blocks[n];
          final periodType = _predominant([for (final w in idx) periodOfWeek[w]]);
          final type = _mesoTypeFromPeriod(periodType, isFirst: seen.add(periodType));
          final typeName = type.name[0].toUpperCase() + type.name.substring(1);
          return Mesocycle(
            number: n + 1,
            name: 'Meso ${n + 1} – $typeName',
            type: type,
            startDate: ordered[idx.first].startDate,
            endDate: ordered[idx.last].endDate,
            weeks: idx.length,
            objective: _defaultObjective(type),
          );
        }(),
    ];
  }

  static MesocycleType _mesoTypeFromPeriod(PeriodType type, {required bool isFirst}) {
    switch (type) {
      case PeriodType.preparatorioGeneral:
        return isFirst ? MesocycleType.introductorio : MesocycleType.desarrollador;
      case PeriodType.preparatorioEspecial:
        return MesocycleType.precompetitivo;
      case PeriodType.competitivo:
        return MesocycleType.competitivo;
      case PeriodType.transicion:
        return MesocycleType.recuperacion;
      case PeriodType.etapa:
        return MesocycleType.desarrollador;
    }
  }

  static String _defaultObjective(MesocycleType type) {
    switch (type) {
      case MesocycleType.introductorio:
        return 'Adaptación y acondicionamiento base';
      case MesocycleType.desarrollador:
        return 'Desarrollo de capacidades físicas y técnicas';
      case MesocycleType.estabilizador:
        return 'Estabilización y consolidación de logros';
      case MesocycleType.competitivo:
        return 'Rendimiento máximo en competencia';
      case MesocycleType.recuperacion:
        return 'Recuperación y regeneración';
      case MesocycleType.precompetitivo:
        return 'Preparación específica para competencia';
      case MesocycleType.acumulacion:
        return 'Volumen alto: capacidades básicas, condición general y técnica de base (efecto residual largo)';
      case MesocycleType.transformacion:
        return 'Más intensidad y menos volumen: precisión, táctica y lanzamientos a ritmo de competencia';
      case MesocycleType.realizacion:
        return 'Descarga y modelación competitiva: afinar estrategia, confianza y pico de rendimiento';
    }
  }

  /// Nombre de etapa y mesociclo de cada semana, y su distribución: la que
  /// el entrenador definió para el tipo de mesociclo o, si no la definió, la
  /// del tipo de microciclo (igual que el servidor).
  static List<Microcycle> _enrichMicrocycles(
    List<Microcycle> microcycles,
    List<MacrocyclePeriod> periods,
    List<Mesocycle> mesocycles,
    Map<MesocycleType, TrainingDistribution> mesoDistributions,
  ) {
    return microcycles.map((micro) {
      final day = micro.startDate;
      final period = periods
              .where((p) => !day.isBefore(p.startDate) && !day.isAfter(p.endDate))
              .firstOrNull ??
          periods.where((p) => !p.startDate.isAfter(micro.endDate)).lastOrNull;
      final meso = mesocycles
          .where((m) => !day.isBefore(m.startDate) && !day.isAfter(m.endDate))
          .firstOrNull;
      return micro.copyWith(
        periodName: period?.name,
        mesocycleName: meso?.name,
        trainingDistribution: (meso == null ? null : mesoDistributions[meso.type]) ??
            TrainingDistribution.forMicrocycleType(micro.type),
      );
    }).toList();
  }

  /// Número de semana ISO 8601 (igual que el servidor).
  static int _isoWeek(DateTime date) {
    final thursday = date.add(Duration(days: 4 - date.weekday));
    final firstJan = DateTime(thursday.year, 1, 1);
    return thursday.difference(firstJan).inDays ~/ 7 + 1;
  }
}

// ═══════════════════════════════════════════════════════════════════
// PLANIFICADOR POR BLOQUES (ATR) — mismo algoritmo que el servidor
// (Services/Planning/BlockPeriodization.cs)
// ═══════════════════════════════════════════════════════════════════

class _WeekPlan {
  final int stage;
  final MesocycleType block;
  final MicrocycleType microType;
  const _WeekPlan(this.stage, this.block, this.microType);
}

class _StagePlan {
  final int firstWeek;
  final int lastWeek;
  final String name;
  final bool isRecovery;
  const _StagePlan(this.firstWeek, this.lastWeek, this.name, {this.isRecovery = false});
}

class _BlockPlan {
  final List<_WeekPlan> weeks;
  final List<_StagePlan> stages;
  const _BlockPlan(this.weeks, this.stages);
}

/// Etapas ATR: acumulación (2-6 sem) → transformación (2-4 sem) →
/// realización (1-2 sem + competencia). Etapas de 6-10 semanas; ventanas
/// más largas se parten en etapas de 8 semanas que terminan en un control.
abstract final class _BlockPlanner {
  static const controlStage = 'Etapa de control';
  static const _maxPrepWeeks = 10;

  static _BlockPlan build(List<(DateTime, DateTime)> weeks, List<MacrocycleEvent> events) {
    final n = weeks.length;
    final stages = <_StagePlan>[];
    final slots = List<_WeekPlan?>.filled(n, null);
    if (n == 0) return _BlockPlan(const [], stages);

    DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);
    final comps = events.where((e) => e.type == EventType.competencia).toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));
    MacrocycleEvent? compAt(int i) => comps
        .where((c) => !day(c.startDate).isAfter(weeks[i].$2) && !day(c.endDate).isBefore(weeks[i].$1))
        .firstOrNull;
    bool isComp(int i) => compAt(i) != null;

    // Ventanas competitivas (máximo 1 semana libre entre competencias).
    final clusters = <(int, int)>[];
    for (var i = 0; i < n; i++) {
      if (!isComp(i)) continue;
      if (clusters.isNotEmpty && i - clusters.last.$2 <= 2) {
        clusters[clusters.length - 1] = (clusters.last.$1, i);
      } else {
        clusters.add((i, i));
      }
    }

    var stage = 0;
    void addStage(int from, int to, String name, {bool recovery = false}) {
      stage++;
      stages.add(_StagePlan(from, to, name, isRecovery: recovery));
    }

    void fill(int from, int count, MesocycleType block, MicrocycleType Function(int j, int len) type) {
      for (var j = 0; j < count; j++) {
        slots[from + j] = _WeekPlan(stage, block, type(j, count));
      }
    }

    void atr(int from, int to, int realization, String name, {required bool endsInCompetition}) {
      addStage(from, to, name);
      final length = to - from + 1;
      realization = realization < 1 ? 1 : (realization > length ? length : realization);
      final prep = length - realization;
      final int transmutation = prep <= 1 ? prep : max(1, min(4, (prep * 0.4).round()));
      final accumulation = prep - transmutation;

      fill(from, accumulation, MesocycleType.acumulacion, (j, len) {
        if (len >= 4 && j == len - 1) return MicrocycleType.descarga;
        return j == 0 ? MicrocycleType.ordinario : MicrocycleType.choque;
      });
      fill(from + accumulation, transmutation, MesocycleType.transformacion,
          (_, __) => MicrocycleType.intensidad);
      final rFrom = from + accumulation + transmutation;
      fill(rFrom, realization, MesocycleType.realizacion, (j, len) {
        if (isComp(rFrom + j)) return MicrocycleType.competitivo;
        if (endsInCompetition) return MicrocycleType.activacion;
        return j == len - 1 ? MicrocycleType.evaluacion : MicrocycleType.activacion;
      });
    }

    var cursor = 0;
    if (clusters.isEmpty) {
      while (cursor < n) {
        final remaining = n - cursor;
        final length = remaining <= _maxPrepWeeks + 1 ? remaining : 8;
        atr(cursor, cursor + length - 1, 1, controlStage, endsInCompetition: false);
        cursor += length;
      }
    } else {
      for (var c = 0; c < clusters.length; c++) {
        final (compFrom, compTo) = clusters[c];
        final target = compAt(compFrom)?.name ?? 'Competencia';

        if (c > 0 && compFrom - cursor >= 5) {
          addStage(cursor, cursor, 'Recuperación', recovery: true);
          fill(cursor, 1, MesocycleType.recuperacion, (_, __) => MicrocycleType.recuperacion);
          cursor++;
        }

        if (compFrom < cursor) {
          addStage(cursor, compTo, target);
          final from = cursor;
          fill(from, compTo - from + 1, MesocycleType.realizacion,
              (j, _) => isComp(from + j) ? MicrocycleType.competitivo : MicrocycleType.activacion);
        } else {
          var from = cursor;
          while (compFrom - from > _maxPrepWeeks + 1) {
            atr(from, from + 7, 1, controlStage, endsInCompetition: false);
            from += 8;
          }
          final compWeeks = compTo - compFrom + 1;
          final preWeeks = compFrom - from;
          atr(from, compTo, compWeeks + (preWeeks >= 3 ? 1 : 0), target, endsInCompetition: true);
        }
        cursor = compTo + 1;
      }

      if (cursor < n) {
        addStage(cursor, n - 1, 'Transición', recovery: true);
        fill(cursor, n - cursor, MesocycleType.recuperacion, (_, __) => MicrocycleType.recuperacion);
      }
    }

    return _BlockPlan(
      [
        for (var i = 0; i < n; i++)
          slots[i] ?? _WeekPlan(stage, MesocycleType.acumulacion, MicrocycleType.ordinario),
      ],
      stages,
    );
  }
}
