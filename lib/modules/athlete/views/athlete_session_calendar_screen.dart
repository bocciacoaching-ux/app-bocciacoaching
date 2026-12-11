import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/microcycle.dart';
import '../../../data/models/training_session.dart';
import '../../../data/providers/athlete_session_provider.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/profile_menu_button.dart';
import '../../coach/widgets/macrocycle_style.dart';
import 'training_player_screen.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';

/// "Mi Calendario" del deportista al estilo Google Calendar / Teams:
/// vistas Día, Semana (rejilla por horas), Mes y Agenda. Cada sesión es un
/// bloque con el color del tipo de semana; las que no tienen hora van en la
/// franja "Sin hora" de arriba, como los eventos de todo el día.
class AthleteSessionCalendarScreen extends StatefulWidget {
  final bool embedded;
  const AthleteSessionCalendarScreen({super.key, this.embedded = false});

  @override
  State<AthleteSessionCalendarScreen> createState() => _AthleteSessionCalendarScreenState();
}

enum _View { day, week, month, agenda }

/// Sesión ya ubicada en el calendario.
class _Event {
  final AthleteSessionSummary s;
  final DateTime day;

  /// Inicio y fin en minutos desde medianoche (null = sin hora).
  final int? start;
  final int? end;
  const _Event(this.s, this.day, this.start, this.end);

  bool get timed => start != null;
  MicrocycleType get type => MicrocycleType.parse(s.microcycleType);
  Color get color => MacroStyle.micro(type);
  String get title => 'Sesión · ${type.label}';
}

class _AthleteSessionCalendarScreenState extends State<AthleteSessionCalendarScreen> {
  _View? _view;
  DateTime _anchor = _dayOf(DateTime.now());

  static const _firstHour = 5;
  static const _lastHour = 23;
  static const _hourHeight = 58.0;

  static DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);
  static DateTime _mondayOf(DateTime d) => _dayOf(d).subtract(Duration(days: d.weekday - 1));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final session = context.read<SessionProvider>().session;
    if (session == null) return;
    await context.read<AthleteSessionProvider>().loadAthletesSessions(session.userId);
  }

  // ══════════════════════════════════════════════════════════════════
  // DATOS
  // ══════════════════════════════════════════════════════════════════

  /// Hora planificada de la sesión. Si aún está programada, la hora que puso
  /// el entrenador es "de reloj"; si ya se inició, la API guarda la hora del
  /// servidor (UTC) y se pasa a la hora local.
  static _Event _event(AthleteSessionSummary s) {
    final day = _dayOf(AthleteSessionProvider.scheduledDateOf(s));
    var t = s.startTime;
    if (t == null) return _Event(s, day, null, null);
    if (!s.isPending && !t.isUtc) {
      t = DateTime.utc(t.year, t.month, t.day, t.hour, t.minute).toLocal();
    }
    final start = t.hour * 60 + t.minute;
    var minutes = s.duration > 0 ? s.duration : 60;
    final e = s.endTime;
    if (s.isCompleted && e != null && s.startTime != null && e.isAfter(s.startTime!)) {
      minutes = e.difference(s.startTime!).inMinutes.clamp(15, 600);
    }
    return _Event(s, day, start, math.min(24 * 60, start + minutes));
  }

  Map<DateTime, List<_Event>> _byDay(List<AthleteSessionSummary> sessions) {
    final map = <DateTime, List<_Event>>{};
    for (final s in sessions) {
      final e = _event(s);
      map.putIfAbsent(e.day, () => []).add(e);
    }
    for (final list in map.values) {
      list.sort((a, b) => (a.start ?? -1).compareTo(b.start ?? -1));
    }
    return map;
  }

  // ══════════════════════════════════════════════════════════════════
  // NAVEGACIÓN
  // ══════════════════════════════════════════════════════════════════

  void _move(int direction) {
    setState(() {
      switch (_view!) {
        case _View.day:
          _anchor = _anchor.add(Duration(days: direction));
        case _View.week:
        case _View.agenda:
          _anchor = _anchor.add(Duration(days: 7 * direction));
        case _View.month:
          _anchor = DateTime(_anchor.year, _anchor.month + direction, 1);
      }
    });
  }

  String _title() {
    switch (_view!) {
      case _View.day:
        return '${_cap(_weekdays[_anchor.weekday - 1])} ${_anchor.day} de ${_months[_anchor.month - 1]} ${_anchor.year}';
      case _View.month:
        return '${_cap(_months[_anchor.month - 1])} ${_anchor.year}';
      case _View.week:
      case _View.agenda:
        final a = _mondayOf(_anchor);
        final b = a.add(const Duration(days: 6));
        return a.month == b.month
            ? '${a.day} – ${b.day} ${_short(b.month)} ${b.year}'
            : '${a.day} ${_short(a.month)} – ${b.day} ${_short(b.month)} ${b.year}';
    }
  }

  // ══════════════════════════════════════════════════════════════════
  // BUILD
  // ══════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AthleteSessionProvider>();
    final width = MediaQuery.of(context).size.width;
    _view ??= width >= 720 ? _View.week : _View.agenda;
    final events = _byDay(provider.sessions);

    final body = Column(
      children: [
        _toolbar(width),
        if (provider.isLoading) LinearProgressIndicator(minHeight: 2, color: AppColors.primary),
        Expanded(
          child: switch (_view!) {
            _View.day => _TimeGrid(
                days: [_anchor],
                events: events,
                firstHour: _firstHour,
                lastHour: _lastHour,
                hourHeight: _hourHeight,
                onTap: _openEvent,
              ),
            _View.week => _TimeGrid(
                days: List.generate(7, (i) => _mondayOf(_anchor).add(Duration(days: i))),
                events: events,
                firstHour: _firstHour,
                lastHour: _lastHour,
                hourHeight: _hourHeight,
                onTap: _openEvent,
                onDayTap: (d) => setState(() {
                  _anchor = d;
                  _view = _View.day;
                }),
              ),
            _View.month => _monthView(events),
            _View.agenda => _agendaView(events, provider),
          },
        ),
      ],
    );

    if (widget.embedded) return body;

    return AppScaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: Text('Mi Calendario',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.titleSm, color: AppColors.textStrong)),
        actions: const [ProfileMenuButton(), SizedBox(width: AppSpace.s8)],
      ),
      drawer: AppDrawer(activeRoute: AppDrawerRoute.miCalendario, teamName: '', teamFlag: ''),
      body: SafeArea(top: false, bottom: false, child: body),
    );
  }

  // ── Barra de herramientas (como Google Calendar) ──────────────────

  Widget _toolbar(double width) {
    final compact = width < 600;
    final views = {
      _View.day: ('Día', Icons.view_day_outlined),
      _View.week: ('Semana', Icons.view_week_outlined),
      _View.month: ('Mes', Icons.calendar_view_month_outlined),
      _View.agenda: ('Agenda', Icons.view_agenda_outlined),
    };

    final nav = Row(mainAxisSize: MainAxisSize.min, children: [
      OutlinedButton(
        onPressed: () => setState(() => _anchor = _dayOf(DateTime.now())),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          side: BorderSide(color: AppColors.border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          visualDensity: VisualDensity.compact,
        ),
        child: const Text('Hoy'),
      ),
      const SizedBox(width: AppSpace.s4),
      IconButton(
        tooltip: 'Anterior',
        visualDensity: VisualDensity.compact,
        icon: const Icon(Icons.chevron_left_rounded),
        onPressed: () => _move(-1),
      ),
      IconButton(
        tooltip: 'Siguiente',
        visualDensity: VisualDensity.compact,
        icon: const Icon(Icons.chevron_right_rounded),
        onPressed: () => _move(1),
      ),
    ]);

    final title = Text(_title(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: compact ? 16 : 20, fontWeight: FontWeight.w600, color: AppColors.textPrimary));

    final switcher = SegmentedButton<_View>(
      segments: [
        for (final e in views.entries)
          ButtonSegment(
            value: e.key,
            tooltip: e.value.$1,
            icon: compact ? Icon(e.value.$2, size: 18) : null,
            label: compact ? null : Text(e.value.$1),
          ),
      ],
      selected: {_view!},
      showSelectedIcon: false,
      style: ButtonStyle(
        visualDensity: VisualDensity.compact,
        backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? AppColors.primary10 : AppColors.surface),
        foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? AppColors.primary : AppColors.textSecondary),
        side: WidgetStatePropertyAll(BorderSide(color: AppColors.border)),
      ),
      onSelectionChanged: (v) => setState(() => _view = v.first),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s12, AppSpace.s8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: compact
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [nav, const SizedBox(width: AppSpace.s4), Expanded(child: title)]),
              const SizedBox(height: AppSpace.s8),
              switcher,
            ])
          : Row(children: [nav, const SizedBox(width: AppSpace.s12), Expanded(child: title), switcher]),
    );
  }

  // ── Mes ───────────────────────────────────────────────────────────

  Widget _monthView(Map<DateTime, List<_Event>> events) {
    final first = DateTime(_anchor.year, _anchor.month, 1);
    final start = _mondayOf(first);
    final today = _dayOf(DateTime.now());
    return Column(children: [
      Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
        child: Row(children: [
          for (final d in const ['LUN', 'MAR', 'MIÉ', 'JUE', 'VIE', 'SÁB', 'DOM'])
            Expanded(
              child: Text(d,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
            ),
        ]),
      ),
      Expanded(
        child: Column(children: [
          for (var w = 0; w < 6; w++)
            Expanded(
              child: Row(children: [
                for (var i = 0; i < 7; i++)
                  () {
                    final day = start.add(Duration(days: w * 7 + i));
                    final list = events[day] ?? const <_Event>[];
                    final inMonth = day.month == _anchor.month;
                    final isToday = day == today;
                    return Expanded(
                      child: InkWell(
                        onTap: () => setState(() {
                          _anchor = day;
                          _view = _View.day;
                        }),
                        child: Container(
                          decoration: BoxDecoration(
                            color: inMonth ? AppColors.surface : AppColors.background,
                            border: Border(
                              right: BorderSide(color: AppColors.border),
                              bottom: BorderSide(color: AppColors.border),
                            ),
                          ),
                          padding: const EdgeInsets.all(AppSpace.s2),
                          child: LayoutBuilder(builder: (context, c) {
                            final maxChips = math.max(0, ((c.maxHeight - 28) / 20).floor());
                            final shown = list.take(maxChips).toList();
                            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              Center(
                                child: Container(
                                  width: 24,
                                  height: 24,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: isToday ? AppColors.primaryFill : Colors.transparent,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text('${day.day}',
                                      style: TextStyle(
                                        fontSize: AppType.label,
                                        fontWeight: isToday ? FontWeight.bold : FontWeight.w500,
                                        color: isToday
                                            ? AppColors.white
                                            : (inMonth ? AppColors.textPrimary : AppColors.iconMuted),
                                      )),
                                ),
                              ),
                              const SizedBox(height: AppSpace.s2),
                              for (final e in shown) _MonthChip(event: e, onTap: () => _openEvent(e)),
                              if (list.length > shown.length)
                                Padding(
                                  padding: const EdgeInsets.only(left: AppSpace.s4, top: 1),
                                  child: Text('+${list.length - shown.length} más',
                                      style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                                ),
                            ]);
                          }),
                        ),
                      ),
                    );
                  }(),
              ]),
            ),
        ]),
      ),
    ]);
  }

  // ── Agenda ────────────────────────────────────────────────────────

  Widget _agendaView(Map<DateTime, List<_Event>> events, AthleteSessionProvider provider) {
    final from = _mondayOf(_anchor);
    final to = from.add(const Duration(days: 42));
    final days = events.keys.where((d) => !d.isBefore(from) && d.isBefore(to)).toList()..sort();
    final today = _dayOf(DateTime.now());

    if (days.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(children: [
          const SizedBox(height: 80),
          Icon(Icons.event_available_outlined, size: 56, color: AppColors.iconMuted),
          const SizedBox(height: AppSpace.s12),
          Text(
            provider.hasSessions ? 'Sin sesiones en estas semanas' : 'Tu entrenador aún no ha programado sesiones',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
          ),
        ]),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(AppSpace.s8, AppSpace.s8, AppSpace.s12, AppSpace.s24),
        itemCount: days.length,
        itemBuilder: (context, i) {
          final day = days[i];
          final isToday = day == today;
          final list = events[day]!;
          final newMonth = i == 0 || days[i - 1].month != day.month;
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (newMonth)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, 0, AppSpace.s6),
                child: Text('${_cap(_months[day.month - 1])} ${day.year}',
                    style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.s6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  width: 60,
                  child: Column(children: [
                    Text(_weekdays[day.weekday - 1].substring(0, 3).toUpperCase(),
                        style: TextStyle(
                            fontSize: AppType.caption,
                            fontWeight: FontWeight.w600,
                            color: isToday ? AppColors.primary : AppColors.textSecondary)),
                    const SizedBox(height: AppSpace.s2),
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isToday ? AppColors.primaryFill : Colors.transparent,
                        shape: BoxShape.circle,
                      ),
                      child: Text('${day.day}',
                          style: TextStyle(
                              fontSize: AppType.titleSm,
                              fontWeight: FontWeight.w600,
                              color: isToday ? AppColors.white : AppColors.textPrimary)),
                    ),
                  ]),
                ),
                Expanded(
                  child: Column(children: [
                    for (final e in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpace.s6),
                        child: _AgendaCard(event: e, onTap: () => _openEvent(e)),
                      ),
                  ]),
                ),
              ]),
            ),
          ]);
        },
      ),
    );
  }

  // ── Detalle de la sesión ──────────────────────────────────────────

  void _openEvent(_Event e) {
    final s = e.s;
    final status = _statusOf(s);
    // Solo se entrena la sesión de hoy (o la que ya está en curso).
    final now = DateTime.now();
    final isToday = DateUtils.isSameDay(e.day, now);
    final canTrain = s.statusKey == 'en_proceso' || isToday;
    showAppModal<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.s20, 0, AppSpace.s20, AppSpace.s20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                margin: const EdgeInsets.only(top: AppSpace.s6),
                width: 16,
                height: 16,
                decoration: BoxDecoration(color: e.color, borderRadius: BorderRadius.circular(4)),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.title, style: const TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w600)),
                  const SizedBox(height: AppSpace.s4),
                  Text(
                    '${_cap(_weekdays[e.day.weekday - 1])}, ${e.day.day} de ${_months[e.day.month - 1]}'
                    '${e.timed ? ' · ${_hhmm(e.start!)} – ${_hhmm(e.end!)}' : ' · Sin hora definida'}',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ]),
              ),
            ]),
            const SizedBox(height: AppSpace.s16),
            _detailRow(Icons.flag_outlined, status.$1, color: status.$2),
            if ((s.macrocycleName ?? '').isNotEmpty)
              _detailRow(Icons.calendar_month_outlined, '${s.macrocycleName} · Semana ${s.microcycleNumber}'),
            if (s.duration > 0) _detailRow(Icons.timer_outlined, '${s.duration} minutos de entrenamiento'),
            _detailRow(Icons.checklist_rounded, '${s.totalSections} ejercicios en ${s.totalParts} bloques'),
            if (!s.isCompleted && s.statusKey != 'cancelada' && !canTrain)
              _detailRow(Icons.lock_clock_outlined,
                  e.day.isAfter(now) ? 'Podrás entrenarla el día de la sesión.' : 'Esta sesión ya pasó: solo se entrena la sesión del día.',
                  color: AppColors.warning),
            const SizedBox(height: AppSpace.s16),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.of(context).pushNamed('/training-session-detail', arguments: s.trainingSessionId);
                  },
                  icon: const Icon(Icons.list_alt_rounded, size: 18),
                  label: const Text('Ver detalle'),
                ),
              ),
              if (!s.isCompleted && s.statusKey != 'cancelada' && canTrain) ...[
                const SizedBox(width: AppSpace.s8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => TrainingPlayerScreen(sessionId: s.trainingSessionId)));
                      if (mounted) _load();
                    },
                    style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primaryFill),
                    icon: Icon(s.statusKey == 'en_proceso' ? Icons.play_circle_fill_rounded : Icons.bolt_rounded,
                        size: 18),
                    label: Text(s.statusKey == 'en_proceso' ? 'Continuar' : 'Entrenar'),
                  ),
                ),
              ],
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String text, {Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s6),
        child: Row(children: [
          Icon(icon, size: 20, color: color ?? AppColors.iconMuted),
          const SizedBox(width: AppSpace.s16),
          Expanded(child: Text(text, style: TextStyle(fontSize: AppType.body, color: color ?? AppColors.textPrimary))),
        ]),
      );

  // ── Textos ────────────────────────────────────────────────────────

  static const _weekdays = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];
  static const _months = [
    'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio',
    'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
  ];
  static String _short(int m) => _months[m - 1].substring(0, 3);
  static String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

String _hhmm(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
}

(String, Color) _statusOf(AthleteSessionSummary s) => switch (s.statusKey) {
      'terminada' || 'finalizada' => ('Completada', AppColors.success),
      'en_proceso' => ('En curso', AppColors.inProgress),
      'cancelada' => ('Cancelada', AppColors.error),
      _ => ('Programada', AppColors.primary),
    };

// ════════════════════════════════════════════════════════════════════
// REJILLA POR HORAS (Día / Semana)
// ════════════════════════════════════════════════════════════════════

class _TimeGrid extends StatefulWidget {
  final List<DateTime> days;
  final Map<DateTime, List<_Event>> events;
  final int firstHour;
  final int lastHour;
  final double hourHeight;
  final void Function(_Event) onTap;
  final void Function(DateTime)? onDayTap;

  const _TimeGrid({
    required this.days,
    required this.events,
    required this.firstHour,
    required this.lastHour,
    required this.hourHeight,
    required this.onTap,
    this.onDayTap,
  });

  @override
  State<_TimeGrid> createState() => _TimeGridState();
}

class _TimeGridState extends State<_TimeGrid> {
  static const _gutter = 56.0;
  late final ScrollController _scroll;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    // Abre cerca de la hora actual (o a las 7:00), como Google Calendar.
    final now = DateTime.now();
    final hour = (now.hour - 1).clamp(widget.firstHour, widget.lastHour - 6);
    _scroll = ScrollController(initialScrollOffset: (math.max(hour, 7) - widget.firstHour) * widget.hourHeight);
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
    final allDay = {for (final d in widget.days) d: (widget.events[d] ?? const <_Event>[]).where((e) => !e.timed).toList()};
    final hasAllDay = allDay.values.any((l) => l.isNotEmpty);
    final hours = widget.lastHour - widget.firstHour;
    final single = widget.days.length == 1;

    return Column(children: [
      // Cabecera de días.
      Container(
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
        padding: const EdgeInsets.only(top: AppSpace.s6),
        child: Row(children: [
          const SizedBox(width: _gutter),
          for (final d in widget.days)
            Expanded(
              child: InkWell(
                onTap: widget.onDayTap == null ? null : () => widget.onDayTap!(d),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.s6),
                  child: Column(children: [
                    Text(const ['LUN', 'MAR', 'MIÉ', 'JUE', 'VIE', 'SÁB', 'DOM'][d.weekday - 1],
                        style: TextStyle(
                            fontSize: AppType.caption,
                            fontWeight: FontWeight.w600,
                            color: d == today ? AppColors.primary : AppColors.textSecondary)),
                    const SizedBox(height: AppSpace.s2),
                    Container(
                      width: single ? 44 : 34,
                      height: single ? 44 : 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: d == today ? AppColors.primaryFill : Colors.transparent,
                        shape: BoxShape.circle,
                      ),
                      child: Text('${d.day}',
                          style: TextStyle(
                              fontSize: single ? 22 : 18,
                              fontWeight: FontWeight.w500,
                              color: d == today ? AppColors.white : AppColors.textPrimary)),
                    ),
                  ]),
                ),
              ),
            ),
        ]),
      ),

      // Franja "Sin hora" (como los eventos de todo el día).
      if (hasAllDay)
        Container(
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: _gutter,
              child: Padding(
                padding: EdgeInsets.only(top: AppSpace.s4, right: AppSpace.s6),
                child: Text('Sin hora',
                    textAlign: TextAlign.right, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
              ),
            ),
            for (final d in widget.days)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.s2),
                  child: Column(children: [
                    for (final e in allDay[d]!)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpace.s2),
                        child: _MonthChip(event: e, onTap: () => widget.onTap(e), filled: true),
                      ),
                  ]),
                ),
              ),
          ]),
        ),

      // Rejilla por horas.
      Expanded(
        child: SingleChildScrollView(
          controller: _scroll,
          child: SizedBox(
            height: hours * widget.hourHeight + 8,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: _gutter,
                child: Stack(children: [
                  for (var h = 1; h < hours; h++)
                    Positioned(
                      top: h * widget.hourHeight - 7,
                      right: 8,
                      child: Text(_hhmm((widget.firstHour + h) * 60),
                          style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                    ),
                ]),
              ),
              for (final d in widget.days)
                Expanded(
                  child: LayoutBuilder(builder: (context, c) {
                    final timed = (widget.events[d] ?? const <_Event>[]).where((e) => e.timed).toList();
                    final lanes = _layout(timed);
                    final laneCount = lanes.isEmpty ? 1 : lanes.values.map((l) => l.$2).reduce(math.max);
                    return Stack(children: [
                      // Líneas de hora y separador del día.
                      for (var h = 0; h <= hours; h++)
                        Positioned(
                          top: h * widget.hourHeight,
                          left: 0,
                          right: 0,
                          child: Divider(height: 1, thickness: 1, color: AppColors.border),
                        ),
                      Positioned(
                        top: 0,
                        bottom: 0,
                        left: 0,
                        child: VerticalDivider(width: 1, thickness: 1, color: AppColors.border),
                      ),
                      if (d == today)
                        Positioned.fill(child: Container(color: AppColors.primary.withValues(alpha: 0.03))),
                      // Sesiones.
                      for (final e in timed)
                        () {
                          final (lane, count) = lanes[e]!;
                          final top = (e.start! - widget.firstHour * 60) / 60 * widget.hourHeight;
                          final height = math.max(22.0, (e.end! - e.start!) / 60 * widget.hourHeight - 2);
                          final w = (c.maxWidth - 6) / math.max(count, laneCount == 0 ? 1 : count);
                          return Positioned(
                            top: math.max(0, top),
                            left: 2 + lane * w,
                            width: w - 2,
                            height: height,
                            child: _EventBlock(event: e, onTap: () => widget.onTap(e)),
                          );
                        }(),
                      // Línea de la hora actual.
                      if (d == today) _nowLine(),
                    ]);
                  }),
                ),
            ]),
          ),
        ),
      ),
    ]);
  }

  Widget _nowLine() {
    final now = DateTime.now();
    final minutes = now.hour * 60 + now.minute;
    if (minutes < widget.firstHour * 60 || minutes > widget.lastHour * 60) return const SizedBox.shrink();
    final top = (minutes - widget.firstHour * 60) / 60 * widget.hourHeight;
    return Positioned(
      top: top - 5,
      left: -5,
      right: 0,
      child: Row(children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: AppColors.primaryFill, shape: BoxShape.circle)),
        Expanded(child: Container(height: 2, color: AppColors.primaryFill)),
      ]),
    );
  }

  /// Reparte en columnas las sesiones que se solapan (carril, total de carriles del grupo).
  static Map<_Event, (int, int)> _layout(List<_Event> events) {
    final result = <_Event, (int, int)>{};
    final sorted = [...events]..sort((a, b) => a.start!.compareTo(b.start!));
    var group = <_Event>[];
    var groupEnd = -1;
    final laneEnds = <int>[];

    void close() {
      final lanes = group.map((e) => result[e]!.$1).fold<int>(0, math.max) + 1;
      for (final e in group) {
        result[e] = (result[e]!.$1, lanes);
      }
      group = [];
      laneEnds.clear();
    }

    for (final e in sorted) {
      if (group.isNotEmpty && e.start! >= groupEnd) close();
      var lane = laneEnds.indexWhere((end) => end <= e.start!);
      if (lane < 0) {
        lane = laneEnds.length;
        laneEnds.add(e.end!);
      } else {
        laneEnds[lane] = e.end!;
      }
      result[e] = (lane, 1);
      group.add(e);
      groupEnd = math.max(groupEnd, e.end!);
    }
    if (group.isNotEmpty) close();
    return result;
  }
}

// ════════════════════════════════════════════════════════════════════
// PIEZAS
// ════════════════════════════════════════════════════════════════════

/// Bloque de una sesión en la rejilla (estilo Google Calendar / Teams).
class _EventBlock extends StatelessWidget {
  final _Event event;
  final VoidCallback onTap;
  const _EventBlock({required this.event, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = event.s;
    final done = s.isCompleted;
    final inProgress = s.statusKey == 'en_proceso';
    final color = event.color;
    return Material(
      color: done ? color.withValues(alpha: 0.12) : color.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: inProgress ? AppColors.inProgress : color, width: 4)),
          ),
          padding: const EdgeInsets.fromLTRB(AppSpace.s6, AppSpace.s2, AppSpace.s4, AppSpace.s2),
          child: LayoutBuilder(builder: (context, c) {
            final fg = done ? color : AppColors.white;
            final tall = c.maxHeight > 44;
            // Las sesiones cortas dejan un bloque muy bajo: el contenido se recorta
            // en lugar de desbordarse (franjas amarillas).
            return ClipRect(
              child: OverflowBox(
                alignment: Alignment.topLeft,
                minHeight: 0,
                maxHeight: double.infinity,
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                if (done) Icon(Icons.check_circle_rounded, size: 12, color: fg),
                if (inProgress) const Icon(Icons.timelapse_rounded, size: 12, color: AppColors.white),
                if (done || inProgress) const SizedBox(width: AppSpace.s2),
                Expanded(
                  child: Text(event.title,
                      maxLines: tall ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: c.maxHeight < 20 ? 11 : 12,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                        color: fg,
                        decoration: done ? TextDecoration.lineThrough : null,
                        decorationColor: fg,
                      )),
                ),
              ]),
              if (tall)
                Text('${_hhmm(event.start!)} – ${_hhmm(event.end!)}',
                    maxLines: 1, style: TextStyle(fontSize: AppType.caption, color: fg.withValues(alpha: 0.9))),
              if (c.maxHeight > 66)
                Text('${s.totalSections} ejercicios',
                    maxLines: 1, style: TextStyle(fontSize: AppType.caption, color: fg.withValues(alpha: 0.9))),
                ]),
              ),
            );
          }),
        ),
      ),
    );
  }
}

/// Píldora de una sesión (vista Mes y franja "Sin hora").
class _MonthChip extends StatelessWidget {
  final _Event event;
  final VoidCallback onTap;
  final bool filled;
  const _MonthChip({required this.event, required this.onTap, this.filled = false});

  @override
  Widget build(BuildContext context) {
    final done = event.s.isCompleted;
    final color = event.color;
    final solid = filled && !done;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        height: 19,
        margin: const EdgeInsets.only(bottom: 1),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
        decoration: BoxDecoration(
          color: solid ? color : (done ? color.withValues(alpha: 0.10) : Colors.transparent),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(children: [
          if (!solid) ...[
            Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: AppSpace.s4),
          ],
          Expanded(
            child: Text(
              event.timed ? '${_hhmm(event.start!)} ${event.type.label}' : event.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppType.caption,
                fontWeight: FontWeight.w600,
                color: solid ? AppColors.white : AppColors.textPrimary,
                decoration: done ? TextDecoration.lineThrough : null,
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Tarjeta de la vista Agenda.
class _AgendaCard extends StatelessWidget {
  final _Event event;
  final VoidCallback onTap;
  const _AgendaCard({required this.event, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = event.s;
    final status = _statusOf(s);
    final done = s.isCompleted;
    return Material(
      color: done ? event.color.withValues(alpha: 0.08) : event.color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(border: Border(left: BorderSide(color: event.color, width: 5))),
          padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s12, AppSpace.s8),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(event.title,
                    style: TextStyle(
                      fontSize: AppType.body,
                      fontWeight: FontWeight.w600,
                      decoration: done ? TextDecoration.lineThrough : null,
                    )),
                const SizedBox(height: AppSpace.s2),
                Text(
                  [
                    event.timed ? '${_hhmm(event.start!)} – ${_hhmm(event.end!)}' : 'Sin hora',
                    if (s.duration > 0) '${s.duration} min',
                    '${s.totalSections} ejercicios',
                  ].join(' · '),
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                ),
              ]),
            ),
            const SizedBox(width: AppSpace.s8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
              decoration: BoxDecoration(color: status.$2.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
              child: Text(status.$1, style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: status.$2)),
            ),
          ]),
        ),
      ),
    );
  }
}
