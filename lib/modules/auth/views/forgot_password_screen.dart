import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/routes/app_routes.dart';
import 'widgets/responsive_auth_layout.dart';

import '../../../shared/widgets/app_notice.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen>
    with SingleTickerProviderStateMixin {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();
  bool _showPassword = false;

  final List<TextEditingController> _codeCtrls =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _codeNodes = List.generate(6, (_) => FocusNode());

  bool _loading = false;
  String? _errorMessage;
  int _step = 0; // 0 = email, 1 = code, 2 = new password

  late AnimationController _animController;
  late Animation<double> _fadeIn;
  late Animation<Offset> _slideUp;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeIn = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _slideUp = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _animController.forward();

    for (var i = 0; i < _codeCtrls.length; i++) {
      _codeCtrls[i].addListener(() {
        final text = _codeCtrls[i].text;
        if (text.isNotEmpty && i < _codeCtrls.length - 1) {
          _codeNodes[i + 1].requestFocus();
        }
        if (_codeCtrls.every((c) => c.text.trim().isNotEmpty)) {
          _verifyCode();
        }
      });
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    for (final c in _codeCtrls) {
      c.dispose();
    }
    for (final n in _codeNodes) {
      n.dispose();
    }
    super.dispose();
  }

  void _goToStep(int step) {
    _animController.reset();
    setState(() {
      _step = step;
      _errorMessage = null;
    });
    _animController.forward();
  }

  bool get _emailValid {
    final v = _emailCtrl.text.trim();
    return RegExp(r"^[^@\s]+@[^@\s]+\.[^@\s]+$").hasMatch(v);
  }

  /// El backend exige al menos 8 caracteres.
  bool get _pwValid => _passwordCtrl.text.length >= 8;
  bool get _pwMatch => _passwordCtrl.text == _confirmPasswordCtrl.text;

  /// Token de un solo uso (10 min) devuelto al verificar el código.
  String? _resetToken;

  String get _email => _emailCtrl.text.trim();

  void _clearCode() {
    for (final c in _codeCtrls) {
      c.clear();
    }
  }

  // Paso 1: POST /api/v1/auth/password-reset/request
  // Responde siempre 200 (exista o no el correo) y el código lo genera el
  // backend.
  Future<void> _sendCode() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    final result = await AuthService.instance.requestPasswordReset(_email);
    if (!mounted) return;
    setState(() => _loading = false);

    if (result['success'] == true) {
      _clearCode();
      _resetToken = null;
      _goToStep(1);
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar(result['message'] as String? ??
              'forgotPassword.siCorreoEstaRegistrado'.tr),
      );
    } else {
      setState(() => _errorMessage =
          result['message'] as String? ?? 'forgotPassword.noPudoEnviarCodigo'.tr);
    }
  }

  // Paso 2: POST /api/v1/auth/password-reset/verify → resetToken
  // 400 = código incorrecto. Tras 5 intentos el código se invalida y hay
  // que pedir otro: se muestra el mensaje del backend.
  Future<void> _verifyCode() async {
    final code = _codeCtrls.map((c) => c.text.trim()).join();
    if (code.length < 6 || _loading) return;
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    final result = await AuthService.instance
        .verifyPasswordResetCode(email: _email, code: code);
    if (!mounted) return;
    setState(() => _loading = false);

    if (result['success'] == true) {
      _resetToken = result['resetToken'] as String;
      _goToStep(2);
    } else {
      _clearCode();
      _codeNodes.first.requestFocus();
      setState(() => _errorMessage =
          result['message'] as String? ?? 'forgotPassword.codigoInvalidoExpirado'.tr);
    }
  }

  // Paso 3: POST /api/v1/auth/password-reset/confirm
  // 401 = el token expiró o ya se usó → volver al paso 1.
  Future<void> _resetPassword() async {
    if (!_pwMatch) {
      setState(() => _errorMessage = 'forgotPassword.contrasenasNoCoinciden'.tr);
      return;
    }
    final resetToken = _resetToken;
    if (resetToken == null) {
      _goToStep(0);
      setState(() => _errorMessage =
          'forgotPassword.codigoExpiroYaUso'.tr);
      return;
    }
    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    final result = await AuthService.instance.confirmPasswordReset(
      email: _email,
      newPassword: _passwordCtrl.text,
      resetToken: resetToken,
    );

    if (!mounted) return;
    setState(() => _loading = false);

    if (result['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar('forgotPassword.contrasenaRestablecidaIniciaSesi'.tr),
      );
      // Todas las sesiones del usuario se cerraron: al login.
      Navigator.of(context)
          .pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
    } else if (result['statusCode'] == 401) {
      _resetToken = null;
      _clearCode();
      _goToStep(0);
      setState(() => _errorMessage = result['message'] as String?);
    } else {
      setState(() => _errorMessage = result['message'] as String?);
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    return ResponsiveAuthLayout(
      logo: SvgPicture.asset(
        'assets/images/isologo-h-crema.svg',
        semanticsLabel: 'Boccia Coaching',
        height: 80,
        fit: BoxFit.contain,
      ),
      mobileHeaderExtra: Padding(
        padding: EdgeInsets.only(top: topPadding + AppSpace.s12, left: AppSpace.s16),
        child: IconButton(tooltip: 'bn.volver'.tr,
          icon: const Icon(Symbols.arrow_back_rounded, color: AppColors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      fadeIn: _fadeIn,
      slideUp: _slideUp,
      content: _buildContent(),
    );
  }

  Widget _buildContent() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpace.s24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _step == 0
                ? 'register.recuperarContrasena'.tr
                : _step == 1
                    ? 'register.verificaTuCorreo'.tr
                    : 'forgotPassword.nuevaContrasena'.tr,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: AppType.headline,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpace.s8),
          Text(
            _step == 0
                ? 'forgotPassword.introduceTuCorreoPara'.tr
                : _step == 1
                    ? 'forgotPassword.siEstaRegistradoRecibiras'.trParams({'a': '${_emailCtrl.text}'})
                    : 'forgotPassword.creaNuevaContrasenaMenos'.tr,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.body),
          ),
          const SizedBox(height: AppSpace.s24),
          if (_step == 0) _buildStepEmail(),
          if (_step == 1) _buildStepCode(),
          if (_step == 2) _buildStepPassword(),
          if (_errorMessage != null) ...[
            const SizedBox(height: AppSpace.s16),
            _errorBanner(_errorMessage!),
          ],
        ],
      ),
    );
  }

  Widget _buildStepEmail() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label('login.correo'.tr),
        TextFormField(
          controller: _emailCtrl,
          keyboardType: TextInputType.emailAddress,
          onChanged: (_) => setState(() {}),
          decoration: _inputDecoration(
            hint: 'ejemplo@correo.com',
            prefixIcon: Symbols.email_rounded,
          ),
        ),
        const SizedBox(height: AppSpace.s24),
        _btn(
          label: 'register.enviarCodigo'.tr,
          onPressed: _emailValid ? _sendCode : null,
          loading: _loading,
        ),
        const SizedBox(height: AppSpace.s16),
        _backToLoginBtn(),
      ],
    );
  }

  Widget _buildStepCode() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(6, (i) {
            return SizedBox(
              width: 44,
              height: 52,
              child: TextField(
                controller: _codeCtrls[i],
                focusNode: _codeNodes[i],
                textAlign: TextAlign.center,
                textAlignVertical: TextAlignVertical.center,
                keyboardType: TextInputType.number,
                maxLength: 1,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: TextStyle(
                  fontSize: AppType.title,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
                decoration: InputDecoration(
                  counterText: '',
                  filled: true,
                  fillColor: AppColors.surface,
                  contentPadding: EdgeInsets.zero,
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
                    borderSide: BorderSide(color: AppColors.primary, width: 2),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: AppSpace.s24),
        _btn(
          label: 'forgotPassword.verificarCodigo'.tr,
          onPressed: _codeCtrls.every((c) => c.text.length == 1) ? _verifyCode : null,
          loading: _loading,
        ),
        const SizedBox(height: AppSpace.s16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(
              onPressed: _loading ? null : () => _goToStep(0),
              child: Text(
                'forgotPassword.cambiarCorreo'.tr,
                style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.body),
              ),
            ),
            Text(' | ', style: TextStyle(color: AppColors.textSecondary)),
            TextButton(
              onPressed: _loading ? null : _sendCode,
              child: Text('register.reenviarCodigo'.tr, style: TextStyle(fontSize: AppType.body)),
            ),
          ],
        ),
        _backToLoginBtn(),
      ],
    );
  }

  Widget _buildStepPassword() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label('forgotPassword.nuevaContrasena'.tr),
        TextFormField(
          controller: _passwordCtrl,
          obscureText: !_showPassword,
          onChanged: (_) => setState(() {}),
          decoration: _inputDecoration(
            hint: '••••••••',
            prefixIcon: Symbols.lock_outline_rounded,
            suffixIcon: IconButton(tooltip: 'forgotPassword.mostrarUOcultarContrasena'.tr,
              icon: Icon(_showPassword ? Symbols.visibility_rounded : Symbols.visibility_off_rounded),
              onPressed: () => setState(() => _showPassword = !_showPassword),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.s16),
        _label('forgotPassword.confirmarContrasena'.tr),
        TextFormField(
          controller: _confirmPasswordCtrl,
          obscureText: !_showPassword,
          onChanged: (_) => setState(() {}),
          decoration: _inputDecoration(
            hint: '••••••••',
            prefixIcon: Symbols.lock_outline_rounded,
          ),
        ),
        const SizedBox(height: AppSpace.s24),
        _btn(
          label: 'forgotPassword.restablecerContrasena'.tr,
          onPressed: _pwValid && _pwMatch ? _resetPassword : null,
          loading: _loading,
        ),
        const SizedBox(height: AppSpace.s16),
        Center(
          child: TextButton(
            onPressed: () => _goToStep(1),
            child: Text(
              'register.atras'.tr,
              style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.body),
            ),
          ),
        ),
        _backToLoginBtn(),
      ],
    );
  }

  Widget _backToLoginBtn() {
    return Center(
      child: TextButton(
        onPressed: () => Navigator.of(context).pushReplacementNamed(AppRoutes.login),
        child: Text(
          'forgotPassword.volverInicioSesion'.tr,
          style: TextStyle(
            color: AppColors.primary,
            fontWeight: FontWeight.w600,
            decoration: TextDecoration.underline,
          ),
        ),
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s6),
      child: Text(text, style: const TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w600)),
    );
  }

  InputDecoration _inputDecoration({required String hint, required IconData prefixIcon, Widget? suffixIcon}) {
    return InputDecoration(
      prefixIcon: Icon(prefixIcon, color: AppColors.iconMuted, size: 20),
      hintText: hint,
      filled: true,
      fillColor: AppColors.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md), borderSide: BorderSide(color: AppColors.borderStrong)),
      suffixIcon: suffixIcon,
    );
  }

  Widget _btn({required String label, required VoidCallback? onPressed, bool loading = false}) {
    return SizedBox(
      height: 50,
      child: AppButton.primary(onPressed: loading ? null : onPressed, expand: true, child: loading ? const CircularProgressIndicator(color: AppColors.white) : Text(label)),
    );
  }

  Widget _errorBanner(String message) {
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(color: AppColors.errorBg, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Text(message, style: TextStyle(color: AppColors.error, fontSize: AppType.body)),
    );
  }
}
