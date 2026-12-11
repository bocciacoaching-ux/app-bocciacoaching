import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/services/coach_agenda_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/coach_agenda.dart';
import '../../../data/models/macrocycle.dart';
import '../../../data/models/microcycle.dart';
import '../../../data/providers/macrocycle_provider.dart';
import '../../../data/providers/team_provider.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/profile_menu_button.dart';
import '../widgets/macrocycle_style.dart';
import 'micro_planner_screen.dart';
import '../../../core/features/feature_keys.dart';
import '../../../core/features/feature_guard.dart';
import '../../../data/providers/feature_provider.dart';
import 'training_session_detail_screen.dart' show openSessionDetail;
import '../../../shared/widgets/app_modal.dart';
import '../../../core/reports/training_week.dart';
import '../../../core/services/session_schedule_service.dart';
import '../../../data/providers/wellness_provider.dart';
import '../widgets/session_schedule_sheet.dart';
import '../widgets/training_week_board.dart';

/// Entrenamiento del entrenador:
/// - **Atletas**: la semana de cada atleta en una fila (L-D) para ver de un
///   vistazo qué días ya tiene programados, con accesos a planificar, ver
///   sesiones o crear una sesión en un día.
/// - **Mi calendario**: las actividades propias del entrenador (relleno sólido)
///   y las sesiones que programó a sus atletas (con textura rayada).
class MicrocycleOverviewScreen extends StatefulWidget {
  const MicrocycleOverviewScreen({super.key});

  @override
  State<MicrocycleOverviewScreen> createState() => _MicrocycleOverviewScreenState();
}

class _MicrocycleOverviewScreenState extends State<MicrocycleOverviewScreen> with SingleTickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final _agendaService = CoachAgendaService.instance;
  late final TabController _tabs;

  static const _dayShort = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
  static const _dayNames = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];
  static const _apiDays = ['Lunes', 'Martes', 'Miercoles', 'Jueves', 'Viernes', 'Sabado', 'Domingo'];
  static const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
  static const _monthsLong = [
    'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio',
    'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre',
  ];

  // Semana por atleta.
  late DateTime _weekStart;
  CoachAgenda? _week;
  bool _loadingWeek = true;
  String? _weekError;

  /// Tablero de la semana (por día) o la vista por atleta.
  bool _board = true;

  /// Filtro del tablero: null = todos; "cat:BC2" o "ath:{id}".
  String? _filter;

  /// Semáforo de bienestar de hoy por atleta (equipo seleccionado).
  Map<String, String?> _wellnessToday = const {};

  // Calendario del entrenador.
  late DateTime _month;
  late DateTime _selectedDay;
  CoachAgenda? _monthAgenda;
  bool _loadingMonth = true;
  String? _monthError;
  bool _showActivities = true;
  bool _showSessions = true;

  static bool _isRecent(Macrocycle m) => m.endDate.isAfter(DateTime.now().subtract(const Duration(days: 30)));

  String? get _teamId => context.read<TeamProvider>().selectedTeam?.teamId;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this)..addListener(() => setState(() {}));
    final today = dayOnly(DateTime.now());
    _weekStart = today.subtract(Duration(days: today.weekday - 1));
    _month = DateTime(today.year, today.month);
    _selectedDay = today;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<MacrocycleProvider>().loadMacrocycles(teamId: _teamId, loadFullWhere: _isRecent);
      _loadWeek();
      _loadMonth();
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _loadWeek() async {
    setState(() {
      _loadingWeek = _week == null;
      _weekError = null;
    });
    final r = await _agendaService.agenda(_weekStart, _weekStart.add(const Duration(days: 6)), teamId: _teamId);
    if (!mounted) return;
    setState(() {
      _loadingWeek = false;
      if (r.ok) {
        _week = r.data;
      } else {
        _weekError = r.error;
      }
    });
    _loadWellness();
  }

  Future<void> _loadWellness() async {
    final teamId = _teamId;
    if (teamId == null) return;
    try {
      final h = await context.read<WellnessProvider>().service.getTeamHistory(teamId, days: 7);
      if (!mounted) return;
      final today = dayOnly(DateTime.now());
      setState(() => _wellnessToday = {
            for (final e in h.byAthlete.entries)
              e.key: e.value.where((w) => _sameDay(w.date, today)).firstOrNull?.level,
          });
    } catch (_) {
      // Sin bienestar: las tarjetas muestran el punto gris.
    }
  }

  /// Carga la cuadrícula del mes (de lunes a domingo, 6 semanas).
  Future<void> _loadMonth() async {
    setState(() {
      _loadingMonth = _monthAgenda == null;
      _monthError = null;
    });
    final (from, to) = _gridRange(_month);
    final r = await _agendaService.agenda(from, to, teamId: _teamId);
    if (!mounted) return;
    setState(() {
      _loadingMonth = false;
      if (r.ok) {
        _monthAgenda = r.data;
      } else {
        _monthError = r.error;
      }
    });
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      context.read<MacrocycleProvider>().loadMacrocycles(teamId: _teamId, loadFullWhere: _isRecent),
      _loadWeek(),
      _loadMonth(),
    ]);
  }

  static (DateTime, DateTime) _gridRange(DateTime month) {
    final first = DateTime(month.year, month.month);
    final start = first.subtract(Duration(days: first.weekday - 1));
    return (start, start.add(const Duration(days: 41)));
  }

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  // ══════════════════════════════════════════════════════════════════
  // BUILD
  // ══════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      maxContentWidth: AppContentWidth.wide,
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      drawer: const AppDrawer(activeRoute: AppDrawerRoute.entrenamiento),
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        leading: AppScaffold.usesPersistentDrawer(context)
            ? null
            : IconButton(tooltip: 'Abrir menú',
                icon: Icon(Icons.menu, color: AppColors.textSecondary),
                onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              ),
        title: const Text('Entrenamiento', style: AppTextStyles.titleLarge),
        centerTitle: true,
        actions: const [ProfileMenuButton(), SizedBox(width: AppSpace.s8)],
        bottom: TabBar(
          controller: _tabs,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textSecondary,
          indicatorColor: AppColors.primary,
          labelStyle: const TextStyle(fontWeight: FontWeight.w800),
          tabs: const [
            Tab(icon: Icon(Icons.view_week_rounded, size: 20), text: 'Semana'),
            Tab(icon: Icon(Icons.calendar_month_rounded, size: 20), text: 'Mi calendario'),
          ],
        ),
      ),
      floatingActionButton: _tabs.index == 1 && context.watch<FeatureProvider>().isEnabled(FeatureKeys.coachAgenda)
          ? FloatingActionButton.extended(
              onPressed: () => _editActivity(null, day: _selectedDay),
              backgroundColor: AppColors.primaryFill,
              foregroundColor: AppColors.white,
              icon: const Icon(Icons.add),
              label: const Text('Nueva actividad'),
            )
          : null,
      body: TabBarView(
        controller: _tabs,
        children: [
          RefreshIndicator(onRefresh: _refreshAll, child: _athletesTab()),
          // Mi calendario: bloqueado si el plan no incluye la agenda.
          FeatureLockedView(
            keyFor: (_) => FeatureKeys.coachAgenda,
            child: RefreshIndicator(onRefresh: _refreshAll, child: _calendarTab()),
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  // PESTAÑA ATLETAS: la semana de cada atleta
  // ══════════════════════════════════════════════════════════════════

  Widget _athletesTab() {
    final macros = context.watch<MacrocycleProvider>();
    final week = _week;
    final weekEnd = _weekStart.add(const Duration(days: 6));

    // Atletas: los de los macrociclos vigentes y los que tienen semana en el rango.
    final athletes = <String, String>{};
    for (final m in macros.macrocycles.where(_isRecent)) {
      if (m.athleteId.isNotEmpty) athletes[m.athleteId] = m.athleteName.isEmpty ? 'Atleta' : m.athleteName;
    }
    for (final m in week?.microcycles ?? const <AgendaMicro>[]) {
      athletes.putIfAbsent(m.athleteId, () => m.athleteName);
    }
    final sessions = week?.sessions ?? const <AgendaSession>[];
    final ids = athletes.keys.toList()
      ..sort((a, b) {
        // Primero los que tienen semana planificada, luego por nombre.
        final ha = week?.microcycles.any((m) => m.athleteId == a) ?? false;
        final hb = week?.microcycles.any((m) => m.athleteId == b) ?? false;
        if (ha != hb) return ha ? -1 : 1;
        return athletes[a]!.toLowerCase().compareTo(athletes[b]!.toLowerCase());
      });

    final programmed = sessions.where((s) => !s.cancelled).length;
    final done = sessions.where((s) => s.isDone).length;
    final withWeek = ids.where((id) => sessions.any((s) => s.athleteId == id && !s.cancelled)).length;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s32),
      children: [
        _weekHeader(weekEnd, programmed, done, withWeek, ids.length),
        const SizedBox(height: 10),
        _viewBar(sessions),
        const SizedBox(height: 10),
        if (_board && !_loadingWeek && _weekError == null && week != null && ids.isNotEmpty)
          ..._boardView(week, athletes)
        else ...[
        if (!_board) ...[_statusLegend(), const SizedBox(height: 12)],
        if ((macros.isLoading && macros.macrocycles.isEmpty) || _loadingWeek)
          Padding(
            padding: EdgeInsets.all(AppSpace.s40),
            child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
          )
        else if (_weekError != null)
          _errorBox(_weekError!, _loadWeek)
        else if (ids.isEmpty)
          _emptyAthletes()
        else
          for (final id in ids) _athleteWeekCard(id, athletes[id]!, week!, sessions.where((s) => s.athleteId == id).toList()),
        ],
      ],
    );
  }

  // ── Tablero de la semana ─────────────────────────────────────────

  Widget _viewBar(List<AgendaSession> sessions) {
    final live = sessions.where((s) => s.inProgress).length;
    return Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
      SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: true, icon: Icon(Icons.view_column_rounded, size: 18), label: Text('Tablero')),
          ButtonSegment(value: false, icon: Icon(Icons.people_alt_outlined, size: 18), label: Text('Por atleta')),
        ],
        selected: {_board},
        showSelectedIcon: false,
        style: const ButtonStyle(visualDensity: VisualDensity.compact),
        onSelectionChanged: (v) => setState(() => _board = v.first),
      ),
      if (live > 0)
        ActionChip(
          avatar: const Icon(Icons.circle, size: 10, color: AppColors.error),
          backgroundColor: AppColors.error.withValues(alpha: 0.1),
          side: BorderSide.none,
          label: Text('$live ${live == 1 ? 'entrenando' : 'entrenando'} ahora',
              style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.w700)),
          onPressed: () => Navigator.of(context).pushNamed(AppRoutes.liveTrainings),
        ),
    ]);
  }

  List<Widget> _boardView(CoachAgenda week, Map<String, String> athletes) {
    final members = context.watch<TeamProvider>().members;
    final categories = <String, String>{
      for (final m in members)
        if ((m.category ?? '').trim().isNotEmpty && athletes.containsKey(m.userId)) m.userId: m.category!.trim().toUpperCase(),
    };
    final cats = categories.values.toSet().toList()..sort();
    final withSessions = athletes.keys.where((id) => week.sessions.any((s) => s.athleteId == id)).toList()
      ..sort((a, b) => athletes[a]!.toLowerCase().compareTo(athletes[b]!.toLowerCase()));

    Set<String>? ids;
    final f = _filter;
    if (f != null && f.startsWith('cat:')) {
      ids = {for (final e in categories.entries) if (e.value == f.substring(4)) e.key};
    } else if (f != null && f.startsWith('ath:')) {
      ids = {f.substring(4)};
    }
    final tw = TrainingWeek(_weekStart, week.sessions).only(ids);
    final wide = MediaQuery.sizeOf(context).width >= 700;

    Widget chip(String? key, String label) => Padding(
          padding: const EdgeInsets.only(right: 6),
          child: ChoiceChip(
            label: Text(label),
            selected: _filter == key,
            onSelected: (_) => setState(() => _filter = key),
          ),
        );

    return [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          chip(null, 'Todos (${athletes.length})'),
          for (final c in cats) chip('cat:$c', c),
          for (final id in withSessions) chip('ath:$id', athletes[id]!.split(' ').take(2).join(' ')),
        ]),
      ),
      const SizedBox(height: 10),
      if (wide) ...[
        TrainingWeekLoad(loads: tw.loads, today: tw.today),
        const SizedBox(height: 10),
      ],
      TrainingWeekBoard(
        week: tw,
        wellness: _wellnessToday,
        onOpen: (s) => _openSession(s.id),
        onOptions: _sessionOptions,
        onDrop: _dropSession,
        onCreate: (day) => _createOn(day, ids),
      ),
      if (wide) ...[
        const SizedBox(height: 8),
        const Text(
          'Arrastra una sesión a otro día para moverla (solo si no se ha iniciado). Con Alt presionada se copia.',
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
      ],
    ];
  }

  static const _weekdayNames = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];

  Future<void> _dropSession(AgendaSession s, DateTime day, bool copy) async {
    final label = '${_weekdayNames[day.weekday - 1]} ${day.day}';
    if (!copy && !s.canMove) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('La sesión ya se inició'),
          content: Text('No se puede mover. ¿Quieres copiarla al $label?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Copiar')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      copy = true;
    }
    final svc = SessionScheduleService.instance;
    final String? error;
    if (copy) {
      final r = await svc.copy(s.id, date: day, athleteIds: [s.athleteId]);
      error = r.error;
    } else {
      final r = await svc.move(s.id, date: day);
      error = r.error;
    }
    if (!mounted) return;
    if (error != null) {
      showMacroSnack(context, error, error: true);
    } else {
      showMacroSnack(context, '${s.athleteName}: sesión ${copy ? 'copiada' : 'movida'} al $label.', success: true);
      _refreshAll();
    }
  }

  Future<void> _sessionOptions(AgendaSession s) async {
    final action = await showAppModal<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('${s.athleteName}${s.scheduledTime == null ? '' : ' · ${s.scheduledTime}'}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
          ListTile(
            leading: const Icon(Icons.open_in_new_rounded),
            title: const Text('Ver la sesión'),
            onTap: () => Navigator.pop(ctx, 'open'),
          ),
          if (s.canMove)
            ListTile(
              leading: const Icon(Icons.event_repeat_rounded),
              title: const Text('Mover a otra fecha'),
              onTap: () => Navigator.pop(ctx, 'move'),
            ),
          ListTile(
            leading: const Icon(Icons.copy_all_rounded),
            title: const Text('Copiar a otro día'),
            onTap: () => Navigator.pop(ctx, 'copy'),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (action == null || !mounted) return;
    if (action == 'open') return _openSession(s.id);
    final changed = await showSessionScheduleSheet(
        context, s.id, action == 'move' ? SessionScheduleMode.move : SessionScheduleMode.copy);
    if (changed && mounted) _refreshAll();
  }

  /// "+ Sesión" en un día: el atleta con semana planificada ese día (o elegirlo).
  Future<void> _createOn(DateTime day, Set<String>? ids) async {
    final micros = (_week?.microcycles ?? const <AgendaMicro>[])
        .where((m) => m.contains(day) && (ids == null || ids.contains(m.athleteId)))
        .toList()
      ..sort((a, b) => a.athleteName.toLowerCase().compareTo(b.athleteName.toLowerCase()));
    if (micros.isEmpty) {
      showMacroSnack(context, 'Ningún atleta tiene una semana planificada ese día.', error: true);
      return;
    }
    var micro = micros.first;
    if (micros.length > 1) {
      final picked = await showAppModal<AgendaMicro>(
        context: context,
        showDragHandle: true,
        backgroundColor: AppColors.surface,
        builder: (ctx) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('Nueva sesión el ${_weekdayNames[day.weekday - 1]} ${day.day}: ¿para quién?',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            Flexible(
              child: ListView(shrinkWrap: true, children: [
                for (final m in micros)
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.primary10,
                      child: Text(_initials(m.athleteName),
                          style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800, fontSize: 12)),
                    ),
                    title: Text(m.athleteName),
                    subtitle: Text('${m.macrocycleName} · Semana ${m.number}'),
                    onTap: () => Navigator.pop(ctx, m),
                  ),
              ]),
            ),
            const SizedBox(height: 8),
          ]),
        ),
      );
      if (picked == null || !mounted) return;
      micro = picked;
    }
    await _createSession(micro, day.weekday - 1);
  }

  Widget _weekHeader(DateTime weekEnd, int programmed, int done, int withWeek, int athletes) {
    final today = dayOnly(DateTime.now());
    final isThisWeek = !today.isBefore(_weekStart) && !today.isAfter(weekEnd);
    final range = _weekStart.month == weekEnd.month
        ? '${_weekStart.day} – ${weekEnd.day} de ${_monthsLong[weekEnd.month - 1].toLowerCase()}'
        : '${_weekStart.day} ${_months[_weekStart.month - 1]} – ${weekEnd.day} ${_months[weekEnd.month - 1]}';
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpace.s8, AppSpace.s8, AppSpace.s8, AppSpace.s12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.headerGradientTop, AppColors.headerGradientBottom],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(children: [
        Row(children: [
          IconButton(
            tooltip: 'Semana anterior',
            icon: const Icon(Icons.chevron_left_rounded, color: AppColors.white),
            onPressed: () {
              setState(() => _weekStart = _weekStart.subtract(const Duration(days: 7)));
              _loadWeek();
            },
          ),
          Expanded(
            child: Column(children: [
              Text(isThisWeek ? 'Esta semana' : 'Semana', style: TextStyle(color: AppColors.white.withValues(alpha: 0.8), fontSize: AppType.label)),
              Text(range, style: const TextStyle(color: AppColors.white, fontSize: AppType.titleSm, fontWeight: FontWeight.w900)),
            ]),
          ),
          IconButton(
            tooltip: 'Semana siguiente',
            icon: const Icon(Icons.chevron_right_rounded, color: AppColors.white),
            onPressed: () {
              setState(() => _weekStart = _weekStart.add(const Duration(days: 7)));
              _loadWeek();
            },
          ),
        ]),
        const SizedBox(height: AppSpace.s6),
        Wrap(alignment: WrapAlignment.center, spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
          MacroHeaderChip(icon: Icons.people_alt_outlined, label: '$withWeek de $athletes atletas con sesiones'),
          MacroHeaderChip(icon: Icons.event_available_rounded, label: '$programmed sesiones'),
          MacroHeaderChip(icon: Icons.check_circle_outline_rounded, label: '$done realizadas'),
          if (!isThisWeek)
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () {
                final t = dayOnly(DateTime.now());
                setState(() => _weekStart = t.subtract(Duration(days: t.weekday - 1)));
                _loadWeek();
              },
              child: const MacroHeaderChip(icon: Icons.today_rounded, label: 'Ir a hoy'),
            ),
        ]),
      ]),
    );
  }

  Widget _statusLegend() => Wrap(spacing: AppSpace.s12, runSpacing: AppSpace.s6, children: [
        _legendDot(AppColors.primary, 'Programada'),
        _legendDot(AppColors.inProgress, 'En curso'),
        _legendDot(AppColors.success, 'Realizada'),
        _legendDot(AppColors.error, 'Cancelada'),
        Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(3),
              border: Border.all(color: AppColors.borderStrong, style: BorderStyle.solid),
            ),
          ),
          const SizedBox(width: AppSpace.s4),
          Text('Libre', style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
        ]),
      ]);

  Widget _legendDot(Color c, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: AppSpace.s4),
        Text(text, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
      ]);

  Widget _athleteWeekCard(String athleteId, String name, CoachAgenda week, List<AgendaSession> sessions) {
    final micros = week.microcycles.where((m) => m.athleteId == athleteId).toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));
    final micro = micros.isEmpty ? null : micros.first;
    final active = sessions.where((s) => !s.cancelled).toList();
    final daysWithSession = {for (final s in active) s.date.weekday};
    final done = sessions.where((s) => s.isDone).length;
    final type = micro == null ? null : MicrocycleType.parse(micro.type);

    return MacroCard(
      margin: const EdgeInsets.only(bottom: AppSpace.s12),
      accent: type == null ? AppColors.iconMuted : MacroStyle.micro(type),
      padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s12, AppSpace.s12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.primary10,
            child: Text(_initials(name),
                style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w900, fontSize: AppType.bodySm)),
          ),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
              const SizedBox(height: AppSpace.s2),
              Text(
                micro == null ? 'Sin microciclo esta semana' : '${micro.macrocycleName} · Semana ${micro.number}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
              ),
            ]),
          ),
          if (type != null) ...[
            const SizedBox(width: AppSpace.s6),
            MacroTag(label: type.label, color: MacroStyle.micro(type)),
          ],
        ]),
        const SizedBox(height: AppSpace.s12),

        // Franja L-D: qué días ya tiene programados.
        Row(children: [
          for (var i = 0; i < 7; i++) ...[
            Expanded(child: _dayCell(i, micro, sessions)),
            if (i < 6) const SizedBox(width: AppSpace.s4),
          ],
        ]),
        const SizedBox(height: AppSpace.s8),
        Row(children: [
          Expanded(
            child: Text(
              micro == null
                  ? 'Crea o genera su macrociclo para programar esta semana.'
                  : daysWithSession.isEmpty
                      ? 'Aún no tiene días programados'
                      : '${daysWithSession.length} ${daysWithSession.length == 1 ? 'día programado' : 'días programados'}'
                          '${done > 0 ? ' · $done ${done == 1 ? 'realizada' : 'realizadas'}' : ''}',
              style: TextStyle(
                fontSize: AppType.label,
                fontWeight: FontWeight.w600,
                color: daysWithSession.isEmpty ? AppColors.warning : AppColors.textSecondary,
              ),
            ),
          ),
          if (micro != null) ...[
            _miniAction(Icons.auto_awesome_outlined, 'Planificar', () async {
              await Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => MicroPlannerScreen(microcycleId: micro.microcycleId, title: '$name · Semana ${micro.number}'),
              ));
              _refreshAll();
            }),
            const SizedBox(width: AppSpace.s6),
            _miniAction(Icons.view_list_rounded, 'Sesiones', () => _openSessions(micro)),
          ],
        ]),
      ]),
    );
  }

  Widget _dayCell(int i, AgendaMicro? micro, List<AgendaSession> sessions) {
    final day = _weekStart.add(Duration(days: i));
    final today = _sameDay(day, DateTime.now());
    final inMicro = micro?.contains(day) ?? false;
    final daySessions = sessions.where((s) => _sameDay(s.date, day)).toList();
    final s = daySessions.isEmpty
        ? null
        : (daySessions.firstWhere((x) => !x.cancelled, orElse: () => daySessions.first));
    final info = s?.statusInfo;
    // Relleno con texto blanco: en oscuro el color de estado se aclara, por eso se usa su versión de relleno.
    final color = info == null ? null : AppColors.fillOf(info.$2);
    // El atleta indicó que no puede entrenar este día (sus días de entrenamiento).
    final unavailable = inMicro && (micro?.isUnavailable(i + 1) ?? false);

    final many = daySessions.length > 1;
    return Tooltip(
      message: s == null
          ? (inMicro
              ? (unavailable
                  ? '${_dayNames[i]}: ${micro!.athleteName.split(' ').first} no puede entrenar este día · toca para programar igual'
                  : '${_dayNames[i]}: libre · toca para crear una sesión')
              : _dayNames[i])
          : many
              ? '${_dayNames[i]}: ${daySessions.length} sesiones · toca para verlas'
              : '${_dayNames[i]}: ${info!.$1}${s.duration > 0 ? ' · ${s.duration} min' : ''}'
                  '${s.scheduledTime == null ? '' : ' · ${s.scheduledTime}'} · mantén presionado para agregar otra',
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: many
            ? () => _daySessionsSheet(micro, i, daySessions)
            : s != null
                ? () => _openSession(s.id)
                : inMicro
                    ? () => _createSession(micro!, i)
                    : null,
        onLongPress: s != null && inMicro ? () => _daySessionsSheet(micro, i, daySessions) : null,
        child: Container(
          height: 58,
          foregroundDecoration: unavailable && s == null
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.warning.withValues(alpha: 0.6)),
                )
              : null,
          decoration: BoxDecoration(
            color: color ?? (inMicro ? (unavailable ? AppColors.background : AppColors.surface) : AppColors.background),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: today ? AppColors.headerGradientTop : (color ?? (inMicro ? AppColors.border : AppColors.surfaceVariant)),
              width: today ? 2 : 1,
            ),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(_dayShort[i],
                style: TextStyle(
                  fontSize: AppType.caption,
                  fontWeight: FontWeight.w800,
                  color: color != null ? AppColors.white : (inMicro ? AppColors.textSecondary : AppColors.iconMuted),
                )),
            Text('${day.day}',
                style: TextStyle(
                  fontSize: AppType.body,
                  fontWeight: FontWeight.w900,
                  color: color != null ? AppColors.white : (inMicro ? AppColors.textPrimary : AppColors.iconMuted),
                )),
            if (many)
              Text('×${daySessions.length}',
                  style: const TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w900, color: AppColors.white))
            else if (s != null)
              Icon(
                s.hasTheory ? Icons.menu_book_rounded : info!.$3,
                size: 13,
                color: AppColors.white,
              )
            else if (unavailable)
              Icon(Icons.block_rounded, size: 13, color: AppColors.warning)
            else if (inMicro)
              Icon(Icons.add_rounded, size: 13, color: AppColors.iconMuted)
            else
              const SizedBox(height: AppSpace.s12),
          ]),
        ),
      ),
    );
  }

  Widget _miniAction(IconData icon, String label, VoidCallback onTap) => InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s6),
          decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(20)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 15, color: AppColors.primary),
            const SizedBox(width: AppSpace.s4),
            Text(label, style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: AppColors.primary)),
          ]),
        ),
      );

  Widget _emptyAthletes() => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s40),
        child: Column(children: [
          Icon(Icons.fitness_center_outlined, size: 56, color: AppColors.iconMuted),
          const SizedBox(height: AppSpace.s8),
          const Text('Sin macrociclos activos', style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.bodyLg)),
          const SizedBox(height: AppSpace.s4),
          Text('Crea un macrociclo para planificar las sesiones de tus atletas.',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: AppSpace.s12),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pushNamed(AppRoutes.macrocycleBuilder),
            icon: const Icon(Icons.add),
            label: const Text('Crear macrociclo'),
          ),
        ]),
      );

  Widget _errorBox(String error, VoidCallback retry) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s32),
        child: Column(children: [
          Icon(Icons.cloud_off_rounded, size: 40, color: AppColors.primary),
          const SizedBox(height: AppSpace.s8),
          Text(error, textAlign: TextAlign.center),
          const SizedBox(height: AppSpace.s8),
          FilledButton(onPressed: retry, child: const Text('Reintentar')),
        ]),
      );

  // ── Navegación ───────────────────────────────────────────────────

  Microcycle? _findMicro(String id) {
    for (final m in context.read<MacrocycleProvider>().macrocycles) {
      for (final mi in m.microcycles) {
        if (mi.microcycleId == id) return mi;
      }
    }
    return null;
  }

  Future<void> _openSessions(AgendaMicro micro) async {
    final m = _findMicro(micro.microcycleId);
    if (m == null) {
      showMacroSnack(context, 'Abre el macrociclo del atleta para ver esta semana.', error: true);
      return;
    }
    await Navigator.of(context).pushNamed(AppRoutes.trainingSessions, arguments: m);
    _refreshAll();
  }

  /// Sesiones de un día (un atleta puede tener varias) y opción de agregar otra.
  Future<void> _daySessionsSheet(AgendaMicro? micro, int dayIndex, List<AgendaSession> sessions) async {
    final action = await showAppModal<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s20, 0, AppSpace.s20, AppSpace.s8),
            child: Text('${_dayNames[dayIndex]} · ${sessions.length} ${sessions.length == 1 ? 'sesión' : 'sesiones'}',
                style: const TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold)),
          ),
          for (final (k, x) in sessions.indexed)
            ListTile(
              leading: CircleAvatar(
                backgroundColor: x.statusInfo.$2.withValues(alpha: 0.15),
                child: Icon(x.statusInfo.$3, color: x.statusInfo.$2, size: 20),
              ),
              title: Text(['Sesión ${k + 1}', if (x.scheduledTime != null) x.scheduledTime!].join(' · '),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${x.statusInfo.$1} · ${x.throws} lanz.${x.duration > 0 ? ' · ${x.duration} min' : ''}'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.pop(ctx, x.id),
            ),
          if (micro != null)
            ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.primary10,
                child: Icon(Icons.add_rounded, color: AppColors.primary),
              ),
              title: const Text('Agregar otra sesión este día', style: TextStyle(fontWeight: FontWeight.w700)),
              onTap: () => Navigator.pop(ctx, '+'),
            ),
          const SizedBox(height: AppSpace.s8),
        ]),
      ),
    );
    if (action == null || !mounted) return;
    if (action == '+') {
      if (micro != null) await _createSession(micro, dayIndex);
    } else {
      await _openSession(action);
    }
  }

  Future<void> _openSession(String id) async {
    await openSessionDetail(context, id);
    _refreshAll();
  }

  Future<void> _createSession(AgendaMicro micro, int dayIndex) async {
    // La advertencia de disponibilidad (día no disponible o lleno) la muestra el formulario.
    await Navigator.of(context).pushNamed(AppRoutes.trainingSessionForm, arguments: {
      'microcycleId': micro.microcycleId,
      'microcycleLabel': '${micro.athleteName} · Semana ${micro.number}',
      'dayOfWeek': _apiDays[dayIndex],
    });
    _refreshAll();
  }

  // ══════════════════════════════════════════════════════════════════
  // PESTAÑA MI CALENDARIO
  // ══════════════════════════════════════════════════════════════════

  List<CoachActivity> _activitiesOn(DateTime day) =>
      _showActivities ? (_monthAgenda?.activities ?? const []).where((a) => a.onDay(day)).toList() : const [];

  List<AgendaSession> _sessionsOn(DateTime day) =>
      _showSessions ? (_monthAgenda?.sessions ?? const []).where((s) => _sameDay(s.date, day)).toList() : const [];

  Widget _calendarTab() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s12, 96),
      children: [
        _monthHeader(),
        const SizedBox(height: AppSpace.s8),
        _layerToggles(),
        const SizedBox(height: AppSpace.s8),
        if (_loadingMonth)
          Padding(padding: EdgeInsets.all(AppSpace.s40), child: Center(child: CircularProgressIndicator(color: AppColors.primary)))
        else if (_monthError != null)
          _errorBox(_monthError!, _loadMonth)
        else ...[
          _monthGrid(),
          const SizedBox(height: AppSpace.s16),
          _dayAgenda(_selectedDay),
        ],
      ],
    );
  }

  Widget _monthHeader() => Row(children: [
        IconButton(
          tooltip: 'Mes anterior',
          icon: const Icon(Icons.chevron_left_rounded),
          onPressed: () {
            setState(() => _month = DateTime(_month.year, _month.month - 1));
            _loadMonth();
          },
        ),
        Expanded(
          child: Text('${_monthsLong[_month.month - 1]} ${_month.year}',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w900)),
        ),
        IconButton(
          tooltip: 'Mes siguiente',
          icon: const Icon(Icons.chevron_right_rounded),
          onPressed: () {
            setState(() => _month = DateTime(_month.year, _month.month + 1));
            _loadMonth();
          },
        ),
        TextButton(
          onPressed: () {
            final t = dayOnly(DateTime.now());
            setState(() {
              _month = DateTime(t.year, t.month);
              _selectedDay = t;
            });
            _loadMonth();
          },
          child: const Text('Hoy'),
        ),
      ]);

  /// Leyenda y filtros: sólido = mis actividades, rayado = sesiones de atletas.
  Widget _layerToggles() => Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
        FilterChip(
          avatar: Container(
            width: 18,
            height: 12,
            decoration: BoxDecoration(color: AppColors.headerGradientTop, borderRadius: BorderRadius.circular(3)),
          ),
          label: Text('Mis actividades (${_monthAgenda?.activities.length ?? 0})'),
          selected: _showActivities,
          showCheckmark: false,
          onSelected: (v) => setState(() => _showActivities = v),
        ),
        FilterChip(
          avatar: SizedBox(width: 18, height: 12, child: HatchedBox(color: AppColors.primary, radius: 3)),
          label: Text('Sesiones de mis atletas (${_monthAgenda?.sessions.length ?? 0})'),
          selected: _showSessions,
          showCheckmark: false,
          onSelected: (v) => setState(() => _showSessions = v),
        ),
      ]);

  Widget _monthGrid() {
    final (start, _) = _gridRange(_month);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        Container(
          color: AppColors.background,
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s6),
          child: Row(children: [
            for (final d in _dayShort)
              Expanded(
                child: Text(d,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: AppColors.textSecondary)),
              ),
          ]),
        ),
        for (var w = 0; w < 6; w++)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var d = 0; d < 7; d++) Expanded(child: _monthCell(start.add(Duration(days: w * 7 + d)))),
          ]),
      ]),
    );
  }

  Widget _monthCell(DateTime day) {
    final inMonth = day.month == _month.month;
    final today = _sameDay(day, DateTime.now());
    final selected = _sameDay(day, _selectedDay);
    final acts = _activitiesOn(day);
    final sess = _sessionsOn(day);
    final items = <Widget>[
      for (final a in acts) _barActivity(a),
      for (final s in sess) _barSession(s),
    ];
    const maxBars = 3;
    return InkWell(
      onTap: () => setState(() => _selectedDay = day),
      onLongPress: () => _editActivity(null, day: day),
      child: Container(
        height: 84,
        padding: const EdgeInsets.fromLTRB(AppSpace.s2, AppSpace.s2, AppSpace.s2, AppSpace.s2),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary10 : (inMonth ? AppColors.surface : AppColors.background),
          border: Border(
            top: BorderSide(color: AppColors.border),
            right: BorderSide(color: AppColors.border, width: 0.5),
          ),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Align(
            alignment: Alignment.topCenter,
            child: Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: today ? AppColors.primaryFill : null, shape: BoxShape.circle),
              child: Text('${day.day}',
                  style: TextStyle(
                    fontSize: AppType.label,
                    fontWeight: today || selected ? FontWeight.w900 : FontWeight.w600,
                    color: today ? AppColors.white : (inMonth ? AppColors.textPrimary : AppColors.iconMuted),
                  )),
            ),
          ),
          const SizedBox(height: AppSpace.s2),
          ...items.take(maxBars).map((w) => Padding(padding: const EdgeInsets.only(bottom: AppSpace.s2), child: w)),
          if (items.length > maxBars)
            Text('+${items.length - maxBars}',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: AppColors.textSecondary)),
        ]),
      ),
    );
  }

  Widget _barActivity(CoachActivity a) => Container(
        height: 14,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s2),
        decoration: BoxDecoration(color: a.type.color, borderRadius: BorderRadius.circular(3)),
        child: Text(a.title,
            maxLines: 1,
            overflow: TextOverflow.clip,
            style: const TextStyle(fontSize: AppType.caption, color: AppColors.white, fontWeight: FontWeight.w700, height: 1.45)),
      );

  Widget _barSession(AgendaSession s) {
    final c = s.statusInfo.$2;
    return SizedBox(
      height: 14,
      child: HatchedBox(
        color: c,
        radius: 3,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s2),
          child: Text(_firstName(s.athleteName),
              maxLines: 1,
              overflow: TextOverflow.clip,
              style: TextStyle(fontSize: AppType.caption, color: Color.lerp(c, Colors.black, 0.35), fontWeight: FontWeight.w800, height: 1.45)),
        ),
      ),
    );
  }

  /// Lista del día elegido: actividades (sólidas) y sesiones de atletas (rayadas).
  Widget _dayAgenda(DateTime day) {
    final acts = _activitiesOn(day);
    final sess = _sessionsOn(day);
    final title = '${_dayNames[day.weekday - 1]} ${day.day} de ${_monthsLong[day.month - 1].toLowerCase()}';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: MacroSectionTitle(title: title, icon: Icons.today_rounded)),
        TextButton.icon(
          onPressed: () => _editActivity(null, day: day),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Actividad'),
        ),
      ]),
      const SizedBox(height: AppSpace.s6),
      if (acts.isEmpty && sess.isEmpty)
        Container(
          padding: const EdgeInsets.all(AppSpace.s16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Text('Nada programado este día. Mantén presionado un día del calendario para crear una actividad.',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
        ),
      if (acts.isNotEmpty) ...[
        Padding(
          padding: EdgeInsets.only(bottom: AppSpace.s6, left: AppSpace.s2),
          child: Text('MIS ACTIVIDADES',
              style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: AppColors.primaryStrong, letterSpacing: 0.6)),
        ),
        for (final a in acts) _activityCard(a),
      ],
      if (sess.isNotEmpty) ...[
        const SizedBox(height: AppSpace.s6),
        Padding(
          padding: EdgeInsets.only(bottom: AppSpace.s6, left: AppSpace.s2),
          child: Text('SESIONES DE MIS ATLETAS',
              style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: AppColors.primary, letterSpacing: 0.6)),
        ),
        for (final s in sess) _sessionCard(s),
      ],
    ]);
  }

  Widget _activityCard(CoachActivity a) {
    final c = a.type.color;
    String hm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    final multiDay = !_sameDay(a.startAt, a.endAt);
    final when = a.allDay
        ? (multiDay ? 'Del ${a.startAt.day} ${_months[a.startAt.month - 1]} al ${a.endAt.day} ${_months[a.endAt.month - 1]}' : 'Todo el día')
        : multiDay
            ? '${a.startAt.day} ${_months[a.startAt.month - 1]} ${hm(a.startAt)} – ${a.endAt.day} ${_months[a.endAt.month - 1]} ${hm(a.endAt)}'
            : '${hm(a.startAt)} – ${hm(a.endAt)}';
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s8),
      child: Material(
        color: c,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _editActivity(a),
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.s12),
            child: Row(children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: AppColors.onColorOverlay, borderRadius: BorderRadius.circular(10)),
                child: Icon(a.type.icon, color: AppColors.white, size: 20),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(a.title, style: const TextStyle(color: AppColors.white, fontWeight: FontWeight.w800, fontSize: AppType.body)),
                  const SizedBox(height: AppSpace.s2),
                  Text(
                    [a.type.label, when, if ((a.location ?? '').isNotEmpty) a.location!].join(' · '),
                    style: TextStyle(color: AppColors.white.withValues(alpha: 0.9), fontSize: AppType.label),
                  ),
                ]),
              ),
              const Icon(Icons.edit_outlined, color: AppColors.white, size: 18),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _sessionCard(AgendaSession s) {
    final (label, c, icon) = s.statusInfo;
    final type = MicrocycleType.parse(s.microcycleType);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s8),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openSession(s.id),
        child: HatchedBox(
          color: c,
          radius: 14,
          border: true,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.s12),
            child: Row(children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: AppColors.surface,
                child: Text(_initials(s.athleteName), style: TextStyle(color: c, fontWeight: FontWeight.w900, fontSize: AppType.label)),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Sesión de ${s.athleteName}',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body, color: AppColors.textPrimary)),
                  const SizedBox(height: AppSpace.s2),
                  Text(
                    [
                      '${s.macrocycleName} · Semana ${s.microcycleNumber}',
                      if (s.duration > 0) '${s.duration} min',
                      if (s.hasTheory) 'con teoría',
                    ].join(' · '),
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textPrimary),
                  ),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
                  decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(icon, size: 13, color: c),
                    const SizedBox(width: AppSpace.s2),
                    Text(label, style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: c)),
                  ]),
                ),
                const SizedBox(height: AppSpace.s4),
                Text(type.label, style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: MacroStyle.micro(type))),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  Future<void> _editActivity(CoachActivity? activity, {DateTime? day}) async {
    final changed = await showAppModal<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ActivitySheet(activity: activity, day: day ?? _selectedDay, teamId: _teamId),
    );
    if (changed == true) {
      _loadMonth();
    }
  }

  // ── Utilidades ───────────────────────────────────────────────────

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  static String _firstName(String name) => name.trim().split(RegExp(r'\s+')).first;
}

// ════════════════════════════════════════════════════════════════════
// TEXTURA RAYADA (sesiones de los atletas)
// ════════════════════════════════════════════════════════════════════

/// Caja con rayas diagonales: identifica lo que NO es del entrenador
/// (las sesiones de sus atletas) frente a sus actividades (relleno sólido).
class HatchedBox extends StatelessWidget {
  final Color color;
  final double radius;
  final bool border;
  final Widget? child;
  const HatchedBox({super.key, required this.color, this.radius = 6, this.border = false, this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: CustomPaint(
        painter: _HatchPainter(color),
        foregroundPainter: border ? _BorderPainter(color, radius) : null,
        child: child ?? const SizedBox.expand(),
      ),
    );
  }
}

class _HatchPainter extends CustomPainter {
  final Color color;
  _HatchPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = color.withValues(alpha: 0.10));
    final p = Paint()
      ..color = color.withValues(alpha: 0.28)
      ..strokeWidth = 2;
    const gap = 7.0;
    final diag = size.width + size.height;
    for (double x = -size.height; x < diag; x += gap) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), p);
    }
  }

  @override
  bool shouldRepaint(covariant _HatchPainter old) => old.color != color;
}

class _BorderPainter extends CustomPainter {
  final Color color;
  final double radius;
  _BorderPainter(this.color, this.radius);

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius((Offset.zero & size).deflate(0.75), Radius.circular(math.max(0, radius - 0.75)));
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = color.withValues(alpha: 0.55),
    );
  }

  @override
  bool shouldRepaint(covariant _BorderPainter old) => old.color != color;
}

// ════════════════════════════════════════════════════════════════════
// CREAR / EDITAR ACTIVIDAD
// ════════════════════════════════════════════════════════════════════

class _ActivitySheet extends StatefulWidget {
  final CoachActivity? activity;
  final DateTime day;
  final String? teamId;
  const _ActivitySheet({this.activity, required this.day, this.teamId});

  @override
  State<_ActivitySheet> createState() => _ActivitySheetState();
}

class _ActivitySheetState extends State<_ActivitySheet> {
  final _title = TextEditingController();
  final _location = TextEditingController();
  final _notes = TextEditingController();
  late ActivityType _type;
  late bool _allDay;
  late DateTime _start;
  late DateTime _end;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final a = widget.activity;
    _title.text = a?.title ?? '';
    _location.text = a?.location ?? '';
    _notes.text = a?.notes ?? '';
    _type = a?.type ?? ActivityType.reunion;
    _allDay = a?.allDay ?? false;
    final d = widget.day;
    _start = a?.startAt ?? DateTime(d.year, d.month, d.day, 9);
    _end = a?.endAt ?? DateTime(d.year, d.month, d.day, 10);
  }

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _notes.dispose();
    super.dispose();
  }

  static String _fmtDate(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  static String _fmtTime(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  Future<void> _pickDate(bool start) async {
    final current = start ? _start : _end;
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        final dur = _end.difference(_start);
        _start = DateTime(picked.year, picked.month, picked.day, _start.hour, _start.minute);
        _end = _start.add(dur);
      } else {
        _end = DateTime(picked.year, picked.month, picked.day, _end.hour, _end.minute);
      }
    });
  }

  Future<void> _pickTime(bool start) async {
    final current = start ? _start : _end;
    final picked = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(current));
    if (picked == null) return;
    setState(() {
      if (start) {
        final dur = _end.difference(_start);
        _start = DateTime(_start.year, _start.month, _start.day, picked.hour, picked.minute);
        _end = _start.add(dur.isNegative ? const Duration(hours: 1) : dur);
      } else {
        _end = DateTime(_end.year, _end.month, _end.day, picked.hour, picked.minute);
      }
    });
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      showMacroSnack(context, 'Ponle un título a la actividad.', error: true);
      return;
    }
    if (_end.isBefore(_start)) {
      showMacroSnack(context, 'La actividad no puede terminar antes de empezar.', error: true);
      return;
    }
    setState(() => _busy = true);
    final a = CoachActivity(
      id: widget.activity?.id,
      teamId: widget.activity?.teamId ?? widget.teamId,
      title: _title.text.trim(),
      type: _type,
      startAt: _start,
      endAt: _end,
      allDay: _allDay,
      location: _location.text.trim().isEmpty ? null : _location.text.trim(),
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    );
    final r = await CoachAgendaService.instance.save(a);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) {
      showMacroSnack(context, r.error!, error: true);
      return;
    }
    showMacroSnack(context, widget.activity == null ? 'Actividad creada' : 'Actividad actualizada', success: true);
    Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    final id = widget.activity?.id;
    if (id == null) return;
    setState(() => _busy = true);
    final r = await CoachAgendaService.instance.delete(id);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) {
      showMacroSnack(context, r.error!, error: true);
      return;
    }
    showMacroSnack(context, 'Actividad eliminada', success: true);
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    Widget dateRow(String label, bool start) {
      final d = start ? _start : _end;
      return Row(children: [
        SizedBox(width: 64, child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700))),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _pickDate(start),
            icon: const Icon(Icons.event_rounded, size: 18),
            label: Text(_fmtDate(d)),
          ),
        ),
        if (!_allDay) ...[
          const SizedBox(width: AppSpace.s8),
          OutlinedButton.icon(
            onPressed: () => _pickTime(start),
            icon: const Icon(Icons.schedule_rounded, size: 18),
            label: Text(_fmtTime(d)),
          ),
        ],
      ]);
    }

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(AppSpace.s20, 0, AppSpace.s20, AppSpace.s20),
            children: [
              Text(widget.activity == null ? 'Nueva actividad' : 'Editar actividad',
                  style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w900)),
              const SizedBox(height: AppSpace.s4),
              Text('Tus actividades se ven con color sólido; las sesiones de tus atletas, rayadas.',
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              const SizedBox(height: AppSpace.s12),
              TextField(
                controller: _title,
                autofocus: widget.activity == null,
                maxLength: 150,
                decoration: const InputDecoration(
                    labelText: 'Título', hintText: 'Ej.: Reunión con la liga', border: OutlineInputBorder()),
              ),
              const SizedBox(height: AppSpace.s6),
              Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
                for (final t in ActivityType.values)
                  ChoiceChip(
                    avatar: Icon(t.icon, size: 16, color: _type == t ? AppColors.white : t.color),
                    label: Text(t.label),
                    selected: _type == t,
                    selectedColor: t.color,
                    labelStyle: TextStyle(color: _type == t ? AppColors.white : AppColors.textPrimary, fontWeight: FontWeight.w600),
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _type = t),
                  ),
              ]),
              const SizedBox(height: AppSpace.s8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _allDay,
                onChanged: (v) => setState(() => _allDay = v),
                title: const Text('Todo el día'),
              ),
              dateRow('Inicio', true),
              const SizedBox(height: AppSpace.s8),
              dateRow('Fin', false),
              const SizedBox(height: AppSpace.s12),
              TextField(
                controller: _location,
                decoration: const InputDecoration(
                    labelText: 'Lugar (opcional)', prefixIcon: Icon(Icons.place_outlined), border: OutlineInputBorder()),
              ),
              const SizedBox(height: AppSpace.s12),
              TextField(
                controller: _notes,
                minLines: 2,
                maxLines: 5,
                decoration: const InputDecoration(labelText: 'Notas (opcional)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: AppSpace.s16),
              Row(children: [
                if (widget.activity != null)
                  TextButton.icon(
                    onPressed: _busy ? null : _delete,
                    style: TextButton.styleFrom(foregroundColor: AppColors.error),
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: const Text('Eliminar'),
                  ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: _busy ? null : _save,
                  icon: _busy
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.save_outlined),
                  label: const Text('Guardar'),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}
