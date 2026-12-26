import 'package:get/get.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/services.dart';

import '../../../core/reports/training_week.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/coach_agenda.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../core/i18n/i18n_dates.dart';

List<String> get _weekdays => [for (var d = 1; d <= 7; d++) diaTres(d)];
List<String> get _weekdaysLong => [for (var d = 1; d <= 7; d++) nombreDia(d)];

/// Color de cada bloque en la barra de reparto.
Color trainingBlockColor(AgendaBlock b) {
  if (b.isTheory) return AppColors.chart4;
  return switch (TrainingWeek.blockKind(b.name)) {
    'propulsion' => AppColors.primary,
    'saremas' => AppColors.chart3,
    '2x1' => AppColors.chart2,
    'escenarios' => AppColors.warning,
    _ => AppColors.chart6,
  };
}

Color _wellnessColor(String? level) => switch (level) {
      'Green' => AppColors.success,
      'Yellow' => const Color(0xFFE8B13D),
      'Red' => AppColors.error,
      _ => AppColors.border,
    };

String _wellnessName(String? level) => switch (level) {
      'Green' => 'trainingWeekBoard.bienestarOptimoHoy'.tr,
      'Yellow' => 'trainingWeekBoard.bienestarPrecaucionHoy'.tr,
      'Red' => 'twb.riesgo'.tr,
      _ => 'trainingWeekBoard.sinBienestarHoy'.tr,
    };

String _initials(String name) {
  final p = name.trim().split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
  if (p.isEmpty) return '?';
  return (p.first[0] + (p.length > 1 ? p[1][0] : '')).toUpperCase();
}

bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// Arrastrar en pantallas táctiles: mantener presionado para no chocar con el scroll.
bool get _touch =>
    !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

/// Tarjeta de una sesión: atleta, hora, lanzamientos, reparto por bloque, estado y bienestar.
class TrainingSessionCard extends StatelessWidget {
  final AgendaSession session;
  final String? wellness;
  final bool missed;
  final bool large;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool elevated;

  const TrainingSessionCard({
    required this.session,
    this.wellness,
    this.missed = false,
    this.large = false,
    this.onTap,
    this.onLongPress,
    this.elevated = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final s = session;
    final (label, color, _) = s.statusInfo;
    final statusLabel = missed ? 'trainingWeekBoard.noHizo'.tr : (s.isDone ? 'ic.estTerminada'.tr : label);
    final statusColor = missed ? AppColors.error : color;
    final total = s.blocks.fold<int>(0, (a, b) => a + (b.isTheory ? 0 : b.throws));
    final info = [
      if (s.scheduledTime != null) s.scheduledTime!,
      if (!s.cancelled && s.throws > 0) 'sty.lanz'.trParams({'a': '${s.throws}'}),
      if (s.duration > 0) '${s.duration} min',
      if (s.hasTheory) 'trainingWeekBoard.teoria'.tr,
    ].join(' · ');

    return Semantics(
      button: onTap != null,
      label: '${s.athleteName}, $statusLabel${info.isEmpty ? '' : ', $info'}. ${_wellnessName(wellness)}',
      excludeSemantics: true,
      child: Material(
        color: AppColors.surface,
        elevation: elevated ? 8 : 0,
        shadowColor: Colors.black26,
        borderRadius: BorderRadius.circular(AppRadius.md),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Container(
            decoration: BoxDecoration(border: Border(left: BorderSide(color: statusColor, width: 4))),
            padding: EdgeInsets.fromLTRB(AppSpace.s8, large ? AppSpace.s8 : AppSpace.s8, AppSpace.s8, large ? AppSpace.s8 : AppSpace.s8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                CircleAvatar(
                  radius: large ? 13 : 11,
                  backgroundColor: AppColors.primary10,
                  child: Text(_initials(s.athleteName),
                      style: TextStyle(fontSize: large ? 11 : 9.5, fontWeight: FontWeight.w800, color: AppColors.primary)),
                ),
                const SizedBox(width: AppSpace.s6),
                Expanded(
                  child: Text(s.athleteName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: large ? 14 : 12.5, fontWeight: FontWeight.w700)),
                ),
                Tooltip(
                  message: _wellnessName(wellness),
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(color: _wellnessColor(wellness), shape: BoxShape.circle),
                  ),
                ),
              ]),
              if (info.isNotEmpty) ...[
                const SizedBox(height: AppSpace.s4),
                Text(info,
                    maxLines: 2,
                    style: TextStyle(fontSize: large ? 12.5 : 11.5, color: AppColors.textSecondary)),
              ],
              if (total > 0) ...[
                const SizedBox(height: AppSpace.s6),
                Tooltip(
                  message: [
                    for (final b in s.blocks)
                      if (!b.isTheory && b.throws > 0) '${b.name}: ${b.throws}',
                  ].join('\n'),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.xs),
                    child: SizedBox(
                      height: large ? 8 : 6,
                      child: Row(children: [
                        for (final (i, b) in s.blocks.where((b) => !b.isTheory && b.throws > 0).indexed) ...[
                          if (i > 0) const SizedBox(width: AppSpace.s2),
                          Expanded(flex: b.throws, child: ColoredBox(color: trainingBlockColor(b))),
                        ],
                      ]),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpace.s6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.tint(statusColor),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Text(
                  s.inProgress && s.throws > 0 ? '$statusLabel · ${(s.doneThrows * 100 / s.throws).round()} %' : statusLabel,
                  style: TextStyle(
                    fontSize: AppType.caption,
                    fontWeight: FontWeight.w700,
                    color: AppColors.onTint(statusColor, 0.3),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Barras de la carga de la semana: planificado, realizado y perdido por día.
class TrainingWeekLoad extends StatelessWidget {
  final List<DayLoad> loads;
  final DateTime today;
  const TrainingWeekLoad({required this.loads, required this.today, super.key});

  static Color get planned => AppColors.primary30;

  @override
  Widget build(BuildContext context) {
    final maxV = loads.fold<int>(1, (m, l) => [m, l.planned, l.done, l.lost].reduce((a, b) => a > b ? a : b));
    final totalPlanned = loads.fold<int>(0, (a, l) => a + l.planned);
    final totalDone = loads.fold<int>(0, (a, l) => a + l.done);
    Widget bar(int v, Color c) => Container(
          width: 12,
          height: v == 0 ? 0 : 4 + 60.0 * v / maxV,
          decoration: BoxDecoration(color: c, borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xs))),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s12, AppSpace.s8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text('trainingWeekBoard.cargaSemana'.tr, style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.bodySm)),
          ),
          Text('trainingWeekBoard.lanzamientos'.trParams({'a': '$totalDone', 'b': '$totalPlanned'}),
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ]),
        const SizedBox(height: AppSpace.s8),
        SizedBox(
          height: 70,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final (i, l) in loads.indexed)
              Expanded(
                child: Tooltip(
                  message: '${_weekdaysLong[i]}: ${'trainingWeekBoard.planificadosHechos'.trParams({'a': '${l.planned}', 'b': '${l.done}'})}'
                      '${l.lost > 0 ? ' · ${l.lost} perdidos' : ''}',
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      bar(l.planned, planned),
                      const SizedBox(width: AppSpace.s2),
                      bar(l.done, AppColors.primary),
                      if (l.lost > 0) ...[const SizedBox(width: AppSpace.s2), bar(l.lost, AppColors.error)],
                    ],
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(height: AppSpace.s4),
        Row(children: [
          for (final (i, l) in loads.indexed)
            Expanded(
              child: Text(_weekdays[i],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: AppType.caption,
                    fontWeight: _sameDay(l.date, today) ? FontWeight.w800 : FontWeight.w400,
                    color: _sameDay(l.date, today) ? AppColors.primary : AppColors.textSecondary,
                  )),
            ),
        ]),
        const SizedBox(height: AppSpace.s6),
        Wrap(spacing: AppSpace.s12, children: [
          _Legend(planned, 'twb.planificado'.tr),
          _Legend(AppColors.primary, 'twb.realizado'.tr),
          _Legend(AppColors.error, 'twb.perdido'.tr),
        ]),
      ]),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String text;
  const _Legend(this.color, this.text);

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadius.xs))),
        const SizedBox(width: AppSpace.s4),
        Text(text, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
      ]);
}

/// Tablero de la semana: una columna por día con las tarjetas de sesión. Se arrastra una tarjeta
/// a otro día para moverla (con Alt se copia). En el celular se muestra un día a la vez.
class TrainingWeekBoard extends StatefulWidget {
  final TrainingWeek week;
  final Map<String, String?> wellness;
  final void Function(AgendaSession s) onOpen;
  final void Function(AgendaSession s) onOptions;
  final void Function(AgendaSession s, DateTime day, bool copy) onDrop;
  final void Function(DateTime day) onCreate;

  const TrainingWeekBoard({
    required this.week,
    required this.wellness,
    required this.onOpen,
    required this.onOptions,
    required this.onDrop,
    required this.onCreate,
    super.key,
  });

  @override
  State<TrainingWeekBoard> createState() => _TrainingWeekBoardState();
}

class _TrainingWeekBoardState extends State<TrainingWeekBoard> {
  late DateTime _selected = _initialDay();

  DateTime _initialDay() {
    final w = widget.week;
    final i = w.days.indexWhere((d) => _sameDay(d, w.today));
    return i >= 0 ? w.days[i] : w.days.first;
  }

  @override
  void didUpdateWidget(covariant TrainingWeekBoard old) {
    super.didUpdateWidget(old);
    if (!_sameDay(old.week.weekStart, widget.week.weekStart)) _selected = _initialDay();
  }

  Widget _card(AgendaSession s, {bool large = false}) => TrainingSessionCard(
        session: s,
        wellness: widget.wellness[s.athleteId],
        missed: widget.week.missed(s),
        large: large,
        onTap: () => widget.onOpen(s),
        onLongPress: _touch ? null : () => widget.onOptions(s),
      );

  Widget _draggable(AgendaSession s, double width) {
    final feedback = SizedBox(
      width: width,
      child: TrainingSessionCard(session: s, wellness: widget.wellness[s.athleteId], elevated: true),
    );
    final child = _card(s);
    final dimmed = Opacity(opacity: 0.35, child: child);
    if (_touch) {
      return LongPressDraggable<AgendaSession>(
        data: s,
        feedback: Material(color: Colors.transparent, child: Transform.rotate(angle: -0.04, child: feedback)),
        childWhenDragging: dimmed,
        child: child,
      );
    }
    return Draggable<AgendaSession>(
      data: s,
      feedback: Material(color: Colors.transparent, child: Transform.rotate(angle: -0.04, child: feedback)),
      childWhenDragging: dimmed,
      child: MouseRegion(cursor: SystemMouseCursors.grab, child: child),
    );
  }

  Widget _column(int i, DateTime day, double? width) {
    final sessions = widget.week.on(day);
    final isToday = _sameDay(day, widget.week.today);
    final past = day.isBefore(widget.week.today);
    final active = sessions.where((s) => !s.cancelled).length;
    return DragTarget<AgendaSession>(
      onWillAcceptWithDetails: (d) => !_sameDay(d.data.date, day) && !past,
      onAcceptWithDetails: (d) => widget.onDrop(d.data, day, HardwareKeyboard.instance.isAltPressed),
      builder: (context, candidate, _) {
        final hovering = candidate.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: width,
          constraints: const BoxConstraints(minHeight: 380),
          padding: const EdgeInsets.all(AppSpace.s8),
          decoration: BoxDecoration(
            color: hovering
                ? AppColors.success.withValues(alpha: 0.12)
                : isToday
                    ? AppColors.primary10
                    : AppColors.surfaceVariant.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: hovering ? AppColors.success : (isToday ? AppColors.primary : Colors.transparent),
              width: 2,
            ),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.s4, AppSpace.s2, AppSpace.s4, AppSpace.s8),
              child: Row(children: [
                Expanded(
                  child: Text('${_weekdays[i]} ${day.day}',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: AppType.bodySm,
                        color: isToday ? AppColors.primary : AppColors.textPrimary,
                      )),
                ),
                if (active > 0)
                  Text('trainingWeekBoard.ses'.trParams({'a': '$active'}), style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
              ]),
            ),
            if (hovering)
              Container(
                height: 48,
                margin: const EdgeInsets.only(bottom: AppSpace.s8),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.success, width: 1.5),
                ),
                child: Text(
                  (HardwareKeyboard.instance.isAltPressed ? 'twb.soltarCopiar' : 'twb.soltarMover').trParams({'a': diaEnFrase(i + 1)}),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: AppType.caption, color: AppColors.success, fontWeight: FontWeight.w600),
                ),
              ),
            for (final s in sessions)
              Padding(padding: const EdgeInsets.only(bottom: AppSpace.s8), child: _draggable(s, (width ?? 170) - 16)),
            if (sessions.isEmpty && !hovering)
              Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpace.s16),
                child: Text('ih.diaDescanso'.tr, textAlign: TextAlign.center, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              ),
            if (!past)
              TextButton.icon(
                onPressed: () => widget.onCreate(day),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    side: BorderSide(color: AppColors.border),
                  ),
                ),
                icon: const Icon(Symbols.add_rounded, size: 16),
                label: Text('qa.sesion'.tr, style: TextStyle(fontSize: AppType.label)),
              ),
          ]),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final days = widget.week.days;
      // Celular: una tira de días y las sesiones del día elegido.
      if (c.maxWidth < 700) return _phone(days);
      const gap = 8.0;
      final fit = (c.maxWidth - gap * 6) / 7;
      if (fit >= 150) {
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (i, d) in days.indexed) ...[
            if (i > 0) const SizedBox(width: gap),
            Expanded(child: _column(i, d, null)),
          ],
        ]);
      }
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (i, d) in days.indexed) ...[
            if (i > 0) const SizedBox(width: gap),
            _column(i, d, 172),
          ],
        ]),
      );
    });
  }

  Widget _phone(List<DateTime> days) {
    final sessions = widget.week.on(_selected);
    final i = days.indexWhere((d) => _sameDay(d, _selected));
    final load = widget.week.load(_selected);
    final isToday = _sameDay(_selected, widget.week.today);
    final past = _selected.isBefore(widget.week.today);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        for (final (k, d) in days.indexed) ...[
          if (k > 0) const SizedBox(width: AppSpace.s4),
          Expanded(
            child: Material(
              color: _sameDay(d, _selected) ? AppColors.primary : AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: () => setState(() => _selected = d),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.s6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: _sameDay(d, widget.week.today) ? AppColors.primary : AppColors.surfaceVariant,
                    ),
                  ),
                  child: Column(children: [
                    Text(_weekdays[k],
                        style: TextStyle(
                            fontSize: AppType.caption,
                            color: _sameDay(d, _selected) ? AppColors.white : AppColors.textSecondary)),
                    Text('${d.day}',
                        style: TextStyle(
                            fontSize: AppType.bodyLg,
                            fontWeight: FontWeight.w800,
                            color: _sameDay(d, _selected) ? AppColors.white : AppColors.textPrimary)),
                    Container(
                      width: 6,
                      height: 6,
                      margin: const EdgeInsets.only(top: AppSpace.s2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: widget.week.on(d).any((s) => !s.cancelled)
                            ? (_sameDay(d, _selected) ? AppColors.white : AppColors.primary)
                            : Colors.transparent,
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ],
      ]),
      const SizedBox(height: AppSpace.s12),
      Text(
        '${_weekdaysLong[i < 0 ? 0 : i]} ${_selected.day}${isToday ? ' · ${'twb.hoy'.tr}' : ''} · '
        '${(sessions.length == 1 ? 'ovw.unaSesion' : 'mp.nSesiones').trParams({'a': '${sessions.length}'})}',
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body),
      ),
      const SizedBox(height: AppSpace.s8),
      if (sessions.isEmpty)
        Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpace.s16),
          child: Text('ih.diaDescanso'.tr, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
        ),
      for (final s in sessions)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.s8),
          child: TrainingSessionCard(
            session: s,
            wellness: widget.wellness[s.athleteId],
            missed: widget.week.missed(s),
            large: true,
            onTap: () => widget.onOpen(s),
            onLongPress: () => widget.onOptions(s),
          ),
        ),
      if (!past)
        AppButton.secondary(onPressed: () => widget.onCreate(_selected), icon: const Icon(Symbols.add_rounded), child: Text('trainingWeekBoard.nuevaSesionEsteDia'.tr)),
      if (load.planned > 0) ...[
        const SizedBox(height: AppSpace.s12),
        Container(
          padding: const EdgeInsets.all(AppSpace.s12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text('trainingWeekBoard.cargaDia'.tr, style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.bodySm))),
              Text('trainingWeekBoard.planificadosHechos'.trParams({'a': '${load.planned}', 'b': '${load.done}'}),
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            ]),
            const SizedBox(height: AppSpace.s8),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.xs),
              child: LinearProgressIndicator(
                value: (load.done / load.planned).clamp(0.0, 1.0),
                minHeight: 10,
                color: AppColors.primary,
                backgroundColor: TrainingWeekLoad.planned,
              ),
            ),
          ]),
        ),
      ],
      const SizedBox(height: AppSpace.s8),
      Text('trainingWeekBoard.mantenPresionadaSesionPara'.tr,
          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
    ]);
  }
}
