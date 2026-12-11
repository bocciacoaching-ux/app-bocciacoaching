import 'dart:typed_data';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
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
import 'strength_evaluations_view.dart';
import 'training_indicators_tab.dart';
import '../../../core/services/signature_service.dart';
import '../../../shared/widgets/signature_editor.dart';

import '../../../shared/widgets/app_notice.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';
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
        _error = 'No se pudieron cargar las estadísticas. Intenta de nuevo.';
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
        _snack('Aún no hay datos para exportar.');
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
      _snack('Aún no hay datos para exportar.');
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
      _snack('Elige un atleta en la pestaña "Atleta" para incluirlo.');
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
          title: const Text('Exportar estadísticas en PDF'),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Elige las secciones del informe. El PDF lleva el membrete '
                    'de Boccia Coaching.',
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
                          ? '${s.label}: ${_athlete!.athleteName}'
                          : s.label),
                      subtitle: s == StatsPdfSection.atleta && _athlete == null
                          ? const Text('Elige un atleta en la pestaña "Atleta"')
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
                    title: const Text('Incluir mi firma'),
                    subtitle: Text(sig == null
                        ? 'Aún no has cargado tu firma.'
                        : 'Se agrega al final del informe con tu nombre.'),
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
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Image.memory(sig!, fit: BoxFit.contain, semanticLabel: 'Firma'),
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
                        label: Text(sig == null ? 'Cargar firma' : 'Cambiar firma'),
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
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.primaryFill),
              onPressed: selected.isEmpty
                  ? null
                  : () => Navigator.pop(
                        ctx,
                        _ExportOptions(
                          sections: StatsPdfSection.values.where(selected.contains).toList(),
                          includeSignature: include && sig != null,
                          signature: sig,
                        ),
                      ),
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
              label: const Text('Generar PDF'),
            ),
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
        _snack('Informe descargado: $fileName');
      } else {
        _showSavedSheet(path, fileName);
      }
    } catch (e) {
      debugPrint('[Statistics] Error generando PDF: $e');
      if (mounted) _snack('No se pudo generar el PDF. Intenta de nuevo.');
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
              const Text('Informe generado',
                  style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold)),
              const SizedBox(height: AppSpace.s4),
              Text(fileName,
                  style: TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: AppSpace.s12),
              ListTile(
                leading: Icon(Icons.open_in_new, color: AppColors.primary),
                title: const Text('Abrir PDF'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final ok = await openReportFile(path);
                  if (!ok && mounted) {
                    _snack('No hay una aplicación para abrir PDF. '
                        'Usa "Compartir".');
                  }
                },
              ),
              ListTile(
                leading: Icon(Icons.share_outlined, color: AppColors.primary),
                title: const Text('Compartir'),
                onTap: () {
                  Navigator.pop(ctx);
                  shareReportFile(path, text: 'Informe de estadísticas');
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
      tooltip: 'Exportar PDF',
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
        elevation: 0,
        title: isAthlete
            ? Text('Mis estadísticas',
                style: TextStyle(
                    color: AppColors.textStrong, fontWeight: FontWeight.bold))
            : TeamSelectorChip(
                teamName: selected?.nameTeam ?? 'Sin equipo',
                teamFlag: '',
                teamSubtitle: selected?.country ?? '',
                teamImageUrl: selected?.image,
                onTap: () => _scaffoldKey.currentState?.openEndDrawer(),
              ),
        actions: [exportButton, const ProfileMenuButton(), const SizedBox(width: AppSpace.s8)],
        bottom: isAthlete
            ? null
            : TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                labelColor: AppColors.primary,
                unselectedLabelColor: AppColors.textSecondary,
                indicatorColor: AppColors.primary,
                tabs: [
                  Tab(text: 'Resumen'),
                  Tab(text: 'Fuerza'),
                  Tab(text: 'Dirección'),
                  Tab(text: 'SAREMAS+'),
                  Tab(text: 'Atleta'),
                  Tab(text: 'Entrenamiento'),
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
          child: isAthlete ? _athleteSelfBody() : _coachBody(selected == null),
        ),
      ),
    );

    return isAthlete
        ? scaffold
        : DefaultTabController(length: 6, child: scaffold);
  }

  Widget _coachBody(bool noTeam) {
    if (noTeam) {
      return const _EmptyState(
        icon: Icons.groups_outlined,
        message: 'Selecciona un equipo para ver sus estadísticas.',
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
        actionLabel: 'Reintentar',
        onAction: () => _loadTeam(force: true),
      );
    }
    final r = _report;
    if (r == null) return const SizedBox.shrink();

    return TabBarView(
      children: [
        _scroll(_resumenTab(r)),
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

  List<Widget> _resumenTab(TeamReport r) {
    final i = r.indicators;
    return [
      _KpiGrid(children: [
        _Kpi('Atletas', '${i.totalAthletes}', Icons.groups_outlined),
        _Kpi('Atletas activos', '${i.activeAthletes}',
            Icons.directions_run_outlined),
        _Kpi('Pruebas completadas', '${i.completedTests}',
            Icons.task_alt_outlined),
        _Kpi('Promedio general', pct(i.generalAverage), Icons.insights_outlined),
        _Kpi('Evaluaciones', '${r.totalEvaluations}',
            Icons.assignment_outlined),
      ]),
      const SizedBox(height: AppSpace.s12),
      _KpiGrid(children: [
        _Kpi('Fuerza', '${r.strengthEvaluations.length}',
            Icons.fitness_center_outlined,
            color: AppColors.distanceShort),
        _Kpi('Dirección', '${r.directionEvaluations.length}',
            Icons.explore_outlined,
            color: AppColors.distanceMedium),
        _Kpi('SAREMAS+', '${r.saremasEvaluations.length}',
            Icons.track_changes_outlined,
            color: AppColors.distanceLong),
        _Kpi('Tareas pendientes', '${i.pendingTasks}',
            Icons.pending_actions_outlined,
            color: AppColors.warning),
      ]),
      _SectionCard(
        title: 'Evolución mensual',
        subtitle: 'Rendimiento promedio de las pruebas por mes',
        child: r.monthly.isEmpty
            ? const _InlineEmpty('Sin datos de evolución todavía.')
            : _LineChartCard(
                labels: r.monthly.map((m) => m.label).toList(),
                series: [
                  _Series('Rendimiento',
                      r.monthly.map((m) => m.averagePerformance).toList(),
                      AppColors.primary),
                ],
                maxY: 100,
                suffix: '%',
              ),
      ),
      if (r.monthly.isNotEmpty)
        _SectionCard(
          title: 'Pruebas realizadas por mes',
          child: _HBarList(items: [
            for (final m in r.monthly)
              _BarItem(m.label, m.testsCount.toDouble(),
                  _max(r.monthly.map((e) => e.testsCount.toDouble())),
                  '${m.testsCount}', AppColors.secondary),
          ]),
        ),
      _SectionCard(
        title: 'Atletas con mejor rendimiento',
        child: r.topAthletes.isEmpty
            ? const _InlineEmpty('Aún no hay atletas evaluados.')
            : Column(
                children: [
                  for (var k = 0; k < r.topAthletes.length; k++)
                    _RankTile(
                      position: k + 1,
                      name: r.topAthletes[k].athleteName,
                      subtitle: 'Última evaluación: '
                          '${formatShortDate(r.topAthletes[k].lastEvaluationDate)}',
                      value: num1(r.topAthletes[k].performanceScore),
                      onTap: () => _goToAthlete(r.topAthletes[k].athleteId,
                          r.topAthletes[k].athleteName),
                    ),
                ],
              ),
      ),
      _SectionCard(
        title: 'Pruebas recientes',
        child: r.recentTests.isEmpty
            ? const _InlineEmpty('No hay pruebas recientes.')
            : _DataTableCard(
                headers: const ['Fecha', 'Atleta', 'Prueba', 'Resultado', 'Estado'],
                rows: [
                  for (final t in r.recentTests)
                    [
                      formatShortDate(t.testDate),
                      t.athleteName,
                      t.testType,
                      num1(t.score),
                      t.status,
                    ],
                ],
              ),
      ),
    ];
  }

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
        segments: const [
          ButtonSegment(
              value: 0,
              icon: Icon(Icons.bar_chart_outlined),
              label: Text('Análisis')),
          ButtonSegment(
              value: 1,
              icon: Icon(Icons.list_alt_outlined),
              label: Text('Evaluaciones')),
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

    final s = r.strength;
    final a = s.averages;
    return Column(
      children: [
        toggle,
        Expanded(
          child: _scroll([
            if (s.isEmpty)
              const _EmptyState(
                icon: Icons.fitness_center_outlined,
                message: 'No hay resultados de la prueba de fuerza para este '
                    'equipo.',
                compact: true,
              )
            else ...[
              _KpiGrid(children: [
                _Kpi('Efectividad', pct(a.effectiveness),
                    Icons.check_circle_outline,
                    color: AppColors.chart3),
                _Kpi('Precisión', pct(a.accuracy), Icons.gps_fixed,
                    color: AppColors.primary),
                _Kpi('Efectivos (prom.)', num1(a.effectiveThrows),
                    Icons.thumb_up_alt_outlined),
                _Kpi('Fallidos (prom.)', num1(a.failedThrows),
                    Icons.close_rounded,
                    color: AppColors.error),
                _Kpi('Atletas', '${s.athletes.length}', Icons.groups_outlined),
              ]),
              _SectionCard(
                title: 'Rendimiento por distancia',
                subtitle: 'Promedio del equipo',
                child: _DistanceChart(
                  effectiveness: a.effectivenessByDistance,
                  accuracy: a.accuracyByDistance,
                ),
              ),
              _SectionCard(
                title: 'Ranking por efectividad',
                child: _HBarList(items: [
                  for (final at in s.athletes)
                    _BarItem(at.athleteName, at.effectiveness, 100,
                        pct(at.effectiveness), AppColors.primary,
                        onTap: () => _goToAthlete(at.athleteId, at.athleteName)),
                ]),
              ),
              _SectionCard(
                title: 'Ranking por precisión',
                child: _HBarList(items: [
                  for (final at in [...s.athletes]
                    ..sort((x, y) => y.accuracy.compareTo(x.accuracy)))
                    _BarItem(at.athleteName, at.accuracy, 100,
                        pct(at.accuracy), AppColors.distanceMedium),
                ]),
              ),
              _SectionCard(
                title: 'Detalle por atleta',
                child: _DataTableCard(
                  headers: const [
                    'Atleta',
                    'Efectividad',
                    'Precisión',
                    'Efectivos',
                    'Fallidos',
                    'Corta',
                    'Media',
                    'Larga',
                  ],
                  rows: [
                    for (final at in s.athletes)
                      [
                        at.athleteName,
                        pct(at.effectiveness),
                        pct(at.accuracy),
                        '${at.effectiveThrows}',
                        '${at.failedThrows}',
                        pct(at.effectivenessByDistance.short, decimals: 0),
                        pct(at.effectivenessByDistance.medium, decimals: 0),
                        pct(at.effectivenessByDistance.long, decimals: 0),
                      ],
                  ],
                ),
              ),
            ],
          ]),
        ),
      ],
    );
  }

  // ──────────────────────────────────────────────────────────────────
  // DIRECCION
  // ──────────────────────────────────────────────────────────────────

  List<Widget> _direccionTab(TeamReport r) {
    if (r.directionEvaluations.isEmpty) {
      return const [
        _EmptyState(
          icon: Icons.explore_outlined,
          message: 'No hay evaluaciones de dirección para este equipo.',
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
        const _InlineEmpty('Esta evaluación no tiene resultados todavía.')
      else ...[
        _KpiGrid(children: [
          _Kpi('Efectividad', pct(avg!.effectiveness),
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
          title: 'Tendencia de desviación',
          subtitle: totalDev == 0
              ? 'Sin lanzamientos desviados'
              : 'Total de lanzamientos desviados: $totalDev',
          child: _DeviationBar(left: d.deviatedLeft, right: d.deviatedRight),
        ),
        _SectionCard(
          title: 'Rendimiento por distancia',
          child: _DistanceChart(
            effectiveness: avg.effectivenessByDistance,
            accuracy: avg.accuracyByDistance,
          ),
        ),
        _SectionCard(
          title: 'Ranking por efectividad',
          child: _HBarList(items: [
            for (final at in d.athletes)
              _BarItem(at.athleteName, at.effectiveness, 100,
                  pct(at.effectiveness), AppColors.primary),
          ]),
        ),
        _SectionCard(
          title: 'Detalle por atleta',
          child: _DataTableCard(
            headers: const [
              'Atleta',
              'Efectividad',
              'Precisión',
              'Efectivos',
              'Fallidos',
              'Desv. izq.',
              'Desv. der.',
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
      return const [
        _EmptyState(
          icon: Icons.track_changes_outlined,
          message: 'No hay evaluaciones SAREMAS+ para este equipo.',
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
          title: 'Puntaje promedio por atleta',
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
          title: 'Resumen por atleta',
          child: _DataTableCard(
            headers: const [
              'Atleta',
              'Evaluaciones',
              'Promedio',
              'Mejor',
              'Última',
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
          const _InlineEmpty('Esta evaluación no tiene estadísticas todavía.')
        else ...[
          _KpiGrid(children: [
            _Kpi(
                'Puntaje total',
                '${num1(s.totalScore, decimals: 0)}/'
                    '${num1(s.maxPossibleScore, decimals: 0)}',
                Icons.emoji_events_outlined),
            _Kpi('Logro', pct(s.scorePct), Icons.percent,
                color: AppColors.chart3),
            _Kpi('Prom. por lanzamiento', num1(s.averageScore, decimals: 2),
                Icons.analytics_outlined),
            _Kpi('Lanzamientos', '${s.throwsCompleted}',
                Icons.sports_handball_outlined),
            if (s.averageDistance != null)
              _Kpi('Distancia media', '${num1(s.averageDistance, decimals: 2)} m',
                  Icons.straighten),
          ]),
          if (s.byDiagonal.isNotEmpty)
            _SectionCard(
              title: 'Promedio por diagonal',
              child: _HBarList(items: [
                for (final b in s.byDiagonal)
                  _BarItem(prettyStatsKey(b.key), b.average, 4,
                      num1(b.average, decimals: 2), AppColors.primary),
              ]),
            ),
          if (s.byComponent.isNotEmpty)
            _SectionCard(
              title: 'Promedio por componente',
              child: _HBarList(items: [
                for (final b in s.byComponent)
                  _BarItem(prettyStatsKey(b.key), b.average, 4,
                      num1(b.average, decimals: 2), AppColors.distanceMedium),
              ]),
            ),
          if (s.byBlock.isNotEmpty)
            _SectionCard(
              title: 'Puntaje por bloque',
              child: _DataTableCard(
                headers: const ['Bloque', 'Total', 'Promedio'],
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
              title: 'Causas de fallo más frecuentes',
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
      return const [
        _EmptyState(
          icon: Icons.person_search_outlined,
          message: 'Aún no hay atletas con evaluaciones en este equipo.',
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
        decoration: _fieldDecoration('Atleta'),
        hint: const Text('Elige un atleta'),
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
        const _InlineEmpty('Elige un atleta para ver su informe individual.')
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
          : const _EmptyState(
              icon: Icons.insights_outlined,
              message: 'Aún no hay estadísticas para mostrar.',
            );
    }
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => _loadAthlete(
          session?.userId ?? _athleteId ?? '', session?.fullName ?? ''),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s24 + bottom),
        children: _athleteContent(_athlete!),
      ),
    );
  }

  List<Widget> _athleteContent(AthleteReport a) {
    final d = a.dashboard;
    return [
      _AthleteHeader(name: a.athleteName, dashboard: d),
      const SizedBox(height: AppSpace.s12),
      // Indicadores de entrenamiento del propio atleta (por componente técnico).
      if (context.read<SessionProvider>().session?.isAthlete ?? false)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.s12),
          child: Card(
            elevation: 0,
            color: AppColors.primary10,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: ListTile(
              leading: Icon(Icons.fitness_center_rounded, color: AppColors.primary),
              title: const Text('Mis indicadores de entrenamiento', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('Efectividad y volumen por componente técnico, con informes'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => Scaffold(
                  backgroundColor: AppColors.background,
                  appBar: AppBar(
                    backgroundColor: AppColors.surface,
                    elevation: 0,
                    title: const Text('Mis indicadores de entrenamiento'),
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
      _KpiGrid(children: [
        _Kpi('Eval. fuerza', '${d.strengthEvaluations}',
            Icons.fitness_center_outlined),
        _Kpi('Última fuerza', pct(d.strengthLastScore), Icons.bolt_outlined,
            color: AppColors.distanceShort),
        _Kpi('Efectividad media', pct(d.strengthAverageEffectiveness),
            Icons.check_circle_outline,
            color: AppColors.chart3),
        _Kpi('Eval. dirección', '${d.directionEvaluations}',
            Icons.explore_outlined),
        _Kpi('Última dirección', pct(d.directionLastScore), Icons.near_me,
            color: AppColors.distanceMedium),
        _Kpi('Eval. SAREMAS+', '${d.saremasEvaluations}',
            Icons.track_changes_outlined),
        _Kpi('Último SAREMAS+', d.saremasLastTotalScore?.toString() ?? '-',
            Icons.emoji_events_outlined,
            color: AppColors.distanceLong),
        _Kpi('Promedio SAREMAS+', num1(d.saremasAverageScore),
            Icons.insights_outlined),
      ]),
      if (a.lastStrength != null)
        _SectionCard(
          title: 'Último resultado de fuerza por distancia',
          child: _DistanceChart(
            effectiveness: a.lastStrength!.effectivenessByDistance,
            accuracy: a.lastStrength!.accuracyByDistance,
          ),
        ),
      _SectionCard(
        title: 'Evolución en la prueba de fuerza',
        subtitle: a.strengthHistory.length >= 2
            ? 'Variación de efectividad: '
                '${a.strengthTrend >= 0 ? '+' : ''}'
                '${a.strengthTrend.toStringAsFixed(1)} puntos'
            : null,
        child: a.strengthHistory.isEmpty
            ? const _InlineEmpty('Sin evaluaciones de fuerza.')
            : _LineChartCard(
                labels: [
                  for (var k = 0; k < a.strengthHistory.length; k++)
                    a.strengthHistory[k].date != null
                        ? formatShortDate(a.strengthHistory[k].date)
                        : 'Eval. ${k + 1}',
                ],
                series: [
                  _Series(
                      'Efectividad',
                      a.strengthHistory.map((e) => e.effectiveness).toList(),
                      AppColors.primary),
                  _Series(
                      'Precisión',
                      a.strengthHistory.map((e) => e.accuracy).toList(),
                      AppColors.distanceMedium),
                ],
                maxY: 100,
                suffix: '%',
              ),
      ),
      _SectionCard(
        title: 'Evolución en SAREMAS+',
        subtitle: a.saremas.points.isEmpty
            ? null
            : 'Promedio general ${num1(a.saremas.overallAverage)} · '
                '${_trendText(a.saremas.trend)}',
        child: a.saremas.points.isEmpty
            ? const _InlineEmpty('Sin evaluaciones SAREMAS+.')
            : _LineChartCard(
                labels: a.saremas.points
                    .map((p) => formatShortDate(p.date))
                    .toList(),
                series: [
                  _Series(
                      'Puntaje total',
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

  static String _trendText(double t) {
    if (t > 0.05) return 'tendencia en mejora';
    if (t < -0.05) return 'tendencia en descenso';
    return 'tendencia estable';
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
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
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
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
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

  const _SectionCard({required this.title, this.subtitle, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: AppSpace.s12),
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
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
            borderRadius: BorderRadius.circular(6),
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
                        borderRadius: BorderRadius.circular(4),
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
                color: color, borderRadius: BorderRadius.circular(3)),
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

  static const _names = ['Corta', 'Media', 'Larga'];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(spacing: AppSpace.s16, children: [
          _LegendDot('Efectividad', AppColors.primary),
          _LegendDot('Precisión', AppColors.secondary),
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
                    '${ri == 0 ? 'Efectividad' : 'Precisión'}\n'
                    '${rod.toY.toStringAsFixed(1)}%',
                    const TextStyle(color: Colors.white, fontSize: AppType.label),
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
                            top: Radius.circular(4)),
                      ),
                      BarChartRodData(
                        toY: accuracy.values[k].clamp(0, 100).toDouble(),
                        color: AppColors.secondary,
                        width: 18,
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4)),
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
                      return Padding(
                        padding: const EdgeInsets.only(top: AppSpace.s6),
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
                        const TextStyle(color: Colors.white, fontSize: AppType.label),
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
            Text('Izquierda $left',
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const Spacer(),
            Text('Derecha $right',
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(width: AppSpace.s4),
            Icon(Icons.east, size: 16, color: AppColors.distanceLong),
          ],
        ),
        const SizedBox(height: AppSpace.s8),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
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
              ? 'Sin desviaciones registradas'
              : left == right
                  ? 'Desviación equilibrada'
                  : 'Tendencia a desviar hacia la '
                      '${left > right ? 'izquierda' : 'derecha'} '
                      '(${(100 * (left > right ? lf : 1 - lf)).toStringAsFixed(0)}%)',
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

class _RankTile extends StatelessWidget {
  final int position;
  final String name;
  final String subtitle;
  final String value;
  final VoidCallback? onTap;

  const _RankTile({
    required this.position,
    required this.name,
    required this.subtitle,
    required this.value,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final medal = switch (position) {
      1 => AppColors.chart5,
      2 => AppColors.iconMuted,
      3 => AppColors.medalBronze,
      _ => AppColors.primary30,
    };
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: medal,
        foregroundColor: Colors.white,
        child: Text('$position',
            style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
      title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: AppType.label)),
      trailing: Text(value,
          style: TextStyle(
              fontSize: AppType.bodyLg,
              fontWeight: FontWeight.bold,
              color: AppColors.primary)),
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
            decoration: _fieldDecoration('Evaluación'),
            hint: const Text('Elige una evaluación'),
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
        borderRadius: BorderRadius.circular(16),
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
                      ? 'Sin macrociclo activo'
                      : '${dashboard.activeMacrocycleName}'
                          '${dashboard.currentPeriod != null ? ' · ${dashboard.currentPeriod}' : ''}',
                  style: TextStyle(color: AppColors.onColorMuted, fontSize: AppType.label),
                ),
                if (dashboard.macrocycleProgress != null) ...[
                  const SizedBox(height: AppSpace.s8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: progress.clamp(0.0, 1.0),
                      minHeight: 6,
                      backgroundColor: Colors.white24,
                      color: AppColors.secondary,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s4),
                  Text(
                      'Avance del macrociclo: '
                      '${pct(dashboard.macrocycleProgress, decimals: 0)}',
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
          borderRadius: BorderRadius.circular(12),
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
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.primaryFill),
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
    return compact ? content : Center(child: content);
  }
}
