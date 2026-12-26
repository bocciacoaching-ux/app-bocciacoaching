import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

import '../../../core/reports/report_file_saver.dart';
import '../../../core/services/athlete_report_service.dart';
import '../../../core/services/team_membership_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../data/models/data_share.dart' show ShareThrow;
import '../../../shared/widgets/app_scaffold.dart';

const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
String _date(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// Historial de evaluaciones de un deportista en todos los equipos en que ha
/// estado (las evaluaciones son suyas y lo acompañan). Solo lectura y solo
/// sus lanzamientos. Lo ven el deportista y sus entrenadores actuales.
class AthleteEvaluationHistoryScreen extends StatefulWidget {
  final String athleteId;
  final String athleteName;

  /// Lo consulta una entidad de la que el atleta ya salió: solo ve lo anterior a esta fecha.
  final DateTime? visibleUntil;
  const AthleteEvaluationHistoryScreen({super.key, required this.athleteId, required this.athleteName, this.visibleUntil});

  @override
  State<AthleteEvaluationHistoryScreen> createState() => _AthleteEvaluationHistoryScreenState();
}

class _AthleteEvaluationHistoryScreenState extends State<AthleteEvaluationHistoryScreen> {
  final _service = TeamMembershipService.instance;
  List<HistoryEvaluation>? _items;
  String? _error;
  bool _downloading = false;

  String get _first => widget.athleteName.split(' ').firstWhere((w) => w.isNotEmpty, orElse: () => widget.athleteName);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await _service.history(widget.athleteId);
    if (!mounted) return;
    setState(() {
      _items = r.data ?? _items;
      _error = r.ok ? null : r.error;
    });
  }

  static Color _pctColor(double? p) => p == null
      ? AppColors.iconMuted
      : p >= 70
          ? AppColors.success
          : p >= 50
              ? AppColors.warning
              : AppColors.error;

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return AppScaffold(
      maxContentWidth: AppContentWidth.compact,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        title: Text('hx.titulo'.trParams({'n': widget.athleteName}),
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: AppType.titleSm)),
        actions: [
          // Informe PDF del atleta (lo arma el servidor con la plantilla estándar).
          IconButton(
            tooltip: 'hx.descargarPdf'.tr,
            onPressed: _downloading ? null : _downloadReport,
            icon: _downloading
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Icon(Symbols.picture_as_pdf_rounded, color: AppColors.textPrimary),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        color: AppColors.primary,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s32),
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpace.s12),
              decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(AppRadius.md)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Symbols.history_rounded, size: 18, color: AppColors.primary),
                const SizedBox(width: AppSpace.s8),
                Expanded(
                  child: Text(
                    widget.visibleUntil != null
                        ? 'hx.hastaFecha'.trParams({'n': _first, 'f': _date(widget.visibleUntil!.toLocal())})
                        : 'hx.soloLectura'.trParams({'n': _first}),
                    style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary, height: 1.35),
                  ),
                ),
              ]),
            ),
            if (items == null && _error == null)
              const Padding(padding: EdgeInsets.all(AppSpace.s32), child: Center(child: CircularProgressIndicator()))
            else if (items == null)
              Padding(
                padding: const EdgeInsets.all(AppSpace.s16),
                child: Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
              )
            else if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.all(AppSpace.s24),
                child: Text('athleteEvaluationHistory.todaviaNoTieneEvaluaciones'.trParams({'a': '$_first'}),
                    textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
              )
            else
              for (final g in HistoryGroup.of(items)) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.s4, AppSpace.s16, AppSpace.s4, AppSpace.s8),
                  child: Row(children: [
                    Flexible(
                      child: Text(g.teamName.toUpperCase(),
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: AppType.label,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.3,
                              color: AppColors.textSecondary)),
                    ),
                    if (g.fromOtherTeam) ...[
                      const SizedBox(width: AppSpace.s8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
                        decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(AppRadius.xl)),
                        child: Text('hx.equipoAnterior'.tr,
                            style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                      ),
                    ],
                  ]),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(children: [
                    for (var i = 0; i < g.items.length; i++) ...[
                      if (i > 0) Divider(height: 1, color: AppColors.border),
                      _row(g.items[i]),
                    ],
                  ]),
                ),
              ],
          ],
        ),
      ),
    );
  }

  Widget _row(HistoryEvaluation e) => InkWell(
        onTap: () => _open(e),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
          child: Row(children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _pctColor(e.percent).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Text(e.percent == null ? '—' : '${e.percent!.toStringAsFixed(0)}%',
                  style: TextStyle(fontWeight: FontWeight.w800, color: _pctColor(e.percent))),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${e.kindLabel} · ${_date(e.date)}',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.body, color: AppColors.textPrimary)),
                Text('athleteEvaluationHistory.lanzamientosPts'.trParams({'a': '${e.throws}', 'b': '${e.points}'}),
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              ]),
            ),
            Icon(Symbols.chevron_right_rounded, color: AppColors.iconMuted),
          ]),
        ),
      );

  Future<void> _downloadReport() async {
    setState(() => _downloading = true);
    final (bytes, error) = await AthleteReportService.instance.download(widget.athleteId);
    if (!mounted) return;
    if (bytes == null) {
      setState(() => _downloading = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error ?? 'hx.noGenerado'.tr)));
      return;
    }
    final fileName = 'informe-${_first.toLowerCase()}-${DateTime.now().toIso8601String().substring(0, 10)}.pdf';
    final path = await saveReportFile(bytes, fileName);
    if (!mounted) return;
    setState(() => _downloading = false);
    if (reportDownloadsDirectly || path == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('hx.descargado'.trParams({'f': fileName}))));
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s16, 0, AppSpace.s16, AppSpace.s4),
            child: Text('hx.informeListo'.trParams({'n': _first}),
                style: const TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16),
            child: Text('hx.ultimos90'.tr,
                style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm)),
          ),
          const SizedBox(height: AppSpace.s8),
          ListTile(
            leading: Icon(Symbols.open_in_new_rounded, color: AppColors.primary),
            title: Text('hx.abrir'.tr),
            onTap: () async {
              Navigator.pop(ctx);
              await openReportFile(path);
            },
          ),
          ListTile(
            leading: Icon(Symbols.share_rounded, color: AppColors.primary),
            title: Text('hx.compartir'.tr),
            onTap: () {
              Navigator.pop(ctx);
              shareReportFile(path, text: 'hx.informeDe'.trParams({'n': widget.athleteName}));
            },
          ),
          const SizedBox(height: AppSpace.s8),
        ]),
      ),
    );
  }

  Future<void> _open(HistoryEvaluation e) async {
    final r = await _service.historyThrows(widget.athleteId, e);
    if (!mounted) return;
    final throws = r.data;
    if (throws == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(r.error ?? 'hx.noAbierto'.tr)));
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 620),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.95,
        builder: (_, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(AppSpace.s20, 0, AppSpace.s20, AppSpace.s24),
          children: [
            Text('${e.kindLabel} · ${_date(e.date)}',
                style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
            Text(
              [
                if (e.teamName != null) e.teamName!,
                'athleteEvaluationHistory.ptsLanzamientos'.trParams({'a': '${e.points}', 'b': '${e.throws}'}),
                if (e.percent != null) '${e.percent!.toStringAsFixed(1)} %',
              ].join(' · '),
              style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm),
            ),
            const SizedBox(height: AppSpace.s12),
            for (final ShareThrow t in throws)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  radius: 15,
                  backgroundColor: AppColors.primary10,
                  child: Text('${t.order}', style: TextStyle(fontSize: AppType.label, color: AppColors.primary)),
                ),
                title: Text([
                  if (t.box != null) 'hx.cajonN'.trParams({'n': '${t.box}'}),
                  if (t.distance != null) '${t.distance!.toStringAsFixed(1)} m',
                  if (t.component != null) t.component!,
                  if (t.diagonal != null) t.diagonal!,
                ].join(' · ')),
                subtitle: t.observations == null ? null : Text(t.observations!),
                trailing: Text(t.score == null ? '—' : t.score!.toStringAsFixed(t.score! % 1 == 0 ? 0 : 1),
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.bodyLg)),
              ),
          ],
        ),
      ),
    );
  }
}
