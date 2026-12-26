import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/macrocycle.dart';
import '../../../data/models/macrocycle_event.dart';
import '../../../data/models/mesocycle.dart';
import '../../../data/models/microcycle.dart';
import '../../../shared/widgets/app_notice.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../core/i18n/i18n_dates.dart';

/// Colores, íconos, formatos y piezas visuales compartidas por las
/// pantallas de macrociclo (lista, creación y detalle) y el Excel, para
/// que todo use la misma paleta de la marca.
abstract final class MacroStyle {
  // ── Colores por tipo ───────────────────────────────────────────────

  static Color period(PeriodType type) => switch (type) {
        PeriodType.preparatorioGeneral => AppColors.primary,
        PeriodType.preparatorioEspecial => AppColors.chart2,
        PeriodType.competitivo => AppColors.planCompetition,
        PeriodType.transicion => AppColors.actionSecondaryActive,
        PeriodType.etapa => AppColors.primary,
      };

  static Color micro(MicrocycleType type) => switch (type) {
        MicrocycleType.ordinario => AppColors.primary,
        MicrocycleType.choque => AppColors.chart4,
        MicrocycleType.activacion => AppColors.chart5,
        MicrocycleType.estabilizacion => AppColors.chart3,
        MicrocycleType.intensidad => AppColors.warning,
        MicrocycleType.competitivo => AppColors.error,
        MicrocycleType.recuperacion => AppColors.success,
        MicrocycleType.transitorio => AppColors.actionSecondaryActive,
        MicrocycleType.evaluacion => AppColors.chart6,
        MicrocycleType.descarga => AppColors.chart2,
      };

  static Color meso(MesocycleType type) => switch (type) {
        MesocycleType.introductorio => AppColors.chart6,
        MesocycleType.desarrollador => AppColors.primary,
        MesocycleType.estabilizador => AppColors.chart3,
        MesocycleType.competitivo => AppColors.planCompetition,
        MesocycleType.recuperacion => AppColors.planRecovery,
        MesocycleType.precompetitivo => AppColors.chart2,
        MesocycleType.acumulacion => AppColors.primary,
        MesocycleType.transformacion => AppColors.chart4,
        MesocycleType.realizacion => AppColors.planCompetition,
      };

  /// `true` para los mesociclos-bloque del modelo ATR.
  static bool isBlock(MesocycleType t) =>
      t == MesocycleType.acumulacion ||
      t == MesocycleType.transformacion ||
      t == MesocycleType.realizacion;

  /// Abreviatura del bloque ATR (A / T / R) o null si no es un bloque.
  static String? blockLetter(MesocycleType t) => switch (t) {
        MesocycleType.acumulacion => 'A',
        MesocycleType.transformacion => 'T',
        MesocycleType.realizacion => 'R',
        _ => null,
      };

  static Color event(EventType type) => switch (type) {
        EventType.competencia => AppColors.planCompetition,
        EventType.concentracion => AppColors.chart3,
        EventType.campus => AppColors.chart4,
        EventType.evaluacion => AppColors.chart6,
        EventType.descanso => AppColors.planRecovery,
        EventType.controlTecnico => AppColors.primary,
        EventType.intercambio => AppColors.chart2,
        EventType.otro => AppColors.iconMuted,
      };

  /// Color del alcance del evento.
  static Color level(EventLevel level) => switch (level) {
        EventLevel.local => AppColors.chart1,
        EventLevel.regional => AppColors.chart2,
        EventLevel.nacional => AppColors.chart5,
        EventLevel.internacional => AppColors.chart4,
      };

  static IconData levelIcon(EventLevel level) => switch (level) {
        EventLevel.local => Symbols.location_city_rounded,
        EventLevel.regional => Symbols.map_rounded,
        EventLevel.nacional => Symbols.flag_rounded,
        EventLevel.internacional => Symbols.public_rounded,
      };

  static IconData eventIcon(EventType type) => switch (type) {
        EventType.competencia => Symbols.emoji_events_rounded,
        EventType.concentracion => Symbols.groups_rounded,
        EventType.campus => Symbols.school_rounded,
        EventType.evaluacion => Symbols.assignment_rounded,
        EventType.descanso => Symbols.self_improvement_rounded,
        EventType.controlTecnico => Symbols.track_changes_rounded,
        EventType.intercambio => Symbols.swap_horiz_rounded,
        EventType.otro => Symbols.event_note_rounded,
      };

  /// Colores de las categorías de entrenamiento (tabla de distribución).
  static List<(String, Color)> get distribution => <(String, Color)>[
    ('macrocycleStyle.fisicaGeneral'.tr, AppColors.chart6),
    ('macrocycleStyle.fisicaEspecifica'.tr, AppColors.chart3),
    ('macrocycleStyle.tecnica'.tr, AppColors.success),
    ('macrocycleStyle.tactica'.tr, AppColors.chart5),
    ('macrocycleStyle.teorica'.tr, AppColors.chart4),
    ('macrocycleStyle.psicologica'.tr, AppColors.chart2),
  ];

  /// Componentes que se planifican en minutos: física general, teórica y
  /// psicológica (índices de [distribution]). Los demás van en lanzamientos.
  static final minuteComponents = {0, 4, 5};

  static bool isMinuteComponent(int i) => minuteComponents.contains(i);

  /// Volumen de un componente en una sesión de [sessionMinutes]: minutos para
  /// física general, teórica y psicológica; lanzamientos para el resto, según
  /// lo que tarda el atleta en cada bola. Null si faltan datos.
  static String? componentVolume(int i, double share, {int? sessionMinutes, double? secondsPerBall}) {
    if (sessionMinutes == null || sessionMinutes <= 0 || share <= 0) return null;
    final minutes = share * sessionMinutes;
    if (isMinuteComponent(i)) return '${minutes.round()} min';
    if (secondsPerBall == null || secondsPerBall <= 0) return '${minutes.round()} min';
    return 'sty.lanz'.trParams({'a': '${(minutes * 60 / secondsPerBall).round()}'});
  }

  static List<double> distributionValues(TrainingDistribution d) => [
        d.fisicaGeneral,
        d.fisicaEspecial,
        d.tecnica,
        d.tactica,
        d.teorica,
        d.psicologica,
      ];

  // ── Fechas ─────────────────────────────────────────────────────────


  /// "3 feb"
  static String date(DateTime d) => fechaCorta(d, year: false);

  /// "3 feb 2026"
  static String dateYear(DateTime d) => fechaCorta(d);

  /// "3 de febrero de 2026"
  static String dateLong(DateTime d) => fechaLargaConAnio(d);

  static String range(DateTime a, DateTime b) =>
      a.year == b.year ? '${date(a)} – ${dateYear(b)}' : '${dateYear(a)} – ${dateYear(b)}';

  // ── Estado del macrociclo ──────────────────────────────────────────

  static MacroStatus status(Macrocycle m, [DateTime? now]) {
    final today = _day(now ?? DateTime.now());
    if (today.isBefore(_day(m.startDate))) return MacroStatus.upcoming;
    if (today.isAfter(_day(m.endDate))) return MacroStatus.finished;
    return MacroStatus.active;
  }

  /// Semana actual (1..n) o `null` si el macrociclo no está en curso.
  static int? currentWeek(Macrocycle m, [DateTime? now]) {
    final today = _day(now ?? DateTime.now());
    for (final micro in m.microcycles) {
      if (!today.isBefore(_day(micro.startDate)) &&
          !today.isAfter(_day(micro.endDate))) {
        return micro.number;
      }
    }
    if (status(m, now) != MacroStatus.active) return null;
    return (today.difference(_day(m.startDate)).inDays ~/ 7) + 1;
  }

  /// Avance del macrociclo de 0 a 1 según la fecha de hoy.
  static double progress(Macrocycle m, [DateTime? now]) {
    final total = _day(m.endDate).difference(_day(m.startDate)).inDays;
    if (total <= 0) return 0;
    final done = _day(now ?? DateTime.now()).difference(_day(m.startDate)).inDays;
    return (done / total).clamp(0.0, 1.0);
  }

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  static List<BoxShadow> get cardShadow => AppShadow.sm;
}

enum MacroStatus {
  upcoming(Symbols.schedule_rounded),
  active(Symbols.play_circle_rounded),
  finished(Symbols.check_circle_rounded);

  final IconData icon;
  const MacroStatus(this.icon);

  String get label => switch (this) {
        MacroStatus.upcoming => 'sty.proximo'.tr,
        MacroStatus.active => 'ic.enCurso'.tr,
        MacroStatus.finished => 'sty.finalizado'.tr,
      };

  Color get color => switch (this) {
        MacroStatus.upcoming => AppColors.chart6,
        MacroStatus.active => AppColors.inProgress,
        MacroStatus.finished => AppColors.iconMuted,
      };
}

// ═══════════════════════════════════════════════════════════════════
// Widgets compartidos
// ═══════════════════════════════════════════════════════════════════

/// Encabezado con el degradado de la marca (igual que Evaluaciones).
class MacroHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> chips;
  final IconData icon;
  final Widget? bottom;

  /// Versión baja (sin subtítulo ni ícono grande), p. ej. con un detalle
  /// abierto al lado.
  final bool compact;

  const MacroHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.chips = const [],
    this.icon = Symbols.calendar_month_rounded,
    this.bottom,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(compact ? AppSpace.s16 : AppSpace.s20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.headerGradientTop, AppColors.headerGradientBottom],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        boxShadow: AppShadow.glow(AppColors.headerGradientTop),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: AppColors.white,
                        fontSize: compact ? AppType.titleSm : AppType.title,
                        fontWeight: FontWeight.bold,
                        height: 1.2,
                      ),
                    ),
                    if (subtitle != null && !compact) ...[
                      const SizedBox(height: AppSpace.s4),
                      Text(
                        subtitle!,
                        style: TextStyle(
                            color: AppColors.onColorMuted, fontSize: AppType.bodySm, height: 1.3),
                      ),
                    ],
                  ],
                ),
              ),
              if (!compact) ...[
              const SizedBox(width: AppSpace.s12),
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.onColorOverlay,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: Icon(icon, color: AppColors.white, size: 28),
              ),
              ],
            ],
          ),
          if (chips.isNotEmpty) ...[
            const SizedBox(height: AppSpace.s12),
            Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: chips),
          ],
          if (bottom != null) ...[
            const SizedBox(height: AppSpace.s12),
            bottom!,
          ],
        ],
      ),
    );
  }
}

/// Chip translúcido para el encabezado de marca.
class MacroHeaderChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool highlight;

  const MacroHeaderChip({
    super.key,
    required this.icon,
    required this.label,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = highlight ? AppColors.headerGradientTop : AppColors.white;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s6),
      decoration: BoxDecoration(
        color: highlight
            ? AppColors.secondary
            : AppColors.onColorOverlay,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: fg),
          const SizedBox(width: AppSpace.s6),
          Text(label,
              style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600, color: fg)),
        ],
      ),
    );
  }
}

/// Título de sección con ícono.
class MacroSectionTitle extends StatelessWidget {
  final String title;
  final IconData icon;
  final String? subtitle;
  final Widget? trailing;

  /// Al inicio de una pestaña: sin título ni ícono (ya los dice la pestaña),
  /// solo la línea de ayuda y la acción.
  final bool asTabIntro;

  const MacroSectionTitle({
    super.key,
    required this.title,
    required this.icon,
    this.subtitle,
    this.trailing,
    this.asTabIntro = false,
  });

  @override
  Widget build(BuildContext context) {
    if (asTabIntro) {
      if (subtitle == null && trailing == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(left: AppSpace.s2, bottom: AppSpace.s12),
        child: Row(children: [
          Expanded(
            child: Text(subtitle ?? '',
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, height: 1.35)),
          ),
          if (trailing != null) ...[const SizedBox(width: AppSpace.s8), trailing!],
        ]),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(left: AppSpace.s2, bottom: AppSpace.s8),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.primary10,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(icon, size: 18, color: AppColors.primary),
          ),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: AppType.bodyLg,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textStrong,
                  ),
                ),
                if (subtitle != null)
                  Text(subtitle!,
                      style: TextStyle(
                          fontSize: AppType.label, color: AppColors.textSecondary)),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Tarjeta blanca con borde suave (estilo de las tarjetas de la app).
class MacroCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? accent;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry margin;

  /// Abierta en el panel de detalle (lista + detalle): borde de marca.
  final bool selected;

  const MacroCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.s16),
    this.accent,
    this.onTap,
    this.margin = EdgeInsets.zero,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      // El fondo va en la decoración y no en el Material: la sombra se pinta
      // debajo de la decoración y, sin fondo propio, teñía la tarjeta de gris.
      child: Container(
        decoration: BoxDecoration(
          color: selected ? Color.alphaBlend(AppColors.primary10, AppColors.surface) : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          boxShadow: MacroStyle.cardShadow,
        ),
        child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: selected ? AppColors.primary : AppColors.border, width: selected ? 1.6 : 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (accent != null) Container(height: 4, color: accent),
                Padding(padding: padding, child: child),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}

/// Etiqueta de color (tipo, estado...).
class MacroTag extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const MacroTag({super.key, required this.label, required this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    // El texto se oscurece (claro) o aclara (oscuro) para leerse sobre su fondo.
    final fg = AppColors.onTint(color, 0.15);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: AppSpace.s4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: AppType.caption,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// Barra horizontal con las etapas del macrociclo (o sus bloques/mesociclos en el
/// modelo ATR, que no tiene etapas) y, si está en curso, una marca en la fecha de hoy.
class MacroPeriodBar extends StatelessWidget {
  final Macrocycle macrocycle;
  final double height;
  final bool showLabels;

  const MacroPeriodBar({
    super.key,
    required this.macrocycle,
    this.height = 10,
    this.showLabels = false,
  });

  @override
  Widget build(BuildContext context) {
    final periods = macrocycle.isBlockModel
        ? ([...macrocycle.mesocycles]..sort((a, b) => a.startDate.compareTo(b.startDate)))
            .map((x) => (name: x.name, startDate: x.startDate, endDate: x.endDate, weeks: x.weeks, color: MacroStyle.meso(x.type)))
            .toList()
        : macrocycle.periods
            .map((p) => (name: p.name, startDate: p.startDate, endDate: p.endDate, weeks: p.weeks, color: MacroStyle.period(p.type)))
            .toList();
    final totalDays = macrocycle.endDate.difference(macrocycle.startDate).inDays + 1;
    if (periods.isEmpty || totalDays <= 0) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: Container(height: height, color: AppColors.surfaceVariant),
      );
    }
    final status = MacroStyle.status(macrocycle);
    final progress = MacroStyle.progress(macrocycle);

    return LayoutBuilder(builder: (context, c) {
      return Stack(
        clipBehavior: Clip.none,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(height > 14 ? 8 : height),
            child: SizedBox(
              height: height,
              child: Row(
                children: [
                  for (var i = 0; i < periods.length; i++)
                    Expanded(
                      flex: ((periods[i].endDate.difference(periods[i].startDate).inDays + 1) /
                                  totalDays *
                                  1000)
                              .round()
                              .clamp(1, 1000),
                      child: Tooltip(
                        message:
                            'macrocycleStyle.nSem'.trParams({'a': '${periods[i].name}', 'b': '${MacroStyle.range(periods[i].startDate, periods[i].endDate)}', 'c': '${periods[i].weeks}'}),
                        child: Container(
                          margin: EdgeInsets.only(left: i == 0 ? 0 : AppSpace.s2),
                          color: periods[i].color,
                          alignment: Alignment.center,
                          child: showLabels
                              ? Text(
                                  periods[i].name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.white,
                                    fontSize: AppType.caption,
                                    fontWeight: FontWeight.bold,
                                  ),
                                )
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (status == MacroStatus.active)
            Positioned(
              left: (c.maxWidth * progress - 1.5).clamp(0.0, c.maxWidth - 3),
              top: -3,
              bottom: -3,
              child: Container(
                width: 3,
                decoration: BoxDecoration(
                  color: AppColors.textStrong,
                  borderRadius: BorderRadius.circular(AppRadius.xs),
                  border: Border.all(color: AppColors.white, width: 0.5),
                ),
              ),
            ),
        ],
      );
    });
  }
}

/// Leyenda de colores de las etapas.
class MacroPeriodLegend extends StatelessWidget {
  final List<MacrocyclePeriod> periods;
  const MacroPeriodLegend({super.key, required this.periods});

  @override
  Widget build(BuildContext context) {
    final types = <PeriodType>[];
    for (final p in periods) {
      if (!types.contains(p.type)) types.add(p.type);
    }
    return Wrap(
      spacing: AppSpace.s12,
      runSpacing: AppSpace.s6,
      children: [
        for (final t in types)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: MacroStyle.period(t),
                  borderRadius: BorderRadius.circular(AppRadius.xs),
                ),
              ),
              const SizedBox(width: AppSpace.s4),
              Text(t.label,
                  style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
            ],
          ),
      ],
    );
  }
}

/// Muestra un mensaje breve con el estilo de la app.
void showMacroSnack(BuildContext context, String message, {bool error = false, bool success = false}) =>
    AppNotice.show(
      context,
      message,
      type: error
          ? NoticeType.error
          : success
              ? NoticeType.success
              : NoticeType.info,
    );


/// Etiqueta del alcance del evento (local, regional, nacional, internacional).
class EventLevelTag extends StatelessWidget {
  final EventLevel? level;
  const EventLevelTag(this.level, {super.key});

  @override
  Widget build(BuildContext context) {
    final l = level;
    if (l == null) return const SizedBox.shrink();
    return MacroTag(label: l.label, color: MacroStyle.level(l), icon: MacroStyle.levelIcon(l));
  }
}

/// Selector del alcance del evento.
class EventLevelPicker extends StatelessWidget {
  final EventLevel? value;
  final ValueChanged<EventLevel?> onChanged;
  const EventLevelPicker({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('tmx.alcance'.tr, style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
      const SizedBox(height: AppSpace.s6),
      Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
        for (final l in EventLevel.values)
          ChoiceChip(
            avatar: Icon(MacroStyle.levelIcon(l), size: 16, color: value == l ? AppColors.white : MacroStyle.level(l)),
            label: Text(l.label),
            selected: value == l,
            showCheckmark: false,
            selectedColor: MacroStyle.level(l),
            backgroundColor: MacroStyle.level(l).withValues(alpha: 0.08),
            side: BorderSide(color: MacroStyle.level(l).withValues(alpha: 0.4)),
            labelStyle: TextStyle(
              fontSize: AppType.label,
              fontWeight: FontWeight.w600,
              color: value == l ? AppColors.white : MacroStyle.level(l),
            ),
            onSelected: (sel) => onChanged(sel ? l : null),
          ),
      ]),
    ]);
  }
}


/// Estado del macrociclo (En curso, Próximo, Finalizado): el mismo chip en la
/// lista y en el detalle.
class MacroStatusTag extends StatelessWidget {
  final MacroStatus status;
  const MacroStatusTag(this.status, {super.key});

  @override
  Widget build(BuildContext context) =>
      MacroTag(icon: status.icon, label: status.label, color: status.color);
}
