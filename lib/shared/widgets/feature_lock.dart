import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/network/app_messenger.dart';
import '../../core/services/feature_service.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/app_feature.dart';
import '../../data/providers/feature_provider.dart';
import '../../data/providers/session_provider.dart';

/// Uso de funcionalidades segun el plan (ver `docs/FEATURES.md`).
abstract final class FeatureGate {
  /// `true` si [key] esta habilitada. Si no, abre la hoja "Mejora tu plan"
  /// y devuelve `false`.
  static bool check(BuildContext context, String key) {
    final features = context.read<FeatureProvider>();
    if (features.isEnabled(key)) return true;
    showUpgradeSheet(context, key);
    return false;
  }

  /// Ejecuta [action] solo si [key] esta habilitada.
  static void run(BuildContext context, String key, VoidCallback action) {
    if (check(context, key)) action();
  }
}

/// Hoja que invita a cambiar de plan para usar [featureKey].
Future<void> showUpgradeSheet(BuildContext context, String featureKey) {
  return showModalBottomSheet<void>(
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
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.accent2x10,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Icon(Icons.lock_rounded, size: size, color: AppColors.accent2),
    );
  }
}

/// Envuelve una tarjeta: si la funcionalidad esta bloqueada la atenua, le
/// pone un candado con "Mejorar plan" y al tocarla abre la hoja.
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
    final locked = context.watch<FeatureProvider>().isLocked(featureKey);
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
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: const [
                  BoxShadow(color: Color(0x22000000), blurRadius: 8),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.lock_rounded, size: 16, color: AppColors.accent2),
                  SizedBox(width: 6),
                  Text('Mejorar plan',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.neutral1)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UpgradeSheet extends StatefulWidget {
  final String featureKey;
  const _UpgradeSheet({required this.featureKey});

  @override
  State<_UpgradeSheet> createState() => _UpgradeSheetState();
}

class _UpgradeSheetState extends State<_UpgradeSheet> {
  final _service = FeatureService();
  FeaturePlan? _selected;
  bool _sending = false;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FeatureProvider>();
    final AppFeature? feature = provider.feature(widget.featureKey);
    final plans = feature?.availableIn ?? const <FeaturePlan>[];
    _selected ??= plans.isNotEmpty ? plans.first : null;
    final name = feature?.name ?? 'Esta funcionalidad';
    final bottom = MediaQuery.of(context).padding.bottom;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(24, 12, 24, 24 + bottom),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.neutral7,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Center(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(
                    color: AppColors.accent2x10,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.lock_rounded,
                      size: 32, color: AppColors.accent2),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Mejora tu plan',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                '"$name" no está incluida en tu plan'
                '${provider.plan != null ? ' ${provider.plan!.name}' : ''}.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 14, color: AppColors.textSecondary, height: 1.4),
              ),
              if (feature != null && feature.description.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  feature.description,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 13, color: AppColors.neutral5, height: 1.4),
                ),
              ],
              const SizedBox(height: 20),
              if (plans.isNotEmpty) ...[
                const Text('Disponible en',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.neutral4)),
                const SizedBox(height: 8),
                ...plans.map((plan) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _planTile(plan),
                    )),
                const SizedBox(height: 8),
              ],
              SizedBox(
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _sending ? null : () => _request(name),
                  icon: _sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppColors.white),
                        )
                      : const Icon(Icons.workspace_premium_rounded),
                  label: Text(_selected != null
                      ? 'Solicitar plan ${_selected!.name}'
                      : 'Solicitar cambio de plan'),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Ahora no'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _planTile(FeaturePlan plan) {
    final selected = _selected?.subscriptionTypeId == plan.subscriptionTypeId;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() => _selected = plan),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.neutral8,
            width: selected ? 2 : 1,
          ),
          color: selected ? AppColors.primary10 : AppColors.white,
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: selected ? AppColors.primary : AppColors.neutral6,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(plan.name,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 15)),
            ),
            Text(plan.priceLabel,
                style: const TextStyle(
                    color: AppColors.textSecondary, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Future<void> _request(String featureName) async {
    setState(() => _sending = true);
    final error = await _service.requestPlanChange(
      featureName: featureName,
      currentPlan: context.read<FeatureProvider>().plan?.name,
      targetPlan: _selected?.name,
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (error != null) {
      AppMessenger.show(error, isError: true);
      return;
    }
    Navigator.of(context).pop();
    AppMessenger.show(
        'Recibimos tu solicitud. Nuestro equipo te contactará para cambiar de plan.');
  }
}


/// Hoja con lo que incluye el plan actual para el rol activo: funcionalidades
/// habilitadas (✓) y bloqueadas (candado, al tocarlas invita a cambiar de plan).
Future<void> showPlanFeaturesSheet(BuildContext context) {
  return showModalBottomSheet<void>(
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
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(20, 12, 20, 16 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.neutral7,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            provider.plan != null ? 'Plan ${provider.plan!.name}' : 'Tu plan',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(provider.planValidityLabel,
              style: const TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 16),
          if (!provider.loaded)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: features.length,
                separatorBuilder: (_, __) =>
                    const Divider(height: 1, color: AppColors.neutral8),
                itemBuilder: (context, i) {
                  final f = features[i];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: f.enabled
                        ? const Icon(Icons.check_circle_rounded,
                            color: AppColors.success)
                        : const FeatureLockIcon(size: 18),
                    title: Text(f.name,
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: f.enabled
                                ? AppColors.textPrimary
                                : AppColors.neutral5)),
                    subtitle: Text(f.description,
                        style: const TextStyle(fontSize: 12)),
                    trailing: f.enabled
                        ? null
                        : const Text('Mejorar',
                            style: TextStyle(
                                color: AppColors.primary,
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
