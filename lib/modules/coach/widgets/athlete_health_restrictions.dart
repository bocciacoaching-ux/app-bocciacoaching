import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

import '../../../core/services/biomed_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../biomed/widgets/biomed_widgets.dart';

/// Lo que el entrenador ve de la salud de su atleta: si puede entrenar y la
/// indicación del equipo biomédico, sin diagnóstico. No muestra nada si no hay
/// restricciones activas.
class AthleteHealthRestrictionsCard extends StatefulWidget {
  final String athleteId;
  const AthleteHealthRestrictionsCard({super.key, required this.athleteId});

  @override
  State<AthleteHealthRestrictionsCard> createState() => _AthleteHealthRestrictionsCardState();
}

class _AthleteHealthRestrictionsCardState extends State<AthleteHealthRestrictionsCard> {
  List<AthleteRestriction> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await BiomedService.instance.athleteRestrictions(widget.athleteId);
    if (!mounted || r.data == null) return;
    setState(() => _items = r.data!);
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s16),
      child: RestrictionsList(items: _items),
    );
  }
}

class RestrictionsList extends StatelessWidget {
  final List<AthleteRestriction> items;
  const RestrictionsList({super.key, required this.items});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final r in items)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.s8),
            child: Builder(builder: (context) {
              final (fg, bg) = availabilityColors(r.availability);
              return Container(
                padding: const EdgeInsets.all(AppSpace.s12),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: fg.withAlpha(0x55)),
                ),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(r.availability == 'unavailable' ? Symbols.block_rounded : Symbols.health_and_safety_rounded, color: fg),
                  const SizedBox(width: AppSpace.s12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${availabilityLabel(r.availability)} · ${r.title}',
                          style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700, color: fg)),
                      if (r.restriction != null)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpace.s2),
                          child: Text(r.restriction!, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary)),
                        ),
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpace.s2),
                        child: Text(
                          r.expectedReturn == null
                              ? 'bio.coach.segun'.trParams({'a': specialtyLabel(r.specialty).toLowerCase()})
                              : 'bio.coach.retorno'.trParams({'a': bioDate(r.expectedReturn!), 'b': specialtyLabel(r.specialty).toLowerCase()}),
                          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                        ),
                      ),
                    ]),
                  ),
                ]),
              );
            }),
          ),
      ]);
}

/// Aviso abierto desde una notificación del equipo biomédico.
Future<void> showAthleteRestrictionsDialog(BuildContext context, {required String athleteId, String? athleteName}) async {
  final r = await BiomedService.instance.athleteRestrictions(athleteId);
  if (!context.mounted) return;
  final items = r.data ?? const <AthleteRestriction>[];
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(athleteName ?? 'bio.coach.titulo'.tr),
      content: SizedBox(
        width: 440,
        child: r.error != null
            ? Text(r.error!)
            : items.isEmpty
                ? Text('bio.coach.sinRestricciones'.tr)
                : SingleChildScrollView(child: RestrictionsList(items: items)),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text('comun.cerrar'.tr))],
    ),
  );
}
