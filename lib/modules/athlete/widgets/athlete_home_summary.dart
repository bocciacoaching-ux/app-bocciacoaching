import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../../core/i18n/i18n_dates.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../../core/reports/athlete_home.dart';
import '../../../core/reports/strength_analytics.dart';
import '../../../core/services/achievement_service.dart';
import '../../../core/services/stats_report_service.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/achievement.dart';
import '../../../data/providers/team_provider.dart';
import '../../../data/providers/wellness_provider.dart';
import '../../shared/views/strength_analytics_view.dart';
import '../../shared/widgets/stats_layout.dart';
import '../../wellness/wellness_navigation.dart';
import '../views/training_player_screen.dart';
import 'training_streak_card.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/feature_tour.dart';
import '../../../shared/widgets/home_tour.dart';

/// Inicio del atleta: "Hoy", nivel y racha, indicadores, su semana, su bienestar,
/// su progreso en las pruebas, su perfil de fuerza, próximas sesiones, logros y un
/// consejo calculado con sus datos.
class AthleteHomeSummarySection extends StatefulWidget {
  /// Lista de próximas sesiones (la arma la pantalla de inicio).
  final Widget upcoming;

  /// Recorrido de bienvenida: marcas de cada parte y desplazamiento.
  final HomeTour? tour;

  const AthleteHomeSummarySection({super.key, required this.upcoming, this.tour});

  @override
  State<AthleteHomeSummarySection> createState() => _AthleteHomeSummarySectionState();
}

class _AthleteHomeSummarySectionState extends State<AthleteHomeSummarySection> {
  AthleteHomeSummary? _summary;
  StrengthAnalytics? _strength;
  AchievementsSummary? _achievements;
  bool _loading = true;
  String? _teamId;

  WellnessProvider? _wellness;
  String? _wellnessSig;

  @override
  void initState() {
    super.initState();
    _wellness = context.read<WellnessProvider>();
    _wellnessSig = _sigOf(_wellness!);
    _wellness!.addListener(_onWellnessChanged);
    _load();
  }

  @override
  void dispose() {
    _wellness?.removeListener(_onWellnessChanged);
    super.dispose();
  }

  /// Registro de bienestar de hoy (id + respuestas): cambia al responder o corregir.
  static String? _sigOf(WellnessProvider p) {
    final a = p.today?.assessment;
    if (a == null) return null;
    return '${a.dailyWellnessId}|${a.averageScore}|${a.readinessLevel}|${a.updatedAt}';
  }

  /// Al responder o corregir el bienestar de hoy desde otra pantalla
  /// (p. ej. «Mi bienestar»), el inicio vuelve a cargar su resumen.
  void _onWellnessChanged() {
    final sig = _sigOf(_wellness!);
    if (sig == _wellnessSig) return;
    _wellnessSig = sig;
    if (mounted) _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final team = context.watch<TeamProvider>().selectedTeam?.teamId;
    if (team != null && team != _teamId) {
      _teamId = team;
      _loadStrength(team);
    }
  }

  Future<void> _load() async {
    final results = await Future.wait([
      AthleteHomeSummary.fetch(),
      AchievementService.instance.mine(),
    ]);
    if (!mounted) return;
    setState(() {
      _summary = results[0] as AthleteHomeSummary?;
      _achievements = (results[1] as AchievementResult<AchievementsSummary>).data;
      _loading = false;
    });
  }

  Future<void> _loadStrength(String teamId) async {
    final evals = await StatsReportService().fetchStrengthThrows(teamId);
    if (!mounted || evals == null || _teamId != teamId) return;
    setState(() => _strength = StrengthAnalytics(evals, const StrengthFilter(months: null)));
  }

  Future<void> _refresh() async {
    await _load();
    if (_teamId != null) await _loadStrength(_teamId!);
  }

  static String _n(double v, [int dec = 1]) => v.toStringAsFixed(dec).replaceAll('.', ',');


  @override
  Widget build(BuildContext context) {
    final s = _summary;
    if (_loading && s == null) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpace.s24),
        child: Center(child: CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2)),
      );
    }
    final strength = _strength;
    final hasStrength = strength != null && !strength.isEmpty;
    final tip = _tip(strength);
    final tour = widget.tour;
    final k = tour?.keys;
    Widget keyed(GlobalKey? key, Widget child) => key == null ? child : KeyedSubtree(key: key, child: child);

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // En tablet y escritorio la racha va dentro del encabezado, donde el
        // coach ve los días para la competencia; en móvil, como tarjeta aparte.
        LayoutBuilder(builder: (context, c) => c.maxWidth >= 600
            ? keyed(k?.session, _TodayCard(
                summary: s,
                onChanged: _refresh,
                trailing: keyed(k?.streak, const TrainingStreakCard(inHeader: true)),
              ))
            : StatsGrid([
                StatsCell(4, keyed(k?.session, _TodayCard(summary: s, onChanged: _refresh))),
                StatsCell(2, keyed(k?.streak, const TrainingStreakCard())),
              ])),
        const SizedBox(height: AppSpace.s12),
        // Los 4 indicadores en una sola fila desde tablet.
        if (s != null) keyed(k?.kpis, StatsKpiGrid(_kpis(s), columns: (w) => w >= 600 ? 4 : 2)),
        const SizedBox(height: AppSpace.s12),
        LayoutBuilder(builder: (context, c) {
          final hasProgress = s != null && s.tests.any((t) => t.points.isNotEmpty);
          final Widget? week = s == null ? null : StatsCard(
              key: k?.week,
              title: 'ih.miSemana'.tr,
              subtitle: 'ih.miSemanaSub'.tr,
              child: _Week(summary: s),
            );
          final Widget? progress = !hasProgress ? null : StatsCard(
              key: k?.progress,
              title: 'ih.miProgreso'.tr,
              subtitle: 'ih.miProgresoSub'.tr,
              child: StatsDateLines(
                height: 200,
                series: [
                  for (final t in s.tests)
                    if (t.points.isNotEmpty) StatsDateSeries(_testLabel(t), _testColor(t.key), t.points),
                ],
              ),
            );
          final Widget? strengthCard = !hasStrength ? null : StatsCard(
              title: 'ih.miPerfilFuerza'.tr,
              subtitle: (strength.evals.length == 1 ? 'ih.perfilFuerzaSub1' : 'ih.perfilFuerzaSubN')
                  .trParams({'n': '${strength.evals.length}'}),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StrengthDistanceBars(strength.byDistance),
                  if (_reachText(strength) != null) ...[
                    const SizedBox(height: AppSpace.s8),
                    _Rich(_reachText(strength)!),
                  ],
                ],
              ),
            );
          final Widget? achievements = _achievements != null && _achievements!.items.isNotEmpty
              ? StatsCard(key: k?.achievements, title: 'menu.misLogros'.tr, child: _Achievements(_achievements!))
              : null;
          final Widget? tipCard = tip == null ? null : Container(
              padding: const EdgeInsets.all(AppSpace.s16),
              decoration: BoxDecoration(
                color: AppColors.primaryContainer,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(Symbols.lightbulb_outline_rounded, color: AppColors.warning, size: 18),
                    SizedBox(width: AppSpace.s6),
                    Text('ih.consejo'.tr, style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body)),
                  ]),
                  const SizedBox(height: AppSpace.s8),
                  _Rich(tip),
                ],
              ),
            );
          // Móvil: una columna en el orden de siempre.
          if (c.maxWidth < 680) {
            return StatsGrid([
              for (final w in [week, progress, strengthCard, widget.upcoming, achievements, tipCard])
                if (w != null) StatsCell(6, w),
            ]);
          }
          // Tablet y escritorio: filas de dos tarjetas parecidas, con la misma
          // altura; si falta la pareja, la tarjeta ocupa todo el ancho.
          final pairs = [
            [week, widget.upcoming],
            [progress, strengthCard],
            [achievements, tipCard],
          ];
          return StatsGrid(equalHeight: true, [
            for (final pair in pairs)
              for (final w in pair.whereType<Widget>())
                StatsCell(pair.whereType<Widget>().length == 2 ? 3 : 6, w),
          ]);
        }),
      ],
    );
    if (tour == null) return content;
    // La primera vez que hay resumen, el recorrido de bienvenida.
    return FeatureTourAutoStart(id: tour.id, ready: tour.ready && s != null, steps: tour.steps, scroll: tour.scroll, child: content);
  }

  /// Nombre de la prueba en el idioma de la app (el servidor lo manda en español).
  static String _testLabel(HomeTest t) => switch (t.key) {
        'fuerza' => 'tablero.fuerza'.tr,
        'direccion' => 'tablero.direccion'.tr,
        'saremas' => 'SAREMAS+',
        _ => t.label,
      };

  static Color _testColor(String key) => switch (key) {
        'fuerza' => AppColors.primary,
        'direccion' => AppColors.chart2,
        _ => AppColors.chart3,
      };

  List<StatsKpi> _kpis(AthleteHomeSummary s) {
    StatsKpi test(String key, String label) {
      final t = s.test(key);
      final d = t?.delta;
      return StatsKpi(
        label,
        t?.last == null ? '–' : '${_n(t!.last!)} %',
        note: d == null
            ? (t?.lastDate == null ? 'ih.sinEvaluaciones'.tr : 'ih.unaEvaluacion'.tr)
            : 'ih.vsAnterior'.trParams({'cambio': '${d >= 0 ? '▲' : '▼'} ${_n(d.abs())}'}),
        tone: d == null ? 0 : (d > 0.05 ? 1 : (d < -0.05 ? -1 : 0)),
      );
    }

    final c = s.monthCompliance;
    return [
      StatsKpi(
        'tablero.sesionesDelMes'.tr,
        s.monthDue == 0 ? '–' : 'ih.nDeM'.trParams({'n': '${s.monthDone}', 'm': '${s.monthDue}'}),
        note: c == null ? 'ih.sinVencidas'.tr : 'ih.cumplimientoPct'.trParams({'pct': _n(c, 0)}),
        tone: c == null ? 0 : (c >= 80 ? 1 : (c < 60 ? -1 : 0)),
      ),
      test('fuerza', 'tablero.fuerza'.tr),
      test('direccion', 'tablero.direccion'.tr),
      test('saremas', 'SAREMAS+'),
    ];
  }

  /// Frase del alcance efectivo de fuerza.
  String? _reachText(StrengthAnalytics a) {
    final r = a.reach;
    if (r == null) return 'ih.alcanceSin'.tr;
    if (r.dropFrom == null) return 'ih.alcanceTodas'.tr;
    return (r.dropFrom! <= 7 ? 'ih.alcanceMediasLargas' : 'ih.alcanceLargas').trParams({
      'hasta': StrengthAnalytics.meters(r.upTo),
      'desde': StrengthAnalytics.meters(r.dropFrom!),
      'pct': StrengthAnalytics.pct(r.dropAccuracy, decimals: 0),
    });
  }

  /// Consejo calculado con sus datos de fuerza (fatiga, desviación) o su bienestar.
  String? _tip(StrengthAnalytics? a) {
    if (a != null && !a.isEmpty) {
      final tired = a.evals.where((e) {
        final x = a.thirdTally(0, [e]).avgScore, y = a.thirdTally(2, [e]).avgScore;
        return x != null && y != null && y < x;
      }).length;
      if (a.evals.length >= 2 && tired * 2 > a.evals.length) {
        return 'ih.tipFatiga'.tr;
      }
      final dev = a.deviation;
      final right = dev.entries.where((e) => e.key > 0).fold(0, (s, e) => s + e.value);
      final left = dev.entries.where((e) => e.key < 0).fold(0, (s, e) => s + e.value);
      if (right + left >= 5 && (right * 10 >= (right + left) * 7 || left * 10 >= (right + left) * 7)) {
        return (right >= left ? 'ih.tipDerecha' : 'ih.tipIzquierda').tr;
      }
    }
    final w = _summary?.wellnessAverage;
    if (w != null && w < 3) {
      return 'ih.tipBienestar'.trParams({'valor': _n(w)});
    }
    return null;
  }
}

// ═══════════════════════════════════════════════════════════════════
// Hoy
// ═══════════════════════════════════════════════════════════════════

class _TodayCard extends StatelessWidget {
  final AthleteHomeSummary? summary;
  final Future<void> Function() onChanged;

  /// Recuadro a la derecha del encabezado (la racha, en escritorio).
  final Widget? trailing;
  const _TodayCard({required this.summary, required this.onChanged, this.trailing});


  @override
  Widget build(BuildContext context) {
    final now = summary?.today ?? DateTime.now();
    final sessions = summary?.todaySessions ?? const <HomeSession>[];
    final session = sessions.where((x) => !x.isDone).firstOrNull ?? sessions.firstOrNull;
    final wellness = summary?.wellnessToday;
    final event = summary?.nextEvent;

    Widget pill(String text) => Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s6),
          decoration: BoxDecoration(color: AppColors.onColorOverlay, borderRadius: BorderRadius.circular(AppRadius.md)),
          child: Text(text, style: const TextStyle(color: Colors.white, fontSize: AppType.label)),
        );

    return Container(
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        gradient: LinearGradient(
          colors: [AppColors.primaryFill, Color(0xFF2F5D78)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: trailing == null
          ? _info(context, now, sessions, session, wellness, event, pill)
          : Row(children: [
              Expanded(child: _info(context, now, sessions, session, wellness, event, pill)),
              const SizedBox(width: AppSpace.s16),
              trailing!,
            ]),
    );
  }

  Widget _info(BuildContext context, DateTime now, List<HomeSession> sessions, HomeSession? session,
      HomeWellness? wellness, HomeEvent? event, Widget Function(String) pill) {
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${'tablero.hoy'.tr} · ${diaYFechaLarga(now)}',
              style: const TextStyle(color: AppColors.onColorMuted, fontSize: AppType.bodySm)),
          const SizedBox(height: AppSpace.s6),
          if (session == null) ...[
            Text('ih.sinSesionHoy'.tr,
                style: TextStyle(color: Colors.white, fontSize: AppType.titleSm, fontWeight: FontWeight.bold)),
            const SizedBox(height: AppSpace.s2),
            Text('ih.descansa'.tr, style: TextStyle(color: AppColors.onColorMuted, fontSize: AppType.bodySm)),
          ] else ...[
            Text(
              '${session.isDone ? 'ih.sesionCompletada'.tr : 'ih.sesionHoy'.tr} · ${session.duration} min'
              '${session.scheduledTime == null ? '' : ' · ${session.scheduledTime}'}',
              style: const TextStyle(color: Colors.white, fontSize: AppType.titleSm, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: AppSpace.s2),
            Text(
              [
                'ih.microciclo'.trParams({'n': '${session.microcycleNumber}'}),
                if ((session.microcycleType ?? '').isNotEmpty) session.microcycleType!,
                if (session.parts > 0) (session.parts == 1 ? 'ih.parte1' : 'ih.partesN').trParams({'n': '${session.parts}'}),
                if (session.throws > 0) 'ih.lanzamientosN'.trParams({'n': '${session.throws}'}),
              ].join(' · '),
              style: const TextStyle(color: AppColors.onColorMuted, fontSize: AppType.bodySm),
            ),
            if (!session.isDone) ...[
              const SizedBox(height: AppSpace.s8),
              AppButton.inverse(
                onPressed: () async {
                  await Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => TrainingPlayerScreen(sessionId: session.id)));
                  await onChanged();
                },
                icon: const Icon(Symbols.play_arrow_rounded),
                child: Text(session.isInProgress ? 'ih.continuarSesion'.tr : 'ih.iniciarSesion'.tr),
              ),
            ],
            if (sessions.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.s6),
                child: Text('ih.nSesionesHoy'.trParams({'n': '${sessions.length}'}),
                    style: const TextStyle(color: AppColors.onColorMuted, fontSize: AppType.label)),
              ),
          ],
          if (wellness == null) ...[
            const SizedBox(height: AppSpace.s8),
            AppButton.secondary(onPressed: () async {
                await Navigator.of(context).pushNamed(
                  AppRoutes.wellnessQuestionnaire,
                  arguments: const WellnessQuestionnaireArgs.self(),
                );
                await onChanged();
              }, icon: const Icon(Symbols.favorite_rounded, size: 18), color: Colors.white, child: Text('ih.responderBienestar'.tr)),
          ],
          if (wellness != null || event != null) ...[
            const SizedBox(height: AppSpace.s12),
            Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s6, children: [
              if (wellness != null)
                pill('ih.bienestarHoy'.trParams({
                  'nivel': switch (wellness.level) {
                    'Green' => 'ih.optimo'.tr,
                    'Yellow' => 'ih.precaucion'.tr,
                    'Red' => 'ih.riesgo'.tr,
                    _ => 'ih.registrado'.tr,
                  },
                  'valor': wellness.score.toStringAsFixed(1).replaceAll('.', ','),
                })),
              if (event != null)
                pill(event.daysLeft == 0
                    ? 'ih.eventoHoy'.trParams({'evento': event.name})
                    : (event.daysLeft == 1 ? 'ih.eventoEn1' : 'ih.eventoEnN')
                        .trParams({'evento': event.name, 'n': '${event.daysLeft}'})),
            ]),
          ],
        ],
      );
  }
}

// ═══════════════════════════════════════════════════════════════════
// Semana
// ═══════════════════════════════════════════════════════════════════

class _Week extends StatelessWidget {
  final AthleteHomeSummary summary;
  const _Week({required this.summary});


  @override
  Widget build(BuildContext context) {
    final today = summary.today;
    final s = summary;
    final parts = <String>[
      if (s.weekLoad != null) 'ih.cargaSemana'.trParams({'n': '${s.weekLoad!.round()}'}),
      if (s.weekRpe != null)
        'ih.rpePromedio'.trParams({'valor': s.weekRpe!.toStringAsFixed(1).replaceAll('.', ',')}) +
            (s.weekPlannedRpe == null
                ? ''
                : ' ${'ih.rpePlanificado'.trParams({'valor': s.weekPlannedRpe!.toStringAsFixed(1).replaceAll('.', ',')})}'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (final (i, d) in s.week.indexed) ...[
              if (i > 0) const SizedBox(width: AppSpace.s6),
              Expanded(child: _day(d, i, today != null && d.date == today)),
            ],
          ],
        ),
        if (parts.isNotEmpty) ...[
          const SizedBox(height: AppSpace.s12),
          Text(parts.join(' · '), style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
        ],
      ],
    );
  }

  Widget _day(HomeDay d, int i, bool isToday) {
    final (bg, fg, mark) = switch (d.status) {
      'done' => (AppColors.successContainer, AppColors.success, '✓'),
      'missed' => (AppColors.errorContainer, AppColors.error, '✗'),
      'partial' => (AppColors.warningContainer, AppColors.warning, '½'),
      'pending' => (AppColors.primaryContainer, AppColors.onPrimaryContainer, isToday ? 'tablero.hoy'.tr : '•'),
      _ => (AppColors.surfaceVariant, AppColors.textSecondary, isToday ? 'tablero.hoy'.tr : '–'),
    };
    return Tooltip(
      message: switch (d.status) {
        'done' => 'ih.diaHecha'.tr,
        'missed' => 'ih.diaPerdida'.tr,
        'partial' => 'ih.diaParcial'.trParams({'n': '${d.done}', 'm': '${d.sessions}'}),
        'pending' => 'ih.diaPendiente'.tr,
        _ => 'ih.diaDescanso'.tr,
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: isToday ? Border.all(color: AppColors.primary, width: 2) : null,
        ),
        child: Column(children: [
          Text(diaTres(i + 1), style: TextStyle(fontSize: AppType.caption, color: fg)),
          Text('${d.date.day}', style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.bold, color: fg)),
          Text(mark, style: TextStyle(fontSize: AppType.caption, color: fg)),
        ]),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// Logros y textos
// ═══════════════════════════════════════════════════════════════════

class _Achievements extends StatelessWidget {
  final AchievementsSummary data;
  const _Achievements(this.data);

  @override
  Widget build(BuildContext context) {
    final last = [...data.items]..sort((a, b) => b.eventDate.compareTo(a.eventDate));
    Widget medal(String label, int n, Color color) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Column(children: [
              Icon(Symbols.emoji_events_rounded, color: color),
              Text('$n', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.bodyLg)),
              Text(label, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
            ]),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          medal('ih.oro'.tr, data.gold, Medal.oro.color),
          const SizedBox(width: AppSpace.s8),
          medal('ih.plata'.tr, data.silver, Medal.plata.color),
          const SizedBox(width: AppSpace.s8),
          medal('ih.bronce'.tr, data.bronze, Medal.bronce.color),
        ]),
        const SizedBox(height: AppSpace.s8),
        for (final a in last.take(2))
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s4),
            child: Text('${a.tournament} · ${a.resultLabel}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: AppType.label)),
          ),
      ],
    );
  }
}

/// Texto con **negritas**.
class _Rich extends StatelessWidget {
  final String text;
  const _Rich(this.text);

  @override
  Widget build(BuildContext context) {
    final parts = text.split('**');
    return Text.rich(
      TextSpan(children: [
        for (var i = 0; i < parts.length; i++)
          if (parts[i].isNotEmpty)
            TextSpan(text: parts[i], style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w700) : null),
      ]),
      style: TextStyle(fontSize: AppType.bodySm, height: 1.4, color: AppColors.textPrimary),
    );
  }
}
