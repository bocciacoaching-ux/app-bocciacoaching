import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import '../../../data/providers/session_provider.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/biometric_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/network/app_messenger.dart';
import '../../../core/utils/navigation_helper.dart';
import '../../../core/theme/app_dimens.dart';

/// Pantalla de bloqueo biométrico.
/// Se muestra al abrir la app o al volver del segundo plano
/// cuando el usuario tiene activado el desbloqueo biométrico.
class BiometricLockScreen extends StatefulWidget {
  const BiometricLockScreen({super.key});

  @override
  State<BiometricLockScreen> createState() => _BiometricLockScreenState();
}

class _BiometricLockScreenState extends State<BiometricLockScreen> {
  final BiometricService _biometricService = BiometricService();
  final AuthService _authService = AuthService();
  String _biometricLabel = 'Biometría';
  bool _isAuthenticating = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadLabel();
    // Lanzar autenticación automáticamente al abrir la pantalla
    WidgetsBinding.instance.addPostFrameCallback((_) => _authenticate());
  }

  Future<void> _loadLabel() async {
    final label = await _biometricService.getBiometricLabel();
    if (mounted) {
      setState(() => _biometricLabel = label);
    }
  }

  Future<void> _authenticate() async {
    if (_isAuthenticating) return;
    setState(() {
      _isAuthenticating = true;
      _errorMessage = null;
    });

    final success = await _biometricService.authenticate(
      reason: 'Autentícate para acceder a Boccia Coaching',
    );

    if (!mounted) return;

    if (!success) {
      setState(() => _isAuthenticating = false);
      return;
    }

    // Biometría exitosa. Si la sesión JWT sigue vigente (renovándola si el
    // access token expiró) se entra directamente, sin volver a enviar la
    // contraseña.
    final sessionProvider = context.read<SessionProvider>();
    if (_authService.isAuthenticated() && sessionProvider.isLoggedIn) {
      await _authService.validAccessToken();
      if (!mounted) return;
      if (_authService.isAuthenticated()) {
        setState(() => _isAuthenticating = false);
        NavigationHelper.goToDashboard(context);
        return;
      }
    }

    // Sin sesión vigente: la contraseña no se guarda en el dispositivo, así
    // que hay que iniciar sesión de nuevo.
    if (!mounted) return;
    setState(() => _isAuthenticating = false);
    await _authService.logoutLocal();
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed('/');
    AppMessenger.showAfterFrame(AppMessenger.sessionExpiredMessage);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.headerGradientTop,
              AppColors.headerGradientBottom,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Logo
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s40),
                child: SvgPicture.asset(
                  'assets/images/isologo-h-crema.svg',
                  semanticsLabel: 'Boccia Coaching',
                  height: 80,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: AppSpace.s48),

              // Icono de biometría
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: AppColors.white.withAlpha(25),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.fingerprint,
                  size: 48,
                  color: AppColors.white,
                ),
              ),
              const SizedBox(height: AppSpace.s24),

              // Texto informativo
              Text(
                'Desbloquear con $_biometricLabel',
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: AppType.titleSm,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpace.s8),
              Text(
                'Usa $_biometricLabel para acceder a la aplicación',
                style: TextStyle(
                  color: AppColors.white.withAlpha(179),
                  fontSize: AppType.body,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpace.s48),

              // Mensaje de error si la API falla
              if (_errorMessage != null) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.s32),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.s12, vertical: AppSpace.s12),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(25),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(
                          color: Colors.white.withAlpha(77)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline,
                            color: Colors.white, size: 18),
                        const SizedBox(width: AppSpace.s8),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: AppType.bodySm,
                              fontWeight: FontWeight.w500,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.s16),
                // Botón para ir al login manual
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pushReplacementNamed('/');
                  },
                  child: const Text(
                    'Iniciar sesión con correo y contraseña',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: AppType.body,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                      decorationColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.s8),
              ],

              // Botón para reintentar
              if (!_isAuthenticating && _errorMessage == null)
                ElevatedButton.icon(
                  onPressed: _authenticate,
                  icon: const Icon(Icons.fingerprint),
                  label: Text('Usar $_biometricLabel'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.surface,
                    foregroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.s32,
                      vertical: AppSpace.s12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    textStyle: const TextStyle(fontFamily: AppType.fontFamily, 
                      fontSize: AppType.bodyLg,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              else if (_isAuthenticating)
                const CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(AppColors.white),
                ),
            ],
          ),
        ),
        ),
      ),
    );
  }
}
