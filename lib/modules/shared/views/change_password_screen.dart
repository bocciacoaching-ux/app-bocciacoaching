import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/services/auth_service.dart';
import '../../../core/services/google_auth_service.dart';
import '../../../core/network/app_messenger.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/navigation_helper.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

class ChangePasswordScreen extends StatefulWidget {
  /// `true` cuando el usuario entró con una contraseña temporal: no puede
  /// volver atrás ni usar la app hasta cambiarla. Al terminar va a su
  /// dashboard. `false` = cambio voluntario desde el perfil.
  final bool forced;

  const ChangePasswordScreen({super.key, this.forced = false});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();

  final _currentPasswordCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();

  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  bool _loading = false;
  String? _errorMessage;

  /// Quien se registró con Google no conoce ninguna contraseña: confirma con
  /// Google y ese token reemplaza a la contraseña actual.
  String? _googleIdToken;
  String? _googleEmail;
  bool _googleLoading = false;
  bool _success = false;

  late final AnimationController _animController;
  late final Animation<double> _fadeIn;
  late final Animation<Offset> _slideUp;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeIn =
        CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _slideUp = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    _currentPasswordCtrl.dispose();
    _newPasswordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  // ── Enviar formulario ─────────────────────────────────────────────
  Future<void> _submit() async {
    setState(() {
      _errorMessage = null;
      _success = false;
    });

    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);

    // POST /api/v1/auth/change-password: el usuario sale del token. Devuelve
    // un par de tokens nuevos (AuthService los guarda) y cierra las demás
    // sesiones del usuario; esta sigue activa.
    final result = await AuthService.instance.changePassword(
      currentPassword: _googleIdToken == null ? _currentPasswordCtrl.text : '',
      newPassword: _newPasswordCtrl.text,
      confirmPassword: _confirmPasswordCtrl.text,
      googleIdToken: _googleIdToken,
    );

    if (!mounted) return;
    setState(() => _loading = false);

    if (result['success'] == true) {
      if (widget.forced) {
        // Los tokens nuevos ya no traen la marca de contraseña temporal.
        AppMessenger.show('changePassword.contrasenaActualizadaBienvenido'.tr);
        NavigationHelper.goToDashboard(context);
        return;
      }
      setState(() {
        _success = true;
        _googleIdToken = null;
        _googleEmail = null;
      });
      _currentPasswordCtrl.clear();
      _newPasswordCtrl.clear();
      _confirmPasswordCtrl.clear();
    } else {
      setState(() {
        _errorMessage = result['message'] as String? ??
            'changePassword.noPudoActualizarContrasena'.tr;
      });
    }
  }

  // ── Confirmar con Google ──────────────────────────────────────────
  Future<void> _confirmWithGoogle() async {
    setState(() {
      _googleLoading = true;
      _errorMessage = null;
    });
    final result = await GoogleAuthService().verifyEmailWithGoogle();
    if (!mounted) return;
    setState(() => _googleLoading = false);
    if (result['cancelled'] == true) return;
    final token = result['idToken'] as String?;
    if (result['success'] == true && token != null) {
      setState(() {
        _googleIdToken = token;
        _googleEmail = result['email'] as String?;
        _currentPasswordCtrl.clear();
      });
    } else {
      setState(() => _errorMessage = result['message'] as String? ??
          'changePassword.noPudoConfirmarTu'.tr);
    }
  }

  /// Reemplaza el campo de contraseña actual cuando ya se confirmó con Google.
  Widget _googleConfirmed() {
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.successBg,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.success.withAlpha((0.35 * 255).round())),
      ),
      child: Row(children: [
        Icon(Symbols.verified_user_rounded, color: AppColors.success, size: 20),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: Text(
            _googleEmail == null || _googleEmail!.isEmpty
                ? 'changePassword.confirmadoConGoogleNo'.tr
                : 'changePassword.confirmadoConGoogleNo2'.trParams({'a': '$_googleEmail'}),
            style: TextStyle(color: AppColors.textPrimary, fontSize: AppType.label),
          ),
        ),
        TextButton(
          onPressed: _loading
              ? null
              : () => setState(() {
                    _googleIdToken = null;
                    _googleEmail = null;
                  }),
          child: Text('changePassword.deshacer'.tr),
        ),
      ]),
    );
  }

  /// Para quien entró con Google y nunca tuvo contraseña.
  Widget _googleOption() {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.s8),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpace.s4,
        children: [
          Text('changePassword.creasteTuCuentaCon'.tr,
              style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.label)),
          TextButton.icon(
            onPressed: _loading || _googleLoading ? null : _confirmWithGoogle,
            icon: _googleLoading
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Symbols.g_mobiledata_rounded, size: 22),
            label: Text('changePassword.confirmarConGoogle'.tr),
          ),
        ],
      ),
    );
  }

  // ── Decoración de inputs ──────────────────────────────────────────
  InputDecoration _inputDecoration({
    required String hint,
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      prefixIcon: Icon(prefixIcon, color: AppColors.iconMuted, size: 20),
      hintText: hint,
      hintStyle:
          TextStyle(color: AppColors.textSecondary, fontSize: AppType.body),
      filled: true,
      fillColor: AppColors.surface,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: AppColors.borderStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: AppColors.borderStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: AppColors.error, width: 1.5),
      ),
      suffixIcon: suffixIcon,
    );
  }

  // ── Etiqueta de campo ─────────────────────────────────────────────
  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s6),
      child: Text.rich(
        TextSpan(children: [
          TextSpan(
            text: text,
            style: TextStyle(
              fontSize: AppType.bodySm,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          TextSpan(
            text: ' *',
            style: TextStyle(
                color: AppColors.error, fontWeight: FontWeight.w600),
          ),
        ]),
      ),
    );
  }

  // ── Banner de error ───────────────────────────────────────────────
  Widget _errorBanner(String message) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.errorBg,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border:
            Border.all(color: AppColors.error.withAlpha((0.35 * 255).round())),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Symbols.error_rounded,
              color: AppColors.error, size: 18),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: AppType.bodySm,
                fontWeight: FontWeight.w500,
                color: AppColors.error,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Banner de éxito ───────────────────────────────────────────────
  Widget _successBanner() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.successBg,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
            color: AppColors.success.withAlpha((0.35 * 255).round())),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Symbols.check_circle_rounded,
              color: AppColors.success, size: 18),
          SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(
              'changePassword.contrasenaActualizadaCorrectamen'.tr,
              style: TextStyle(
                fontSize: AppType.bodySm,
                fontWeight: FontWeight.w500,
                color: AppColors.success,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Chip de requisito de contraseña ──────────────────────────────
  Widget _requirementChip(String label, bool met) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          met ? Symbols.check_circle_rounded : Symbols.radio_button_unchecked_rounded, fill: met ? 1 : 0,
          size: 14,
          color: met ? AppColors.success : AppColors.iconMuted,
        ),
        const SizedBox(width: AppSpace.s4),
        Text(
          label,
          style: TextStyle(
            fontSize: AppType.caption,
            color: met ? AppColors.success : AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final newPwd = _newPasswordCtrl.text;
    final hasMinLength = newPwd.length >= 8;
    final hasUppercase = newPwd.contains(RegExp(r'[A-Z]'));
    final hasNumber = newPwd.contains(RegExp(r'[0-9]'));
    final hasSpecial =
        newPwd.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>_\-]'));

    final forced = widget.forced;
    final scaffold = AppScaffold(
      maxContentWidth: AppContentWidth.compact,
      backgroundColor: AppColors.background,
      // ── AppBar ──────────────────────────────────────────────────
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        centerTitle: true,
        title: Text(
          'perfil.cambiarContrasena'.tr,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: AppType.bodyLg,
          ),
        ),
        automaticallyImplyLeading: false,
        leading: forced
            ? null
            : IconButton(tooltip: 'bn.volver'.tr,
                icon: Icon(Symbols.arrow_back_ios_new_rounded,
                    color: AppColors.textSecondary, size: 20),
                onPressed: () => Navigator.of(context).pop(),
              ),
        actions: [
          if (forced)
            TextButton.icon(
              onPressed: _loading ? null : _logout,
              icon: const Icon(Symbols.logout_rounded, size: 18),
              label: Text('changePassword.salir'.tr),
              style: TextButton.styleFrom(
                  foregroundColor: AppColors.textSecondary),
            ),
        ],
      ),

      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s20, AppSpace.s20, AppSpace.s20 + MediaQuery.of(context).padding.bottom),
          child: FadeTransition(
            opacity: _fadeIn,
            child: SlideTransition(
              position: _slideUp,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Cabecera informativa ─────────────────────────
                  Container(
                    padding: const EdgeInsets.all(AppSpace.s16),
                    decoration: BoxDecoration(
                      color: AppColors.primary10,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.primary30),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.primary20,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          child: Icon(Symbols.lock_reset_rounded,
                              color: AppColors.primary, size: 24),
                        ),
                        const SizedBox(width: AppSpace.s12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                forced
                                    ? 'changePassword.tuContrasenaEsTemporal'.tr
                                    : 'changePassword.actualizaTuContrasena'.tr,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: AppType.body,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              SizedBox(height: AppSpace.s4),
                              Text(
                                forced
                                    ? 'changePassword.administradorTeAsignoContrasena'.tr
                                    : 'changePassword.porTuSeguridadElige'.tr,
                                style: TextStyle(
                                  fontSize: AppType.label,
                                  color: AppColors.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: AppSpace.s24),

                  // ── Tarjeta del formulario ───────────────────────
                  Material(
                    elevation: AppElevation.md,
                    shadowColor: AppColors.primary20,
                    borderRadius: BorderRadius.circular(AppRadius.xl),
                    color: AppColors.surface,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s24, AppSpace.s20, AppSpace.s24),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // ── Contraseña actual ─────────────────
                            _label(forced
                                ? 'changePassword.contrasenaTemporal'.tr
                                : 'changePassword.contrasenaActual'.tr),
                            if (_googleIdToken != null)
                              _googleConfirmed()
                            else ...[
                            TextFormField(
                              controller: _currentPasswordCtrl,
                              obscureText: _obscureCurrent,
                              textInputAction: TextInputAction.next,
                              decoration: _inputDecoration(
                                hint: '••••••••',
                                prefixIcon: Symbols.lock_outline_rounded,
                                suffixIcon: IconButton(tooltip: 'forgotPassword.mostrarUOcultarContrasena'.tr,
                                  icon: Icon(
                                    _obscureCurrent
                                        ? Symbols.visibility_rounded
                                        : Symbols.visibility_off_rounded,
                                    color: AppColors.iconMuted,
                                    size: 20,
                                  ),
                                  onPressed: () => setState(
                                      () => _obscureCurrent = !_obscureCurrent),
                                ),
                              ),
                              validator: (v) {
                                if (v == null || v.isEmpty) {
                                  return 'changePassword.introduceTuContrasenaActual'.tr;
                                }
                                return null;
                              },
                            ),
                            if (!forced) _googleOption(),
                            ],

                            const SizedBox(height: AppSpace.s20),

                            // ── Nueva contraseña ──────────────────
                            _label('forgotPassword.nuevaContrasena'.tr),
                            TextFormField(
                              controller: _newPasswordCtrl,
                              obscureText: _obscureNew,
                              textInputAction: TextInputAction.next,
                              onChanged: (_) => setState(() {}),
                              decoration: _inputDecoration(
                                hint: '••••••••',
                                prefixIcon: Symbols.lock_outline_rounded,
                                suffixIcon: IconButton(tooltip: 'forgotPassword.mostrarUOcultarContrasena'.tr,
                                  icon: Icon(
                                    _obscureNew
                                        ? Symbols.visibility_rounded
                                        : Symbols.visibility_off_rounded,
                                    color: AppColors.iconMuted,
                                    size: 20,
                                  ),
                                  onPressed: () => setState(
                                      () => _obscureNew = !_obscureNew),
                                ),
                              ),
                              validator: (v) {
                                if (v == null || v.isEmpty) {
                                  return 'changePassword.introduceNuevaContrasena'.tr;
                                }
                                if (v.length < 8) {
                                  return 'changePassword.minimo8Caracteres'.tr;
                                }
                                // Politica del backend: al menos una letra
                                // y un número.
                                if (!v.contains(RegExp(r'[A-Za-zÀ-ÿ]')) ||
                                    !v.contains(RegExp(r'[0-9]'))) {
                                  return 'changePassword.debeTenerMenosLetra'.tr;
                                }
                                if (_googleIdToken == null && v == _currentPasswordCtrl.text) {
                                  return 'changePassword.nuevaContrasenaDebeSer'.tr;
                                }
                                return null;
                              },
                            ),

                            // ── Indicadores de requisitos ─────────
                            if (_newPasswordCtrl.text.isNotEmpty) ...[
                              const SizedBox(height: AppSpace.s8),
                              Wrap(
                                spacing: AppSpace.s12,
                                runSpacing: AppSpace.s6,
                                children: [
                                  _requirementChip(
                                      'cp.ocho'.tr, hasMinLength),
                                  _requirementChip('changePassword.mayuscula'.tr, hasUppercase),
                                  _requirementChip('pf.numero'.tr, hasNumber),
                                  _requirementChip('changePassword.simbolo'.tr, hasSpecial),
                                ],
                              ),
                            ],

                            const SizedBox(height: AppSpace.s20),

                            // ── Confirmar nueva contraseña ────────
                            _label('changePassword.confirmarNuevaContrasena'.tr),
                            TextFormField(
                              controller: _confirmPasswordCtrl,
                              obscureText: _obscureConfirm,
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) =>
                                  _loading ? null : _submit(),
                              decoration: _inputDecoration(
                                hint: '••••••••',
                                prefixIcon: Symbols.lock_outline_rounded,
                                suffixIcon: IconButton(tooltip: 'forgotPassword.mostrarUOcultarContrasena'.tr,
                                  icon: Icon(
                                    _obscureConfirm
                                        ? Symbols.visibility_rounded
                                        : Symbols.visibility_off_rounded,
                                    color: AppColors.iconMuted,
                                    size: 20,
                                  ),
                                  onPressed: () => setState(
                                      () => _obscureConfirm = !_obscureConfirm),
                                ),
                              ),
                              validator: (v) {
                                if (v == null || v.isEmpty) {
                                  return 'changePassword.confirmaNuevaContrasena'.tr;
                                }
                                if (v != _newPasswordCtrl.text) {
                                  return 'register.contrasenasNoCoinciden'.tr;
                                }
                                return null;
                              },
                            ),

                            const SizedBox(height: AppSpace.s24),

                            // ── Banner de feedback ────────────────
                            if (_errorMessage != null) ...[
                              _errorBanner(_errorMessage!),
                              const SizedBox(height: AppSpace.s16),
                            ],
                            if (_success) ...[
                              _successBanner(),
                              const SizedBox(height: AppSpace.s16),
                            ],

                            // ── Botón principal ───────────────────
                            SizedBox(
                              height: 50,
                              child: AppButton.primary(onPressed: _loading ? null : _submit, expand: true, child: _loading
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          color: AppColors.white,
                                        ),
                                      )
                                    : Text('changePassword.actualizarContrasena'.tr)),
                            ),

                            if (_success && !forced) ...[
                              const SizedBox(height: AppSpace.s12),
                              // Botón secundario para volver
                              SizedBox(
                                height: 50,
                                child: AppButton.secondary(onPressed: () => Navigator.of(context).pop(), child: Text('changePassword.volverPerfil'.tr)),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: AppSpace.s24),

                  // ── Nota de seguridad ────────────────────────────
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Symbols.shield_rounded,
                          size: 14, color: AppColors.iconMuted),
                      SizedBox(width: AppSpace.s6),
                      Text(
                        'editProfile.tuInformacionViajaCifrada'.tr,
                        style: TextStyle(
                          fontSize: AppType.caption,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.s16),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (!forced) return scaffold;
    // Obligatorio: "atrás" no sale de esta pantalla.
    return PopScope(canPop: false, child: scaffold);
  }

  /// Cerrar sesión desde el cambio obligatorio (vuelve al login).
  Future<void> _logout() async {
    await AuthService.instance.logout();
  }
}
