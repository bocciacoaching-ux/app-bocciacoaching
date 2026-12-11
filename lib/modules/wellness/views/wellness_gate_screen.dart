import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/providers/onboarding_provider.dart';
import '../../../data/providers/team_provider.dart';
import '../../../data/providers/wellness_provider.dart';
import '../wellness_navigation.dart';
import '../../../core/theme/app_dimens.dart';

/// Paso intermedio tras el login / al reanudar sesion (atletas): consulta
/// `GET /wellness/me/today` y decide:
/// - `mustComplete` → cuestionario obligatorio.
/// - en otro caso → dashboard.
/// - error de red → reintento (y opcion de cerrar sesion).
class WellnessGateScreen extends StatefulWidget {
  const WellnessGateScreen({super.key});

  @override
  State<WellnessGateScreen> createState() => _WellnessGateScreenState();
}

class _WellnessGateScreenState extends State<WellnessGateScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  Future<void> _check() async {
    // Contraseña temporal pendiente: primero hay que cambiarla.
    if (AuthService.instance.mustChangePassword) {
      Navigator.of(context).pushNamedAndRemoveUntil(
          AppRoutes.passwordChangeRequired, (_) => false);
      return;
    }

    // Atleta nuevo: primero la bienvenida (onboarding); al terminarla vuelve
    // a este gate y recien ahi se pide el cuestionario de bienestar.
    final userId = WellnessNavigation.currentUserId(context);
    if (userId != null) {
      final onboarding = context.read<OnboardingProvider>();
      if (onboarding.userId != userId) await onboarding.loadFor(userId);
      if (!mounted) return;
      if (!onboarding.introSeen) {
        Navigator.of(context).pushNamedAndRemoveUntil(
            AppRoutes.onboardingIntro, (_) => false);
        return;
      }
    }

    final provider = context.read<WellnessProvider>();
    // Tras el login siempre se consulta (otro dispositivo pudo responder).
    final status = await provider.checkToday(force: true);
    if (!mounted) return;
    switch (status) {
      case WellnessGateStatus.mustComplete:
        WellnessNavigation.openMandatoryQuestionnaire();
      case WellnessGateStatus.completed:
      case WellnessGateStatus.notRequired:
        Navigator.of(context).pushNamedAndRemoveUntil(
            AppRoutes.athleteDashboard, (_) => false);
      case WellnessGateStatus.error:
        // El 403 de contraseña temporal ya llevo a la pantalla de cambio.
        if (AuthService.instance.mustChangePassword) {
          Navigator.of(context).pushNamedAndRemoveUntil(
              AppRoutes.passwordChangeRequired, (_) => false);
        }
      case WellnessGateStatus.unknown:
      case WellnessGateStatus.checking:
        break; // La UI muestra el reintento.
    }
  }

  Future<void> _logout() async {
    final teamProvider = context.read<TeamProvider>();
    await AuthService.instance.logout(navigate: false);
    teamProvider.clear();
    Get.offAllNamed(AppRoutes.login);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WellnessProvider>();
    final failed = provider.gateStatus == WellnessGateStatus.error;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.s24),
                child: failed
                    ? _ErrorView(
                        message: provider.errorMessage ??
                            'No pudimos verificar tu cuestionario de hoy.',
                        onRetry: _check,
                        onLogout: _logout,
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: AppColors.primary),
                          SizedBox(height: AppSpace.s20),
                          Text(
                            'Verificando tu bienestar de hoy…',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: AppType.body, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final VoidCallback onLogout;

  const _ErrorView({
    required this.message,
    required this.onRetry,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.cloud_off_rounded, size: 56, color: AppColors.iconMuted),
        const SizedBox(height: AppSpace.s16),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: AppType.body, color: AppColors.textPrimary),
        ),
        const SizedBox(height: AppSpace.s24),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Reintentar'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primaryFill),
          ),
        ),
        const SizedBox(height: AppSpace.s8),
        TextButton.icon(
          onPressed: onLogout,
          icon: const Icon(Icons.logout_rounded),
          label: const Text('Cerrar sesión'),
        ),
      ],
    );
  }
}
