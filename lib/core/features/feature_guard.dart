import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../data/providers/feature_provider.dart';
import '../../data/providers/session_provider.dart';
import '../theme/app_colors.dart';
import '../utils/menu_navigation.dart';
import '../utils/navigation_helper.dart';
import '../theme/app_dimens.dart';

/// Clave de la funcionalidad de una ruta segun el rol activo.
typedef FeatureKeyResolver = String Function(bool isAthlete);

/// Middleware de GetX: si el plan no incluye la funcionalidad de la ruta,
/// en lugar de la pantalla se muestra un aviso de que esta bloqueada. Funciona tambien al entrar por URL (web) y se actualiza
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

    final name = features.feature(key)?.name ?? 'featureLock.estaFuncionalidad'.tr;
    final hidden = features.isHidden(key);
    // Apagada para toda la app: dentro de otra pantalla no se muestra; como
    // pantalla, solo se avisa que no está disponible (sin ofrecer planes).
    if (hidden && !fullPage) return const SizedBox.shrink();
    final body = hidden ? _UnavailableMessage(name: name) : _LockedMessage(featureKey: key, name: name);
    if (!fullPage) return body;

    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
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
        padding: const EdgeInsets.all(AppSpace.s32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: AppColors.chart5Bg,
                  shape: BoxShape.circle,
                ),
                child: Icon(Symbols.lock_rounded,
                    size: 40, color: AppColors.chart5),
              ),
              const SizedBox(height: AppSpace.s20),
              Text(
                'featureGuard.estaBloqueada'.trParams({'a': '$name'}),
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: AppType.title, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: AppSpace.s8),
              Text(
                plan != null
                    ? 'featureGuard.estaFuncionalidadEstaBloqueada'.trParams({'a': '${plan.name}'})
                    : 'featureGuard.estaFuncionalidadEstaBloqueada2'.tr,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: AppColors.textSecondary, height: 1.4),
              ),
              const SizedBox(height: AppSpace.s24),
              TextButton(
                onPressed: () => MenuNavigation.go(
                    context, NavigationHelper.dashboardRoute(context)),
                child: Text('bn.irInicio'.tr),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Funcionalidad apagada para toda la app (back office): se informa y se
/// ofrece volver al inicio.
class _UnavailableMessage extends StatelessWidget {
  final String name;
  const _UnavailableMessage({required this.name});

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.s32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(color: AppColors.surfaceVariant, shape: BoxShape.circle),
                child: Icon(Symbols.block_rounded, size: 40, color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpace.s20),
              Text('featureGuard.noDisponibleTitulo'.trParams({'a': name}),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: AppType.title, fontWeight: FontWeight.bold)),
              const SizedBox(height: AppSpace.s8),
              Text('featureGuard.noDisponibleMsj'.tr,
                  textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary, height: 1.4)),
              const SizedBox(height: AppSpace.s24),
              TextButton(
                onPressed: () => MenuNavigation.go(context, NavigationHelper.dashboardRoute(context)),
                child: Text('bn.irInicio'.tr),
              ),
            ]),
          ),
        ),
      );
}
