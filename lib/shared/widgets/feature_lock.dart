import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/app_feature.dart';
import '../../data/providers/feature_provider.dart';
import '../../data/providers/session_provider.dart';
import 'app_modal.dart';
import '../../core/theme/app_dimens.dart';
import 'app_button.dart';

/// Uso de funcionalidades segun el plan (ver `docs/FEATURES.md`).
abstract final class FeatureGate {
  /// `true` si [key] esta habilitada. Si no, avisa que esta bloqueada
  /// y devuelve `false`.
  static bool check(BuildContext context, String key) {
    final features = context.read<FeatureProvider>();
    if (features.isEnabled(key)) return true;
    if (features.isHidden(key)) {
      // Apagada para toda la app: no hay plan que ofrecer.
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text('featureLock.noDisponible'.tr)));
      return false;
    }
    showUpgradeSheet(context, key);
    return false;
  }

  /// Ejecuta [action] solo si [key] esta habilitada.
  static void run(BuildContext context, String key, VoidCallback action) {
    if (check(context, key)) action();
  }
}

/// Hoja que avisa que [featureKey] está bloqueada en el plan del usuario.
Future<void> showUpgradeSheet(BuildContext context, String featureKey) {
  return showAppModal<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _UpgradeSheet(featureKey: featureKey),
  );
}

/// Candado pequeño para opciones de menu y botones bloqueados.
class FeatureLockIcon extends StatelessWidget {
  final double size;
  const FeatureLockIcon({super.key, this.size = 16});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpace.s4),
      decoration: BoxDecoration(
        color: AppColors.chart5Bg,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Icon(Symbols.lock_rounded, size: size, color: AppColors.chart5),
    );
  }
}

/// Envuelve una tarjeta: si la funcionalidad esta bloqueada la atenua, le
/// pone un candado con "Bloqueado" y al tocarla avisa que esta bloqueada.
class FeatureLocked extends StatelessWidget {
  final String featureKey;
  final Widget child;

  const FeatureLocked({
    super.key,
    required this.featureKey,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final features = context.watch<FeatureProvider>();
    // Apagada para toda la app: la tarjeta no se muestra.
    if (features.isHidden(featureKey)) return const SizedBox.shrink();
    final locked = features.isLocked(featureKey);
    if (!locked) return child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => showUpgradeSheet(context, featureKey),
      child: Stack(
        children: [
          // Bloquea los toques del contenido original.
          AbsorbPointer(child: Opacity(opacity: 0.55, child: child)),
          Positioned(
            top: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s6),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.xl),
                boxShadow: AppShadow.sm,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Symbols.lock_rounded, size: 16, color: AppColors.chart5),
                  SizedBox(width: AppSpace.s6),
                  Text('featureLock.bloqueado'.tr,
                      style: TextStyle(
                          fontSize: AppType.label,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Aviso de funcionalidad bloqueada: solo informa, no ofrece cambiar de plan.
class _UpgradeSheet extends StatelessWidget {
  final String featureKey;
  const _UpgradeSheet({required this.featureKey});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FeatureProvider>();
    final AppFeature? feature = provider.feature(featureKey);
    final name = feature?.name ?? 'featureLock.estaFuncionalidad'.tr;
    final bottom = MediaQuery.of(context).padding.bottom;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      padding: EdgeInsets.fromLTRB(AppSpace.s24, AppSpace.s12, AppSpace.s24, AppSpace.s24 + bottom),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppSpace.s20),
              Center(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppColors.chart5Bg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Symbols.lock_rounded, size: 32, color: AppColors.chart5),
                ),
              ),
              const SizedBox(height: AppSpace.s16),
              Text(
                'featureLock.funcionalidadBloqueada'.tr,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: AppType.title, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: AppSpace.s8),
              Text(
                'fl.noIncluida'.trParams({'a': name, 'b': provider.plan != null ? ' ${provider.plan!.name}' : ''}),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: AppType.body, color: AppColors.textSecondary, height: 1.4),
              ),
              if (feature != null && feature.description.isNotEmpty) ...[
                const SizedBox(height: AppSpace.s4),
                Text(
                  feature.description,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary, height: 1.4),
                ),
              ],
              const SizedBox(height: AppSpace.s24),
              SizedBox(
                height: 48,
                child: AppButton.primary(onPressed: () => Navigator.of(context).pop(), expand: true, child: Text('register.entendido'.tr)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


/// Hoja con lo que incluye el plan actual para el rol activo: funcionalidades
/// habilitadas (✓) y bloqueadas (candado).
Future<void> showPlanFeaturesSheet(BuildContext context) {
  return showAppModal<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _PlanFeaturesSheet(),
  );
}

class _PlanFeaturesSheet extends StatelessWidget {
  const _PlanFeaturesSheet();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FeatureProvider>();
    final isAthlete =
        context.watch<SessionProvider>().session?.isAthlete ?? false;
    final features = provider
        .featuresForRole(isAthlete ? 'Athlete' : 'Coach')
        .where((f) => !f.isCore)
        .toList();
    final bottom = MediaQuery.of(context).padding.bottom;

    return Container(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      padding: EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s12, AppSpace.s20, AppSpace.s16 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppSpace.s16),
          Text(
            provider.plan != null ? 'featureLock.plan'.trParams({'a': '${provider.plan!.name}'}) : 'featureLock.tuPlan'.tr,
            style: const TextStyle(fontSize: AppType.title, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: AppSpace.s4),
          Text(provider.planValidityLabel,
              style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: AppSpace.s16),
          if (!provider.loaded)
            const Padding(
              padding: EdgeInsets.all(AppSpace.s24),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: features.length,
                separatorBuilder: (_, __) =>
                    Divider(height: 1, color: AppColors.border),
                itemBuilder: (context, i) {
                  final f = features[i];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: f.enabled
                        ? Icon(Symbols.check_circle_rounded, fill: 1,
                            color: AppColors.success)
                        : const FeatureLockIcon(size: 18),
                    title: Text(f.name,
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: f.enabled
                                ? AppColors.textPrimary
                                : AppColors.textSecondary)),
                    subtitle: Text(f.description,
                        style: const TextStyle(fontSize: AppType.label)),
                    trailing: f.enabled
                        ? null
                        : Text('featureLock.bloqueado'.tr,
                            style: TextStyle(
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w600)),
                    onTap: f.enabled
                        ? null
                        : () => showUpgradeSheet(context, f.key),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
