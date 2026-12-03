import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../data/models/microcycle.dart';
import '../../../data/models/training_session.dart';
import '../../../data/providers/athlete_session_provider.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/profile_menu_button.dart';
import '../../coach/widgets/macrocycle_style.dart';
import 'training_player_screen.dart';

/// "Mi Calendario" del atleta: sesiones planificadas por su entrenador.
///
/// Encabezado de marca con el resumen del mes, calendario semanal o mensual
/// (los puntos de cada día usan el color del tipo de semana del macrociclo)
/// y la lista de sesiones del día elegido.
///
/// Con [embedded] se omite el Scaffold para mostrarse dentro del dashboard.
class AthleteSessionCalendarScreen extends StatefulWidget {
  final bool embedded;
  const AthleteSessionCalendarScreen({super.key, this.embedded = false});

  @override
  State<AthleteSessionCalendarScreen> createState() => _AthleteSessionCalendarScreenState();
}

class _AthleteSessionCalendarScreenState extends State<AthleteSessionCalendarScreen> {
  CalendarFormat _format = CalendarFormat.month;
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();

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

  void _goTo(DateTime day) => setState(() {
        _selectedDay = day;
        _focusedDay = day;
      });

  static DateTime _dateOf(AthleteSessionSummary s) => AthleteSessionProvider.scheduledDateOf(s);
  static DateTime _onlyDay(DateTime d) => DateTime(d.year, d.month, d.day);

  // ══════════════════════════════════════════════════════════════════
  // BUILD
  // ══════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AthleteSessionProvider>();

    final body = RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, 16, 16, 32 + MediaQuery.of(context).padding.bottom),
        children: [
          _header(provider),
          const SizedBox(height: 16),
          if (provider.isLoading && !provider.hasSessions)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
            )
          else ...[
            if (provider.errorMessage != null && !provider.hasSessions) ...[
              _errorCard(),
              const SizedBox(height: 16),
            ],
            _calendarCard(provider),
            const SizedBox(height: 10),
            _legend(),
            const SizedBox(height: 20),
            ..._daySection(provider),
          ],
        ],
      ),
    );

    if (widget.embedded) return ResponsiveUtils.constrainedContainer(child: body);

    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: const Text('Mi Calendario',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppColors.black)),
        actions: const [ProfileMenuButton(), SizedBox(width: 8)],
      ),
      drawer: AppDrawer(activeRoute: AppDrawerRoute.miCalendario, teamName: '', teamFlag: ''),
      body: SafeArea(
        top: false,
        bottom: false,
        child: ResponsiveUtils.constrainedContainer(child: body),
      ),
    );
  }

  // ── Encabezado ──────────────────────────────────────────────────────

  Widget _header(AthleteSessionProvider provider) {
    final month = provider.sessions.where((s) {
      final d = _dateOf(s);
      return d.year == _focusedDay.year && d.month == _focusedDay.month;
    }).toList();
    final done = month.where((s) => s.isCompleted).length;
    final upcoming = provider.upcomingSessions;
    final next = upcoming.isEmpty ? null : _dateOf(upcoming.first);

    return MacroHeader(
      title: 'Mi Calendario',
      subtitle: 'Tus sesiones de entrenamiento planificadas por tu entrenador',
      icon: Icons.calendar_month_rounded,
      chips: [
        MacroHeaderChip(
          icon: Icons.event_note_outlined,
          label: '${month.length} ${month.length == 1 ? 'sesión' : 'sesiones'} en ${_monthName(_focusedDay.month)}',
        ),
        if (month.isNotEmpty)
          MacroHeaderChip(icon: Icons.check_circle_outline, label: '$done completadas'),
        if (next != null)
          MacroHeaderChip(icon: Icons.upcoming_outlined, label: 'Próxima: ${_short(next)}', highlight: true),
      ],
      bottom: month.isEmpty
          ? null
          : ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: done / month.length,
                minHeight: 6,
                backgroundColor: AppColors.white.withValues(alpha: 0.18),
                valueColor: const AlwaysStoppedAnimation(AppColors.secondary),
              ),
            ),
    );
  }

  Widget _errorCard() => MacroCard(
        accent: AppColors.warning,
        child: Row(children: [
          const Icon(Icons.cloud_off_rounded, color: AppColors.warning),
          const SizedBox(width: 10),
          const Expanded(
            child: Text('No se pudieron cargar tus sesiones. Desliza hacia abajo para reintentar.',
                style: TextStyle(fontSize: 13, color: AppColors.textPrimary)),
          ),
          TextButton(onPressed: _load, child: const Text('Reintentar')),
        ]),
      );

  // ── Calendario ─────────────────────────────────────────────────────

  Widget _calendarCard(AthleteSessionProvider provider) {
    final today = DateTime.now();
    final isTodayVisible = isSameDay(_selectedDay, today) &&
        _focusedDay.month == today.month &&
        _focusedDay.year == today.year;

    return MacroCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: Column(
        children: [
          // Encabezado propio: mes, flechas, formato y "Hoy".
          Row(
            children: [
              _roundIcon(Icons.chevron_left_rounded, () {
                setState(() => _focusedDay = _format == CalendarFormat.month
                    ? DateTime(_focusedDay.year, _focusedDay.month - 1, 1)
                    : _focusedDay.subtract(const Duration(days: 7)));
              }),
              Expanded(
                child: Text(
                  '${_capitalize(_monthName(_focusedDay.month))} ${_focusedDay.year}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                ),
              ),
              _roundIcon(Icons.chevron_right_rounded, () {
                setState(() => _focusedDay = _format == CalendarFormat.month
                    ? DateTime(_focusedDay.year, _focusedDay.month + 1, 1)
                    : _focusedDay.add(const Duration(days: 7)));
              }),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SegmentedButton<CalendarFormat>(
                  segments: const [
                    ButtonSegment(value: CalendarFormat.week, label: Text('Semana'), icon: Icon(Icons.view_week_outlined)),
                    ButtonSegment(value: CalendarFormat.month, label: Text('Mes'), icon: Icon(Icons.calendar_view_month)),
                  ],
                  selected: {_format},
                  showSelectedIcon: false,
                  style: ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    backgroundColor: WidgetStateProperty.resolveWith(
                        (s) => s.contains(WidgetState.selected) ? AppColors.primary : AppColors.surface),
                    foregroundColor: WidgetStateProperty.resolveWith(
                        (s) => s.contains(WidgetState.selected) ? AppColors.white : AppColors.textSecondary),
                    side: const WidgetStatePropertyAll(BorderSide(color: AppColors.neutral7)),
                  ),
                  onSelectionChanged: (v) => setState(() => _format = v.first),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: isTodayVisible ? null : () => _goTo(DateTime.now()),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary30),
                  visualDensity: VisualDensity.compact,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                icon: const Icon(Icons.today_rounded, size: 16),
                label: const Text('Hoy'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TableCalendar<AthleteSessionSummary>(
            locale: 'es_ES',
            firstDay: DateTime.utc(2024, 1, 1),
            lastDay: DateTime.utc(2030, 12, 31),
            focusedDay: _focusedDay,
            calendarFormat: _format,
            headerVisible: false,
            startingDayOfWeek: StartingDayOfWeek.monday,
            rowHeight: 48,
            daysOfWeekHeight: 26,
            availableGestures: AvailableGestures.horizontalSwipe,
            selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
            onDaySelected: (selected, focused) => _goTo(selected),
            onFormatChanged: (f) => setState(() => _format = f),
            onPageChanged: (focused) => setState(() => _focusedDay = focused),
            eventLoader: provider.sessionsForDay,
            daysOfWeekStyle: const DaysOfWeekStyle(
              weekdayStyle: TextStyle(color: AppColors.neutral4, fontWeight: FontWeight.w600, fontSize: 12),
              weekendStyle: TextStyle(color: AppColors.neutral5, fontWeight: FontWeight.w600, fontSize: 12),
            ),
            calendarStyle: const CalendarStyle(outsideDaysVisible: false, cellMargin: EdgeInsets.all(3)),
            calendarBuilders: CalendarBuilders<AthleteSessionSummary>(
              dowBuilder: (context, day) => Center(
                child: Text(
                  _weekdayShort(day.weekday),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: day.weekday >= 6 ? AppColors.neutral5 : AppColors.neutral4,
                  ),
                ),
              ),
              defaultBuilder: (context, day, _) => _dayCell(day, provider),
              todayBuilder: (context, day, _) => _dayCell(day, provider, isToday: true),
              selectedBuilder: (context, day, _) =>
                  _dayCell(day, provider, isSelected: true, isToday: isSameDay(day, DateTime.now())),
              markerBuilder: (context, day, events) => const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dayCell(DateTime day, AthleteSessionProvider provider, {bool isSelected = false, bool isToday = false}) {
    final sessions = provider.sessionsForDay(day);
    final weekend = day.weekday >= 6;
    final fg = isSelected
        ? AppColors.white
        : isToday
            ? AppColors.primary
            : weekend
                ? AppColors.neutral5
                : AppColors.textPrimary;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      margin: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: isSelected
            ? AppColors.primary
            : sessions.isNotEmpty
                ? AppColors.primary10
                : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        border: isToday && !isSelected ? Border.all(color: AppColors.primary, width: 1.5) : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '${day.day}',
            style: TextStyle(
              fontSize: 14,
              fontWeight: isSelected || isToday || sessions.isNotEmpty ? FontWeight.bold : FontWeight.w500,
              color: fg,
            ),
          ),
          const SizedBox(height: 3),
          SizedBox(
            height: 6,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final s in sessions.take(3))
                  Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.white : _statusColor(s),
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _roundIcon(IconData icon, VoidCallback onTap) => Material(
        color: AppColors.primary10,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(6), child: Icon(icon, color: AppColors.primary)),
        ),
      );

  Widget _legend() {
    Widget item(Color c, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
        ]);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 14,
      runSpacing: 6,
      children: [
        item(AppColors.primary, 'Programada'),
        item(AppColors.warning, 'En proceso'),
        item(AppColors.success, 'Completada'),
        item(AppColors.error, 'Cancelada'),
      ],
    );
  }

  // ── Sesiones del día ───────────────────────────────────────────────

  List<Widget> _daySection(AthleteSessionProvider provider) {
    final sessions = provider.sessionsForDay(_selectedDay);
    final title = '${_capitalize(_weekdayLong(_selectedDay.weekday))} ${_selectedDay.day} de ${_monthName(_selectedDay.month)}';
    return [
      MacroSectionTitle(
        title: title,
        icon: Icons.event_available_rounded,
        subtitle: sessions.isEmpty
            ? 'Sin sesiones programadas'
            : '${sessions.length} ${sessions.length == 1 ? 'sesión' : 'sesiones'}',
      ),
      if (sessions.isEmpty)
        _emptyDay(provider)
      else
        for (final s in sessions) ...[
          _SessionCard(session: s, color: _statusColor(s), statusLabel: _statusLabel(s)),
          const SizedBox(height: 10),
        ],
    ];
  }

  Widget _emptyDay(AthleteSessionProvider provider) {
    final today = _onlyDay(_selectedDay);
    final next = provider.sessions.where((s) => _onlyDay(_dateOf(s)).isAfter(today)).toList()
      ..sort((a, b) => _dateOf(a).compareTo(_dateOf(b)));
    final nextDate = next.isEmpty ? null : _dateOf(next.first);

    return MacroCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(16)),
            child: const Icon(Icons.self_improvement_rounded, color: AppColors.primary, size: 28),
          ),
          const SizedBox(height: 12),
          const Text('Día libre', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(
            provider.hasSessions
                ? 'No tienes sesiones este día.'
                : 'Tu entrenador aún no ha programado sesiones para ti.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          if (nextDate != null) ...[
            const SizedBox(height: 14),
            FilledButton.tonalIcon(
              onPressed: () => _goTo(nextDate),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary10,
                foregroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              label: Text('Ir a la próxima sesión (${_short(nextDate)})'),
            ),
          ],
        ],
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────

  static Color _statusColor(AthleteSessionSummary s) => switch (s.statusKey) {
        'terminada' || 'finalizada' => AppColors.success,
        'en_proceso' => AppColors.warning,
        'cancelada' => AppColors.error,
        _ => AppColors.primary,
      };

  static String _statusLabel(AthleteSessionSummary s) => switch (s.statusKey) {
        'terminada' => 'Terminada',
        'finalizada' => 'Finalizada',
        'en_proceso' => 'En proceso',
        'cancelada' => 'Cancelada',
        _ => 'Programada',
      };
}

// ════════════════════════════════════════════════════════════════════
// TARJETA DE SESIÓN
// ════════════════════════════════════════════════════════════════════

class _SessionCard extends StatelessWidget {
  final AthleteSessionSummary session;
  final Color color;
  final String statusLabel;

  const _SessionCard({required this.session, required this.color, required this.statusLabel});

  @override
  Widget build(BuildContext context) {
    final type = session.microcycleType == null || session.microcycleType!.isEmpty
        ? null
        : MicrocycleType.parse(session.microcycleType);
    final start = session.startTime;

    return MacroCard(
      accent: color,
      padding: const EdgeInsets.all(14),
      onTap: () => Navigator.of(context).pushNamed('/training-session-detail', arguments: session.trainingSessionId),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                child: Icon(
                  session.isCompleted ? Icons.check_circle_outline_rounded : Icons.sports_handball_rounded,
                  color: color,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sesión de ${(session.dayOfWeek ?? 'entrenamiento').toLowerCase()}',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        session.macrocycleName ?? 'Macrociclo',
                        if (session.microcycleNumber > 0) 'Semana ${session.microcycleNumber}',
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              MacroTag(label: statusLabel, color: color),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (type != null) MacroTag(label: type.label, color: MacroStyle.micro(type), icon: Icons.view_week_outlined),
              if (start != null)
                _info(Icons.schedule_rounded,
                    '${start.hour.toString().padLeft(2, '0')}:${start.minute.toString().padLeft(2, '0')}'),
              if (session.duration > 0) _info(Icons.timer_outlined, '${session.duration} min'),
              if (session.maxThrows > 0) _info(Icons.sports_baseball_outlined, '${session.maxThrows} lanzamientos'),
              if (session.totalParts > 0) _info(Icons.segment_rounded, '${session.totalParts} partes'),
            ],
          ),
          if (!session.isCompleted && session.statusKey != 'cancelada') ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => TrainingPlayerScreen(sessionId: session.trainingSessionId),
                )),
                style: FilledButton.styleFrom(
                  backgroundColor: session.statusKey == 'en_proceso' ? AppColors.warning : const Color(0xFF22C55E),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: Icon(session.statusKey == 'en_proceso' ? Icons.play_circle_fill_rounded : Icons.bolt_rounded, size: 18),
                label: Text(session.statusKey == 'en_proceso' ? 'Continuar entrenamiento' : 'Entrenar'),
              ),
            ),
          ],
          if (session.throwPercentage > 0) ...[
            const SizedBox(height: 12),
            Row(children: [
              const Text('Carga de lanzamientos',
                  style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
              const Spacer(),
              Text('${session.throwPercentage.toStringAsFixed(0)}%',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
            ]),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (session.throwPercentage / 100).clamp(0.0, 1.0),
                minHeight: 6,
                backgroundColor: AppColors.neutral8,
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _info(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: AppColors.neutral9, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 13, color: AppColors.neutral4),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(fontSize: 11.5, color: AppColors.neutral3)),
        ]),
      );
}

// ── Fechas en español ────────────────────────────────────────────────

const _monthNames = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio',
  'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
];
const _weekdays = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];

String _monthName(int m) => _monthNames[(m - 1) % 12];
String _weekdayLong(int w) => _weekdays[w - 1];
String _weekdayShort(int w) => _capitalize(_weekdays[w - 1].substring(0, 3));
String _short(DateTime d) => '${d.day} ${_monthName(d.month).substring(0, 3)}';
String _capitalize(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
