import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/features/feature_keys.dart';
import '../../../core/reports/report_file_saver.dart';
import '../../../core/services/mesocycle_distribution_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/macrocycle.dart';
import '../../../data/providers/macrocycle_provider.dart';
import '../../../data/providers/session_provider.dart';
import '../../../data/providers/team_provider.dart';
import '../../../shared/widgets/feature_lock.dart';
import '../services/macrocycle_excel_export.dart';
import 'macrocycle_style.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';

/// Exporta el macrociclo a Excel con el membrete de la marca.
///
/// - Web: el navegador descarga el archivo.
/// - Móvil/escritorio: se guarda y se ofrece abrirlo o compartirlo; con
///   [share] se abre directamente el menú de compartir.
Future<void> exportMacrocycleToExcel(
  BuildContext context,
  Macrocycle macrocycle, {
  bool share = false,
}) async {
  // Exportar depende del plan (candado + invitación a cambiar).
  if (!FeatureGate.check(context, FeatureKeys.coachMacrocyclesExport)) return;

  final coachName = context.read<SessionProvider>().session?.fullName;
  final teamName = context.read<TeamProvider>().selectedTeam?.nameTeam;
  final navigator = Navigator.of(context, rootNavigator: true);
  final provider = context.read<MacrocycleProvider>();

  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (_) => const _ExportingDialog(),
  );

  MacrocycleExportResult result;
  try {
    // Porcentajes por tipo de mesociclo del entrenador (si no responde, sin ellos).
    final mesoDistributions = await MesocycleDistributionService.instance.customMap();
    // La lista trae solo el resumen: el Excel necesita todas las semanas.
    if (macrocycle.isSummary) macrocycle = await provider.getFull(macrocycle);
    result = await MacrocycleExcelExport.exportToExcel(
      macrocycle,
      coachName: coachName,
      teamName: teamName,
      mesoDistributions: mesoDistributions,
    );
  } catch (e) {
    navigator.pop();
    if (context.mounted) {
      showMacroSnack(context, 'No se pudo generar el Excel: $e', error: true);
    }
    return;
  }
  navigator.pop();
  if (!context.mounted) return;

  if (result.downloadedInBrowser) {
    showMacroSnack(context, 'Descargando ${result.fileName}', success: true);
    return;
  }

  final path = result.filePath!;
  Future<void> doShare() => shareReportFile(
        path,
        mimeType: MacrocycleExcelExport.xlsxMimeType,
        subject: 'Macrociclo: ${macrocycle.name}',
        text: 'Macrociclo de ${macrocycle.athleteName} · '
            '${MacroStyle.range(macrocycle.startDate, macrocycle.endDate)}',
      );

  if (share) {
    await doShare();
    return;
  }

  await showAppModal<void>(
    context: context,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s12, AppSpace.s20, AppSpace.s16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: AppSpace.s16),
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.primary10,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.table_view_rounded, color: AppColors.primary),
                ),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Excel listo',
                          style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold)),
                      const SizedBox(height: AppSpace.s2),
                      Text(result.fileName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.s16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.of(ctx).pop();
                      final opened = await openReportFile(path);
                      if (!opened && context.mounted) {
                        showMacroSnack(context,
                            'No hay una aplicación para abrir archivos de Excel. Compártelo para verlo.');
                      }
                    },
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: const Text('Abrir'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () async {
                      Navigator.of(ctx).pop();
                      await doShare();
                    },
                    icon: const Icon(Icons.share_outlined, size: 18),
                    label: const Text('Compartir'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primaryFill,
                      padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _ExportingDialog extends StatelessWidget {
  const _ExportingDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Padding(
        padding: EdgeInsets.all(AppSpace.s20),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.primary),
            ),
            SizedBox(width: AppSpace.s16),
            Flexible(child: Text('Generando Excel con el membrete…')),
          ],
        ),
      ),
    );
  }
}
