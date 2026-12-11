import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../data/providers/session_provider.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/google_auth_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/navigation_helper.dart';
import '../../../core/utils/validators.dart';
import 'widgets/responsive_auth_layout.dart';
import '../../../core/theme/app_dimens.dart';

class LoginScreen extends StatefulWidget {
  final AuthService? authService;
  final GoogleAuthService? googleAuthService;
  const LoginScreen({super.key, this.authService, this.googleAuthService});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordFocus = FocusNode();
  bool _obscure = true;
  bool _loading = false;
  bool _googleLoading = false;
  bool _slowServer = false;
  bool _capsLock = false;
  bool _submitted = false;
  String? _errorMessage;
  Timer? _slowTimer;

  static const _lastEmailKey = 'auth.lastEmail';
  static const _slowServerDelay = Duration(seconds: 6);

  late AnimationController _animController;
  late Animation<double> _fadeIn;
  late Animation<Offset> _slideUp;

  AuthService get _auth => widget.authService ?? AuthService();
  GoogleAuthService get _googleAuth =>
      widget.googleAuthService ?? GoogleAuthService();

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeIn = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _slideUp = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _animController.forward();
    _passwordFocus.addListener(_updateCapsLock);
    HardwareKeyboard.instance.addHandler(_onKey);
    _restoreEmail();
  }

  /// Correo recibido por argumento (p. ej. tras registrarse) o el último usado.
  Future<void> _restoreEmail() async {
    String? email;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Map && args['email'] is String && mounted) {
        _emailController.text = args['email'] as String;
      }
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      email = prefs.getString(_lastEmailKey);
    } catch (_) {}
    if (!mounted || email == null || _emailController.text.isNotEmpty) return;
    _emailController.text = email;
  }

  Future<void> _rememberEmail(String email) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_lastEmailKey, email);
    } catch (_) {}
  }

  // Bloq Mayús: solo se puede detectar con teclado físico (web y escritorio).
  bool _onKey(KeyEvent event) {
    _updateCapsLock();
    return false;
  }

  void _updateCapsLock() {
    final on = _passwordFocus.hasFocus &&
        HardwareKeyboard.instance.lockModesEnabled
            .contains(KeyboardLockMode.capsLock);
    if (on != _capsLock && mounted) setState(() => _capsLock = on);
  }

  void _startSlowTimer() {
    _slowTimer?.cancel();
    _slowTimer = Timer(_slowServerDelay, () {
      if (mounted && (_loading || _googleLoading)) {
        setState(() => _slowServer = true);
      }
    });
  }

  void _stopSlowTimer() {
    _slowTimer?.cancel();
    _slowTimer = null;
    _slowServer = false;
  }

  @override
  void dispose() {
    _animController.dispose();
    _slowTimer?.cancel();
    HardwareKeyboard.instance.removeHandler(_onKey);
    _passwordFocus.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Tras iniciar sesión vuelve a la pantalla de `?returnUrl=` (si la
  /// sesión expiró estando en ella) o, si no hay, al dashboard del rol.
  void _goToNextScreen() {
    final returnUrl = AuthService.returnUrlFromRoute(
        ModalRoute.of(context)?.settings.name);
    if (returnUrl != null) {
      Navigator.of(context).pushReplacementNamed(returnUrl);
    } else {
      NavigationHelper.goToDashboard(context);
    }
  }

  Future<void> _submit() async {
    if (_loading || _googleLoading) return;
    // Limpiar error previo al intentar de nuevo
    setState(() {
      _errorMessage = null;
      _submitted = true;
    });
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final email = _emailController.text.trim();
    _emailController.text = email;
    final password = _passwordController.text;
    setState(() => _loading = true);
    _startSlowTimer();
    final result = await _auth.signIn(email, password);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _stopSlowTimer();
    });
    if (result != null && result['success'] == true) {
      TextInput.finishAutofillContext();
      await _rememberEmail(email);
      if (!mounted) return;
      // Guardar sesión con los datos del usuario devueltos por la API
      final sessionProvider = context.read<SessionProvider>();
      await sessionProvider
          .saveSession(result['data'] as Map<String, dynamic>);
      // Guardar credenciales para re-autenticación biométrica
      await sessionProvider.rememberEmail(email);
      if (!mounted) return;
      _goToNextScreen();
    } else {
      final status = result?['statusCode'];
      final message = (status == 401 || status == 400 || result == null)
          ? 'El correo o la contraseña no son correctos.'
          : (result['message'] as String?) ??
              'No se pudo iniciar sesión. Inténtalo de nuevo.';
      setState(() => _errorMessage = message);
      // La contraseña se borra para reescribirla; el correo se conserva.
      if (status == 401 || status == 400 || result == null) {
        _passwordController.clear();
        _passwordFocus.requestFocus();
      }
    }
  }

  Future<void> _submitGoogle() async {
    if (_loading || _googleLoading) return;
    setState(() {
      _errorMessage = null;
      _googleLoading = true;
    });
    _startSlowTimer();

    final result = await _googleAuth.signInWithGoogle();
    if (!mounted) return;
    setState(() {
      _googleLoading = false;
      _stopSlowTimer();
    });

    if (result['cancelled'] == true) return;

    if (result['success'] == true && result['data'] != null) {
      final sessionProvider = context.read<SessionProvider>();
      await sessionProvider
          .saveSession(result['data'] as Map<String, dynamic>);
      if (!mounted) return;
      _goToNextScreen();
    } else {
      setState(() => _errorMessage = (result['message'] as String?) ??
          'No se pudo iniciar sesión con Google. Inténtalo de nuevo.');
    }
  }

  // ── Banner de error ───────────────────────────────────────────────
  Widget _errorBanner(String message) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.errorBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.error.withOpacity(0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline_rounded,
              color: AppColors.error, size: 18),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: AppType.body,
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

  Widget _noticeBanner(IconData icon, String message) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary.withOpacity(0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.primary, size: 18),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: AppType.bodySm,
                color: AppColors.textPrimary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Helpers de input ──────────────────────────────────────────────
  InputDecoration _inputDecoration({
    required String hint,
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      prefixIcon: Icon(prefixIcon, color: AppColors.iconMuted, size: 20),
      hintText: hint,
      hintStyle: TextStyle(color: AppColors.textSecondary, fontSize: AppType.body),
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.borderStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.borderStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.error),
      ),
      suffixIcon: suffixIcon,
    );
  }

  Widget _label(String text, {bool required = true}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s6),
      child: Text.rich(
        TextSpan(children: [
          TextSpan(
            text: text,
            style: TextStyle(
              fontSize: AppType.body,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          if (required)
            TextSpan(
              text: ' *',
              style: TextStyle(
                  color: AppColors.error, fontWeight: FontWeight.w600),
            ),
        ]),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return ResponsiveAuthLayout(
      logo: SvgPicture.asset(
        'assets/images/isologo-h-crema.svg',
        semanticsLabel: 'Boccia Coaching',
        height: 80,
        fit: BoxFit.contain,
      ),
      fadeIn: _fadeIn,
      slideUp: _slideUp,
      content: _buildLoginForm(context),
    );
  }

  Widget _buildLoginForm(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(AppSpace.s24, AppSpace.s24, AppSpace.s24, AppSpace.s24 + bottomPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '¡Bienvenido!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: AppType.headline,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpace.s6),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '¿Primera vez en Boccia Coaching? ',
                style: TextStyle(
                  fontSize: AppType.body,
                  color: AppColors.textSecondary,
                ),
              ),
              GestureDetector(
                onTap: () => Navigator.of(context).pushNamed('/register'),
                child: Text(
                  'Regístrate',
                  style: TextStyle(
                    fontSize: AppType.body,
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                    decoration: TextDecoration.underline,
                    decorationColor: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s24),

          // ── Form ────────────────────────────────
          AutofillGroup(
           child: Form(
            key: _formKey,
            autovalidateMode: _submitted
                ? AutovalidateMode.onUserInteraction
                : AutovalidateMode.disabled,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _label('Tu correo electrónico'),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email, AutofillHints.username],
                  autocorrect: false,
                  enableSuggestions: false,
                  enabled: !_loading,
                  onFieldSubmitted: (_) => _passwordFocus.requestFocus(),
                  decoration: _inputDecoration(
                    hint: 'anagonzalez@email.com',
                    prefixIcon: Icons.email_outlined,
                  ),
                  validator: Validators.email,
                ),
                const SizedBox(height: AppSpace.s16),

                _label('Tu contraseña'),
                TextFormField(
                  controller: _passwordController,
                  focusNode: _passwordFocus,
                  obscureText: _obscure,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  autocorrect: false,
                  enableSuggestions: false,
                  enabled: !_loading,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: _inputDecoration(
                    hint: '••••••••',
                    prefixIcon: Icons.lock_outline,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        color: AppColors.iconMuted,
                        size: 20,
                      ),
                      tooltip: _obscure
                          ? 'Mostrar contraseña'
                          : 'Ocultar contraseña',
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  validator: Validators.loginPassword,
                ),
                if (_capsLock)
                  Padding(
                    padding: EdgeInsets.only(top: AppSpace.s6),
                    child: Row(
                      children: [
                        Icon(Icons.keyboard_capslock,
                            size: 16, color: AppColors.warning),
                        SizedBox(width: AppSpace.s6),
                        Text(
                          'Bloq Mayús está activado',
                          style: TextStyle(
                              fontSize: AppType.bodySm, color: AppColors.warning),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: AppSpace.s4),

                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pushNamed('/forgot-password'),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      '¿Olvidaste tu contraseña?',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: AppType.body,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.s16),

                if (_errorMessage != null) ...[
                  Semantics(
                    liveRegion: true,
                    child: _errorBanner(_errorMessage!),
                  ),
                  const SizedBox(height: AppSpace.s12),
                ],
                if (_slowServer) ...[
                  _noticeBanner(Icons.hourglass_top_rounded,
                      'El servidor está despertando, puede tardar hasta un minuto. No cierres la app.'),
                  const SizedBox(height: AppSpace.s12),
                ],

                SizedBox(
                  height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryFill,
                      foregroundColor: AppColors.white,
                      disabledBackgroundColor: AppColors.actionPrimaryDisabled,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: const TextStyle(
                        fontSize: AppType.body,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: _loading ? null : _submit,
                    child: _loading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: AppColors.white,
                            ),
                          )
                        : const Text('Iniciar sesión'),
                  ),
                ),
              ],
            ),
           ),
          ),

          const SizedBox(height: AppSpace.s20),

          // ── Separador ────────────────────────────
          Row(
            children: [
              Expanded(child: Divider(color: AppColors.border)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12),
                child: Text(
                  'O inicia sesión con',
                  style: TextStyle(
                    fontSize: AppType.body,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              Expanded(child: Divider(color: AppColors.border)),
            ],
          ),
          const SizedBox(height: AppSpace.s16),

          // ── Botón Google ─────────────────────────
          SizedBox(
            height: 48,
            child: OutlinedButton(
              onPressed: (_googleLoading || _loading) ? null : _submitGoogle,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                side: BorderSide(color: AppColors.border),
                textStyle: const TextStyle(
                    fontSize: AppType.body, fontWeight: FontWeight.w600),
              ),
              child: _googleLoading
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: AppColors.primary,
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SvgPicture.asset(
                          'assets/images/google-logo.svg',
                          excludeFromSemantics: true,
                          width: 20,
                          height: 20,
                        ),
                        const SizedBox(width: AppSpace.s8),
                        const Text('Continuar con Google'),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
