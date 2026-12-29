import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../core/features/plan_sales.dart';
import '../../core/services/plan_payment_service.dart' show formatMoney;
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../data/models/app_feature.dart';
import '../../data/models/local_currency.dart';
import '../../data/providers/feature_provider.dart';
import '../../modules/shared/views/plan_payment_screen.dart';
import 'app_button.dart';
import 'exchange_rate_note.dart';

/// Función bloqueada: dice qué es, qué planes del rol la incluyen con su
/// costo (los que se configuran en el back office) y lleva a comprarlos.
/// En las apps instaladas solo informa (ver [planSalesEnabled]).
class LockedPlanOffer extends StatefulWidget {
  final String featureKey;

  /// Se llama antes de abrir la compra (el modal se cierra).
  final VoidCallback? onLeave;

  /// Acción cuando no hay nada que comprar o el usuario no quiere hacerlo.
  final String dismissLabel;
  final VoidCallback onDismiss;

  const LockedPlanOffer({
    super.key,
    required this.featureKey,
    required this.dismissLabel,
    required this.onDismiss,
    this.onLeave,
  });

  @override
  State<LockedPlanOffer> createState() => _LockedPlanOfferState();
}

class _LockedPlanOfferState extends State<LockedPlanOffer> {
  String? _planId;

  void _open(String? planId) {
    final navigator = Navigator.of(context, rootNavigator: true);
    widget.onLeave?.call();
    navigator.push(MaterialPageRoute(builder: (_) => PlanPaymentScreen(initialPlanId: planId)));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FeatureProvider>();
    final feature = provider.feature(widget.featureKey);
    final name = feature?.name ?? 'featureLock.estaFuncionalidad'.tr;
    final plans = planSalesEnabled
        ? (feature?.availableIn ?? const <FeaturePlan>[]).where((p) => p.isPaid).toList()
        : const <FeaturePlan>[];
    final selected = plans.where((p) => p.subscriptionTypeId == _planId).firstOrNull ?? plans.firstOrNull;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: AppColors.chart5Bg, shape: BoxShape.circle),
            child: Icon(Symbols.lock_rounded, size: 32, color: AppColors.chart5),
          ),
        ),
        const SizedBox(height: AppSpace.s16),
        Text(
          'fl.noIncluida'.trParams({'a': name, 'b': provider.plan != null ? ' ${provider.plan!.name}' : ''}),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.bold, height: 1.3),
        ),
        if (feature != null && feature.description.isNotEmpty) ...[
          const SizedBox(height: AppSpace.s8),
          Text(
            feature.description,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: AppType.body, color: AppColors.textSecondary, height: 1.4),
          ),
        ],
        const SizedBox(height: AppSpace.s20),
        if (selected == null)
          AppButton.primary(onPressed: widget.onDismiss, expand: true, child: Text(widget.dismissLabel))
        else ...[
          Text(
            (plans.length == 1 ? 'featureLock.incluidaEnUno' : 'featureLock.incluidaEn').tr,
            style: const TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppSpace.s8),
          for (final p in plans)
            _PlanOption(
              plan: p,
              local: provider.local,
              selected: p == selected,
              onTap: () => setState(() => _planId = p.subscriptionTypeId),
            ),
          const SizedBox(height: AppSpace.s8),
          AppButton.primary(
            onPressed: () => _open(selected.subscriptionTypeId),
            expand: true,
            child: Text('featureLock.comprar'.trParams({'a': selected.name})),
          ),
          const SizedBox(height: AppSpace.s4),
          AppButton.tertiary(onPressed: widget.onDismiss, expand: true, child: Text(widget.dismissLabel)),
          const SizedBox(height: AppSpace.s8),
          Text(
            'featureLock.comoPagas'.tr,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, height: 1.4),
          ),
          if (provider.local != null) ...[
            const SizedBox(height: AppSpace.s8),
            ExchangeRateNote(local: provider.local!, textAlign: TextAlign.center),
          ],
        ],
      ],
    );
  }
}

class _PlanOption extends StatelessWidget {
  final FeaturePlan plan;
  final LocalCurrency? local;
  final bool selected;
  final VoidCallback onTap;

  const _PlanOption({required this.plan, this.local, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cents = (plan.monthlyPrice * 100).round();
    final reference = TextStyle(fontSize: AppType.label, color: AppColors.textSecondary);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s8),
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: selected,
        child: Material(
          color: selected ? AppColors.primaryContainer : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.all(AppSpace.s12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: selected ? AppColors.primary : AppColors.border, width: selected ? 2 : 1),
              ),
              child: Row(children: [
                Icon(
                  selected ? Symbols.radio_button_checked_rounded : Symbols.radio_button_unchecked_rounded,
                  size: 20,
                  color: selected ? AppColors.primary : AppColors.textSecondary,
                ),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Text(plan.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.body)),
                ),
                const SizedBox(width: AppSpace.s8),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(formatMoney(cents, 'USD'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
                  Text('featureLock.alMes'.tr, style: reference),
                  if (local != null) Text(local!.approx(cents), style: reference),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
