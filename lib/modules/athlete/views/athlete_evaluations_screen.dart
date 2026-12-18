import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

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
        MyEvalKind.fuerza => Icons.fitness_center_rounded,
        MyEvalKind.direccion => Icons.explore_rounded,
        MyEvalKind.saremas => Icons.track_changes_rounded,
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
      showMacroSnack(context, 'Aún no tienes evaluaciones para exportar.');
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
      final fileName = 'Mis_evaluaciones_${now.year}${two(now.month)}${two(now.day)}.pdf';
      final path = await saveReportFile(bytes, fileName);
      if (!mounted) return;
      if (reportDownloadsDirectly || path == null) {
        showMacroSnack(context, 'PDF descargado: $fileName', success: true);
      } else {
        _showSavedSheet(path, fileName);
      }
    } catch (e) {
      debugPrint('[MisEvaluaciones] Error generando PDF: $e');
      if (mounted) showMacroSnack(context, 'No se pudo generar el PDF. Intenta de nuevo.', error: true);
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
              const Text('PDF generado', style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold)),
              const SizedBox(height: AppSpace.s4),
              Text(fileName, style: TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: AppSpace.s12),
              ListTile(
                leading: Icon(Icons.open_in_new, color: AppColors.primary),
                title: const Text('Abrir PDF'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final ok = await openReportFile(path);
                  if (!ok && mounted) {
                    showMacroSnack(context, 'No hay una aplicación para abrir PDF. Usa "Compartir".');
                  }
                },
              ),
              ListTile(
                leading: Icon(Icons.share_outlined, color: AppColors.primary),
                title: const Text('Compartir'),
                onTap: () {
                  Navigator.pop(ctx);
                  shareReportFile(path, text: 'Mis evaluaciones');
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
          title: 'Tu informe en PDF',
          body: 'Descarga tus evaluaciones para guardarlas o compartirlas.',
        ),
        TourStep(
          target: _kFilter,
          title: 'Filtra por prueba',
          body: 'Mira todas tus evaluaciones juntas o solo fuerza, dirección o SAREMAS+.',
        ),
        TourStep(
          target: _kKpis,
          title: 'Tus resultados clave',
          body: 'Tu último resultado y tu promedio en cada prueba, de un vistazo.',
        ),
        TourStep(
          target: _kChart,
          title: 'Mi rendimiento',
          body: 'Cómo cambian tus resultados con el tiempo. Debajo hay gráficos con más detalle.',
        ),
        TourStep(
          target: _kHistory,
          title: 'Historial',
          body: 'Cada evaluación que registró tu entrenador. Toca una para ver el detalle.',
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
        title: Text('Mis evaluaciones',
            style: TextStyle(color: AppColors.textStrong, fontWeight: FontWeight.bold, fontSize: AppType.titleSm)),
        actions: [
          if (_data != null && !_data!.isEmpty) FeatureTourButton(onPressed: _startTour),
          IconButton(
            tooltip: 'Exportar PDF',
            onPressed: _exporting ? null : _exportPdf,
            icon: _exporting
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                  )
                : Icon(Icons.picture_as_pdf_outlined, color: AppColors.primary),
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
        Center(child: Text('Cargando tus evaluaciones...', style: TextStyle(color: AppColors.textSecondary))),
      ];
    }
    if (data == null) {
      return [
        const SizedBox(height: AppSpace.s64),
        _StateMessage(
          icon: Icons.cloud_off_rounded,
          title: 'No pudimos cargar tus evaluaciones',
          message: _error ?? 'Intenta de nuevo en unos minutos.',
          action: AppButton.primary(onPressed: _load, icon: const Icon(Icons.refresh_rounded, size: 18), child: const Text('Reintentar')),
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
        const _StateMessage(
          icon: Icons.assignment_outlined,
          title: 'Aún no tienes evaluaciones',
          message: 'Cuando tu entrenador termine una evaluación de fuerza, dirección o SAREMAS+, '
              'verás aquí tus resultados y tu evolución.',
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
            const MacroSectionTitle(
              title: 'Mi rendimiento',
              icon: Icons.show_chart_rounded,
              subtitle: 'Evolución de tus resultados en el tiempo',
            ),
            MacroCard(child: _performanceChart(data)),
          ],
        ),
        ..._detailCharts(data),
        const SizedBox(height: AppSpace.s20),
        MacroSectionTitle(
          key: _kHistory,
          title: 'Historial',
          icon: Icons.history_rounded,
          subtitle: '${_visible(data).length} evaluaciones · toca una para ver el detalle',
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
      title: 'Mis evaluaciones',
      subtitle: 'Resultados y estadísticas de las pruebas que registró tu entrenador',
      icon: Icons.insights_rounded,
      chips: [
        MacroHeaderChip(icon: Icons.assignment_turned_in_outlined, label: '${data.total} evaluaciones'),
        if (last != null) MacroHeaderChip(icon: Icons.event_outlined, label: 'Última: ${_fmtDate(last)}'),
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
          icon: const Icon(Icons.download_rounded, size: 18),
          label: Text(_exporting ? 'Generando PDF...' : 'Descargar mi informe en PDF'),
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
          Icon(Icons.info_outline_rounded, color: AppColors.primary, size: 18),
          SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(
              'Las evaluaciones las crea y registra tu entrenador. Aquí puedes consultar tus resultados.',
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
          Icon(Icons.warning_amber_rounded, color: AppColors.warning, size: 18),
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
        chip(null, 'Todas'),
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
          items.add(_KpiData('Fuerza', _pct(data.strengthAverage), 'efectividad promedio',
              colorOf(k), iconOf(k), MyEvaluations.trendOf(l)));
          if (_filter == k && l.isNotEmpty) {
            items.add(_KpiData('Última precisión', _pct(l.last.accuracy), _fmtDate(l.last.date),
                AppColors.secondary, Icons.my_location_rounded, null));
          }
        case MyEvalKind.direccion:
          final l = data.direction;
          items.add(_KpiData('Dirección', _pct(data.directionAverage), 'efectividad promedio',
              colorOf(k), iconOf(k), MyEvaluations.trendOf(l)));
          if (_filter == k && l.isNotEmpty) {
            items.add(_KpiData('Tendencia', l.last.tendency,
                'izq. ${_pct(l.last.deviatedLeft)} · der. ${_pct(l.last.deviatedRight)}',
                AppColors.chart3, Icons.swap_horiz_rounded, null));
          }
        case MyEvalKind.saremas:
          final l = data.saremas;
          items.add(_KpiData('SAREMAS+', data.saremasAverage == null ? '-' : data.saremasAverage!.toStringAsFixed(1),
              'puntaje promedio / 140', colorOf(k), iconOf(k), MyEvaluations.trendOf(l)));
          if (_filter == k && l.isNotEmpty) {
            items.add(_KpiData('Último puntaje', '${l.last.totalScore}',
                '${l.last.averageScore.toStringAsFixed(2)} por lanzamiento', AppColors.chart4,
                Icons.emoji_events_outlined, null));
          }
      }
    }

    if (_filter == null) {
      for (final k in MyEvalKind.values) {
        addKind(k);
      }
      items.add(_KpiData('Evaluaciones', '${data.total}', 'terminadas', AppColors.chart5,
          Icons.assignment_turned_in_outlined, null));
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
        add(MyEvalKind.fuerza, 'Fuerza', data.strength, (e) => e.headline);
        add(MyEvalKind.direccion, 'Dirección', data.direction, (e) => e.headline);
        add(MyEvalKind.saremas, 'SAREMAS+', data.saremas, (e) => e.headline);
      case MyEvalKind.fuerza:
        add(MyEvalKind.fuerza, 'Efectividad', data.strength, (e) => e.headline);
        add(MyEvalKind.fuerza, 'Precisión', data.strength, (e) => (e as MyStrengthResult).accuracy,
            color: AppColors.secondary);
      case MyEvalKind.direccion:
        add(MyEvalKind.direccion, 'Efectividad', data.direction, (e) => e.headline);
        add(MyEvalKind.direccion, 'Precisión', data.direction, (e) => (e as MyDirectionResult).accuracy,
            color: AppColors.secondary);
      case MyEvalKind.saremas:
        add(MyEvalKind.saremas, 'Logro', data.saremas, (e) => e.headline);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _filter == MyEvalKind.saremas
              ? 'Puntaje SAREMAS+ sobre el máximo (%)'
              : _filter == null
                  ? 'Efectividad por tipo de evaluación (SAREMAS+ como % del máximo)'
                  : 'Efectividad y precisión (%)',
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
          section('Por distancia', Icons.straighten_rounded, 'Última evaluación · ${_fmtDate(l.date)}',
              _DistanceBars(
                labels: const ['Corta', 'Media', 'Larga'],
                first: [l.shortEffectiveness, l.mediumEffectiveness, l.longEffectiveness],
                second: [l.shortAccuracy, l.mediumAccuracy, l.longAccuracy],
                firstName: 'Efectividad',
                secondName: 'Precisión',
                color: colorOf(MyEvalKind.fuerza),
              )),
        ];
      case MyEvalKind.direccion when data.direction.isNotEmpty:
        final l = data.direction.last;
        return [
          section('Por distancia', Icons.straighten_rounded, 'Última evaluación · ${_fmtDate(l.date)}',
              _DistanceBars(
                labels: const ['Corta', 'Media', 'Larga'],
                first: [l.shortEffectiveness, l.mediumEffectiveness, l.longEffectiveness],
                firstName: 'Efectividad',
                color: colorOf(MyEvalKind.direccion),
              )),
          section('Desviación lateral', Icons.swap_horiz_rounded, 'Hacia dónde se van tus lanzamientos',
              _DeviationRow(left: l.deviatedLeft, right: l.deviatedRight)),
        ];
      case MyEvalKind.saremas when data.saremasComponents.isNotEmpty:
        return [
          section('Componentes técnicos', Icons.tune_rounded, 'Promedio en todas tus evaluaciones (0 a 5)',
              _ComponentBars(components: data.saremasComponents)),
        ];
      case null:
        // Comparativo: promedio de cada tipo.
        final rows = <(String, double, Color)>[
          if (data.strengthAverage != null) ('Fuerza', data.strengthAverage!, colorOf(MyEvalKind.fuerza)),
          if (data.directionAverage != null) ('Dirección', data.directionAverage!, colorOf(MyEvalKind.direccion)),
          if (data.saremas.isNotEmpty)
            (
              'SAREMAS+',
              data.saremas.map((e) => e.headline).reduce((a, b) => a + b) / data.saremas.length,
              colorOf(MyEvalKind.saremas)
            ),
        ];
        if (rows.length < 2) return const [];
        return [
          section('Comparativo', Icons.bar_chart_rounded, 'Promedio de cada tipo de evaluación (%)',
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
      ('Fecha', _fmtDate(e.date)),
      if (e.coachName.isNotEmpty) ('Entrenador', e.coachName),
      if (e.handSetup.isBoth || e.handSetup.hand != null) ('Mano', e.handSetup.label),
    ];
    Widget? extra;
    switch (e) {
      case MyStrengthResult s:
        rows.addAll([
          ('Efectividad', _pct(s.effectiveness)),
          ('Precisión', _pct(s.accuracy)),
          ('Lanzamientos efectivos', '${s.effectiveThrows} de ${s.effectiveThrows + s.failedThrows}'),
        ]);
        extra = _DistanceBars(
          labels: const ['Corta', 'Media', 'Larga'],
          first: [s.shortEffectiveness, s.mediumEffectiveness, s.longEffectiveness],
          second: [s.shortAccuracy, s.mediumAccuracy, s.longAccuracy],
          firstName: 'Efectividad',
          secondName: 'Precisión',
          color: color,
          height: 170,
        );
      case MyDirectionResult d:
        rows.addAll([
          ('Efectividad', _pct(d.effectiveness)),
          ('Precisión', _pct(d.accuracy)),
          ('Lanzamientos efectivos', '${d.effectiveThrows} de ${d.effectiveThrows + d.failedThrows}'),
          ('Tendencia', d.tendency),
        ]);
        extra = _DeviationRow(left: d.deviatedLeft, right: d.deviatedRight);
      case MySaremasResult r:
        rows.addAll([
          ('Puntaje', '${r.totalScore} de ${r.maxScore}'),
          ('Logro', _pct(r.headline)),
          ('Promedio por lanzamiento', '${r.averageScore.toStringAsFixed(2)} / 5'),
          ('Lanzamientos', '${r.throws}'),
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
              HandComparisonRow('Efectividad', right.effectiveness, left.effectiveness),
              HandComparisonRow('Precisión', right.accuracy, left.accuracy),
              if (right.shortEffectiveness != null || left.shortEffectiveness != null) ...[
                HandComparisonRow('Corta', right.shortEffectiveness, left.shortEffectiveness),
                HandComparisonRow('Media', right.mediumEffectiveness, left.mediumEffectiveness),
                HandComparisonRow('Larga', right.longEffectiveness, left.longEffectiveness),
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
                    Text(e.description.isEmpty ? e.kind.title : e.description,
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

const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

String _fmtDate(DateTime? d) => d == null ? '-' : '${d.day} ${_months[d.month - 1]} ${d.year}';
String _fmtShort(DateTime d) => '${d.day} ${_months[d.month - 1]}';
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
              icon: t >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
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
      MySaremasResult _ => 'puntaje',
      _ => 'efectividad',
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
                Text(result.description.isEmpty ? result.kind.title : result.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: AppType.body, fontWeight: FontWeight.bold)),
                const SizedBox(height: AppSpace.s4),
                Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  MacroTag(label: result.kind.short, color: color),
                  if (result.handSetup.isBoth || result.handSetup.hand != null)
                    MacroTag(
                      label: result.handSetup.isBoth
                          ? 'Ambas manos'
                          : EvaluationHandSetup.shortHand(result.handSetup.hand),
                      color: handColor(result.handSetup.isBoth ? null : result.handSetup.hand),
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
          Icon(Icons.chevron_right_rounded, color: AppColors.iconMuted),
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
          child: Text('Sin datos para graficar.', style: TextStyle(color: AppColors.textSecondary)),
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
        side('Izquierda', left, true),
        Container(
          width: 2,
          height: 52,
          margin: const EdgeInsets.symmetric(horizontal: AppSpace.s8),
          color: AppColors.surfaceVariant,
        ),
        side('Derecha', right, false),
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
