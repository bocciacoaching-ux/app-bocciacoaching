import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../../core/reports/athlete_career.dart';
import '../../../core/reports/report_file_saver.dart';
import '../../../core/reports/stats_pdf_builder.dart';
import '../../../core/reports/training_excel_export.dart';
import '../../../core/services/achievement_service.dart';
import '../../../core/services/signature_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/achievement.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/athlete_medals.dart';
import 'athlete_add_dialogs.dart' show BrandDialog;
import 'macrocycle_style.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

/// Exporta la hoja de vida deportiva del deportista (logros, participaciones
/// y trayectoria) en PDF o Excel.
Future<void> showAthleteCareerExport(BuildContext context, AthleteCareerProfile profile) async {
  final saved = await showDialog<_Saved>(
    context: context,
    builder: (_) => _CareerExportDialog(profile: profile),
  );
  if (saved == null || !context.mounted) return;
  if (reportDownloadsDirectly || saved.path == null) {
    showMacroSnack(context, 'athleteCareerExport.hojaVidaDescargada'.trParams({'a': '${saved.name}'}), success: true);
    return;
  }
  await showAppModal<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.s16, 0, AppSpace.s16, AppSpace.s16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('athleteCareerExport.hojaVidaGenerada'.tr, style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold)),
            const SizedBox(height: AppSpace.s4),
            Text(saved.name, style: TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: AppSpace.s12),
            Row(children: [
              Expanded(
                child: AppButton.secondary(onPressed: () async {
                    Navigator.pop(ctx);
                    final ok = await openReportFile(saved.path!);
                    if (!ok && context.mounted) {
                      showMacroSnack(context, 'trainingIndicators.noHayAplicacionPara'.tr);
                    }
                  }, icon: const Icon(Symbols.open_in_new_rounded, size: 18), child: Text('hx.abrir'.tr)),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: AppButton.primary(onPressed: () async {
                    Navigator.pop(ctx);
                    await shareReportFile(saved.path!,
                        mimeType: saved.mime, subject: 'athleteCareerExport.hojaVidaDeportiva'.trParams({'a': '${profile.name}'}));
                  }, icon: const Icon(Symbols.share_rounded, size: 18), child: Text('hx.compartir'.tr)),
              ),
            ]),
          ],
        ),
      ),
    ),
  );
}

class _Saved {
  final String name;
  final String? path;
  final String mime;
  const _Saved(this.name, this.path, this.mime);
}

enum _Format { pdf, excel }

class _CareerExportDialog extends StatefulWidget {
  final AthleteCareerProfile profile;
  const _CareerExportDialog({required this.profile});

  @override
  State<_CareerExportDialog> createState() => _CareerExportDialogState();
}

class _CareerExportDialogState extends State<_CareerExportDialog> {
  AthleteCareerStats? _stats;
  String? _error;
  bool _loading = true;
  _Format _format = _Format.pdf;
  bool _exporting = false;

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
    final res = await AchievementService.instance.ofAthlete(widget.profile.athleteId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res.ok && res.data != null) {
        _stats = AthleteCareerStats.from(res.data!);
        MedalTallyStore.instance.put(MedalTally.fromSummary(res.data!));
      } else {
        _error = res.error ?? 'achievement.noPudieronCargarLogros'.tr;
      }
    });
  }

  Future<void> _export() async {
    final s = _stats;
    if (s == null || _exporting) return;
    setState(() => _exporting = true);
    try {
      _Saved saved;
      if (_format == _Format.pdf) {
        final session = context.read<SessionProvider>().session;
        StatsPdfSignature? signature;
        if (session != null && !session.isAthlete && await SignatureService.instance.includeByDefault(session.userId)) {
          final img = await SignatureService.instance.get(session.userId);
          if (img != null) signature = StatsPdfSignature(image: img, name: session.fullName.trim());
        }
        final bytes = await StatsPdfBuilder().buildCareerReport(widget.profile, s, signature: signature);
        final name = '${careerFileStem(widget.profile.name)}.pdf';
        final path = await saveReportFile(bytes, name);
        saved = _Saved(name, path, 'application/pdf');
      } else {
        final (name, path) = await AthleteCareerExcelExport.export(widget.profile, s);
        saved = _Saved(name, path, TrainingExcelExport.xlsxMimeType);
      }
      if (mounted) Navigator.of(context).pop(saved);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _exporting = false;
        _error = 'athleteCareerExport.noPudoGenerarArchivo'.tr;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _stats;
    return PopScope(
      canPop: !_exporting,
      child: BrandDialog(
        icon: Symbols.workspace_premium_rounded,
        title: 'athleteProfile.hojaVidaDeportiva'.tr,
        subtitle: widget.profile.name,
        busy: _loading || _exporting,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error != null) ...[
              Container(
                padding: const EdgeInsets.all(AppSpace.s12),
                decoration: BoxDecoration(color: AppColors.errorBg, borderRadius: BorderRadius.circular(AppRadius.md)),
                child: Row(children: [
                  Icon(Symbols.error_rounded, color: AppColors.error, size: 20),
                  const SizedBox(width: AppSpace.s8),
                  Expanded(child: Text(_error!, style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm))),
                  if (s == null) TextButton(onPressed: _load, child: Text('ic.reintentar'.tr)),
                ]),
              ),
              const SizedBox(height: AppSpace.s12),
            ],
            if (_loading && s == null)
              Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpace.s32),
                child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
              )
            else if (s != null) ...[
              _summary(s),
              const SizedBox(height: AppSpace.s16),
              MacroSectionTitle(title: 'athleteCareerExport.formato'.tr, icon: Symbols.file_download_rounded),
              _FormatOption(
                selected: _format == _Format.pdf,
                icon: Symbols.picture_as_pdf_rounded,
                color: AppColors.primary,
                title: 'athleteCareerExport.pdfParaCompartir'.tr,
                subtitle: 'athleteCareerExport.perfilPalmaresTrayectoriaPor'.tr,
                onTap: () => setState(() => _format = _Format.pdf),
              ),
              const SizedBox(height: AppSpace.s8),
              _FormatOption(
                selected: _format == _Format.excel,
                icon: Symbols.table_chart_rounded,
                color: AppColors.primary,
                title: 'athleteCareerExport.excelParaAnalizar'.tr,
                subtitle: 'athleteCareerExport.hojasPerfilParticipacionesTempor'.tr,
                onTap: () => setState(() => _format = _Format.excel),
              ),
              const SizedBox(height: AppSpace.s8),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: _exporting ? null : () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.textSecondary,
              minimumSize: const Size(0, 46),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
            ),
            child: Text('comun.cancelar'.tr),
          ),
          const SizedBox(width: AppSpace.s8),
          AppButton.primary(onPressed: s == null || _exporting ? null : _export, icon: _exporting
                ? const SizedBox(
                    width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Icon(Symbols.download_rounded, size: 20), child: Text(_exporting ? 'bankExerciseForm.generando'.tr : 'athleteCareerExport.exportar'.tr)),
        ],
      ),
    );
  }

  /// Vista previa: medallero, temporadas y últimas participaciones.
  Widget _summary(AthleteCareerStats s) {
    final p = widget.profile;
    final tally = MedalTally(
        athleteId: p.athleteId, gold: s.gold, silver: s.silver, bronze: s.bronze, tournaments: s.tournaments);
    return MacroCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: _stat('${s.tournaments}', (s.tournaments == 1 ? 'ach.torneo' : 'ca.torneos').tr)),
          Expanded(child: _stat('${s.podiums}', (s.podiums == 1 ? 'ace.podio' : 'ace.podios').tr)),
          Expanded(child: _stat('${s.seasons}', (s.seasons == 1 ? 'ace.temporada' : 'ace.temporadas').tr)),
          Expanded(
              child: _stat(p.yearsInSport == null ? '-' : '${p.yearsInSport}', 'athleteCareerExport.anosBoccia'.tr)),
        ]),
        if (s.podiums > 0) ...[
          const SizedBox(height: AppSpace.s12),
          Center(child: MedalTallyRow(tally: tally, size: 30, alignment: WrapAlignment.center)),
        ],
        Divider(height: 24, color: AppColors.border),
        if (s.items.isEmpty)
          Text('athleteCareerExport.aunNoTieneParticipaciones'.tr,
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary))
        else ...[
          Text('athleteCareerExport.ultimasParticipaciones'.tr,
              style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w800, color: AppColors.primaryStrong)),
          const SizedBox(height: AppSpace.s8),
          for (final a in s.items.take(3))
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.s6),
              child: Row(children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: a.medal.color, shape: BoxShape.circle),
                ),
                const SizedBox(width: AppSpace.s8),
                Expanded(
                  child: Text(a.tournament,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                ),
                const SizedBox(width: AppSpace.s8),
                Text('${careerResult(a)} · ${a.eventDate.year}',
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              ]),
            ),
          if (s.items.length > 3)
            Text('athleteCareerExport.masInforme'.trParams({'a': '${s.items.length - 3}'}),
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ],
      ]),
    );
  }

  Widget _stat(String value, String label) => Column(children: [
        Text(value, style: TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w800, color: AppColors.primaryStrong)),
        const SizedBox(height: AppSpace.s2),
        Text(label,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
      ]);
}

class _FormatOption extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _FormatOption({
    required this.selected,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? AppColors.primary10 : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.all(AppSpace.s12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: selected ? AppColors.primary : AppColors.border, width: selected ? 1.6 : 1),
            ),
            child: Row(children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.md)),
                child: Icon(icon, color: color),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title,
                      style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                  const SizedBox(height: AppSpace.s2),
                  Text(subtitle, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                ]),
              ),
              Icon(selected ? Symbols.radio_button_checked_rounded : Symbols.radio_button_unchecked_rounded, fill: selected ? 1 : 0,
                  color: selected ? AppColors.primary : AppColors.iconMuted),
            ]),
          ),
        ),
      );
}
