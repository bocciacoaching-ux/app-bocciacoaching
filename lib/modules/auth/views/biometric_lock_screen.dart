import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../../shared/widgets/app_button.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import '../../../data/providers/session_provider.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/biometric_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/network/app_messenger.dart';
import '../../../core/utils/navigation_helper.dart';
import '../../../core/theme/app_dimens.dart';
import 'widgets/responsive_auth_layout.dart';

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
  String _biometricLabel = 'register.biometria'.tr;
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
      reason: 'biometricLock.autenticateParaAccederBoccia'.tr,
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
    // Mismo diseño del ingreso: fondo con el logo de la marca y hoja blanca.
    return ResponsiveAuthLayout(
      logo: SvgPicture.asset(
        'assets/images/isologo-h-crema.svg',
        semanticsLabel: 'Boccia Coaching',
        height: 80,
        fit: BoxFit.contain,
      ),
      content: _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(AppSpace.s24, AppSpace.s32, AppSpace.s24, AppSpace.s24 + bottomPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Icono de biometría
          Center(
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(color: AppColors.primary10, shape: BoxShape.circle),
              child: Icon(Symbols.fingerprint_rounded, size: 48, color: AppColors.primary),
            ),
          ),
          const SizedBox(height: AppSpace.s24),
          Text(
            'biometricLock.desbloquearCon'.trParams({'a': '$_biometricLabel'}),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: AppType.headline,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpace.s6),
          Text(
            'biometricLock.usaParaAccederAplicacion'.trParams({'a': '$_biometricLabel'}),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: AppType.body, color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpace.s32),

          // Mensaje de error si la API falla
          if (_errorMessage != null) ...[
            Container(
              padding: const EdgeInsets.all(AppSpace.s12),
              decoration: BoxDecoration(
                color: AppColors.errorBg,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(
                children: [
                  Icon(Symbols.error_rounded, color: AppColors.error, size: 18),
                  const SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(
                        color: AppColors.error,
                        fontSize: AppType.bodySm,
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.s16),
          ],

          // Botón para reintentar
          AppButton.primary(
            onPressed: _isAuthenticating ? null : _authenticate,
            loading: _isAuthenticating,
            expand: true,
            icon: const Icon(Symbols.fingerprint_rounded),
            child: Text('biometricLock.usar'.trParams({'a': '$_biometricLabel'})),
          ),
          const SizedBox(height: AppSpace.s12),
          // Siempre se puede entrar con correo y contraseña.
          AppButton.tertiary(
            onPressed: _isAuthenticating ? null : () => Navigator.of(context).pushReplacementNamed('/'),
            expand: true,
            child: Text('biometricLock.iniciarSesionConCorreo'.tr),
          ),
        ],
      ),
    );
  }
}
