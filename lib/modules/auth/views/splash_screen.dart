import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/providers/session_provider.dart';
import '../../../core/services/register_draft.dart';
import '../../../core/services/biometric_service.dart';
import '../../../core/utils/navigation_helper.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/network/app_messenger.dart';
import '../../../core/services/team_invitation_service.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/brand/brand_art.dart';
import '../../../core/services/biomed_service.dart' show BiomedLaunch;

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    // Web: enlace del correo de invitación a un equipo (?invite=...).
    TeamInvitationService.readLaunchToken();
    // Web: enlace del correo de invitación al equipo biomédico (?equipo=biomedico).
    BiomedLaunch.read();
    _navigateToNext();
  }

  Future<void> _navigateToNext() async {
    // La animación dura aprox 4 segundos (240 frames a 60fps)
    await Future.delayed(const Duration(seconds: 4));
    if (!mounted) return;

    // Los datos del usuario ya se cargaron en main(); se releen por si
    // cambiaron (p. ej. otra pestana cerro o inicio sesion).
    final sessionProvider = context.read<SessionProvider>();
    await sessionProvider.loadSession();

    // Esperar a que AuthService restaure la sesión (refresh si el access
    // token expiró). Con el servidor "dormido" no se bloquea más de 20 s:
    // si el refresh sigue en curso, las peticiones lo esperarán.
    await AuthService.ready
        .timeout(const Duration(seconds: 20), onTimeout: () {});
    if (!mounted) return;

    final auth = AuthService.instance;
    final hasUser = sessionProvider.isLoggedIn;
    final biometricService = BiometricService();
    final biometricEnabled = await biometricService.isBiometricEnabled();
    if (!mounted) return;

    if (hasUser && auth.isAuthenticated()) {
      // Sesión válida → comprobar biometría
      if (biometricEnabled) {
        Navigator.of(context).pushReplacementNamed(AppRoutes.biometricLock);
      } else {
        NavigationHelper.goToDashboard(context);
      }
      // Abrió el enlace de invitación con la sesión iniciada: la invitación pasa a sus notificaciones.
      TeamInvitationService.claimLaunchToken();
      return;
    }

    // Sin tokens válidos: la contraseña no se guarda, así que hay que volver a
    // iniciar sesión (la huella solo desbloquea una sesión vigente).

    // Sin sesión → limpiar restos y al login. Si había un usuario, avisar
    // que la sesión expiró (y no dejarlo en una pantalla vacía).
    final hadSession = hasUser || auth.tokens != null;
    if (hadSession) await auth.logoutLocal();
    final draft = hadSession ? null : await RegisterDraft.load();
    if (!mounted) return;
    final nav = Navigator.of(context);
    // El logo del fondo del ingreso entra creciendo desde el centro.
    BrandIntro.pending = true;
    nav.pushReplacementNamed(AppRoutes.login);
    // Llegó con el enlace de invitación y no tiene sesión: directo a crear la cuenta
    // (con "Atrás" vuelve al inicio de sesión, por si ya tiene una).
    if (!hadSession && (TeamInvitationService.launchToken != null || BiomedLaunch.pending)) {
      nav.pushNamed(AppRoutes.register);
      return;
    }
    // Iba a mitad del registro (salió al correo por el código y la app se
    // recargó): vuelve a "Verifica tu correo".
    if (draft != null) {
      nav.pushNamed(AppRoutes.register);
      return;
    }
    if (hadSession) {
      AppMessenger.showAfterFrame(AppMessenger.sessionExpiredMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primaryFill,
      body: SizedBox(
        width: double.infinity,
        height: double.infinity,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s48),
            child: Lottie.asset(
              'assets/animations/splash_animation.json',
              width: 300,
              repeat: false,
              onLoaded: (composition) {
                // Opcional: Podrías ajustar el timer aquí basado en composition.duration
              },
            ),
          ),
        ),
      ),
    );
  }
}
