import 'package:get/get.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/macrocycle.dart';
import '../../../data/models/macrocycle_event.dart';
import '../../../data/models/mesocycle.dart';
import '../../../data/models/microcycle.dart';
import 'macrocycle_style.dart';
import '../../../core/theme/app_dimens.dart';

// ════════════════════════════════════════════════════════════════════
// Piezas del detalle del macrociclo para leerlo de un vistazo:
// resumen ("dónde estamos") y mapa de la temporada (etapas, mesociclos
// de 4 semanas y semanas alineados en una sola línea de tiempo).
// ════════════════════════════════════════════════════════════════════

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

bool _contains(DateTime start, DateTime end, DateTime day) =>
    !_day(day).isBefore(_day(start)) && !_day(day).isAfter(_day(end));

/// Lo que está pasando hoy en el macrociclo.
class MacroNow {
  final Microcycle? week;
  final Mesocycle? meso;
  final MacrocyclePeriod? period;
  final int? weekInMeso;
  final MacrocycleEvent? nextEvent;
  final MacrocycleEvent? nextCompetition;

  const MacroNow({this.week, this.meso, this.period, this.weekInMeso, this.nextEvent, this.nextCompetition});

  factory MacroNow.of(Macrocycle m, [DateTime? now]) {
    final today = _day(now ?? DateTime.now());
    final micros = [...m.microcycles]..sort((a, b) => a.startDate.compareTo(b.startDate));
    final week = micros.where((w) => _contains(w.startDate, w.endDate, today)).firstOrNull;
    final meso = m.mesocycles.where((x) => _contains(x.startDate, x.endDate, today)).firstOrNull;
    final period = m.periods.where((p) => _contains(p.startDate, p.endDate, today)).firstOrNull;
    int? weekInMeso;
    if (meso != null && week != null) {
      final inMeso = micros.where((w) => _contains(meso.startDate, meso.endDate, w.startDate)).toList();
      final i = inMeso.indexWhere((w) => w.number == week.number);
      if (i >= 0) weekInMeso = i + 1;
    }
    final upcoming = m.events.where((e) => !_day(e.endDate).isBefore(today)).toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));
    return MacroNow(
      week: week,
      meso: meso,
      period: period,
      weekInMeso: weekInMeso,
      nextEvent: upcoming.firstOrNull,
      nextCompetition: upcoming.where((e) => e.type == EventType.competencia).firstOrNull,
    );
  }
}

/// Días que faltan para [d] ("hoy", "mañana", "en 12 días", "en curso").
String _countdown(DateTime start, DateTime end) {
  final today = _day(DateTime.now());
  if (_contains(start, end, today)) return 'ic.enCurso'.tr;
  final days = _day(start).difference(today).inDays;
  if (days <= 0) return 'tablero.hoy'.tr;
  if (days == 1) return 'tablero.manana'.tr;
  if (days < 14) return 'macrocycleOverview.dias'.trParams({'a': '$days'});
  return 'macrocycleOverview.semanas'.trParams({'a': '${(days / 7).round()}'});
}

// ── Resumen ─────────────────────────────────────────────────────────

/// Tarjetas del resumen: indicadores y "dónde estamos" hoy.
class MacroOverview extends StatelessWidget {
  final Macrocycle macrocycle;
  const MacroOverview({super.key, required this.macrocycle});

  @override
  Widget build(BuildContext context) {
    final m = macrocycle;
    final status = MacroStyle.status(m);
    final now = MacroNow.of(m);
    final comps = m.events.where((e) => e.type == EventType.competencia).length;
    final progress = MacroStyle.progress(m);

    final kpis = [
      _Kpi(icon: Icons.date_range_outlined, value: '${m.weekCount}', label: 'macrocycleOverview.semanas2'.tr, color: AppColors.primary),
      _Kpi(
          icon: Icons.view_week_outlined,
          value: '${m.mesocycles.length}',
          label: 'macrocycleOverview.mesociclos4Sem'.tr,
          color: AppColors.chart3),
      _Kpi(icon: Icons.emoji_events_outlined, value: '$comps', label: 'menu.competencias'.tr, color: AppColors.planCompetition),
      _Kpi(
          icon: Icons.donut_large_rounded,
          value: '${(progress * 100).round()}%',
          label: 'macrocycleOverview.avance'.tr,
          color: AppColors.primary),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(builder: (context, c) {
          final cols = c.maxWidth >= 620 ? 4 : 2;
          const gap = 10.0;
          final w = (c.maxWidth - gap * (cols - 1)) / cols;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [for (final k in kpis) SizedBox(width: w, child: k)],
          );
        }),
        const SizedBox(height: AppSpace.s12),
        if (status == MacroStatus.active)
          _NowCard(now: now, macrocycle: m)
        else
          _StatusCard(macrocycle: m, status: status, now: now),
      ],
    );
  }
}

class _Kpi extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;
  const _Kpi({required this.icon, required this.value, required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border),
          boxShadow: MacroStyle.cardShadow,
        ),
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(value,
                  style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w800, color: AppColors.primaryStrong)),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
            ]),
          ),
        ]),
      );
}

/// Macrociclo en curso: etapa, mesociclo (semana X de 4) y semana actual.
class _NowCard extends StatelessWidget {
  final MacroNow now;
  final Macrocycle macrocycle;
  const _NowCard({required this.now, required this.macrocycle});

  @override
  Widget build(BuildContext context) {
    final week = now.week;
    final meso = now.meso;
    final period = now.period;
    final weekColor = week == null ? AppColors.primary : MacroStyle.micro(week.type);
    return MacroCard(
      accent: weekColor,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.my_location_rounded, size: 18, color: AppColors.primary),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text('macrocycleOverview.dondeEstamosHoy'.tr,
                style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w800, color: AppColors.primaryStrong)),
          ),
          if (week != null)
            MacroTag(label: 'macrocycleDetail.semana'.trParams({'a': '${week.number}', 'b': '${macrocycle.weekCount}'}), color: AppColors.primary),
        ]),
        const SizedBox(height: AppSpace.s12),
        LayoutBuilder(builder: (context, c) {
          final items = [
            // En el modelo por bloques (ATR) no hay etapas: el mesociclo es el bloque.
            if (!macrocycle.isBlockModel)
            _NowItem(
              title: 'mp.etapa'.tr,
              value: period?.name ?? '—',
              color: period == null ? AppColors.iconMuted : MacroStyle.period(period.type),
              icon: Icons.layers_outlined,
            ),
            _NowItem(
              title: 'macrocycleDetail.mesociclo'.tr,
              value: meso == null ? '—' : meso.name,
              detail: meso == null || now.weekInMeso == null ? null : 'macrocycleDetail.semana'.trParams({'a': '${now.weekInMeso}', 'b': '${meso.weeks}'}),
              color: meso == null ? AppColors.iconMuted : MacroStyle.meso(meso.type),
              icon: Icons.view_week_outlined,
              progress: meso == null || now.weekInMeso == null ? null : now.weekInMeso! / meso.weeks,
            ),
            _NowItem(
              title: 'tablero.kpiEstaSemana'.tr,
              value: week == null ? '—' : week.type.label,
              detail: week == null ? null : MacroStyle.range(week.startDate, week.endDate),
              color: weekColor,
              icon: week?.hasPeakPerformance == true ? Icons.emoji_events_outlined : Icons.today_outlined,
            ),
          ];
          if (c.maxWidth < 560) {
            return Column(children: [
              for (var i = 0; i < items.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.s8), items[i]],
            ]);
          }
          return IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(width: AppSpace.s8),
                Expanded(child: items[i]),
              ],
            ]),
          );
        }),
        if (week != null) ...[
          const SizedBox(height: AppSpace.s12),
          Text('macrocycleOverview.distribucionEstaSemana'.tr,
              style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: AppSpace.s6),
          MacroDistributionStrip(values: MacroStyle.distributionValues(week.trainingDistribution)),
        ],
        if (now.nextEvent != null) ...[
          Divider(height: 26, color: AppColors.border),
          _NextEvent(event: now.nextEvent!, label: 'macrocycleOverview.proximoEvento'.tr),
          if (now.nextCompetition != null && now.nextCompetition != now.nextEvent) ...[
            const SizedBox(height: AppSpace.s8),
            _NextEvent(event: now.nextCompetition!, label: 'macrocycleOverview.proximaCompetencia'.tr),
          ],
        ],
      ]),
    );
  }
}

class _NowItem extends StatelessWidget {
  final String title;
  final String value;
  final String? detail;
  final Color color;
  final IconData icon;
  final double? progress;
  const _NowItem({
    required this.title,
    required this.value,
    this.detail,
    required this.color,
    required this.icon,
    this.progress,
  });

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: AppSpace.s6),
            Text(title.toUpperCase(),
                style: TextStyle(fontSize: AppType.caption, letterSpacing: 0.6, fontWeight: FontWeight.w800, color: color)),
          ]),
          const SizedBox(height: AppSpace.s6),
          Text(value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          if (detail != null) ...[
            const SizedBox(height: AppSpace.s2),
            Text(detail!, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ],
          if (progress != null) ...[
            const SizedBox(height: AppSpace.s8),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.xs),
              child: LinearProgressIndicator(
                value: progress!.clamp(0.0, 1.0),
                minHeight: 6,
                color: color,
                backgroundColor: color.withValues(alpha: 0.15),
              ),
            ),
          ],
        ]),
      );
}

class _NextEvent extends StatelessWidget {
  final MacrocycleEvent event;
  final String label;
  const _NextEvent({required this.event, required this.label});

  @override
  Widget build(BuildContext context) {
    final c = MacroStyle.event(event.type);
    return Row(children: [
      Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Icon(MacroStyle.eventIcon(event.type), size: 19, color: c),
      ),
      const SizedBox(width: AppSpace.s8),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
          Text(event.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          Text(MacroStyle.range(event.startDate, event.endDate),
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ]),
      ),
      MacroTag(label: _countdown(event.startDate, event.endDate), color: c),
    ]);
  }
}

/// Macrociclo que no está en curso: cuándo empieza o cuándo terminó.
class _StatusCard extends StatelessWidget {
  final Macrocycle macrocycle;
  final MacroStatus status;
  final MacroNow now;
  const _StatusCard({required this.macrocycle, required this.status, required this.now});

  @override
  Widget build(BuildContext context) {
    final m = macrocycle;
    final upcoming = status == MacroStatus.upcoming;
    final first = m.mesocycles.isEmpty ? null : (m.mesocycles.toList()..sort((a, b) => a.number.compareTo(b.number))).first;
    return MacroCard(
      accent: status.color,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(status.icon, color: status.color),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(
              upcoming
                  ? 'macrocycleOverview.empieza'.trParams({'a': '${MacroStyle.dateLong(m.startDate)}', 'b': '${_countdown(m.startDate, m.endDate).toLowerCase()}'})
                  : 'macrocycleOverview.termino'.trParams({'a': '${MacroStyle.dateLong(m.endDate)}'}),
              style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
            ),
          ),
        ]),
        if (upcoming && first != null) ...[
          const SizedBox(height: AppSpace.s8),
          Text('mov.arranca'.trParams({'a': first.name}) + ((first.objective ?? '').isEmpty ? '' : ': ${first.objective}'),
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ],
        if (upcoming && now.nextCompetition != null) ...[
          Divider(height: 24, color: AppColors.border),
          _NextEvent(event: now.nextCompetition!, label: 'macrocycleOverview.primeraCompetencia'.tr),
        ],
      ]),
    );
  }
}

/// Barra apilada con los 6 componentes del entrenamiento y su leyenda.
class MacroDistributionStrip extends StatelessWidget {
  final List<double> values;
  const MacroDistributionStrip({super.key, required this.values});

  static List<String> get _short => ['mov.fGeneral'.tr, 'mov.fEspecifica'.tr, 'macrocycleStyle.tecnica'.tr, 'macrocycleStyle.tactica'.tr, 'macrocycleStyle.teorica'.tr, 'macrocycleStyle.psicologica'.tr];

  @override
  Widget build(BuildContext context) {
    final total = values.fold<double>(0, (a, b) => a + b);
    if (total <= 0) {
      return Text('macrocycleDetail.sinDistribucionDefinida'.tr, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.xs),
        child: SizedBox(
          height: 12,
          child: Row(children: [
            for (var i = 0; i < values.length; i++)
              if (values[i] > 0)
                Expanded(
                  flex: (values[i] * 1000).round().clamp(1, 100000),
                  child: Container(
                    margin: EdgeInsets.only(left: i == 0 ? 0 : AppSpace.s2),
                    color: MacroStyle.distribution[i].$2,
                  ),
                ),
          ]),
        ),
      ),
      const SizedBox(height: AppSpace.s6),
      Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s4, children: [
        for (var i = 0; i < values.length; i++)
          if (values[i] > 0)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: MacroStyle.distribution[i].$2, shape: BoxShape.circle),
              ),
              const SizedBox(width: AppSpace.s4),
              Text('${_short[i]} ${(values[i] / total * 100).round()}%',
                  style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
            ]),
      ]),
    ]);
  }
}

// ── Mapa de la temporada ────────────────────────────────────────────

/// Línea de tiempo alineada por semanas: meses, etapas, mesociclos de 4
/// semanas y semanas (tipo, número, competencias y semana actual).
class MacroSeasonMap extends StatelessWidget {
  final Macrocycle macrocycle;
  final ValueChanged<Mesocycle>? onMesoTap;
  const MacroSeasonMap({super.key, required this.macrocycle, this.onMesoTap});

  static const _cell = 36.0;
  static const _gap = 3.0;
  static const _labelWidth = 86.0;

  @override
  Widget build(BuildContext context) {
    final m = macrocycle;
    final weeks = [...m.microcycles]..sort((a, b) => a.startDate.compareTo(b.startDate));
    if (weeks.isEmpty) {
      return MacroCard(
        child: Text('macrocycleDetail.sinSemanasCalculadas'.tr, style: TextStyle(color: AppColors.textSecondary)),
      );
    }
    final today = _day(DateTime.now());

    /// Primera y última semana (índices) dentro de un rango de fechas.
    (int, int)? span(DateTime start, DateTime end) {
      var first = -1, last = -1;
      for (var i = 0; i < weeks.length; i++) {
        if (_contains(start, end, weeks[i].startDate) ||
            (i == 0 && _contains(weeks[i].startDate, weeks[i].endDate, start))) {
          if (first < 0) first = i;
          last = i;
        }
      }
      return first < 0 ? null : (first, last);
    }

    double width(int count) => count * _cell + (count - 1) * _gap;

    Widget spanRow(List<(int, int, Widget)> items) {
      final children = <Widget>[];
      var cursor = 0;
      for (final (first, last, child) in items) {
        if (first > cursor) children.add(SizedBox(width: width(first - cursor) + _gap));
        children.add(Padding(
          padding: const EdgeInsets.only(right: _gap),
          child: SizedBox(width: width(last - first + 1), child: child),
        ));
        cursor = last + 1;
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: children);
    }

    // Meses: se agrupan las semanas por el mes de su lunes.
    final months = <(int, int, Widget)>[];
    for (var i = 0; i < weeks.length;) {
      final mo = weeks[i].startDate.month;
      var j = i;
      while (j + 1 < weeks.length && weeks[j + 1].startDate.month == mo) {
        j++;
      }
      months.add((
        i,
        j,
        Text(
          MacroStyle.date(weeks[i].startDate).split(' ').last.toUpperCase(),
          overflow: TextOverflow.clip,
          maxLines: 1,
          style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: AppColors.textSecondary, letterSpacing: 0.6),
        ),
      ));
      i = j + 1;
    }

    // En el modelo por bloques (ATR) no hay etapas: solo mesociclos (bloques) y semanas.
    final showPeriods = !m.isBlockModel;
    final periods = <(int, int, Widget)>[
      for (final p in [...m.periods]..sort((a, b) => a.startDate.compareTo(b.startDate)))
        if (span(p.startDate, p.endDate) case (final a, final b))
          (a, b, _Block(label: p.name, color: MacroStyle.period(p.type), tooltip: 'macrocycleOverview.nSemanas'.trParams({'a': '${p.name}', 'b': '${MacroStyle.range(p.startDate, p.endDate)}', 'c': '${p.weeks}'}))),
    ];

    final mesos = <(int, int, Widget)>[
      for (final x in [...m.mesocycles]..sort((a, b) => a.number.compareTo(b.number)))
        if (span(x.startDate, x.endDate) case (final a, final b))
          (
            a,
            b,
            _Block(
              label: 'M${x.number} · ${x.type.label}',
              color: MacroStyle.meso(x.type),
              tooltip: '${x.name}\n${MacroStyle.range(x.startDate, x.endDate)} · ${'macrocycleBuilder.semanasCorto'.trParams({'a': '${x.weeks}'})}'
                  '${(x.objective ?? '').isEmpty ? '' : '\n${x.objective}'}',
              filled: true,
              onTap: onMesoTap == null ? null : () => onMesoTap!(x),
            ),
          ),
    ];

    Widget label(String t, IconData icon) => SizedBox(
          width: _labelWidth,
          child: Row(children: [
            Icon(icon, size: 14, color: AppColors.iconMuted),
            const SizedBox(width: AppSpace.s4),
            Flexible(
              child: Text(t,
                  style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
            ),
          ]),
        );

    final weekRow = Row(children: [
      for (final w in weeks)
        Padding(
          padding: const EdgeInsets.only(right: _gap),
          child: _WeekCell(
            week: w,
            size: _cell,
            current: _contains(w.startDate, w.endDate, today),
            past: _day(w.endDate).isBefore(today),
          ),
        ),
    ]);

    return MacroCard(
      padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s12, AppSpace.s8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(height: 18, child: label('', Icons.calendar_today_outlined)),
              const SizedBox(height: AppSpace.s6),
              if (showPeriods) ...[
                SizedBox(height: 30, child: Align(alignment: Alignment.centerLeft, child: label('macrocycleDetail.etapas'.tr, Icons.layers_outlined))),
                const SizedBox(height: AppSpace.s6),
              ],
              SizedBox(height: 34, child: Align(alignment: Alignment.centerLeft, child: label('macrocycleDetail.mesociclos'.tr, Icons.view_week_outlined))),
              const SizedBox(height: AppSpace.s6),
              SizedBox(height: _cell + 14, child: Align(alignment: Alignment.centerLeft, child: label('macrocycleOverview.semanas2'.tr, Icons.grid_view_rounded))),
            ]),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(height: 18, child: spanRow(months)),
              const SizedBox(height: AppSpace.s6),
              if (showPeriods) ...[
                SizedBox(height: 30, child: spanRow(periods)),
                const SizedBox(height: AppSpace.s6),
              ],
              SizedBox(height: 34, child: spanRow(mesos)),
              const SizedBox(height: AppSpace.s6),
              SizedBox(height: _cell + 14, child: weekRow),
            ]),
          ]),
        ),
        const SizedBox(height: AppSpace.s8),
        Wrap(spacing: AppSpace.s12, runSpacing: AppSpace.s6, children: [
          _legendDot(AppColors.primary, 'mov.semanaActual'.tr, ring: true),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.emoji_events_rounded, size: 13, color: AppColors.planCompetition),
            SizedBox(width: AppSpace.s4),
            Text('ic.tipoCompetencia'.tr, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
          ]),
          for (final t in {for (final w in weeks) w.type}) _legendDot(MacroStyle.micro(t), t.label),
        ]),
        const SizedBox(height: AppSpace.s4),
        Text('macrocycleOverview.deslizaParaVerToda'.tr,
            style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
      ]),
    );
  }

  static Widget _legendDot(Color c, String label, {bool ring = false}) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: ring ? Colors.transparent : c,
            borderRadius: BorderRadius.circular(AppRadius.xs),
            border: ring ? Border.all(color: c, width: 2) : null,
          ),
        ),
        const SizedBox(width: AppSpace.s4),
        Text(label, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
      ]);
}

class _Block extends StatelessWidget {
  final String label;
  final Color color;
  final String tooltip;
  final bool filled;
  final VoidCallback? onTap;
  const _Block({required this.label, required this.color, required this.tooltip, this.filled = false, this.onTap});

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Material(
          color: filled ? color : color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            onTap: onTap,
            child: Container(
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: filled ? null : Border(left: BorderSide(color: color, width: 3)),
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppType.caption,
                  fontWeight: FontWeight.w700,
                  color: filled ? Colors.white : AppColors.onTint(color, 0.25),
                ),
              ),
            ),
          ),
        ),
      );
}

class _WeekCell extends StatelessWidget {
  final Microcycle week;
  final double size;
  final bool current;
  final bool past;
  const _WeekCell({required this.week, required this.size, required this.current, required this.past});

  @override
  Widget build(BuildContext context) {
    final c = MacroStyle.micro(week.type);
    return Tooltip(
      message: '${'microPlanner.semana'.trParams({'a': '${week.number}'})} · ${week.type.label}\n${MacroStyle.range(week.startDate, week.endDate)}'
          '${(week.mesocycleName ?? '').isEmpty ? '' : '\n${week.mesocycleName}'}',
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: c.withValues(alpha: past ? 0.35 : 0.85),
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: current ? Border.all(color: AppColors.primaryStrong, width: 2.5) : null,
            boxShadow: current
                ? [BoxShadow(color: AppColors.primary.withValues(alpha: 0.35), blurRadius: 6, offset: const Offset(0, 2))]
                : null,
          ),
          child: week.hasPeakPerformance
              ? const Icon(Icons.emoji_events_rounded, size: 17, color: Colors.white)
              : Text('${week.number}',
                  style: const TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w800, color: Colors.white)),
        ),
        const SizedBox(height: AppSpace.s2),
        Text(MacroStyle.date(week.startDate).split(' ').first,
            style: TextStyle(
                fontSize: AppType.caption,
                color: current ? AppColors.primaryStrong : AppColors.textSecondary,
                fontWeight: current ? FontWeight.w800 : FontWeight.w500)),
      ]),
    );
  }
}

/// Mini tira con las semanas de un mesociclo (tipo de cada semana y la actual).
class MesoWeekStrip extends StatelessWidget {
  final Macrocycle macrocycle;
  final Mesocycle meso;
  const MesoWeekStrip({super.key, required this.macrocycle, required this.meso});

  @override
  Widget build(BuildContext context) {
    final today = _day(DateTime.now());
    final weeks = macrocycle.microcycles
        .where((w) => w.mesocycleName == meso.name || _contains(meso.startDate, meso.endDate, w.startDate))
        .toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));
    if (weeks.isEmpty) return const SizedBox.shrink();
    // Con poco espacio por semana va solo «S9»: el tipo se lee por el color
    // y en el tooltip, en vez de cortarse a «S9 · A…».
    return LayoutBuilder(builder: (context, c) {
    final short = (c.maxWidth - AppSpace.s4 * (weeks.length - 1)) / weeks.length < 92;
    return Row(children: [
      for (var i = 0; i < weeks.length; i++) ...[
        if (i > 0) const SizedBox(width: AppSpace.s4),
        Expanded(
          child: Tooltip(
            message: 'macrocycleOverview.semanaN'.trParams({'a': '${weeks[i].number}', 'b': '${weeks[i].type.label}', 'c': '${MacroStyle.range(weeks[i].startDate, weeks[i].endDate)}'}),
            child: Container(
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: MacroStyle.micro(weeks[i].type).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(
                  color: _contains(weeks[i].startDate, weeks[i].endDate, today)
                      ? AppColors.primaryStrong
                      : MacroStyle.micro(weeks[i].type).withValues(alpha: 0.4),
                  width: _contains(weeks[i].startDate, weeks[i].endDate, today) ? 2 : 1,
                ),
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (weeks[i].hasPeakPerformance) ...[
                  Icon(Icons.emoji_events_rounded, size: 12, color: MacroStyle.micro(weeks[i].type)),
                  const SizedBox(width: AppSpace.s2),
                ],
                Flexible(
                  child: Text(short ? 'S${weeks[i].number}' : 'S${weeks[i].number} · ${weeks[i].type.label}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: AppType.caption,
                          fontWeight: FontWeight.w700,
                          color: AppColors.onTint(MacroStyle.micro(weeks[i].type)))),
                ),
              ]),
            ),
          ),
        ),
      ],
    ]);
    });
  }
}
