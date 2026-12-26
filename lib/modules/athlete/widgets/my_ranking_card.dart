import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../../core/features/feature_keys.dart';
import '../../../core/i18n/i18n_dates.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/services/ranking_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../core/utils/menu_navigation.dart';
import '../../../data/providers/feature_provider.dart';
import '../../shared/widgets/ranking_widgets.dart';

/// "Mi ranking" en el inicio del atleta: su puesto mundial y el de su país.
/// Sin rankings publicados, o si el plan no lo incluye, no ocupa espacio.
class MyRankingCard extends StatefulWidget {
  const MyRankingCard({super.key});

  @override
  State<MyRankingCard> createState() => _MyRankingCardState();
}

class _MyRankingCardState extends State<MyRankingCard> {
  MyRanking? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await RankingService.instance.mine();
    if (mounted) setState(() => _data = r.data);
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    if (d == null || !d.hasRankings) return const SizedBox.shrink();
    if (context.watch<FeatureProvider>().isLocked(FeatureKeys.athleteRanking)) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s12),
      child: MyRankingSummary(data: d, onTap: () => MenuNavigation.go(context, AppRoutes.ranking)),
    );
  }
}

/// Contenido de la tarjeta (sin cargar datos).
class MyRankingSummary extends StatelessWidget {
  final MyRanking data;
  final VoidCallback onTap;
  const MyRankingSummary({super.key, required this.data, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final list = data.list;
    final date = data.world?.date ?? data.country?.date;
    final hasSpot = data.world != null || data.country != null;
    final note = data.missing.isNotEmpty && !hasSpot
        ? 'rk.completaPerfil'.tr
        : !hasSpot
            ? 'rk.sinPuesto'.tr
            : [if (list != null) rankingListLabel(list), if (date != null) 'rk.actualizado'.trParams({'f': fechaCorta(date)})].join(' · ');
    return RankingCard(children: [
      InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(Symbols.leaderboard_rounded, size: 20, color: AppColors.primaryStrong),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text('rk.miRanking'.tr,
                    style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
              ),
              Icon(Symbols.chevron_right_rounded, size: 20, color: AppColors.iconMuted),
            ]),
            if (hasSpot) ...[
              const SizedBox(height: AppSpace.s12),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: RankingSpotTile(label: 'rk.mundial'.tr, spot: data.world)),
                const SizedBox(width: AppSpace.s12),
                Expanded(child: RankingSpotTile(label: data.countryName ?? 'rk.miPais'.tr, spot: data.country)),
              ]),
            ],
            const SizedBox(height: AppSpace.s8),
            Text(note, style: TextStyle(fontSize: AppType.label, height: 1.4, color: AppColors.textSecondary)),
          ]),
        ),
      ),
    ]);
  }
}
