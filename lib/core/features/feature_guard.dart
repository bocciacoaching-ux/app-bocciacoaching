import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../data/providers/feature_provider.dart';
import '../../data/providers/session_provider.dart';
import '../../shared/widgets/feature_lock.dart';
import '../theme/app_colors.dart';
import '../utils/menu_navigation.dart';
import '../utils/navigation_helper.dart';

/// Clave de la funcionalidad de una ruta segun el rol activo.
typedef FeatureKeyResolver = String Function(bool isAthlete);

/// Middleware de GetX: si el plan no incluye la funcionalidad de la ruta,
/// en lugar de la pantalla se muestra un aviso con candado e invitacion a
/// cambiar de plan. Funciona tambien al entrar por URL (web) y se actualiza
/// solo cuando terminan de cargarse las funcionalidades.
class FeatureGuard extends GetMiddleware {
  final FeatureKeyResolver keyFor;

  FeatureGuard(this.keyFor) : super(priority: 3);

  /// Ruta con la misma funcionalidad para cualquier rol.
  FeatureGuard.fixed(String key) : this((_) => key);

  @override
  Widget onPageBuilt(Widget page) =>
      FeatureLockedView(keyFor: keyFor, fullPage: true, child: page);
}

/// Muestra [child] si la funcionalidad esta habilitada; si no, un aviso con
/// candado. Con [fullPage] incluye su propio Scaffold (para rutas).
class FeatureLockedView extends StatelessWidget {
  final FeatureKeyResolver keyFor;
  final Widget child;
  final bool fullPage;

  const FeatureLockedView({
    super.key,
    required this.keyFor,
    required this.child,
    this.fullPage = false,
  });

  @override
  Widget build(BuildContext context) {
    final isAthlete =
        context.watch<SessionProvider>().session?.isAthlete ?? false;
    final features = context.watch<FeatureProvider>();
    final key = keyFor(isAthlete);
    if (features.isEnabled(key)) return child;

    final name = features.feature(key)?.name ?? 'Esta funcionalidad';
    final body = _LockedMessage(featureKey: key, name: name);
    if (!fullPage) return body;

    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
        automaticallyImplyLeading: canPop,
      ),
      body: SafeArea(child: body),
    );
  }
}

class _LockedMessage extends StatelessWidget {
  final String featureKey;
  final String name;

  const _LockedMessage({required this.featureKey, required this.name});

  @override
  Widget build(BuildContext context) {
    final plan = context.watch<FeatureProvider>().plan;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: const BoxDecoration(
                  color: AppColors.accent2x10,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.lock_rounded,
                    size: 40, color: AppColors.accent2),
              ),
              const SizedBox(height: 20),
              Text(
                '$name no está en tu plan',
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                plan != null
                    ? 'Tu plan actual es ${plan.name}. Cámbialo para desbloquear esta funcionalidad.'
                    : 'Cambia de plan para desbloquear esta funcionalidad.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: AppColors.textSecondary, height: 1.4),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: () => showUpgradeSheet(context, featureKey),
                  icon: const Icon(Icons.workspace_premium_rounded),
                  label: const Text('Ver planes'),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => MenuNavigation.go(
                    context, NavigationHelper.dashboardRoute(context)),
                child: const Text('Ir al inicio'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
