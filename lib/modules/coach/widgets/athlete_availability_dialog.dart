import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

import '../../../core/i18n/i18n_dates.dart';
import '../../../core/services/availability_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../athlete/views/availability_screen.dart' show AvailabilityWeekStrip;

/// Días de entrenamiento de un atleta, para el entrenador: cuántos días puede
/// entrenar a la semana, hasta cuántas sesiones, en qué franjas y sus notas.
/// Se abre al tocar el aviso «… actualizó sus días de entrenamiento».
Future<void> showAthleteAvailabilityDialog(
  BuildContext context, {
  required String athleteId,
  String? athleteName,
}) =>
    showDialog<void>(
      context: context,
      builder: (_) => _AthleteAvailabilityDialog(athleteId: athleteId, athleteName: athleteName),
    );

/// Resumen de la semana: días disponibles y máximo de sesiones.
({int days, int sessions}) availabilityTotals(List<AvailabilityDay> days) {
  final available = days.where((d) => d.available).toList();
  return (
    days: available.length,
    sessions: available.fold(0, (sum, d) => sum + d.maxSessions),
  );
}

class _AthleteAvailabilityDialog extends StatefulWidget {
  final String athleteId;
  final String? athleteName;
  const _AthleteAvailabilityDialog({required this.athleteId, this.athleteName});

  @override
  State<_AthleteAvailabilityDialog> createState() => _AthleteAvailabilityDialogState();
}

class _AthleteAvailabilityDialogState extends State<_AthleteAvailabilityDialog> {
  late final Future<AvailabilityResult<AthleteAvailability>> _future =
      AvailabilityService.instance.forAthlete(widget.athleteId);

  @override
  Widget build(BuildContext context) {
    final name = (widget.athleteName ?? '').trim();
    final first = name.isEmpty ? 'disp.elAtleta'.tr : name.split(' ').first;
    return AlertDialog(
      title: Row(children: [
        CircleAvatar(
          backgroundColor: AppColors.primary10,
          child: Icon(Symbols.event_available_rounded, color: AppColors.primary),
        ),
        const SizedBox(width: AppSpace.s12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('disp.titulo'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
            if (name.isNotEmpty)
              Text(name, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ]),
        ),
      ]),
      content: SizedBox(
        width: 420,
        child: FutureBuilder<AvailabilityResult<AthleteAvailability>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(AppSpace.s24),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final a = snap.data?.data;
            if (a == null) {
              return Text(snap.data?.error ?? 'disp.noCargado'.tr,
                  style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm));
            }
            if (!a.isSet) {
              return Text('disp.sinDefinir'.trParams({'n': first}),
                  style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm));
            }
            final t = availabilityTotals(a.days);
            return SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                // Lo principal: cuántos días puede entrenar.
                Container(
                  padding: const EdgeInsets.all(AppSpace.s16),
                  decoration: BoxDecoration(
                    color: AppColors.primary10,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                  ),
                  child: Row(children: [
                    Text('${t.days}',
                        style: TextStyle(
                            fontSize: 40, height: 1, fontWeight: FontWeight.w800, color: AppColors.primaryStrong)),
                    const SizedBox(width: AppSpace.s12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(
                          t.days == 1 ? 'disp.diaSemana'.tr : 'disp.diasSemana'.tr,
                          style: TextStyle(
                              fontSize: AppType.body, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                        ),
                        if (t.days > 0)
                          Text(
                            t.sessions == 1
                                ? 'disp.hastaUnaSesion'.tr
                                : 'disp.hastaSesiones'.trParams({'n': '${t.sessions}'}),
                            style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                          ),
                      ]),
                    ),
                  ]),
                ),
                const SizedBox(height: AppSpace.s16),
                AvailabilityWeekStrip(days: a.days),
                const SizedBox(height: AppSpace.s12),
                if (t.days == 0)
                  Text('disp.ningunDia'.trParams({'n': first}),
                      style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary))
                else
                  for (final d in a.days.where((d) => d.available))
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.s6),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SizedBox(
                          width: 92,
                          child: Text(d.name,
                              style: TextStyle(
                                  fontSize: AppType.bodySm, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                        ),
                        Expanded(
                          child: Text(d.summary,
                              style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
                        ),
                      ]),
                    ),
                if ((a.notes ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: AppSpace.s8),
                  Container(
                    padding: const EdgeInsets.all(AppSpace.s12),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Text('“${a.notes!.trim()}”',
                        style: TextStyle(
                            fontSize: AppType.bodySm, fontStyle: FontStyle.italic, color: AppColors.textSecondary)),
                  ),
                ],
                if (a.updatedAt != null) ...[
                  const SizedBox(height: AppSpace.s12),
                  Text('disp.actualizado'.trParams({'f': fechaCorta(a.updatedAt!)}),
                      style: TextStyle(fontSize: AppType.caption, color: AppColors.iconMuted)),
                ],
              ]),
            );
          },
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text('comun.cerrar'.tr)),
      ],
    );
  }
}
