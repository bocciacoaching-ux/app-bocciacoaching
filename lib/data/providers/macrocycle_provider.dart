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
  Future<void> loadMacrocycles({String? teamId}) async {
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
      final summaries = await _service.getByTeam(teamId);
      if (summaries == null) {
        await _loadFromCache(teamId);
      } else {
        final ids = summaries
            .map((s) => s.macrocycleId)
            .whereType<String>()
            .where((id) => id.isNotEmpty)
            .toList();
        final full = await Future.wait(ids.map(_service.getById));
        _macrocycles = full.whereType<Macrocycle>().toList()
          ..sort((a, b) => b.startDate.compareTo(a.startDate));
        _isOffline = false;
        await _saveCache();
      }
    } catch (e) {
      debugPrint('[MacrocycleProvider] loadMacrocycles error: $e');
      await _loadFromCache(teamId);
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Vuelve a pedir un macrociclo a la API y lo reemplaza en la lista.
  Future<Macrocycle?> refreshOne(String macrocycleId) async {
    final fresh = await _service.getById(macrocycleId);
    if (fresh != null) {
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

    // 1. Etapas (antes de cambiar fechas o eventos, que las recalculan).
    for (final p in edited.periods) {
      final before = original.periods
          .where((o) => o.macrocyclePeriodId == p.macrocyclePeriodId)
          .firstOrNull;
      if (p.macrocyclePeriodId == null || before == null) continue;
      if (before.name != p.name || before.type != p.type) {
        check(
          await _service.updatePeriod(
            macrocyclePeriodId: p.macrocyclePeriodId!,
            name: p.name,
            type: p.type.name,
          ),
          'No se pudo actualizar la etapa ${p.name}.',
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
        check(
          await _service.updateMesocycle(
            mesocycleId: m.mesocycleId!,
            name: m.name,
            type: m.type.name,
            objective: m.objective ?? '',
          ),
          'No se pudo actualizar ${m.name}.',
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
        check(
          await _service.updateMicrocycle(
            microcycleId: micro.microcycleId!,
            macrocycleId: macroId,
            type: typeChanged ? micro.type.name : null,
            hasPeakPerformance: peakChanged ? micro.hasPeakPerformance : null,
            trainingDistribution:
                distChanged || typeChanged ? micro.trainingDistribution.toJson() : null,
          ),
          'No se pudo actualizar la semana ${micro.number}.',
        );
      }
    }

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
            notes: e.notes,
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
            notes: e.notes,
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
      (a.notes ?? '') == (b.notes ?? '');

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
  }) {
    final start = _startOfWeek(startDate);
    final end = DateTime(endDate.year, endDate.month, endDate.day);

    final microcycles = _calculateMicrocycles(start, end, events);
    final periods = _calculatePeriods(start, end, events);
    final mesocycles = _calculateMesocycles(microcycles, periods);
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
    );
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

  /// Mesociclos de hasta 4 semanas dentro de cada etapa.
  static List<Mesocycle> _calculateMesocycles(
    List<Microcycle> microcycles,
    List<MacrocyclePeriod> periods,
  ) {
    final mesocycles = <Mesocycle>[];
    var number = 1;
    for (final period in periods) {
      final micros = microcycles
          .where((m) =>
              !m.startDate.isBefore(period.startDate) &&
              !m.startDate.isAfter(period.endDate))
          .toList();
      for (var i = 0; i < micros.length; i += 4) {
        final block = micros.sublist(i, (i + 4).clamp(0, micros.length));
        final type = _mesoTypeFromPeriod(period.type, isFirst: i == 0);
        final typeName = type.name[0].toUpperCase() + type.name.substring(1);
        mesocycles.add(Mesocycle(
          number: number,
          name: 'Meso $number – $typeName',
          type: type,
          startDate: block.first.startDate,
          endDate: block.last.endDate,
          weeks: block.length,
          objective: _defaultObjective(type),
        ));
        number++;
      }
    }
    return mesocycles;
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
