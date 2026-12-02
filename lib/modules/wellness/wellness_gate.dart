import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../core/routes/app_routes.dart';
import '../../core/services/auth_service.dart';
import '../../data/providers/wellness_provider.dart';
import 'wellness_navigation.dart';

/// Logica comun del gate diario.
abstract final class WellnessGate {
  /// Comprueba el estado de hoy del atleta (sin red si ya se consulto hoy)
  /// y, si debe responder, abre el cuestionario obligatorio. Si la consulta
  /// falla, lleva a la pantalla de verificacion (reintento): no se deja
  /// pasar sin verificar.
  static Future<void> enforce(BuildContext context) async {
    if (!AuthService.instance.isAuthenticated()) return;
    // Con contraseña temporal el backend rechaza todo (403): primero se
    // cambia la contraseña y despues se pide el cuestionario.
    if (AuthService.instance.mustChangePassword) return;
    if (!WellnessNavigation.isAthlete(context)) return;
    // La bienvenida va antes del cuestionario: no se interrumpe.
    if (Get.currentRoute == AppRoutes.onboardingIntro) return;
    final provider = context.read<WellnessProvider>();
    final status = await provider.checkToday();
    switch (status) {
      case WellnessGateStatus.mustComplete:
        WellnessNavigation.openMandatoryQuestionnaire();
      case WellnessGateStatus.error:
        if (Get.currentRoute != AppRoutes.wellnessGate) {
          Get.offAllNamed(AppRoutes.wellnessGate);
        }
      case WellnessGateStatus.unknown:
      case WellnessGateStatus.checking:
      case WellnessGateStatus.notRequired:
      case WellnessGateStatus.completed:
        break;
    }
  }
}

/// Middleware de GetX: envuelve cada pantalla protegida con
/// [WellnessGateGuard]. Asi el gate se aplica tambien al entrar por URL en
/// web o al recargar la pagina.
class WellnessGateMiddleware extends GetMiddleware {
  WellnessGateMiddleware() : super(priority: 2);

  @override
  Widget onPageBuilt(Widget page) => WellnessGateGuard(child: page);
}

/// Al mostrarse, comprueba el gate diario del atleta.
class WellnessGateGuard extends StatefulWidget {
  final Widget child;
  const WellnessGateGuard({super.key, required this.child});

  @override
  State<WellnessGateGuard> createState() => _WellnessGateGuardState();
}

class _WellnessGateGuardState extends State<WellnessGateGuard> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) WellnessGate.enforce(context);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Al volver la app a primer plano, si cambio el dia local desde la ultima
/// consulta, vuelve a consultar `me/today` (y muestra el cuestionario si
/// corresponde). Se coloca en `GetMaterialApp.builder`.
class WellnessLifecycleWatcher extends StatefulWidget {
  final Widget child;
  const WellnessLifecycleWatcher({super.key, required this.child});

  @override
  State<WellnessLifecycleWatcher> createState() =>
      _WellnessLifecycleWatcherState();
}

class _WellnessLifecycleWatcherState extends State<WellnessLifecycleWatcher>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    final provider = context.read<WellnessProvider>();
    // Solo si ya se habia consultado y cambio el dia (o fallo antes).
    if (provider.gateStatus == WellnessGateStatus.unknown) return;
    if (!provider.needsCheck) return;
    final route = Get.currentRoute;
    if (route == AppRoutes.wellnessQuestionnaire ||
        route == AppRoutes.wellnessGate ||
        route == AppRoutes.login ||
        route == AppRoutes.splash) {
      return;
    }
    WellnessGate.enforce(context);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
