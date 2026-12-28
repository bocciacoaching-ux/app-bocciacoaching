import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../../core/i18n/i18n_dates.dart';
import '../../../core/reports/report_file_saver.dart';
import '../../../core/reports/stats_pdf_builder.dart';
import '../../../core/services/my_evaluations_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../data/models/evaluation_hands.dart';
import '../../../data/models/my_evaluations.dart';
import '../../../data/providers/session_provider.dart';
import '../../../data/providers/team_provider.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/evaluation_hand_widgets.dart';
import '../../../shared/widgets/profile_menu_button.dart';
import '../../coach/widgets/macrocycle_style.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/feature_tour.dart';

/// "Mis evaluaciones" del atleta: solo lectura.
///
/// Las evaluaciones las crea y registra el entrenador; aquí el atleta ve sus
/// resultados, la evolución de su rendimiento en gráficas y puede exportar
/// todo a PDF con el membrete de la marca.
class AthleteEvaluationsScreen extends StatefulWidget {
  /// Sin Scaffold propio (para embeberla en otra pantalla).
  final bool embedded;
  const AthleteEvaluationsScreen({super.key, this.embedded = false});

  @override
  State<AthleteEvaluationsScreen> createState() => _AthleteEvaluationsScreenState();
}

class _AthleteEvaluationsScreenState extends State<AthleteEvaluationsScreen> {
  MyEvaluations? _data;
  String? _error;
  bool _loading = true;
  bool _exporting = false;

  /// Tipo filtrado (null = todas).
  MyEvalKind? _filter;

  static Color colorOf(MyEvalKind kind) => switch (kind) {
        MyEvalKind.fuerza => AppColors.distanceShort,
        MyEvalKind.direccion => AppColors.distanceMedium,
        MyEvalKind.saremas => AppColors.distanceLong,
      };

  static IconData iconOf(MyEvalKind kind) => switch (kind) {
        MyEvalKind.fuerza => Symbols.fitness_center_rounded,
        MyEvalKind.direccion => Symbols.explore_rounded,
        MyEvalKind.saremas => Symbols.track_changes_rounded,
      };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await MyEvaluationsService.instance.fetch();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _data = result.data ?? _data;
      _error = result.ok ? null : result.error;
    });
  }

  // ══════════════════════════════════════════════════════════════════
  // EXPORTAR PDF
  // ══════════════════════════════════════════════════════════════════

  Future<void> _exportPdf() async {
    final data = _data;
    if (_exporting) return;
    if (data == null || data.isEmpty) {
      showMacroSnack(context, 'ae.sinExportar'.tr);
      return;
    }
    setState(() => _exporting = true);
    try {
      final session = context.read<SessionProvider>().session;
      final team = context.read<TeamProvider>().selectedTeam?.nameTeam;
      final named = data.athleteName.isEmpty && session != null
          ? MyEvaluations(
              athleteName: session.fullName,
              strength: data.strength,
              direction: data.direction,
              saremas: data.saremas,
              saremasComponents: data.saremasComponents,
            )
          : data;
      final bytes = await StatsPdfBuilder().buildMyEvaluationsReport(named, teamName: team);
      final now = DateTime.now();
      String two(int n) => n.toString().padLeft(2, '0');
      final fileName = '${'ae.archivo'.tr}_${now.year}${two(now.month)}${two(now.day)}.pdf';
      final path = await saveReportFile(bytes, fileName);
      if (!mounted) return;
      if (reportDownloadsDirectly || path == null) {
        showMacroSnack(context, 'ae.pdfDescargado'.trParams({'f': fileName}), success: true);
      } else {
        _showSavedSheet(path, fileName);
      }
    } catch (e) {
      debugPrint('[MisEvaluaciones] Error generando PDF: $e');
      if (mounted) showMacroSnack(context, 'st.noPdf'.tr, error: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _showSavedSheet(String path, String fileName) {
    showAppModal<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.s16, 0, AppSpace.s16, AppSpace.s16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('ae.pdfGenerado'.tr, style: const TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold)),
              const SizedBox(height: AppSpace.s4),
              Text(fileName, style: TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: AppSpace.s12),
              ListTile(
                leading: Icon(Symbols.open_in_new_rounded, color: AppColors.primary),
                title: Text('st.abrirPdf'.tr),
                onTap: () async {
                  Navigator.pop(ctx);
                  final ok = await openReportFile(path);
                  if (!ok && mounted) {
                    showMacroSnack(context, 'st.sinAppPdf'.tr);
                  }
                },
              ),
              ListTile(
                leading: Icon(Symbols.share_rounded, color: AppColors.primary),
                title: Text('hx.compartir'.tr),
                onTap: () {
                  Navigator.pop(ctx);
                  shareReportFile(path, text: 'menu.misEvaluaciones'.tr);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  // BUILD
  // ══════════════════════════════════════════════════════════════════

  // ── Recorrido de la pantalla ────────────────────────────────────────
  final _scroll = ScrollController();
  final _kFilter = GlobalKey();
  final _kKpis = GlobalKey();
  final _kChart = GlobalKey();
  final _kHistory = GlobalKey();
  final _kPdf = GlobalKey();
  static const _tourId = 'atleta_evaluaciones';

  List<TourStep> _tourSteps() => [
        TourStep(
          target: _kPdf,
          title: 'tour.misEval.pdf.titulo'.tr,
          body: 'tour.misEval.pdf'.tr,
        ),
        TourStep(
          target: _kFilter,
          title: 'tour.misEval.filtro.titulo'.tr,
          body: 'tour.misEval.filtro'.tr,
        ),
        TourStep(
          target: _kKpis,
          title: 'tour.misEval.kpis.titulo'.tr,
          body: 'tour.misEval.kpis'.tr,
        ),
        TourStep(
          target: _kChart,
          title: 'tour.misEval.grafico.titulo'.tr,
          body: 'tour.misEval.grafico'.tr,
        ),
        TourStep(
          target: _kHistory,
          title: 'tour.misEval.historial.titulo'.tr,
          body: 'tour.misEval.historial'.tr,
        ),
      ];

  void _startTour() => FeatureTour.start(context, id: _tourId, steps: _tourSteps(), scroll: _scroll);

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _load,
      child: ListView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s32 + MediaQuery.of(context).padding.bottom),
        children: _content(),
      ),
    );

    if (widget.embedded) return list;
    final body = FeatureTourAutoStart(
      id: _tourId,
      ready: _data != null && !_data!.isEmpty,
      steps: _tourSteps,
      scroll: _scroll,
      child: list,
    );

    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        title: Text('menu.misEvaluaciones'.tr,
            style: TextStyle(color: AppColors.textStrong, fontWeight: FontWeight.bold, fontSize: AppType.titleSm)),
        actions: [
          if (_data != null && !_data!.isEmpty) FeatureTourButton(onPressed: _startTour),
          IconButton(
            tooltip: 'st.exportarPdf'.tr,
            onPressed: _exporting ? null : _exportPdf,
            icon: _exporting
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                  )
                : Icon(Symbols.picture_as_pdf_rounded, color: AppColors.primary),
          ),
          const ProfileMenuButton(),
          const SizedBox(width: AppSpace.s8),
        ],
      ),
      drawer: AppDrawer(
        activeRoute: AppDrawerRoute.misEvaluaciones,
        teamName: context.watch<TeamProvider>().selectedTeam?.nameTeam ?? '',
        teamFlag: '',
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: ResponsiveUtils.constrainedContainer(child: body),
      ),
    );
  }

  List<Widget> _content() {
    final data = _data;
    if (_loading && data == null) {
      return [
        SizedBox(height: 120),
        Center(child: CircularProgressIndicator(color: AppColors.primary)),
        SizedBox(height: AppSpace.s12),
        Center(child: Text('ae.cargando'.tr, style: TextStyle(color: AppColors.textSecondary))),
      ];
    }
    if (data == null) {
      return [
        const SizedBox(height: AppSpace.s64),
        _StateMessage(
          icon: Symbols.cloud_off_rounded,
          title: 'ae.noCargadas'.tr,
          message: _error ?? 'ae.intentaMinutos'.tr,
          action: AppButton.primary(onPressed: _load, icon: const Icon(Symbols.refresh_rounded, size: 18), child: Text('ic.reintentar'.tr)),
        ),
      ];
    }

    return [
      _header(data),
      const SizedBox(height: AppSpace.s12),
      _readOnlyNotice(),
      if (_error != null) ...[
        const SizedBox(height: AppSpace.s8),
        _inlineWarning(_error!),
      ],
      const SizedBox(height: AppSpace.s16),
      if (data.isEmpty)
        _StateMessage(
          icon: Symbols.assignment_rounded,
          title: 'ae.sinEvals'.tr,
          message: 'ae.sinEvalsMsj'.tr,
        )
      else ...[
        KeyedSubtree(key: _kFilter, child: _filterBar(data)),
        const SizedBox(height: AppSpace.s16),
        KeyedSubtree(key: _kKpis, child: _kpis(data)),
        const SizedBox(height: AppSpace.s20),
        Column(
          key: _kChart,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MacroSectionTitle(
              title: 'ae.miRendimiento'.tr,
              icon: Symbols.show_chart_rounded,
              subtitle: 'ae.evolucionSub'.tr,
            ),
            MacroCard(child: _performanceChart(data)),
          ],
        ),
        ..._detailCharts(data),
        const SizedBox(height: AppSpace.s20),
        MacroSectionTitle(
          key: _kHistory,
          title: 'ae.historial'.tr,
          icon: Symbols.history_rounded,
          subtitle: 'athleteEvaluations.evaluacionesTocaParaVer'.trParams({'a': '${_visible(data).length}'}),
        ),
        for (final e in _visible(data)) ...[
          _ResultCard(result: e, onTap: () => _openDetail(e)),
          const SizedBox(height: AppSpace.s8),
        ],
      ],
    ];
  }

  List<MyEvaluationResult> _visible(MyEvaluations data) =>
      data.all.where((e) => _filter == null || e.kind == _filter).toList();

  // ── Encabezado ──────────────────────────────────────────────────────

  Widget _header(MyEvaluations data) {
    final last = data.lastDate;
    return MacroHeader(
      title: 'menu.misEvaluaciones'.tr,
      subtitle: 'ae.resultadosSub'.tr,
      icon: Symbols.insights_rounded,
      chips: [
        MacroHeaderChip(icon: Symbols.assignment_turned_in_rounded, label: 'athleteEvaluations.evaluaciones'.trParams({'a': '${data.total}'})),
        if (last != null) MacroHeaderChip(icon: Symbols.event_rounded, label: 'ae.ultimaFecha'.trParams({'f': _fmtDate(last)})),
      ],
      bottom: Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: _kPdf,
          onPressed: _exporting || data.isEmpty ? null : _exportPdf,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.white,
            backgroundColor: AppColors.onColorOverlay,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
          ),
          icon: const Icon(Symbols.download_rounded, size: 18),
          label: Text(_exporting ? 'ae.generandoPdf'.tr : 'ae.descargarInforme'.tr),
        ),
      ),
    );
  }

  Widget _readOnlyNotice() {
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.infoBg,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Icon(Symbols.info_rounded, color: AppColors.primary, size: 18),
          SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(
              'ae.notaCrea'.tr,
              style: TextStyle(fontSize: AppType.label, color: AppColors.primary, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }

  Widget _inlineWarning(String text) => Container(
        padding: const EdgeInsets.all(AppSpace.s8),
        decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Row(children: [
          Icon(Symbols.warning_amber_rounded, color: AppColors.warning, size: 18),
          const SizedBox(width: AppSpace.s8),
          Expanded(child: Text(text, style: TextStyle(fontSize: AppType.label, color: AppColors.warning))),
        ]),
      );

  // ── Filtro ──────────────────────────────────────────────────────────

  Widget _filterBar(MyEvaluations data) {
    int count(MyEvalKind? k) => switch (k) {
          null => data.total,
          MyEvalKind.fuerza => data.strength.length,
          MyEvalKind.direccion => data.direction.length,
          MyEvalKind.saremas => data.saremas.length,
        };
    Widget chip(MyEvalKind? kind, String label) {
      final selected = _filter == kind;
      final color = kind == null ? AppColors.primary : colorOf(kind);
      return ChoiceChip(
        selected: selected,
        showCheckmark: false,
        onSelected: (_) => setState(() => _filter = kind),
        avatar: kind == null ? null : Icon(iconOf(kind), size: 16, color: selected ? AppColors.white : color),
        label: Text('$label (${count(kind)})'),
        labelStyle: TextStyle(
          fontSize: AppType.label,
          fontWeight: FontWeight.w600,
          color: selected ? AppColors.white : AppColors.textPrimary,
        ),
        selectedColor: AppColors.fillOf(color),
        backgroundColor: AppColors.surface,
        side: BorderSide(color: selected ? AppColors.fillOf(color) : AppColors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        chip(null, 'ae.todas'.tr),
        const SizedBox(width: AppSpace.s8),
        for (final k in MyEvalKind.values) ...[
          chip(k, k.short),
          const SizedBox(width: AppSpace.s8),
        ],
      ]),
    );
  }

  // ── KPIs ────────────────────────────────────────────────────────────

  Widget _kpis(MyEvaluations data) {
    final items = <_KpiData>[];
    void addKind(MyEvalKind k) {
      switch (k) {
        case MyEvalKind.fuerza:
          final l = data.strength;
          items.add(_KpiData('tablero.fuerza'.tr, _pct(data.strengthAverage), 'ae.efectividadProm'.tr,
              colorOf(k), iconOf(k), MyEvaluations.trendOf(l)));
          if (_filter == k && l.isNotEmpty) {
            items.add(_KpiData('ae.ultimaPrecision'.tr, _pct(l.last.accuracy), _fmtDate(l.last.date),
                AppColors.secondary, Symbols.my_location_rounded, null));
          }
        case MyEvalKind.direccion:
          final l = data.direction;
          items.add(_KpiData('tablero.direccion'.tr, _pct(data.directionAverage), 'ae.efectividadProm'.tr,
              colorOf(k), iconOf(k), MyEvaluations.trendOf(l)));
          if (_filter == k && l.isNotEmpty) {
            items.add(_KpiData('ae.tendencia'.tr, l.last.tendency,
                'ae.izqDer'.trParams({'i': _pct(l.last.deviatedLeft), 'd': _pct(l.last.deviatedRight)}),
                AppColors.chart3, Symbols.swap_horiz_rounded, null));
          }
        case MyEvalKind.saremas:
          final l = data.saremas;
          items.add(_KpiData('SAREMAS+', data.saremasAverage == null ? '-' : data.saremasAverage!.toStringAsFixed(1),
              'ae.puntajeProm140'.tr, colorOf(k), iconOf(k), MyEvaluations.trendOf(l)));
          if (_filter == k && l.isNotEmpty) {
            items.add(_KpiData('ae.ultimoPuntaje'.tr, '${l.last.totalScore}',
                'athleteEvaluations.porLanzamiento'.trParams({'a': '${l.last.averageScore.toStringAsFixed(2)}'}), AppColors.chart4,
                Symbols.emoji_events_rounded, null));
          }
      }
    }

    if (_filter == null) {
      for (final k in MyEvalKind.values) {
        addKind(k);
      }
      items.add(_KpiData('menu.evaluaciones'.tr, '${data.total}', 'ae.terminadas'.tr, AppColors.chart5,
          Symbols.assignment_turned_in_rounded, null));
    } else {
      addKind(_filter!);
    }

    return LayoutBuilder(builder: (context, c) {
      final columns = c.maxWidth > 640 ? 4 : 2;
      final width = (c.maxWidth - (columns - 1) * 10) / columns;
      return Wrap(
        spacing: AppSpace.s8,
        runSpacing: AppSpace.s8,
        children: [for (final k in items) SizedBox(width: width, child: _KpiTile(k))],
      );
    });
  }

  // ── Gráfica principal ──────────────────────────────────────────────

  Widget _performanceChart(MyEvaluations data) {
    final series = <_TimeSeries>[];
    void add(MyEvalKind k, String name, List<MyEvaluationResult> list, double Function(MyEvaluationResult) y,
        {Color? color}) {
      final pts = list.where((e) => e.date != null).toList();
      if (pts.isNotEmpty) series.add(_TimeSeries(name, color ?? colorOf(k), [for (final e in pts) (e.date!, y(e))]));
    }

    switch (_filter) {
      case null:
        add(MyEvalKind.fuerza, 'tablero.fuerza'.tr, data.strength, (e) => e.headline);
        add(MyEvalKind.direccion, 'tablero.direccion'.tr, data.direction, (e) => e.headline);
        add(MyEvalKind.saremas, 'SAREMAS+', data.saremas, (e) => e.headline);
      case MyEvalKind.fuerza:
        add(MyEvalKind.fuerza, 'sx.efectividad'.tr, data.strength, (e) => e.headline);
        add(MyEvalKind.fuerza, 'sx.precision'.tr, data.strength, (e) => (e as MyStrengthResult).accuracy,
            color: AppColors.secondary);
      case MyEvalKind.direccion:
        add(MyEvalKind.direccion, 'sx.efectividad'.tr, data.direction, (e) => e.headline);
        add(MyEvalKind.direccion, 'sx.precision'.tr, data.direction, (e) => (e as MyDirectionResult).accuracy,
            color: AppColors.secondary);
      case MyEvalKind.saremas:
        add(MyEvalKind.saremas, 'ae.logro'.tr, data.saremas, (e) => e.headline);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _filter == MyEvalKind.saremas
              ? 'ae.puntajeSobreMax'.tr
              : _filter == null
                  ? 'ae.efectPorTipo'.tr
                  : 'ae.efectYPrecision'.tr,
          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpace.s12),
        _TimeLineChart(series: series),
      ],
    );
  }

  List<Widget> _detailCharts(MyEvaluations data) {
    Widget section(String title, IconData icon, String subtitle, Widget child) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: AppSpace.s20),
            MacroSectionTitle(title: title, icon: icon, subtitle: subtitle),
            MacroCard(child: child),
          ],
        );

    switch (_filter) {
      case MyEvalKind.fuerza when data.strength.isNotEmpty:
        final l = data.strength.last;
        return [
          section('ae.porDistancia'.tr, Symbols.straighten_rounded, 'ae.ultimaEvalFecha'.trParams({'f': _fmtDate(l.date)}),
              _DistanceBars(
                labels: ['ev.distCorta'.tr, 'ev.distMedia'.tr, 'ev.distLarga'.tr],
                first: [l.shortEffectiveness, l.mediumEffectiveness, l.longEffectiveness],
                second: [l.shortAccuracy, l.mediumAccuracy, l.longAccuracy],
                firstName: 'sx.efectividad'.tr,
                secondName: 'sx.precision'.tr,
                color: colorOf(MyEvalKind.fuerza),
              )),
        ];
      case MyEvalKind.direccion when data.direction.isNotEmpty:
        final l = data.direction.last;
        return [
          section('ae.porDistancia'.tr, Symbols.straighten_rounded, 'ae.ultimaEvalFecha'.trParams({'f': _fmtDate(l.date)}),
              _DistanceBars(
                labels: ['ev.distCorta'.tr, 'ev.distMedia'.tr, 'ev.distLarga'.tr],
                first: [l.shortEffectiveness, l.mediumEffectiveness, l.longEffectiveness],
                firstName: 'sx.efectividad'.tr,
                color: colorOf(MyEvalKind.direccion),
              )),
          section('sa.desvLateral'.tr, Symbols.swap_horiz_rounded, 'athleteEvaluations.haciaDondeVanTus'.tr,
              _DeviationRow(left: l.deviatedLeft, right: l.deviatedRight)),
        ];
      case MyEvalKind.saremas when data.saremasComponents.isNotEmpty:
        return [
          section('trainingIndicators.componentesTecnicos'.tr, Symbols.tune_rounded, 'athleteEvaluations.promedioTodasTusEvaluaciones'.tr,
              _ComponentBars(components: data.saremasComponents)),
        ];
      case null:
        // Comparativo: promedio de cada tipo.
        final rows = <(String, double, Color)>[
          if (data.strengthAverage != null) ('tablero.fuerza'.tr, data.strengthAverage!, colorOf(MyEvalKind.fuerza)),
          if (data.directionAverage != null) ('tablero.direccion'.tr, data.directionAverage!, colorOf(MyEvalKind.direccion)),
          if (data.saremas.isNotEmpty)
            (
              'SAREMAS+',
              data.saremas.map((e) => e.headline).reduce((a, b) => a + b) / data.saremas.length,
              colorOf(MyEvalKind.saremas)
            ),
        ];
        if (rows.length < 2) return const [];
        return [
          section('ae.comparativo'.tr, Symbols.bar_chart_rounded, 'athleteEvaluations.promedioCadaTipoEvaluacion'.tr,
              Column(children: [for (final r in rows) _PercentRow(label: r.$1, value: r.$2, color: r.$3)])),
        ];
      default:
        return const [];
    }
  }

  // ── Detalle ─────────────────────────────────────────────────────────

  void _openDetail(MyEvaluationResult e) {
    final color = colorOf(e.kind);
    final rows = <(String, String)>[
      ('ae.fecha'.tr, _fmtDate(e.date)),
      if (e.coachName.isNotEmpty) ('ent.rolCoachM'.tr, e.coachName),
      if (e.handSetup.usesBothHands || e.handSetup.hand != null) ('ae.mano'.tr, e.handSetup.label),
    ];
    Widget? extra;
    switch (e) {
      case MyStrengthResult s:
        rows.addAll([
          ('sx.efectividad'.tr, _pct(s.effectiveness)),
          ('sx.precision'.tr, _pct(s.accuracy)),
          ('ae.lanzEfectivos'.tr, 'ae.deN'.trParams({'a': '${s.effectiveThrows}', 'b': '${s.effectiveThrows + s.failedThrows}'})),
        ]);
        extra = _DistanceBars(
          labels: ['ev.distCorta'.tr, 'ev.distMedia'.tr, 'ev.distLarga'.tr],
          first: [s.shortEffectiveness, s.mediumEffectiveness, s.longEffectiveness],
          second: [s.shortAccuracy, s.mediumAccuracy, s.longAccuracy],
          firstName: 'sx.efectividad'.tr,
          secondName: 'sx.precision'.tr,
          color: color,
          height: 170,
        );
      case MyDirectionResult d:
        rows.addAll([
          ('sx.efectividad'.tr, _pct(d.effectiveness)),
          ('sx.precision'.tr, _pct(d.accuracy)),
          ('ae.lanzEfectivos'.tr, 'ae.deN'.trParams({'a': '${d.effectiveThrows}', 'b': '${d.effectiveThrows + d.failedThrows}'})),
          ('ae.tendencia'.tr, d.tendency),
        ]);
        extra = _DeviationRow(left: d.deviatedLeft, right: d.deviatedRight);
      case MySaremasResult r:
        rows.addAll([
          ('ae.puntajeLabel'.tr, 'ae.deN'.trParams({'a': '${r.totalScore}', 'b': '${r.maxScore}'})),
          ('ae.logro'.tr, _pct(r.headline)),
          ('ae.promPorLanz5'.tr, '${r.averageScore.toStringAsFixed(2)} / 5'),
          ('sx.lanzamientos'.tr, '${r.throws}'),
        ]);
      default:
        break;
    }

    // Evaluación simultánea: comparación derecha vs. izquierda.
    final right = e.hands.where((h) => h.hand == EvaluationHandSetup.right).firstOrNull;
    final left = e.hands.where((h) => h.hand == EvaluationHandSetup.left).firstOrNull;
    final Widget? handsCard = right != null && left != null
        ? HandComparisonCard(
            rows: [
              HandComparisonRow('sx.efectividad'.tr, right.effectiveness, left.effectiveness),
              HandComparisonRow('sx.precision'.tr, right.accuracy, left.accuracy),
              if (right.shortEffectiveness != null || left.shortEffectiveness != null) ...[
                HandComparisonRow('ev.distCorta'.tr, right.shortEffectiveness, left.shortEffectiveness),
                HandComparisonRow('ev.distMedia'.tr, right.mediumEffectiveness, left.mediumEffectiveness),
                HandComparisonRow('ev.distLarga'.tr, right.longEffectiveness, left.longEffectiveness),
              ],
            ],
            rightThrows: right.throws,
            leftThrows: left.throws,
          )
        : null;

    final detail = extra;
    showAppModal<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpace.s20, 0, AppSpace.s20, AppSpace.s20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(iconOf(e.kind), color: color),
                ),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(e.kind.title, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                    Text(e.description.isEmpty ? e.kind.title : nombreEvaluacionVisible(e.description),
                        style: const TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold)),
                  ]),
                ),
              ]),
              const SizedBox(height: AppSpace.s16),
              for (final r in rows)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.s6),
                  child: Row(children: [
                    Expanded(child: Text(r.$1, style: TextStyle(color: AppColors.textSecondary))),
                    Text(r.$2, style: const TextStyle(fontWeight: FontWeight.w600)),
                  ]),
                ),
              if (handsCard != null) ...[
                const SizedBox(height: AppSpace.s12),
                handsCard,
              ],
              if (detail != null) ...[
                const Divider(height: 28),
                detail,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════
// HELPERS
// ════════════════════════════════════════════════════════════════════

String _fmtDate(DateTime? d) => d == null ? '-' : fechaCorta(d);
String _fmtShort(DateTime d) => fechaCorta(d, year: false);
String _pct(double? v) => v == null ? '-' : '${v.toStringAsFixed(1)}%';

class _KpiData {
  final String label;
  final String value;
  final String caption;
  final Color color;
  final IconData icon;
  final double? trend;
  const _KpiData(this.label, this.value, this.caption, this.color, this.icon, this.trend);
}

class _KpiTile extends StatelessWidget {
  final _KpiData data;
  const _KpiTile(this.data);

  @override
  Widget build(BuildContext context) {
    final t = data.trend;
    return MacroCard(
      padding: const EdgeInsets.all(AppSpace.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: data.color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(data.icon, size: 17, color: data.color),
            ),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: Text(data.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
            ),
          ]),
          const SizedBox(height: AppSpace.s8),
          Text(data.value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: AppType.title, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
          const SizedBox(height: AppSpace.s2),
          Text(data.caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
          if (t != null) ...[
            const SizedBox(height: AppSpace.s8),
            MacroTag(
              label: '${t >= 0 ? '+' : ''}${t.toStringAsFixed(1)} pts',
              color: t >= 0 ? AppColors.trendUp : AppColors.trendDown,
              icon: t >= 0 ? Symbols.trending_up_rounded : Symbols.trending_down_rounded,
            ),
          ],
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  final MyEvaluationResult result;
  final VoidCallback onTap;
  const _ResultCard({required this.result, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = _AthleteEvaluationsScreenState.colorOf(result.kind);
    final value = switch (result) {
      MySaremasResult s => '${s.totalScore}/${s.maxScore}',
      _ => _pct(result.headline),
    };
    final caption = switch (result) {
      MySaremasResult _ => 'ae.puntajeMin'.tr,
      _ => 'ae.efectividadMin'.tr,
    };
    return MacroCard(
      accent: color,
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpace.s12),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Icon(_AthleteEvaluationsScreenState.iconOf(result.kind), color: color, size: 22),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(result.description.isEmpty ? result.kind.title : nombreEvaluacionVisible(result.description),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: AppType.body, fontWeight: FontWeight.bold)),
                const SizedBox(height: AppSpace.s4),
                Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  MacroTag(label: result.kind.short, color: color),
                  if (result.handSetup.usesBothHands || result.handSetup.hand != null)
                    MacroTag(
                      label: result.handSetup.usesBothHands
                          ? 'ae.ambasManos'.tr
                          : EvaluationHandSetup.shortHand(result.handSetup.hand),
                      color: handColor(result.handSetup.usesBothHands ? null : result.handSetup.hand),
                    ),
                  Text(_fmtDate(result.date), style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                  if (result.coachName.isNotEmpty)
                    Text('· ${result.coachName}',
                        style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                ]),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.s8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(value, style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold, color: color)),
              Text(caption, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
            ],
          ),
          const SizedBox(width: AppSpace.s4),
          Icon(Symbols.chevron_right_rounded, color: AppColors.iconMuted),
        ],
      ),
    );
  }
}

class _StateMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;
  const _StateMessage({required this.icon, required this.title, required this.message, this.action});

  @override
  Widget build(BuildContext context) {
    return MacroCard(
      padding: const EdgeInsets.all(AppSpace.s24),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(AppRadius.lg)),
            child: Icon(icon, color: AppColors.primary, size: 30),
          ),
          const SizedBox(height: AppSpace.s12),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold)),
          const SizedBox(height: AppSpace.s6),
          Text(message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary, height: 1.4)),
          if (action != null) ...[const SizedBox(height: AppSpace.s16), action!],
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final String label;
  final Color color;
  const _LegendDot(this.label, this.color);

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: AppSpace.s6),
        Text(label, style: TextStyle(fontSize: AppType.label, color: AppColors.textPrimary)),
      ]);
}

// ── Gráfica de línea en el tiempo ─────────────────────────────────────

class _TimeSeries {
  final String name;
  final Color color;
  final List<(DateTime, double)> points;
  const _TimeSeries(this.name, this.color, this.points);
}

class _TimeLineChart extends StatelessWidget {
  final List<_TimeSeries> series;
  const _TimeLineChart({required this.series});

  @override
  Widget build(BuildContext context) {
    final all = series.expand((s) => s.points).toList();
    if (all.isEmpty) {
      return SizedBox(
        height: 120,
        child: Center(
          child: Text('ae.sinGraficar'.tr, style: TextStyle(color: AppColors.textSecondary)),
        ),
      );
    }
    final first = all.map((p) => p.$1).reduce((a, b) => a.isBefore(b) ? a : b);
    final last = all.map((p) => p.$1).reduce((a, b) => a.isAfter(b) ? a : b);
    double x(DateTime d) => d.difference(first).inHours / 24.0;
    final span = x(last) <= 0 ? 1.0 : x(last);
    final dataMax = all.map((p) => p.$2).reduce((a, b) => a > b ? a : b);
    final top = dataMax > 100 ? (dataMax * 1.1).ceilToDouble() : 100.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (series.length > 1) ...[
          Wrap(spacing: AppSpace.s16, runSpacing: AppSpace.s6, children: [for (final s in series) _LegendDot(s.name, s.color)]),
          const SizedBox(height: AppSpace.s12),
        ],
        SizedBox(
          height: 220,
          child: LineChart(
            LineChartData(
              minY: 0,
              maxY: top,
              minX: -span * 0.03,
              maxX: span * 1.03,
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: top / 4,
                getDrawingHorizontalLine: (_) => FlLine(color: AppColors.border, strokeWidth: 1),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 40,
                    interval: top / 4,
                    getTitlesWidget: (v, meta) => Text('${v.toStringAsFixed(0)}%',
                        style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    interval: span <= 0 ? 1 : span / 3,
                    getTitlesWidget: (v, meta) {
                      if (v < 0 || v > span * 1.001) return const SizedBox.shrink();
                      final d = first.add(Duration(hours: (v * 24).round()));
                      return Padding(
                        padding: const EdgeInsets.only(top: AppSpace.s6),
                        child: Text(_fmtShort(d),
                            style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                      );
                    },
                  ),
                ),
              ),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  getTooltipItems: (spots) => [
                    for (final s in spots)
                      LineTooltipItem(
                        '${series[s.barIndex].name}: ${s.y.toStringAsFixed(1)}%',
                        const TextStyle(fontFamily: AppType.fontFamily, color: Colors.white, fontSize: AppType.label),
                      ),
                  ],
                ),
              ),
              lineBarsData: [
                for (final s in series)
                  LineChartBarData(
                    spots: [for (final p in s.points) FlSpot(x(p.$1), p.$2)],
                    isCurved: true,
                    preventCurveOverShooting: true,
                    color: s.color,
                    barWidth: 2,
                    dotData: FlDotData(
                      show: true,
                      getDotPainter: (spot, p, bar, i) => FlDotCirclePainter(
                        radius: 4,
                        color: s.color,
                        strokeWidth: 2,
                        strokeColor: AppColors.surface,
                      ),
                    ),
                    belowBarData: BarAreaData(
                      show: series.length == 1,
                      color: s.color.withValues(alpha: 0.10),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ── Barras por distancia ─────────────────────────────────────────────

class _DistanceBars extends StatelessWidget {
  final List<String> labels;
  final List<double> first;
  final List<double>? second;
  final String firstName;
  final String? secondName;
  final Color color;
  final double height;

  const _DistanceBars({
    required this.labels,
    required this.first,
    this.second,
    required this.firstName,
    this.secondName,
    required this.color,
    this.height = 200,
  });

  @override
  Widget build(BuildContext context) {
    final two = second != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (two) ...[
          Wrap(spacing: AppSpace.s16, children: [
            _LegendDot(firstName, color),
            _LegendDot(secondName ?? '', AppColors.secondary),
          ]),
          const SizedBox(height: AppSpace.s12),
        ],
        SizedBox(
          height: height,
          child: BarChart(
            BarChartData(
              maxY: 100,
              minY: 0,
              alignment: BarChartAlignment.spaceAround,
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: 25,
                getDrawingHorizontalLine: (_) => FlLine(color: AppColors.border, strokeWidth: 1),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 36,
                    interval: 25,
                    getTitlesWidget: (v, meta) => Text('${v.toInt()}%',
                        style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 26,
                    getTitlesWidget: (v, meta) => Padding(
                      padding: const EdgeInsets.only(top: AppSpace.s6),
                      child: Text(labels[v.toInt().clamp(0, labels.length - 1)],
                          style: TextStyle(fontSize: AppType.label, color: AppColors.textPrimary)),
                    ),
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipItem: (group, gi, rod, ri) => BarTooltipItem(
                    '${ri == 0 ? firstName : secondName}\n${rod.toY.toStringAsFixed(1)}%',
                    const TextStyle(fontFamily: AppType.fontFamily, color: Colors.white, fontSize: AppType.label),
                  ),
                ),
              ),
              barGroups: [
                for (var k = 0; k < labels.length; k++)
                  BarChartGroupData(
                    x: k,
                    barsSpace: 4,
                    barRods: [
                      BarChartRodData(
                        toY: first[k].clamp(0, 100).toDouble(),
                        color: color,
                        width: two ? 16 : 26,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xs)),
                      ),
                      if (two)
                        BarChartRodData(
                          toY: second![k].clamp(0, 100).toDouble(),
                          color: AppColors.secondary,
                          width: 16,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xs)),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ── Desviación izquierda / derecha ───────────────────────────────────

class _DeviationRow extends StatelessWidget {
  final double left;
  final double right;
  const _DeviationRow({required this.left, required this.right});

  @override
  Widget build(BuildContext context) {
    Widget side(String label, double v, bool isLeft) => Expanded(
          child: Column(
            crossAxisAlignment: isLeft ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              const SizedBox(height: AppSpace.s6),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: SizedBox(
                  height: 12,
                  child: Stack(children: [
                    Container(color: AppColors.surfaceVariant),
                    FractionallySizedBox(
                      alignment: isLeft ? Alignment.centerRight : Alignment.centerLeft,
                      widthFactor: (v / 100).clamp(0.0, 1.0),
                      child: Container(color: isLeft ? AppColors.chart1 : AppColors.chart3),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: AppSpace.s6),
              Text(_pct(v), style: const TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
        );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        side('ae.izquierda'.tr, left, true),
        Container(
          width: 2,
          height: 52,
          margin: const EdgeInsets.symmetric(horizontal: AppSpace.s8),
          color: AppColors.surfaceVariant,
        ),
        side('ae.derecha'.tr, right, false),
      ],
    );
  }
}

// ── Barras horizontales ──────────────────────────────────────────────

class _PercentRow extends StatelessWidget {
  final String label;
  final double value;
  final double max;
  final Color color;
  final String? valueText;
  const _PercentRow({required this.label, required this.value, required this.color, this.max = 100, this.valueText});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s6),
      child: Row(children: [
        SizedBox(
          width: 110,
          child: Text(label,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: AppType.label)),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: LinearProgressIndicator(
              value: max <= 0 ? 0 : (value / max).clamp(0.0, 1.0),
              minHeight: 10,
              backgroundColor: AppColors.surfaceVariant,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ),
        const SizedBox(width: AppSpace.s8),
        SizedBox(
          width: 48,
          child: Text(valueText ?? _pct(value),
              textAlign: TextAlign.right, style: const TextStyle(fontSize: AppType.label, fontWeight: FontWeight.bold)),
        ),
      ]),
    );
  }
}

class _ComponentBars extends StatelessWidget {
  final List<MySaremasComponent> components;
  const _ComponentBars({required this.components});

  static String _pretty(String key) {
    var s = key.replaceAll('_', ' ').replaceAll('-', ' ');
    s = s.replaceAllMapped(RegExp(r'([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]!.toLowerCase()}');
    return s.isEmpty ? key : s[0].toUpperCase() + s.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    final sorted = [...components]..sort((a, b) => b.average.compareTo(a.average));
    return Column(children: [
      for (final c in sorted)
        _PercentRow(
          label: _pretty(c.component),
          value: c.average,
          max: 5,
          color: AppColors.distanceLong,
          valueText: c.average.toStringAsFixed(2),
        ),
    ]);
  }
}
