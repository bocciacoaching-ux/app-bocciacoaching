import 'dart:typed_data';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../shared/widgets/feature_tour.dart';
import 'package:provider/provider.dart';

import '../../../core/reports/report_file_saver.dart';
import '../../../core/reports/stats_pdf_builder.dart';
import '../../../core/reports/stats_report_models.dart';
import '../../../core/services/stats_report_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../data/providers/session_provider.dart';
import '../../../data/providers/team_provider.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/profile_menu_button.dart';
import '../../../shared/widgets/team_end_drawer.dart';
import '../../../shared/widgets/team_selector_chip.dart';
import 'strength_analytics_view.dart';
import 'team_overview_view.dart';
import 'strength_evaluations_view.dart';
import 'training_indicators_tab.dart';
import '../../../core/services/signature_service.dart';
import '../../../shared/widgets/signature_editor.dart';

import '../../../shared/widgets/app_notice.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
/// Estadisticas del equipo (entrenador) o del propio atleta (rol atleta),
/// con exportacion a PDF membreteado.
///
/// Pestanas del entrenador: Resumen, Fuerza, Direccion, SAREMAS+ y Atleta.
class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  // Recorrido de la pantalla («dónde está cada cosa»).
  final _kTeam = GlobalKey();
  final _kTabs = GlobalKey();
  final _kPdf = GlobalKey();
  final _overviewKeys = TeamOverviewTourKeys();
  final _overviewScroll = ScrollController();
  final _kIndicators = GlobalKey();
  final _kAthleteKpis = GlobalKey();
  final _kEvolution = GlobalKey();
  final _athleteScroll = ScrollController();

  List<TourStep> _tourSteps(bool isAthlete) => isAthlete
      ? [
          TourStep(
            target: _kIndicators,
            title: 'Tus entrenamientos',
            body: 'Cómo te fue en cada entrenamiento: aciertos y lanzamientos por técnica, con el informe de cada '
                'sesión.',
          ),
          TourStep(
            target: _kAthleteKpis,
            title: 'Tus números',
            body: 'Cuántas evaluaciones hiciste y tus últimos resultados de fuerza, dirección y SAREMAS+.',
          ),
          TourStep(
            target: _kEvolution,
            title: 'Tu evolución',
            body: 'Gráficos de cada prueba en el tiempo. Más abajo están dirección y SAREMAS+.',
          ),
          TourStep(
            target: _kPdf,
            title: 'Tu informe en PDF',
            body: 'Descarga tus estadísticas para guardarlas o compartirlas.',
          ),
        ]
      : [
          TourStep(
            target: _kTeam,
            title: 'Equipo activo',
            body: 'Todo lo que ves es de este equipo. Tócalo para cambiar de equipo.',
          ),
          TourStep(
            target: _kTabs,
            title: 'Pestañas',
            body: 'Resumen del equipo, cada evaluación (Fuerza, Dirección, SAREMAS+), Atleta para ver a uno en '
                'detalle y Entrenamiento para carga y sesiones.',
          ),
          // Las partes del Resumen (si el coach está en otra pestaña, se saltan).
          TourStep(
            target: _overviewKeys.period,
            title: 'Periodo',
            body: 'Elige qué tiempo mirar: los últimos 30 días, 3, 6 o 12 meses, o un rango de fechas.',
          ),
          TourStep(
            target: _overviewKeys.kpis,
            title: 'El equipo en números',
            body: 'Atletas activos, cumplimiento, horas, carga, bienestar y el promedio de cada prueba en ese periodo.',
          ),
          TourStep(
            target: _overviewKeys.alerts,
            title: 'Alertas del equipo',
            body: 'Lo que conviene revisar: atletas en riesgo, con carga alta o sin evaluar.',
          ),
          TourStep(
            target: _overviewKeys.semaphore,
            title: 'Semáforo del equipo',
            body: 'Cada atleta en todos los indicadores, en verde, amarillo o rojo. Toca uno para ver su detalle.',
          ),
          TourStep(
            target: _kPdf,
            title: 'Informe en PDF',
            body: 'Genera un informe con membrete eligiendo las secciones que quieres incluir.',
          ),
        ];

  void _startTour(bool isAthlete) => FeatureTour.start(context,
      id: isAthlete ? 'athlete_estadisticas' : 'coach_estadisticas',
      steps: _tourSteps(isAthlete),
      scroll: isAthlete ? _athleteScroll : _overviewScroll);

  @override
  void dispose() {
    _athleteScroll.dispose();
    _overviewScroll.dispose();
    super.dispose();
  }
  final StatsReportService _service = StatsReportService();

  // Informe del equipo.
  TeamReport? _report;
  String? _loadedTeamId;
  bool _loading = false;
  String? _error;

  // Pestana Fuerza: 0 = analisis, 1 = evaluaciones.
  int _strengthMode = 0;

  // Pestana Direccion / SAREMAS+: evaluacion elegida.
  EvaluationAthletes? _direction;
  bool _directionLoading = false;
  SaremasEvaluationStats? _saremas;
  bool _saremasLoading = false;

  // Pestana Atleta (o vista del rol atleta).
  String? _athleteId;
  AthleteReport? _athlete;
  bool _athleteLoading = false;

  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  Future<void> _init() async {
    final session = context.read<SessionProvider>().session;
    if (session == null) return;
    if (session.isAthlete) {
      await _loadAthlete(session.userId, session.fullName);
      return;
    }
    final teams = context.read<TeamProvider>();
    if (teams.selectedTeam == null) {
      await teams.fetchTeams(session.userId);
    }
    await _loadTeam();
  }

  Future<void> _loadTeam({bool force = false}) async {
    final team = context.read<TeamProvider>().selectedTeam;
    final session = context.read<SessionProvider>().session;
    if (team == null || session == null) return;
    if (!force && _loadedTeamId == team.teamId && (_report != null || _loading)) {
      return;
    }

    final teamChanged = _loadedTeamId != team.teamId;
    setState(() {
      _loading = true;
      _error = null;
      _loadedTeamId = team.teamId;
      if (teamChanged) {
        _report = null;
        _athlete = null;
        _athleteId = null;
        _direction = null;
        _saremas = null;
      }
    });
    try {
      final report = await _service.fetchTeamReport(
        teamId: team.teamId,
        teamName: team.nameTeam,
        coachId: session.userId,
      );
      if (!mounted || _loadedTeamId != team.teamId) return;
      setState(() {
        _report = report;
        _direction = report.lastDirection;
        _saremas = report.lastSaremas;
        _loading = false;
      });
      if (_athleteId != null) {
        await _loadAthlete(_athleteId!, _athlete?.athleteName ?? '');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'st.errorCargar'.tr;
      });
    }
  }

  Future<void> _loadAthlete(String athleteId, String name) async {
    setState(() {
      _athleteId = athleteId;
      _athleteLoading = true;
    });
    final report = await _service.fetchAthleteReport(
      athleteId: athleteId,
      athleteName: name,
      team: _report,
    );
    if (!mounted || _athleteId != athleteId) return;
    setState(() {
      _athlete = report;
      _athleteLoading = false;
    });
  }

  Future<void> _selectDirection(EvaluationSummary e) async {
    setState(() => _directionLoading = true);
    final data = await _service.directionEvaluation(e);
    if (!mounted) return;
    setState(() {
      _direction = data;
      _directionLoading = false;
    });
  }

  Future<void> _selectSaremas(EvaluationSummary e) async {
    setState(() => _saremasLoading = true);
    final data = await _service.saremasEvaluation(e);
    if (!mounted) return;
    setState(() {
      _saremas = data;
      _saremasLoading = false;
    });
  }

  // ════════════════════════════════════════════════════════════════════
  // EXPORTAR PDF
  // ════════════════════════════════════════════════════════════════════

  Future<void> _exportPdf() async {
    if (_exporting) return;
    final session = context.read<SessionProvider>().session;
    if (session == null) return;

    if (session.isAthlete) {
      final athlete = _athlete;
      if (athlete == null) {
        _snack('st.sinDatosExportar'.tr);
        return;
      }
      await _generate(
        () => StatsPdfBuilder().buildAthleteReport(athlete),
        'Estadisticas_${_slug(athlete.athleteName)}',
      );
      return;
    }

    final report = _report;
    if (report == null) {
      _snack('st.sinDatosExportar'.tr);
      return;
    }

    // Firma del entrenador (opcional) y su preferencia guardada.
    final signatures = SignatureService.instance;
    final signature = await signatures.get(session.userId);
    final includeDefault = await signatures.includeByDefault(session.userId);
    if (!mounted) return;

    final options = await _askExportOptions(
      userId: session.userId,
      signature: signature,
      includeSignature: includeDefault,
    );
    if (options == null || options.sections.isEmpty) return;
    if (options.signature != null) {
      await signatures.setIncludeByDefault(session.userId, options.includeSignature);
    }

    final sections = options.sections;
    final withAthlete = sections.contains(StatsPdfSection.atleta);
    if (withAthlete && _athlete == null) {
      _snack('st.eligeAtletaIncluir'.tr);
      return;
    }
    final pdfSignature = options.includeSignature && options.signature != null
        ? StatsPdfSignature(image: options.signature!, name: session.fullName.trim())
        : null;
    await _generate(
      () => StatsPdfBuilder().buildTeamReport(
        report,
        sections: sections.toSet(),
        athlete: withAthlete ? _athlete : null,
        signature: pdfSignature,
      ),
      'Estadisticas_${_slug(report.teamName)}',
    );
  }

  Future<_ExportOptions?> _askExportOptions({
    required String userId,
    required Uint8List? signature,
    required bool includeSignature,
  }) {
    final selected = <StatsPdfSection>{
      StatsPdfSection.resumen,
      StatsPdfSection.fuerza,
      StatsPdfSection.direccion,
      StatsPdfSection.saremas,
      if (_athlete != null) StatsPdfSection.atleta,
    };
    var sig = signature;
    var include = includeSignature && signature != null;

    return showDialog<_ExportOptions>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('st.exportarTitulo'.tr),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'st.eligeSecciones'.tr,
                    style: Theme.of(ctx)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: AppSpace.s8),
                  for (final s in StatsPdfSection.values)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      activeColor: AppColors.primary,
                      value: selected.contains(s),
                      enabled: s != StatsPdfSection.atleta || _athlete != null,
                      title: Text(s == StatsPdfSection.atleta && _athlete != null
                          ? '${_secTr(s)}: ${_athlete!.athleteName}'
                          : _secTr(s)),
                      subtitle: s == StatsPdfSection.atleta && _athlete == null
                          ? Text('st.eligeAtletaTab'.tr)
                          : null,
                      onChanged: (v) => setLocal(() {
                        if (v == true) {
                          selected.add(s);
                        } else {
                          selected.remove(s);
                        }
                      }),
                    ),
                  const Divider(height: 24),
                  // ── Firma del entrenador ─────────────────────────
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: include,
                    onChanged: sig == null ? null : (v) => setLocal(() => include = v),
                    title: Text('st.incluirFirma'.tr),
                    subtitle: Text(sig == null
                        ? 'st.sinFirma'.tr
                        : 'st.conFirma'.tr),
                  ),
                  Row(
                    children: [
                      if (sig != null)
                        Container(
                          height: 48,
                          width: 140,
                          padding: const EdgeInsets.all(AppSpace.s4),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Image.memory(sig!, fit: BoxFit.contain, semanticLabel: 'st.firma'.tr),
                        ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () async {
                          final updated = await showSignatureEditor(ctx, userId: userId);
                          setLocal(() {
                            sig = updated;
                            include = updated != null;
                          });
                        },
                        icon: const Icon(Icons.draw_outlined, size: 18),
                        label: Text(sig == null ? 'st.cargarFirma'.tr : 'st.cambiarFirma'.tr),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('comun.cancelar'.tr),
            ),
            AppButton.primary(onPressed: selected.isEmpty
                  ? null
                  : () => Navigator.pop(
                        ctx,
                        _ExportOptions(
                          sections: StatsPdfSection.values.where(selected.contains).toList(),
                          includeSignature: include && sig != null,
                          signature: sig,
                        ),
                      ), icon: const Icon(Icons.picture_as_pdf_outlined, size: 18), child: Text('st.generarPdf'.tr)),
          ],
        ),
      ),
    );
  }

  Future<void> _generate(
      Future<Uint8List> Function() build, String baseName) async {
    setState(() => _exporting = true);
    try {
      final bytes = await build();
      final now = DateTime.now();
      final stamp = '${now.year}${now.month.toString().padLeft(2, '0')}'
          '${now.day.toString().padLeft(2, '0')}';
      final fileName = '${baseName}_$stamp.pdf';
      final path = await saveReportFile(bytes, fileName);
      if (!mounted) return;
      if (reportDownloadsDirectly || path == null) {
        _snack('hx.descargado'.trParams({'f': fileName}));
      } else {
        _showSavedSheet(path, fileName);
      }
    } catch (e) {
      debugPrint('[Statistics] Error generando PDF: $e');
      if (mounted) _snack('st.noPdf'.tr);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _showSavedSheet(String path, String fileName) {
    showAppModal<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.s16, 0, AppSpace.s16, AppSpace.s16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('st.informeGenerado'.tr,
                  style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold)),
              const SizedBox(height: AppSpace.s4),
              Text(fileName,
                  style: TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: AppSpace.s12),
              ListTile(
                leading: Icon(Icons.open_in_new, color: AppColors.primary),
                title: Text('st.abrirPdf'.tr),
                onTap: () async {
                  Navigator.pop(ctx);
                  final ok = await openReportFile(path);
                  if (!ok && mounted) {
                    _snack('st.sinAppPdf'.tr);
                  }
                },
              ),
              ListTile(
                leading: Icon(Icons.share_outlined, color: AppColors.primary),
                title: Text('hx.compartir'.tr),
                onTap: () {
                  Navigator.pop(ctx);
                  shareReportFile(path, text: 'st.informeEstadisticas'.tr);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(AppNotice.snackBar(message));
  }

  // ════════════════════════════════════════════════════════════════════
  // BUILD
  // ════════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final isAthlete =
        context.watch<SessionProvider>().session?.isAthlete ?? false;
    final teamProvider = context.watch<TeamProvider>();
    final selected = teamProvider.selectedTeam;

    // Si el equipo cambio por otra via (drawer lateral), recargar.
    if (!isAthlete &&
        selected != null &&
        selected.teamId != _loadedTeamId &&
        !_loading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadTeam();
      });
    }

    final exportButton = IconButton(
      key: _kPdf,
      tooltip: 'st.exportarPdf'.tr,
      onPressed: _exporting ? null : _exportPdf,
      icon: _exporting
          ? SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: AppColors.primary),
            )
          : Icon(Icons.picture_as_pdf_outlined, color: AppColors.primary),
    );

    final scaffold = AppScaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        title: isAthlete
            ? Text('st.misEstadisticas'.tr,
                style: TextStyle(
                    color: AppColors.textStrong, fontWeight: FontWeight.bold, fontSize: AppType.titleSm))
            : TeamSelectorChip(
                chipKey: _kTeam,
                teamName: selected?.nameTeam ?? 'Sin equipo',
                teamFlag: selected?.flag ?? '',
                teamSubtitle: selected?.country ?? '',
                teamImageUrl: selected?.image,
                onTap: () => _scaffoldKey.currentState?.openEndDrawer(),
              ),
        actions: [
          FeatureTourButton(onPressed: () => _startTour(isAthlete)),
          exportButton,
          const ProfileMenuButton(),
          const SizedBox(width: AppSpace.s8),
        ],
        bottom: isAthlete
            ? null
            : TabBar(
                key: _kTabs,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                labelColor: AppColors.primary,
                unselectedLabelColor: AppColors.textSecondary,
                indicatorColor: AppColors.primary,
                tabs: [
                  Tab(text: 'st.tabResumen'.tr),
                  Tab(text: 'tablero.fuerza'.tr),
                  Tab(text: 'tablero.direccion'.tr),
                  const Tab(text: 'SAREMAS+'),
                  Tab(text: 'tablero.atleta'.tr),
                  Tab(text: 'menu.entrenamiento'.tr),
                ],
              ),
      ),
      drawer: AppDrawer(
        activeRoute: AppDrawerRoute.estadisticas,
        teamName: selected?.nameTeam ?? 'Sin equipo',
        teamFlag: '',
      ),
      endDrawer: isAthlete
          ? null
          : TeamEndDrawer(
              // El cambio de equipo lo detecta `build` y recarga el informe.
              onTeamSelected: (team) => teamProvider.selectTeam(team),
            ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: ResponsiveUtils.constrainedContainer(
          child: FeatureTourAutoStart(
            // La clave cambia con el rol para no mezclar los recorridos.
            key: ValueKey(isAthlete),
            id: isAthlete ? 'athlete_estadisticas' : 'coach_estadisticas',
            ready: isAthlete ? _athlete != null : _report != null,
            steps: () => _tourSteps(isAthlete),
            scroll: isAthlete ? _athleteScroll : _overviewScroll,
            child: isAthlete ? _athleteSelfBody() : _coachBody(selected == null),
          ),
        ),
      ),
    );

    return isAthlete
        ? scaffold
        : DefaultTabController(length: 6, child: scaffold);
  }

  Widget _coachBody(bool noTeam) {
    if (noTeam) {
      return _EmptyState(
        icon: Icons.groups_outlined,
        message: 'st.eligeEquipoVer'.tr,
      );
    }
    if (_loading && _report == null) {
      return Center(
          child: CircularProgressIndicator(color: AppColors.primary));
    }
    if (_error != null && _report == null) {
      return _EmptyState(
        icon: Icons.cloud_off_outlined,
        message: _error!,
        actionLabel: 'ent.reintentar'.tr,
        onAction: () => _loadTeam(force: true),
      );
    }
    final r = _report;
    if (r == null) return const SizedBox.shrink();

    return TabBarView(
      children: [
        // Resumen transversal: entrenamiento, bienestar y pruebas del período.
        TeamOverviewView(
          teamId: r.teamId,
          onAthleteTap: _goToAthlete,
          controller: _overviewScroll,
          tourKeys: _overviewKeys,
        ),
        _fuerzaTab(r),
        _scroll(_direccionTab(r)),
        _scroll(_saremasTab(r)),
        _scroll(_atletaTab(r)),
        // Indicadores de las sesiones por componente técnico (equipo o atleta).
        TrainingIndicatorsTab(
          key: ValueKey('training-${r.teamId}'),
          teamId: r.teamId,
          teamName: r.teamName,
        ),
      ],
    );
  }

  Widget _scroll(List<Widget> children) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => _loadTeam(force: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s24 + bottom),
        children: [
          if (_loading) LinearProgressIndicator(color: AppColors.primary),
          ...children,
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────────────────────
  // RESUMEN
  // ──────────────────────────────────────────────────────────────────

  void _goToAthlete(String id, String name) {
    if (id.isEmpty) return;
    DefaultTabController.maybeOf(_scaffoldKey.currentContext ?? context)
        ?.animateTo(4);
    _loadAthlete(id, name);
  }

  // ──────────────────────────────────────────────────────────────────
  // FUERZA
  // ──────────────────────────────────────────────────────────────────

  Widget _fuerzaTab(TeamReport r) {
    final toggle = Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, 0),
      child: SegmentedButton<int>(
        segments: [
          ButtonSegment(
              value: 0,
              icon: Icon(Icons.bar_chart_outlined),
              label: Text('st.analisis'.tr)),
          ButtonSegment(
              value: 1,
              icon: Icon(Icons.list_alt_outlined),
              label: Text('menu.evaluaciones'.tr)),
        ],
        selected: {_strengthMode},
        onSelectionChanged: (s) => setState(() => _strengthMode = s.first),
      ),
    );

    if (_strengthMode == 1) {
      return Column(
        children: [
          toggle,
          Expanded(child: StrengthEvaluationsView(teamId: r.teamId)),
        ],
      );
    }

    return Column(
      children: [
        toggle,
        // Análisis con cada lanzamiento: filtros por atleta, período y mano.
        Expanded(child: StrengthAnalyticsView(teamId: r.teamId)),
      ],
    );
  }

  // ──────────────────────────────────────────────────────────────────
  // DIRECCION
  // ──────────────────────────────────────────────────────────────────

  List<Widget> _direccionTab(TeamReport r) {
    if (r.directionEvaluations.isEmpty) {
      return [
        _EmptyState(
          icon: Icons.explore_outlined,
          message: 'st.sinEvalDireccion'.tr,
          compact: true,
        ),
      ];
    }
    final d = _direction;
    final avg = d?.averages;
    final totalDev = (d?.deviatedLeft ?? 0) + (d?.deviatedRight ?? 0);
    return [
      _EvaluationPicker(
        evaluations: r.directionEvaluations,
        selectedId: d?.evaluation.id,
        loading: _directionLoading,
        onChanged: _selectDirection,
      ),
      const SizedBox(height: AppSpace.s12),
      if (d == null || d.athletes.isEmpty)
        _InlineEmpty('st.sinResultadosEval'.tr)
      else ...[
        _KpiGrid(children: [
          _Kpi('sx.efectividad'.tr, pct(avg!.effectiveness),
              Icons.check_circle_outline,
              color: AppColors.chart3),
          _Kpi('Precisión', pct(avg.accuracy), Icons.gps_fixed),
          _Kpi('Desv. izquierda', '${d.deviatedLeft}', Icons.west,
              color: AppColors.chart1),
          _Kpi('Desv. derecha', '${d.deviatedRight}', Icons.east,
              color: AppColors.distanceLong),
          _Kpi('Atletas', '${d.athletes.length}', Icons.groups_outlined),
        ]),
        _SectionCard(
          title: 'st.tendenciaDesv'.tr,
          subtitle: totalDev == 0
              ? 'st.sinDesviados'.tr
              : 'st.totalDesviados'.trParams({'n': '$totalDev'}),
          child: _DeviationBar(left: d.deviatedLeft, right: d.deviatedRight),
        ),
        _SectionCard(
          title: 'st.rendimientoDistancia'.tr,
          child: _DistanceChart(
            effectiveness: avg.effectivenessByDistance,
            accuracy: avg.accuracyByDistance,
          ),
        ),
        _SectionCard(
          title: 'st.rankingEfectividad'.tr,
          child: _HBarList(items: [
            for (final at in d.athletes)
              _BarItem(at.athleteName, at.effectiveness, 100,
                  pct(at.effectiveness), AppColors.primary),
          ]),
        ),
        _SectionCard(
          title: 'st.detalleAtleta'.tr,
          child: _DataTableCard(
            headers: [
              'tablero.atleta'.tr,
              'sx.efectividad'.tr,
              'sx.precision'.tr,
              'st.efectivos'.tr,
              'st.fallidos'.tr,
              'st.desvIzq'.tr,
              'st.desvDer'.tr,
            ],
            rows: [
              for (final at in d.athletes)
                [
                  at.athleteName,
                  pct(at.effectiveness),
                  pct(at.accuracy),
                  '${at.effectiveThrows}',
                  '${at.failedThrows}',
                  '${at.deviatedLeft} (${pct(at.deviatedLeftPct, decimals: 0)})',
                  '${at.deviatedRight} (${pct(at.deviatedRightPct, decimals: 0)})',
                ],
            ],
          ),
        ),
      ],
    ];
  }

  // ──────────────────────────────────────────────────────────────────
  // SAREMAS+
  // ──────────────────────────────────────────────────────────────────

  List<Widget> _saremasTab(TeamReport r) {
    final t = r.saremas;
    if (t.isEmpty && r.saremasEvaluations.isEmpty) {
      return [
        _EmptyState(
          icon: Icons.track_changes_outlined,
          message: 'st.sinEvalSaremas'.tr,
          compact: true,
        ),
      ];
    }
    final s = _saremas;
    return [
      _KpiGrid(children: [
        _Kpi('Evaluaciones', '${t.totalEvaluations}', Icons.assignment_outlined),
        _Kpi('Completadas', '${t.completedEvaluations}', Icons.task_alt,
            color: AppColors.chart3),
        _Kpi('Promedio equipo', num1(t.averageTeamScore), Icons.insights,
            color: AppColors.distanceMedium),
        _Kpi('Atletas', '${t.athletes.length}', Icons.groups_outlined),
      ]),
      if (t.athletes.isNotEmpty) ...[
        _SectionCard(
          title: 'st.puntajePromAtleta'.tr,
          child: _HBarList(items: [
            for (final at in t.athletes)
              _BarItem(
                at.athleteName,
                at.averageScore,
                _max(t.athletes.map((e) => e.averageScore)),
                num1(at.averageScore),
                AppColors.distanceMedium,
                onTap: () => _goToAthlete(at.athleteId, at.athleteName),
              ),
          ]),
        ),
        _SectionCard(
          title: 'st.resumenAtleta'.tr,
          child: _DataTableCard(
            headers: [
              'tablero.atleta'.tr,
              'menu.evaluaciones'.tr,
              'st.promedio'.tr,
              'st.mejor'.tr,
              'st.ultima'.tr,
            ],
            rows: [
              for (final at in t.athletes)
                [
                  at.athleteName,
                  '${at.evaluationsCompleted}',
                  num1(at.averageScore),
                  at.bestScore?.toString() ?? '-',
                  formatShortDate(at.lastEvaluationDate),
                ],
            ],
          ),
        ),
      ],
      if (r.saremasEvaluations.isNotEmpty) ...[
        const SizedBox(height: AppSpace.s8),
        _EvaluationPicker(
          evaluations: r.saremasEvaluations,
          selectedId: s?.evaluation.id,
          loading: _saremasLoading,
          onChanged: _selectSaremas,
        ),
        const SizedBox(height: AppSpace.s12),
        if (s == null)
          _InlineEmpty('st.sinEstadisticasEval'.tr)
        else ...[
          _KpiGrid(children: [
            _Kpi(
                'sx.puntajeTotal'.tr,
                '${num1(s.totalScore, decimals: 0)}/'
                    '${num1(s.maxPossibleScore, decimals: 0)}',
                Icons.emoji_events_outlined),
            _Kpi('Logro', pct(s.scorePct), Icons.percent,
                color: AppColors.chart3),
            _Kpi('st.promPorLanz'.tr, num1(s.averageScore, decimals: 2),
                Icons.analytics_outlined),
            _Kpi('sx.lanzamientos'.tr, '${s.throwsCompleted}',
                Icons.sports_handball_outlined),
            if (s.averageDistance != null)
              _Kpi('st.distanciaMedia'.tr, '${num1(s.averageDistance, decimals: 2)} m',
                  Icons.straighten),
          ]),
          if (s.byDiagonal.isNotEmpty)
            _SectionCard(
              title: 'st.promPorDiagonal'.tr,
              child: _HBarList(items: [
                for (final b in s.byDiagonal)
                  _BarItem(prettyStatsKey(b.key), b.average, 4,
                      num1(b.average, decimals: 2), AppColors.primary),
              ]),
            ),
          if (s.byComponent.isNotEmpty)
            _SectionCard(
              title: 'st.promPorComponente'.tr,
              child: _HBarList(items: [
                for (final b in s.byComponent)
                  _BarItem(prettyStatsKey(b.key), b.average, 4,
                      num1(b.average, decimals: 2), AppColors.distanceMedium),
              ]),
            ),
          if (s.byBlock.isNotEmpty)
            _SectionCard(
              title: 'st.puntajePorBloque'.tr,
              child: _DataTableCard(
                headers: ['st.bloque'.tr, 'st.total'.tr, 'st.promedio'.tr],
                rows: [
                  for (final b in s.byBlock)
                    [
                      prettyStatsKey(b.key),
                      num1(b.total, decimals: 0),
                      num1(b.average, decimals: 2),
                    ],
                ],
              ),
            ),
          if (s.failureTags.isNotEmpty)
            _SectionCard(
              title: 'st.causasFrecuentes'.tr,
              child: _HBarList(items: [
                for (final f in s.failureTags.take(10))
                  _BarItem(prettyStatsKey(f.key), f.value.toDouble(),
                      s.failureTags.first.value.toDouble(), '${f.value}',
                      AppColors.chart4),
              ]),
            ),
        ],
      ],
    ];
  }

  // ──────────────────────────────────────────────────────────────────
  // ATLETA
  // ──────────────────────────────────────────────────────────────────

  List<Widget> _atletaTab(TeamReport r) {
    final athletes = r.knownAthletes;
    if (athletes.isEmpty) {
      return [
        _EmptyState(
          icon: Icons.person_search_outlined,
          message: 'st.sinAtletasEval'.tr,
          compact: true,
        ),
      ];
    }
    final ids = athletes.map((e) => e.key).toSet();
    return [
      DropdownButtonFormField<String>(
        key: ValueKey('athlete-${r.teamId}-$_athleteId'),
        initialValue: ids.contains(_athleteId) ? _athleteId : null,
        isExpanded: true,
        decoration: _fieldDecoration('tablero.atleta'.tr),
        hint: Text('st.eligeAtleta'.tr),
        items: [
          for (final a in athletes)
            DropdownMenuItem(value: a.key, child: Text(a.value)),
        ],
        onChanged: (id) {
          if (id == null) return;
          final name = athletes.firstWhere((e) => e.key == id).value;
          _loadAthlete(id, name);
        },
      ),
      const SizedBox(height: AppSpace.s12),
      if (_athleteId == null)
        _InlineEmpty('st.eligeAtletaInforme'.tr)
      else if (_athleteLoading && _athlete == null)
        Padding(
          padding: EdgeInsets.all(AppSpace.s32),
          child: Center(
              child: CircularProgressIndicator(color: AppColors.primary)),
        )
      else if (_athlete != null) ...[
        if (_athleteLoading)
          LinearProgressIndicator(color: AppColors.primary),
        ..._athleteContent(_athlete!),
      ],
    ];
  }

  Widget _athleteSelfBody() {
    final bottom = MediaQuery.of(context).padding.bottom;
    final session = context.read<SessionProvider>().session;
    if (_athlete == null) {
      return _athleteLoading
          ? Center(
              child: CircularProgressIndicator(color: AppColors.primary))
          : _EmptyState(
              icon: Icons.insights_outlined,
              message: 'st.sinEstadisticas'.tr,
            );
    }
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => _loadAthlete(
          session?.userId ?? _athleteId ?? '', session?.fullName ?? ''),
      child: ListView(
        controller: _athleteScroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s24 + bottom),
        children: _athleteContent(_athlete!),
      ),
    );
  }

  List<Widget> _athleteContent(AthleteReport a) {
    final d = a.dashboard;
    // Las claves del recorrido solo van en «Mis estadísticas» del atleta.
    final self = context.read<SessionProvider>().session?.isAthlete ?? false;
    return [
      _AthleteHeader(name: a.athleteName, dashboard: d),
      const SizedBox(height: AppSpace.s12),
      // Indicadores de entrenamiento del propio atleta (por componente técnico).
      if (self)
        Padding(
          key: _kIndicators,
          padding: const EdgeInsets.only(bottom: AppSpace.s12),
          child: Card(
            elevation: AppElevation.none,
            color: AppColors.primary10,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
            child: ListTile(
              leading: Icon(Icons.fitness_center_rounded, color: AppColors.primary),
              title: Text('st.misIndicadores'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('st.misIndicadoresSub'.tr),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => Scaffold(
                  backgroundColor: AppColors.background,
                  appBar: AppBar(
                    backgroundColor: AppColors.surface,
                    elevation: AppElevation.none,
                    title: Text('st.misIndicadores'.tr),
                  ),
                  body: TrainingIndicatorsTab(
                    teamId: null,
                    teamName: a.athleteName,
                    fixedAthleteId: context.read<SessionProvider>().session!.userId,
                  ),
                ),
              )),
            ),
          ),
        ),
      KeyedSubtree(key: self ? _kAthleteKpis : null, child: _KpiGrid(children: [
        _Kpi('st.evalFuerza'.tr, '${d.strengthEvaluations}',
            Icons.fitness_center_outlined),
        _Kpi('st.ultimaFuerza'.tr, pct(d.strengthLastScore), Icons.bolt_outlined,
            color: AppColors.distanceShort),
        _Kpi('st.efectividadMedia'.tr, pct(d.strengthAverageEffectiveness),
            Icons.check_circle_outline,
            color: AppColors.chart3),
        _Kpi('st.evalDireccion'.tr, '${d.directionEvaluations}',
            Icons.explore_outlined),
        _Kpi('st.ultimaDireccion'.tr, pct(d.directionLastScore), Icons.near_me,
            color: AppColors.distanceMedium),
        _Kpi('st.evalSaremas'.tr, '${d.saremasEvaluations}',
            Icons.track_changes_outlined),
        _Kpi('st.ultimoSaremas'.tr, d.saremasLastTotalScore?.toString() ?? '-',
            Icons.emoji_events_outlined,
            color: AppColors.distanceLong),
        _Kpi('st.promSaremas'.tr, num1(d.saremasAverageScore),
            Icons.insights_outlined),
      ])),
      if (a.lastStrength != null)
        _SectionCard(
          title: 'st.ultimoFuerzaDist'.tr,
          child: _DistanceChart(
            effectiveness: a.lastStrength!.effectivenessByDistance,
            accuracy: a.lastStrength!.accuracyByDistance,
          ),
        ),
      _SectionCard(
        key: self ? _kEvolution : null,
        title: 'st.evolucionFuerza'.tr,
        subtitle: a.strengthHistory.length >= 2
            ? 'st.variacionEfect'.trParams({'v': '${a.strengthTrend >= 0 ? '+' : ''}${a.strengthTrend.toStringAsFixed(1)}'})
            : null,
        child: a.strengthHistory.isEmpty
            ? _InlineEmpty('st.sinEvalFuerza'.tr)
            : _LineChartCard(
                labels: [
                  for (var k = 0; k < a.strengthHistory.length; k++)
                    a.strengthHistory[k].date != null
                        ? formatShortDate(a.strengthHistory[k].date)
                        : 'st.evalN'.trParams({'n': '${k + 1}'}),
                ],
                series: [
                  _Series(
                      'sx.efectividad'.tr,
                      a.strengthHistory.map((e) => e.effectiveness).toList(),
                      AppColors.primary),
                  _Series(
                      'sx.precision'.tr,
                      a.strengthHistory.map((e) => e.accuracy).toList(),
                      AppColors.distanceMedium),
                ],
                maxY: 100,
                suffix: '%',
              ),
      ),
      _SectionCard(
        title: 'st.evolucionSaremas'.tr,
        subtitle: a.saremas.points.isEmpty
            ? null
            : 'st.promedioGeneral'.trParams({'v': num1(a.saremas.overallAverage), 't': _trendText(a.saremas.trend)}),
        child: a.saremas.points.isEmpty
            ? _InlineEmpty('st.sinEvalSaremasPunto'.tr)
            : _LineChartCard(
                labels: a.saremas.points
                    .map((p) => formatShortDate(p.date))
                    .toList(),
                series: [
                  _Series(
                      'sx.puntajeTotal'.tr,
                      a.saremas.points
                          .map((p) => p.totalScore.toDouble())
                          .toList(),
                      AppColors.distanceLong),
                ],
                maxY: 140,
              ),
      ),
    ];
  }

  // ──────────────────────────────────────────────────────────────────
  // UTILIDADES
  // ──────────────────────────────────────────────────────────────────

  static String _secTr(StatsPdfSection s) => switch (s) {
        StatsPdfSection.resumen => 'st.secResumen'.tr,
        StatsPdfSection.fuerza => 'st.secFuerza'.tr,
        StatsPdfSection.direccion => 'st.secDireccion'.tr,
        StatsPdfSection.saremas => 'SAREMAS+',
        StatsPdfSection.atleta => 'st.secAtleta'.tr,
      };

  static String _trendText(double t) {
    if (t > 0.05) return 'st.tendenciaMejora'.tr;
    if (t < -0.05) return 'st.tendenciaDescenso'.tr;
    return 'st.tendenciaEstable'.tr;
  }

  static double _max(Iterable<double> values) {
    if (values.isEmpty) return 1;
    final m = values.reduce((a, b) => a > b ? a : b);
    return m <= 0 ? 1 : m;
  }

  static String _slug(String s) {
    final cleaned = s
        .replaceAll(RegExp(r'[^A-Za-z0-9áéíóúÁÉÍÓÚñÑ _-]'), '')
        .trim()
        .replaceAll(RegExp(r'\s+'), '_');
    return cleaned.isEmpty ? 'informe' : cleaned;
  }
}

/// Opciones elegidas en el diálogo de exportación.
class _ExportOptions {
  final List<StatsPdfSection> sections;
  final bool includeSignature;
  final Uint8List? signature;
  const _ExportOptions({required this.sections, required this.includeSignature, this.signature});
}

InputDecoration _fieldDecoration(String label) => InputDecoration(
      labelText: label,
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: AppColors.border),
      ),
    );

// ════════════════════════════════════════════════════════════════════
// WIDGETS
// ════════════════════════════════════════════════════════════════════

class _Kpi extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  _Kpi(this.label, this.value, this.icon,
      {Color? color}) : color = color ?? AppColors.primary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: AppType.bodyLg,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textStrong)),
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: AppType.caption, color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiGrid extends StatelessWidget {
  final List<Widget> children;
  const _KpiGrid({required this.children});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 1000
          ? 5
          : c.maxWidth >= 720
              ? 4
              : c.maxWidth >= 480
                  ? 3
                  : 2;
      const gap = 10.0;
      final w = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final k in children) SizedBox(width: w, child: k)],
      );
    });
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;

  const _SectionCard({super.key, required this.title, this.subtitle, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: AppSpace.s12),
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: TextStyle(
                  fontSize: AppType.body,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textStrong)),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpace.s2),
            Text(subtitle!,
                style: TextStyle(
                    fontSize: AppType.label, color: AppColors.textSecondary)),
          ],
          const SizedBox(height: AppSpace.s12),
          child,
        ],
      ),
    );
  }
}

class _BarItem {
  final String label;
  final double value;
  final double max;
  final String display;
  final Color color;
  final VoidCallback? onTap;

  const _BarItem(this.label, this.value, this.max, this.display, this.color,
      {this.onTap});
}

class _HBarList extends StatelessWidget {
  final List<_BarItem> items;
  const _HBarList({required this.items});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final it in items)
          InkWell(
            onTap: it.onTap,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: Tooltip(
              message: '${it.label}: ${it.display}',
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 130,
                      child: Text(it.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: AppType.label, color: AppColors.textPrimary)),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.xs),
                        child: Stack(
                          children: [
                            Container(height: 12, color: AppColors.background),
                            FractionallySizedBox(
                              alignment: Alignment.centerLeft,
                              widthFactor: it.max <= 0
                                  ? 0
                                  : (it.value / it.max).clamp(0.0, 1.0),
                              child:
                                  Container(height: 12, color: it.color),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpace.s8),
                    SizedBox(
                      width: 56,
                      child: Text(it.display,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                              fontSize: AppType.label,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary)),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  final String label;
  final Color color;
  const _LegendDot(this.label, this.color);

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
                color: color, borderRadius: BorderRadius.circular(AppRadius.xs)),
          ),
          const SizedBox(width: AppSpace.s6),
          Text(label,
              style:
                  TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ],
      );
}

/// Efectividad y precision por distancia (barras agrupadas).
class _DistanceChart extends StatelessWidget {
  final DistanceTriple effectiveness;
  final DistanceTriple accuracy;

  const _DistanceChart({required this.effectiveness, required this.accuracy});

  static List<String> get _names => ['ev.distCorta'.tr, 'ev.distMedia'.tr, 'ev.distLarga'.tr];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(spacing: AppSpace.s16, children: [
          _LegendDot('sx.efectividad'.tr, AppColors.primary),
          _LegendDot('sx.precision'.tr, AppColors.secondary),
        ]),
        const SizedBox(height: AppSpace.s12),
        SizedBox(
          height: 200,
          child: BarChart(
            BarChartData(
              maxY: 100,
              minY: 0,
              alignment: BarChartAlignment.spaceAround,
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: 25,
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: AppColors.border, strokeWidth: 1),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles:
                    AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles:
                    AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 36,
                    interval: 25,
                    getTitlesWidget: (v, meta) => Text('${v.toInt()}%',
                        style: TextStyle(
                            fontSize: AppType.caption, color: AppColors.textSecondary)),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 26,
                    getTitlesWidget: (v, meta) => Padding(
                      padding: const EdgeInsets.only(top: AppSpace.s6),
                      child: Text(_names[v.toInt().clamp(0, 2)],
                          style: TextStyle(
                              fontSize: AppType.label, color: AppColors.textPrimary)),
                    ),
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipItem: (group, gi, rod, ri) => BarTooltipItem(
                    '${ri == 0 ? 'sx.efectividad'.tr : 'sx.precision'.tr}\n'
                    '${rod.toY.toStringAsFixed(1)}%',
                    const TextStyle(fontFamily: AppType.fontFamily, color: Colors.white, fontSize: AppType.label),
                  ),
                ),
              ),
              barGroups: [
                for (var k = 0; k < 3; k++)
                  BarChartGroupData(
                    x: k,
                    barsSpace: 4,
                    barRods: [
                      BarChartRodData(
                        toY: effectiveness.values[k].clamp(0, 100).toDouble(),
                        color: AppColors.primary,
                        width: 18,
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(AppRadius.xs)),
                      ),
                      BarChartRodData(
                        toY: accuracy.values[k].clamp(0, 100).toDouble(),
                        color: AppColors.secondary,
                        width: 18,
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(AppRadius.xs)),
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

class _Series {
  final String name;
  final List<double> values;
  final Color color;
  const _Series(this.name, this.values, this.color);
}

class _LineChartCard extends StatelessWidget {
  final List<String> labels;
  final List<_Series> series;
  final double maxY;
  final String suffix;

  const _LineChartCard({
    required this.labels,
    required this.series,
    required this.maxY,
    this.suffix = '',
  });

  @override
  Widget build(BuildContext context) {
    final dataMax = series
        .expand((s) => s.values)
        .fold<double>(0, (a, b) => a > b ? a : b);
    final top = dataMax > maxY ? dataMax * 1.1 : maxY;
    final step = labels.length > 8 ? (labels.length / 6).ceil() : 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (series.length > 1) ...[
          Wrap(spacing: AppSpace.s16, children: [
            for (final s in series) _LegendDot(s.name, s.color),
          ]),
          const SizedBox(height: AppSpace.s12),
        ],
        SizedBox(
          height: 220,
          child: LineChart(
            LineChartData(
              minY: 0,
              maxY: top,
              minX: 0,
              maxX: (labels.length - 1).clamp(1, 1000).toDouble(),
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: top / 4,
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: AppColors.border, strokeWidth: 1),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles:
                    AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles:
                    AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 38,
                    interval: top / 4,
                    getTitlesWidget: (v, meta) => Text(
                        '${v.toStringAsFixed(0)}$suffix',
                        style: TextStyle(
                            fontSize: AppType.caption, color: AppColors.textSecondary)),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: 1,
                    reservedSize: 28,
                    getTitlesWidget: (v, meta) {
                      final i = v.round();
                      if (v != i.toDouble() ||
                          i < 0 ||
                          i >= labels.length ||
                          i % step != 0) {
                        return const SizedBox.shrink();
                      }
                      // La primera y la última fecha se corren hacia adentro
                      // para que no se corten en el borde del gráfico.
                      return SideTitleWidget(
                        axisSide: meta.axisSide,
                        space: AppSpace.s6,
                        fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                        child: Text(labels[i],
                            style: TextStyle(
                                fontSize: AppType.caption,
                                color: AppColors.textSecondary)),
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
                        '${series[s.barIndex].name}: '
                        '${s.y.toStringAsFixed(1)}$suffix',
                        const TextStyle(fontFamily: AppType.fontFamily, color: Colors.white, fontSize: AppType.label),
                      ),
                  ],
                ),
              ),
              lineBarsData: [
                for (final s in series)
                  LineChartBarData(
                    spots: [
                      for (var k = 0; k < s.values.length; k++)
                        FlSpot(k.toDouble(), s.values[k]),
                    ],
                    isCurved: true,
                    preventCurveOverShooting: true,
                    color: s.color,
                    barWidth: 2.5,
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

class _DeviationBar extends StatelessWidget {
  final int left;
  final int right;
  const _DeviationBar({required this.left, required this.right});

  @override
  Widget build(BuildContext context) {
    final total = left + right;
    final lf = total == 0 ? 0.5 : left / total;
    return Column(
      children: [
        Row(
          children: [
            Icon(Icons.west, size: 16, color: AppColors.chart1),
            const SizedBox(width: AppSpace.s4),
            Text('st.izquierdaN'.trParams({'n': '$left'}),
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const Spacer(),
            Text('st.derechaN'.trParams({'n': '$right'}),
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(width: AppSpace.s4),
            Icon(Icons.east, size: 16, color: AppColors.distanceLong),
          ],
        ),
        const SizedBox(height: AppSpace.s8),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: SizedBox(
            height: 16,
            child: total == 0
                ? Container(color: AppColors.surfaceVariant)
                : Row(
                    children: [
                      Expanded(
                        flex: (lf * 1000).round().clamp(1, 999),
                        child: Container(color: AppColors.chart1),
                      ),
                      const SizedBox(width: AppSpace.s2),
                      Expanded(
                        flex: ((1 - lf) * 1000).round().clamp(1, 999),
                        child: Container(color: AppColors.distanceLong),
                      ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: AppSpace.s6),
        Text(
          total == 0
              ? 'st.sinDesviaciones'.tr
              : left == right
                  ? 'st.desviacionEquilibrada'.tr
                  : 'st.tendenciaHacia'.trParams({
                      'lado': left > right ? 'st.izquierda'.tr : 'st.derecha'.tr,
                      'p': (100 * (left > right ? lf : 1 - lf)).toStringAsFixed(0),
                    }),
          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _DataTableCard extends StatelessWidget {
  final List<String> headers;
  final List<List<String>> rows;
  const _DataTableCard({required this.headers, required this.rows});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowHeight: 38,
        dataRowMinHeight: 36,
        dataRowMaxHeight: 44,
        columnSpacing: 20,
        horizontalMargin: 8,
        headingRowColor: WidgetStateProperty.all(AppColors.primary10),
        headingTextStyle: TextStyle(
            fontWeight: FontWeight.bold,
            color: AppColors.primaryStrong,
            fontSize: AppType.label),
        dataTextStyle:
            TextStyle(fontSize: AppType.label, color: AppColors.textPrimary),
        columns: [for (final h in headers) DataColumn(label: Text(h))],
        rows: [
          for (final r in rows)
            DataRow(cells: [for (final c in r) DataCell(Text(c))]),
        ],
      ),
    );
  }
}

class _EvaluationPicker extends StatelessWidget {
  final List<EvaluationSummary> evaluations;
  final String? selectedId;
  final bool loading;
  final ValueChanged<EvaluationSummary> onChanged;

  const _EvaluationPicker({
    required this.evaluations,
    required this.selectedId,
    required this.loading,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final ids = evaluations.map((e) => e.id).toSet();
    return Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            key: ValueKey('eval-${ids.join(',')}-$selectedId'),
            initialValue: ids.contains(selectedId) ? selectedId : null,
            isExpanded: true,
            decoration: _fieldDecoration('tablero.evaluacion'.tr),
            hint: Text('st.eligeEvaluacion'.tr),
            items: [
              for (final e in evaluations)
                DropdownMenuItem(
                  value: e.id,
                  child: Text(
                    '${formatShortDate(e.date)} · ${e.title} (${e.stateLabel})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: loading
                ? null
                : (id) {
                    if (id == null) return;
                    onChanged(evaluations.firstWhere((e) => e.id == id));
                  },
          ),
        ),
        if (loading) ...[
          const SizedBox(width: AppSpace.s12),
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
                strokeWidth: 2, color: AppColors.primary),
          ),
        ],
      ],
    );
  }
}

class _AthleteHeader extends StatelessWidget {
  final String name;
  final AthleteDashboard dashboard;
  const _AthleteHeader({required this.name, required this.dashboard});

  @override
  Widget build(BuildContext context) {
    final progress = (dashboard.macrocycleProgress ?? 0) / 100;
    final initials = name
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    return Container(
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.headerGradientTop, AppColors.headerGradientBottom],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: AppColors.secondary,
            foregroundColor: AppColors.onSecondary,
            child: Text(initials.isEmpty ? '?' : initials,
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: AppType.titleSm,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: AppSpace.s4),
                Text(
                  dashboard.activeMacrocycleName == null
                      ? 'st.sinMacrociclo'.tr
                      : '${dashboard.activeMacrocycleName}'
                          '${dashboard.currentPeriod != null ? ' · ${dashboard.currentPeriod}' : ''}',
                  style: TextStyle(color: AppColors.onColorMuted, fontSize: AppType.label),
                ),
                if (dashboard.macrocycleProgress != null) ...[
                  const SizedBox(height: AppSpace.s8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.xs),
                    child: LinearProgressIndicator(
                      value: progress.clamp(0.0, 1.0),
                      minHeight: 6,
                      backgroundColor: Colors.white24,
                      color: AppColors.secondary,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s4),
                  Text(
                      'st.avanceMacro'.trParams({'p': pct(dashboard.macrocycleProgress, decimals: 0)}),
                      style: TextStyle(
                          color: AppColors.onColorMuted, fontSize: AppType.caption)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineEmpty extends StatelessWidget {
  final String message;
  const _InlineEmpty(this.message);

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpace.s16),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Text(message,
            style: TextStyle(color: AppColors.textSecondary)),
      );
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool compact;

  const _EmptyState({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: EdgeInsets.all(compact ? AppSpace.s24 : AppSpace.s32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpace.s16),
            decoration: BoxDecoration(
              color: AppColors.primary10,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 36, color: AppColors.primary),
          ),
          const SizedBox(height: AppSpace.s12),
          Text(message,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary)),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpace.s12),
            AppButton.primary(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
    return compact ? content : Center(child: content);
  }
}
