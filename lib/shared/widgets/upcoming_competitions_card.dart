import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import 'package:get/get.dart';

import '../../core/i18n/i18n_dates.dart';
import '../../core/routes/app_routes.dart';
import '../../core/services/competition_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/utils/menu_navigation.dart';
import '../../core/features/feature_keys.dart';
import '../../data/providers/feature_provider.dart';

/// Tarjeta "Próximas competencias" para los tableros: las 3 más cercanas.
/// Sin competencias programadas no ocupa espacio. [athlete] decide la fuente
/// (mis convocatorias o las que gestiono) y a dónde lleva el toque.
class UpcomingCompetitionsCard extends StatefulWidget {
  final bool athlete;
  const UpcomingCompetitionsCard({super.key, required this.athlete});

  @override
  State<UpcomingCompetitionsCard> createState() => _UpcomingCompetitionsCardState();
}

class _UpcomingCompetitionsCardState extends State<UpcomingCompetitionsCard> {
  List<({String name, DateTime date, String? place})> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final now = DateTime.now().subtract(const Duration(days: 1));
    List<({String name, DateTime date, String? place})> items;
    if (widget.athlete) {
      final r = await CompetitionService.instance.mine();
      items = [
        for (final c in r.data ?? const <MyCompetition>[])
          if (c.status == 'scheduled' && c.startDate != null && c.startDate!.isAfter(now))
            (name: c.name, date: c.startDate!, place: c.location),
      ];
    } else {
      final r = await CompetitionService.instance.list();
      items = [
        for (final c in r.data ?? const <Competition>[])
          if (c.status == 'scheduled' && c.startDate != null && c.startDate!.isAfter(now))
            (name: c.name, date: c.startDate!, place: c.location),
      ];
    }
    items.sort((a, b) => a.date.compareTo(b.date));
    if (mounted) setState(() => _items = items.take(3).toList());
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) return const SizedBox.shrink();
    if (context.watch<FeatureProvider>().isHidden(FeatureKeys.competitions(isAthlete: widget.athlete))) {
      return const SizedBox.shrink();
    }
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onTap: () =>
            MenuNavigation.go(context, widget.athlete ? AppRoutes.myCompetitions : AppRoutes.competitions),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Symbols.emoji_events_rounded, size: 18, color: AppColors.primaryStrong),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text('comp.proximasCard'.tr,
                    style: TextStyle(
                        fontSize: AppType.bodySm, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              ),
              Icon(Symbols.chevron_right_rounded, size: 18, color: AppColors.iconMuted),
            ]),
            const SizedBox(height: AppSpace.s8),
            for (final c in _items)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.s4),
                child: Row(children: [
                  SizedBox(
                    width: 56,
                    child: Text(fechaCorta(c.date, year: false),
                        style: TextStyle(
                            fontSize: AppType.label, fontWeight: FontWeight.w700, color: AppColors.primaryStrong)),
                  ),
                  Expanded(
                    child: Text(
                      (c.place ?? '').isEmpty ? c.name : '${c.name} · ${c.place}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                    ),
                  ),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}
