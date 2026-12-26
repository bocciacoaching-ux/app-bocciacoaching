import 'package:get/get.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../../core/reports/report_file_saver.dart';
import '../../../core/reports/stats_pdf_builder.dart';
import '../../../core/reports/stats_report_models.dart';
import '../../../core/reports/training_excel_export.dart';
import '../../../core/services/signature_service.dart';
import '../../../core/services/training_indicators_service.dart';
import '../../../core/theme/app_colors.dart';
import 'training_analysis_view.dart';
import '../../../data/models/training_indicators.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/charts/live_stats_widgets.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../../coach/widgets/macrocycle_style.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

/// Pestaña "Entrenamiento" de Estadísticas: indicadores de las sesiones por
/// componente técnico (Propulsión, SAREMAS+, 2x1, Escenarios de juego), de
/// todo el equipo o de un atleta, con informes en PDF y Excel.
class TrainingIndicatorsTab extends StatefulWidget {
  final String? teamId;
  final String teamName;

  /// Atleta fijo (vista del propio atleta): sin selector.
  final String? fixedAthleteId;

  const TrainingIndicatorsTab({super.key, required this.teamId, required this.teamName, this.fixedAthleteId});

  @override
  State<TrainingIndicatorsTab> createState() => _TrainingIndicatorsTabState();
}

enum _Period {
  w4(4),
  w8(8),
  w12(12),
  m6(26),
  custom(0);

  final int weeks;
  const _Period(this.weeks);

  String get label => switch (this) {
        _Period.m6 => 'ti.meses6'.tr,
        _Period.custom => 'ti.personalizado'.tr,
        _ => 'ti.semanasN'.trParams({'a': '$weeks'}),
      };
}

class _TrainingIndicatorsTabState extends State<TrainingIndicatorsTab> with AutomaticKeepAliveClientMixin {
  final _service = TrainingIndicatorsService.instance;

  String? _athleteId;
  _Period _period = _Period.w8;
  DateTimeRange? _custom;
  String? _component;

  TrainingIndicators? _data;
  List<TrainingAthleteOption> _options = const [];
  bool _loading = true;
  String? _error;
  bool _exporting = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _athleteId = widget.fixedAthleteId;
    _load();
  }

  @override
  void didUpdateWidget(covariant TrainingIndicatorsTab old) {
    super.didUpdateWidget(old);
    if (old.teamId != widget.teamId) {
      _athleteId = widget.fixedAthleteId;
      _options = const [];
      _load();
    }
  }

  DateTimeRange get _range {
    if (_period == _Period.custom && _custom != null) return _custom!;
    final today = DateTime.now();
    final end = DateTime(today.year, today.month, today.day);
    return DateTimeRange(start: end.subtract(Duration(days: _period.weeks * 7 - 1)), end: end);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final r = _range;
    final res = await _service.fetch(teamId: widget.teamId, athleteId: _athleteId, from: r.start, to: r.end);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res.ok) {
        _data = res.data;
        if (res.data!.athleteOptions.isNotEmpty) _options = res.data!.athleteOptions;
        if (_component != null && !res.data!.components.any((c) => c.key == _component)) _component = null;
        _component ??= res.data!.components.isEmpty ? null : res.data!.components.first.key;
      } else {
        _error = res.error;
      }
    });
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: _custom ?? _range,
      helpText: 'trainingIndicators.periodoIndicadores'.tr,
      saveText: 'sl.aplicar'.tr,
    );
    if (picked == null) return;
    setState(() {
      _custom = picked;
      _period = _Period.custom;
    });
    _load();
  }

  // ── Informes ────────────────────────────────────────────────────────────

  Future<void> _exportPdf() async {
    final d = _data;
    if (d == null || d.isEmpty) return showMacroSnack(context, 'trainingIndicators.noHayDatosPara'.tr, error: true);
    setState(() => _exporting = true);
    try {
      final session = context.read<SessionProvider>().session;
      StatsPdfSignature? signature;
      if (session != null && !session.isAthlete && await SignatureService.instance.includeByDefault(session.userId)) {
        final img = await SignatureService.instance.get(session.userId);
        if (img != null) signature = StatsPdfSignature(image: img, name: session.fullName.trim());
      }
      final bytes = await StatsPdfBuilder().buildTrainingReport(d, teamName: widget.teamName, signature: signature);
      final who = (d.athleteName ?? widget.teamName).trim().replaceAll(RegExp(r'\s+'), '_');
      final name = 'Indicadores_entrenamiento_${who}_${d.to.year}${d.to.month.toString().padLeft(2, '0')}${d.to.day.toString().padLeft(2, '0')}.pdf';
      final path = await saveReportFile(bytes, name);
      if (mounted) _saved(name, path, 'application/pdf');
    } catch (_) {
      if (mounted) showMacroSnack(context, 'trainingIndicators.noPudoGenerarPdf'.tr, error: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportExcel() async {
    final d = _data;
    if (d == null || d.isEmpty) return showMacroSnack(context, 'trainingIndicators.noHayDatosPara'.tr, error: true);
    setState(() => _exporting = true);
    try {
      final (name, path) = await TrainingExcelExport.export(d, teamName: widget.teamName);
      if (mounted) _saved(name, path, TrainingExcelExport.xlsxMimeType);
    } catch (_) {
      if (mounted) showMacroSnack(context, 'trainingIndicators.noPudoGenerarExcel'.tr, error: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _saved(String name, String? path, String mime) {
    if (reportDownloadsDirectly || path == null) {
      showMacroSnack(context, 'tit.descargado'.trParams({'a': name}), success: true);
      return;
    }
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
              Text('st.informeGenerado'.tr, style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold)),
              const SizedBox(height: AppSpace.s4),
              Text(name, style: TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: AppSpace.s12),
              Row(children: [
                Expanded(
                  child: AppButton.secondary(onPressed: () async {
                      Navigator.pop(ctx);
                      final ok = await openReportFile(path);
                      if (!ok && mounted) showMacroSnack(context, 'trainingIndicators.noHayAplicacionPara'.tr);
                    }, icon: const Icon(Symbols.open_in_new_rounded, size: 18), child: Text('hx.abrir'.tr)),
                ),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: AppButton.primary(onPressed: () async {
                      Navigator.pop(ctx);
                      await shareReportFile(path, mimeType: mime, subject: 'trainingIndicators.indicadoresEntrenamiento'.tr);
                    }, icon: const Icon(Symbols.share_rounded, size: 18), child: Text('hx.compartir'.tr)),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  // ── UI ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final d = _data;
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s32 + MediaQuery.of(context).padding.bottom),
        children: [
          _filters(),
          const SizedBox(height: AppSpace.s12),
          if (_loading && d == null)
            const Padding(padding: EdgeInsets.all(AppSpace.s48), child: Center(child: CircularProgressIndicator()))
          else if (_error != null && d == null)
            _message(Symbols.cloud_off_rounded, _error!, action: TextButton(onPressed: _load, child: Text('ic.reintentar'.tr)))
          else if (d == null || d.isEmpty)
            _message(Symbols.fitness_center_rounded,
                (_athleteId != null ? 'ti.sinSesionesAtleta' : 'ti.sinSesiones').tr)
          else
            AnimatedOpacity(
              opacity: _loading ? 0.5 : 1,
              duration: const Duration(milliseconds: 200),
              child: _content(d),
            ),
        ],
      ),
    );
  }

  Widget _filters() {
    final fixed = widget.fixedAthleteId != null;
    final athlete = DropdownButtonFormField<String?>(
      // La clave lo recrea si el atleta cambia desde la tabla.
      key: ValueKey('athlete-$_athleteId-${_options.length}'),
      initialValue: _athleteId,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'tablero.atleta'.tr,
        prefixIcon: const Icon(Symbols.person_search_rounded, size: 20),
        isDense: true,
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      ),
      items: [
        DropdownMenuItem<String?>(value: null, child: Text('trainingIndicators.todoEquipo'.tr)),
        for (final o in _options) DropdownMenuItem<String?>(value: o.id, child: Text(o.name, overflow: TextOverflow.ellipsis)),
      ],
      onChanged: (v) {
        setState(() => _athleteId = v);
        _load();
      },
    );

    final periods = Wrap(
      spacing: AppSpace.s6,
      runSpacing: AppSpace.s6,
      children: [
        for (final p in _Period.values)
          ChoiceChip(
            label: Text(p == _Period.custom && _custom != null
                ? '${formatShortDate(_custom!.start)} – ${formatShortDate(_custom!.end)}'
                : p.label),
            avatar: p == _Period.custom ? const Icon(Symbols.date_range_rounded, size: 16) : null,
            selected: _period == p,
            showCheckmark: false,
            selectedColor: AppColors.primaryFill,
            labelStyle: TextStyle(
              color: _period == p ? Colors.white : AppColors.textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: AppType.label,
            ),
            onSelected: (_) {
              if (p == _Period.custom) {
                _pickRange();
                return;
              }
              setState(() => _period = p);
              _load();
            },
          ),
      ],
    );

    final reports = Wrap(
      spacing: AppSpace.s8,
      children: [
        AppButton.secondary(onPressed: _exporting || _data == null ? null : _exportPdf, icon: const Icon(Symbols.picture_as_pdf_rounded, size: 18), child: const Text('PDF')),
        AppButton.secondary(onPressed: _exporting || _data == null ? null : _exportExcel, icon: _exporting
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Symbols.table_chart_rounded, size: 18), child: const Text('Excel')),
      ],
    );

    return MacroCard(
      child: LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth >= 760;
        if (wide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (!fixed) SizedBox(width: 260, child: athlete),
              if (!fixed) const SizedBox(width: AppSpace.s16),
              Expanded(child: periods),
              const SizedBox(width: AppSpace.s12),
              reports,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!fixed) ...[athlete, const SizedBox(height: AppSpace.s12)],
            periods,
            const SizedBox(height: AppSpace.s8),
            Align(alignment: Alignment.centerRight, child: reports),
          ],
        );
      }),
    );
  }

  Widget _message(IconData icon, String text, {Widget? action}) => MacroCard(
        padding: const EdgeInsets.all(AppSpace.s24),
        child: Column(
          children: [
            Icon(icon, size: 44, color: AppColors.iconMuted),
            const SizedBox(height: AppSpace.s8),
            Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
            if (action != null) ...[const SizedBox(height: AppSpace.s8), action],
          ],
        ),
      );

  static String _pct(double? v) => v == null ? '–' : '${v.toStringAsFixed(v >= 100 ? 0 : 1)} %';

  Widget _content(TrainingIndicators d) {
    final selected = d.components.where((c) => c.key == _component).firstOrNull ?? d.components.first;
    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 980;
      final detail = _componentDetail(selected);
      final trend = d.weeks.length > 1 ? _trend(d) : null;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (d.athleteName != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.s8),
              child: Text('trainingIndicators.indicadores'.trParams({'a': '${d.athleteName}'}),
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodyLg, color: AppColors.textPrimary)),
            ),
          KpiGrid(tiles: [
            KpiTile(
              label: 'ep.efectividad'.tr,
              value: _pct(d.total.effectiveness),
              color: AppColors.primary,
              icon: Symbols.track_changes_rounded,
              ring: (d.total.effectiveness ?? 0) / 100,
              caption: 'trainingIndicators.aciertos'.trParams({'a': '${d.total.hits}', 'b': '${d.total.scored}'}),
            ),
            KpiTile(
              label: 'ic.colCumplimiento'.tr,
              value: _pct(d.total.compliance),
              color: AppColors.chart2,
              icon: Symbols.task_alt_rounded,
              ring: (d.total.compliance ?? 0) / 100,
              caption: 'trainingIndicators.lanzamientos'.trParams({'a': '${d.total.done}', 'b': '${d.total.planned}'}),
            ),
            KpiTile(
              label: 'rp.sesionesHechas'.tr,
              value: '${d.sessionsDone}/${d.sessions}',
              color: AppColors.chart3,
              icon: Symbols.event_available_rounded,
              caption: d.athleteName == null ? 'trainingIndicators.atletas'.trParams({'a': '${d.athletes}'}) : 'trainingIndicators.periodo'.tr,
            ),
            KpiTile(
              label: 'trainingIndicators.esfuerzoRpe'.tr,
              value: d.avgRpe == null ? '–' : d.avgRpe!.toStringAsFixed(1),
              color: AppColors.readinessAmber,
              icon: Symbols.local_fire_department_rounded,
              caption: d.analysis.avgPlannedRpe == null
                  ? 'trainingIndicators.promedioReportado110'.tr
                  : 'trainingIndicators.planificado'.trParams({'a': '${d.analysis.avgPlannedRpe!.toStringAsFixed(1)}'}),
            ),
            KpiTile(
              label: 'trainingIndicators.horas'.tr,
              value: '${(d.analysis.minutes / 60).toStringAsFixed(d.analysis.minutes >= 600 ? 0 : 1)} h',
              color: AppColors.primary,
              icon: Symbols.schedule_rounded,
              caption: d.sessionsDone == 0
                  ? 'trainingIndicators.sinSesionesHechas'.tr
                  : 'trainingIndicators.minPorSesion'.trParams({'a': '${(d.analysis.minutes / d.sessionsDone).round()}'}),
            ),
            KpiTile(
              label: 'trainingIndicators.cargaSemanal'.tr,
              value: d.analysis.weeklyLoad == null ? '–' : 'trainingIndicators.ua'.trParams({'a': '${d.analysis.weeklyLoad!.round()}'}),
              color: AppColors.chart3,
              icon: Symbols.trending_up_rounded,
              caption: 'teamOverview.porAtletaRpeMin'.tr,
            ),
            KpiTile(
              label: 'trainingIndicators.objetivosSeries'.tr,
              value: d.analysis.goals == 0 ? '–' : '${(d.analysis.goalsReached * 100 / d.analysis.goals).round()} %',
              color: AppColors.success,
              icon: Symbols.flag_rounded,
              ring: d.analysis.goals == 0 ? null : d.analysis.goalsReached / d.analysis.goals,
              caption: d.analysis.goals == 0 ? 'trainingIndicators.sinSeriesConMeta'.tr : 'trainingIndicators.seriesLlegaronMeta'.trParams({'a': '${d.analysis.goals}'}),
            ),
            KpiTile(
              label: 'trainingIndicators.validacion'.tr,
              value: d.analysis.validationGap == null
                  ? '–'
                  : '${d.analysis.validationGap! > 0 ? '+' : ''}${d.analysis.validationGap!.toStringAsFixed(1)} pts',
              color: AppColors.teamRed,
              icon: Symbols.fact_check_rounded,
              caption: d.analysis.validatedSets == 0
                  ? 'trainingIndicators.sinSeriesValidadas'.tr
                  : 'trainingIndicators.atletaVsEntrenadorSeries'.trParams({'a': '${d.analysis.validatedSets}'}),
            ),
          ]),
          // Análisis por montaje, momento de la sesión, metas, esfuerzo y día.
          TrainingAnalysisView(data: d),
          const SizedBox(height: AppSpace.s8),
          LiveSection(
            title: 'trainingIndicators.componentesTecnicos'.tr,
            icon: Symbols.category_rounded,
            caption: 'trainingIndicators.tocaComponenteParaVer'.tr,
            child: _componentCards(d),
          ),
          if (wide && trend != null)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [Expanded(child: detail), const SizedBox(width: AppSpace.s12), Expanded(child: trend)],
            )
          else ...[
            detail,
            if (trend != null) trend,
          ],
          if (d.athleteName == null && d.athleteRows.isNotEmpty) _athletes(d),
        ],
      );
    });
  }

  Widget _componentCards(TrainingIndicators d) => LayoutBuilder(builder: (context, c) {
        final cols = c.maxWidth >= 900 ? 4 : (c.maxWidth >= 520 ? 2 : 1);
        final w = (c.maxWidth - 10 * (cols - 1)) / cols;
        return Wrap(
          spacing: AppSpace.s8,
          runSpacing: AppSpace.s8,
          children: [
            for (final comp in d.components)
              SizedBox(width: w, child: _ComponentCard(comp: comp, selected: comp.key == _component, onTap: () => setState(() => _component = comp.key))),
          ],
        );
      });

  Widget _componentDetail(TrainingComponent c) {
    final color = TrainingComponentStyle.color(c.key);
    return LiveSection(
      title: c.name,
      icon: TrainingComponentStyle.icon(c.key),
      caption: 'trainingIndicators.efectividadPorEjercicioLanzamien'.tr,
      child: Column(
        children: [
          for (final e in c.exercises)
            LiveBarRow(
              label: e.label,
              fraction: ((e.v.effectiveness ?? 0) / 100).clamp(0, 1).toDouble(),
              value: _pct(e.v.effectiveness),
              color: color,
              caption: 'ti.lanzCumplimiento'.trParams({'a': '${e.v.done}', 'b': '${e.v.planned}', 'c': _pct(e.v.compliance)}) +
                  (e.v.scored > 0 ? ' · ${'ti.aciertosN'.trParams({'a': '${e.v.hits}'})}' : ' · ${'ti.sinAciertos'.tr}'),
            ),
        ],
      ),
    );
  }

  Widget _trend(TrainingIndicators d) {
    final keys = d.components.map((c) => c.key).toList();
    final weeks = d.weeks;
    LineChartBarData line(String? key) {
      final color = key == null ? AppColors.textPrimary : TrainingComponentStyle.color(key);
      final spots = <FlSpot>[
        for (var i = 0; i < weeks.length; i++)
          if ((key == null ? weeks[i].v.effectiveness : weeks[i].effectivenessByComponent[key]) case final v?)
            FlSpot(i.toDouble(), v),
      ];
      return LineChartBarData(
        spots: spots,
        color: color,
        barWidth: key == null ? 3 : 2,
        isCurved: true,
        preventCurveOverShooting: true,
        dashArray: key == null ? [6, 4] : null,
        dotData: FlDotData(show: weeks.length <= 12),
      );
    }

    return LiveSection(
      title: 'trainingIndicators.evolucionSemanal'.tr,
      icon: Symbols.show_chart_rounded,
      caption: 'trainingIndicators.efectividadPorSemanaLinea'.tr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 220,
            child: LineChart(
              LineChartData(
                minY: 0,
                maxY: 100,
                minX: 0,
                maxX: (weeks.length - 1).toDouble(),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: 25,
                  getDrawingHorizontalLine: (_) => FlLine(color: AppColors.border, strokeWidth: 1),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 25,
                      reservedSize: 34,
                      getTitlesWidget: (v, _) =>
                          Text('${v.toInt()}%', style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: weeks.length > 8 ? (weeks.length / 6).ceilToDouble() : 1,
                      reservedSize: 24,
                      getTitlesWidget: (v, _) {
                        final i = v.toInt();
                        if (i < 0 || i >= weeks.length || v != i.toDouble()) return const SizedBox.shrink();
                        final w = weeks[i].weekStart;
                        return Padding(
                          padding: const EdgeInsets.only(top: AppSpace.s6),
                          child: Text('${w.day}/${w.month}', style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                        );
                      },
                    ),
                  ),
                ),
                lineBarsData: [for (final k in keys) line(k), line(null)],
              ),
            ),
          ),
          const SizedBox(height: AppSpace.s8),
          Wrap(
            spacing: AppSpace.s12,
            runSpacing: AppSpace.s6,
            children: [
              for (final comp in d.components)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 10, height: 10, decoration: BoxDecoration(color: TrainingComponentStyle.color(comp.key), shape: BoxShape.circle)),
                  const SizedBox(width: AppSpace.s6),
                  Text(comp.name, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                ]),
            ],
          ),
        ],
      ),
    );
  }

  Widget _athletes(TrainingIndicators d) {
    return LiveSection(
      title: 'trainingIndicators.atletasEquipo'.tr,
      icon: Symbols.groups_rounded,
      caption: 'trainingIndicators.ordenadosPorEfectividadToca'.tr,
      child: Column(
        children: [
          for (var i = 0; i < d.athleteRows.length; i++)
            _AthleteRow(
              rank: i + 1,
              row: d.athleteRows[i],
              components: d.components,
              onTap: () {
                setState(() => _athleteId = d.athleteRows[i].athleteId);
                _load();
              },
            ),
        ],
      ),
    );
  }
}

class _ComponentCard extends StatelessWidget {
  final TrainingComponent comp;
  final bool selected;
  final VoidCallback onTap;
  const _ComponentCard({required this.comp, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = TrainingComponentStyle.color(comp.key);
    final eff = comp.v.effectiveness;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.08) : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: selected ? color : AppColors.border, width: selected ? 1.8 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(AppRadius.sm)),
                child: Icon(TrainingComponentStyle.icon(comp.key), color: color, size: 19),
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text(comp.name,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ]),
            const SizedBox(height: AppSpace.s12),
            Text(eff == null ? '–' : '${eff.toStringAsFixed(1)} %',
                style: TextStyle(fontSize: AppType.headline, fontWeight: FontWeight.w800, color: color)),
            Text('efectividad', style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
            const SizedBox(height: AppSpace.s8),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.xs),
              child: LinearProgressIndicator(
                value: ((comp.v.compliance ?? 0) / 100).clamp(0, 1).toDouble(),
                minHeight: 6,
                backgroundColor: AppColors.surfaceVariant,
                color: color,
              ),
            ),
            const SizedBox(height: AppSpace.s6),
            Text(
              'trainingIndicators.lanzTandas'.trParams({'a': '${comp.v.done}', 'b': '${comp.v.planned}', 'c': '${comp.v.setsDone}', 'd': '${comp.v.setsPlanned}'}),
              style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _AthleteRow extends StatelessWidget {
  final int rank;
  final TrainingAthleteRow row;
  final List<TrainingComponent> components;
  final VoidCallback onTap;
  const _AthleteRow({required this.rank, required this.row, required this.components, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final eff = row.v.effectiveness;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s8, horizontal: AppSpace.s4),
        child: Row(
          children: [
            SizedBox(
              width: 24,
              child: Text('$rank', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
            ),
            UserAvatar(image: row.image, name: row.name, radius: 18, fontSize: AppType.label),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(row.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: AppSpace.s4),
                  Wrap(
                    spacing: AppSpace.s6,
                    runSpacing: AppSpace.s4,
                    children: [
                      for (final c in components)
                        if (row.doneByComponent[c.key] case final n? when n > 0)
                          _MiniChip(
                            color: TrainingComponentStyle.color(c.key),
                            text: '${c.name.split(' ').first} ${_TrainingIndicatorsTabState._pct(row.effectivenessByComponent[c.key])}',
                          ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.s8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(eff == null ? '–' : '${eff.toStringAsFixed(1)} %',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body, color: AppColors.primary)),
                Text('trainingIndicators.sesLanz'.trParams({'a': '${row.sessionsDone}', 'b': '${row.sessions}', 'c': '${row.v.done}'}),
                    style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
              ],
            ),
            Icon(Symbols.chevron_right_rounded, color: AppColors.iconMuted),
          ],
        ),
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  final Color color;
  final String text;
  const _MiniChip({required this.color, required this.text});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s2),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.sm)),
        child: Text(text, style: TextStyle(fontSize: AppType.caption, color: color, fontWeight: FontWeight.w700)),
      );
}
