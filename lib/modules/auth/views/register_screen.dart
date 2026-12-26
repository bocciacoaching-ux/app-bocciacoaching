import 'package:get/get.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/services/register_draft.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/utils/navigation_helper.dart';
import '../../../core/utils/validators.dart';
import '../../../data/providers/session_provider.dart';
import '../../../core/services/user_service.dart';
import '../../../core/services/email_service.dart';
import '../../../core/services/google_auth_service.dart';
import '../../../core/services/team_invitation_service.dart';
import 'widgets/responsive_auth_layout.dart';

import '../../../shared/widgets/app_notice.dart';
import '../../../data/models/geo.dart';
import '../../../shared/widgets/location_picker.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/services/biomed_service.dart' show BiomedLaunch;
import '../../../core/utils/person_name.dart';
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen>
    with SingleTickerProviderStateMixin {
  // ── Controllers ───────────────────────────────────────────────────
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _confirmFocus = FocusNode();
  bool _showPassword = false;
  bool _showConfirm = false;
  bool _nameTouched = false;
  bool _lastNameTouched = false;
  bool _acceptTerms = false;

  /// El correo ya tiene cuenta: se ofrece iniciar sesión con él.
  bool _emailExists = false;

  // Step 3 selections
  String? _selectedRole = 'Deportista';
  // Solo para deportistas; el entrenador puede indicar sus categorías en el perfil.
  String? _selectedCategory;

  /// País de residencia (ISO 3166-1). El resto de la ubicación se completa en el perfil.
  GeoLocation _country = GeoLocation.empty;

    final List<String> _categories = ['BC1', 'BC2', 'BC3', 'BC4'];

  // Código de verificación (6 dígitos): un solo campo que admite pegar y
  // autocompletar desde el SMS/correo; las casillas son solo visuales.
  static const _codeLength = 6;
  static const _resendCooldown = 60;
  final _codeCtrl = TextEditingController();
  final _codeFocus = FocusNode();
  String _lastVerifiedCode = '';
  Timer? _resendTimer;
  int _resendSeconds = 0;

  // bool _loading = false; // Usado por step 1 (verificación de correo) — comentado
  bool _loading = false;
  String? _errorMessage;
  int _step = 0; // 0 = email, 1 = code, 2 = password, 3 = profile

  // ── Registro con Google ───────────────────────────────────────────
  final GoogleAuthService _googleAuth = GoogleAuthService();
  bool _googleLoading = false;
  bool _isGoogleFlow = false; // true cuando el registro proviene de Google
  String? _googleIdToken; // idToken de Firebase obtenido en la verificación

  // ── Invitación a un equipo (enlace del correo: ?invite=...) ───────
  TeamInviteInfo? _invite;
  String? _inviteNotice;

  /// Se muestra la opción de profesional de la salud (equipo biomédico).
  bool _showBiomed = false;

  late AnimationController _animController;
  late Animation<double> _fadeIn;
  late Animation<Offset> _slideUp;

  // ── Lifecycle ─────────────────────────────────────────────────────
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
    _restoreDraft().then((_) => _loadInvite()).then((_) => _loadBiomedLaunch());

    // Verificación automática al completar los 6 dígitos (una vez por código).
    _codeCtrl.addListener(() {
      final code = _codeCtrl.text;
      if (mounted) setState(() {});
      if (code.length == _codeLength && code != _lastVerifiedCode && !_loading) {
        _lastVerifiedCode = code;
        _verifyCode();
      }
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    _confirmFocus.dispose();
    _nameCtrl.dispose();
    _lastNameCtrl.dispose();
    _codeCtrl.dispose();
    _codeFocus.dispose();
    _resendTimer?.cancel();
    super.dispose();
  }

  // ── Registro a medio camino ───────────────────────────────────────

  /// Si ya se había enviado el código (y la app se recargó al ir al correo),
  /// vuelve a "Verifica tu correo" con el mismo correo.
  Future<void> _restoreDraft() async {
    final d = await RegisterDraft.load();
    if (d == null || !mounted || _step != 0) return;
    TeamInvitationService.launchToken ??= d.inviteToken;
    _emailCtrl.text = d.email;
    if (d.role != null) _selectedRole = d.role;
    final elapsed = DateTime.now().toUtc().difference(d.sentAt.toUtc()).inSeconds;
    _goToStep(1);
    if (elapsed < _resendCooldown) _startResendCooldown(_resendCooldown - elapsed);
    _codeFocus.requestFocus();
  }

  // ── Invitación a un equipo ────────────────────────────────────────

  /// Si llegó con el enlace del correo de invitación, prellena el correo y el nombre
  /// y deja el rol en Deportista. Al crear la cuenta, la invitación queda en sus notificaciones.
  Future<void> _loadInvite() async {
    final token = TeamInvitationService.launchToken;
    if (token == null) return;
    final r = await TeamInvitationService.instance.info(token);
    if (!mounted) return;
    final info = r.data;
    if (info == null) {
      TeamInvitationService.launchToken = null;
      return;
    }
    if (!info.isPending) {
      TeamInvitationService.launchToken = null;
      setState(() => _inviteNotice = switch (info.status) {
            'claimed' => 'register.estaInvitacionYaUso'.tr,
            'expired' => 'register.invitacionVencioPideleTe'.trParams({'a': '${info.coachName}'}),
            _ => 'register.invitacionFueCancelada'.trParams({'a': '${info.coachName}'}),
          });
      return;
    }
    setState(() {
      _invite = info;
      if (_emailCtrl.text.trim().isEmpty) _emailCtrl.text = info.email;
      if (_nameCtrl.text.trim().isEmpty && (info.name ?? '').trim().isNotEmpty) _fillName(info.name!);
      // El rol de la cuenta es el de la invitación (deportista o entrenador del equipo).
      _selectedRole = info.asCoach ? 'Entrenador' : 'Deportista';
      if (info.asCoach) _selectedCategory = null;
    });
  }

  // ── Invitación al equipo biomédico ───────────────────────────────

  /// Abrió el enlace del correo del equipo biomédico: prellena el correo y
  /// deja elegido el rol de profesional de la salud.
  void _loadBiomedLaunch() {
    if (!BiomedLaunch.pending || !mounted || _invite != null) return;
    setState(() {
      _showBiomed = true;
      _selectedRole = 'Biomedico';
      _selectedCategory = null;
      final email = BiomedLaunch.email;
      if (email != null && _emailCtrl.text.trim().isEmpty) _emailCtrl.text = email;
    });
  }

  bool get _isBiomed => _selectedRole == 'Biomedico';

  Widget _buildInviteBanner() {
    final invite = _invite;
    final text = invite != null
        ? invite.asCoach
            ? 'register.teInvitoSerEntrenador'.trParams({'a': '${invite.coachName}', 'b': '${invite.teamName}'})
            : 'register.teInvitoUnirteCrea'.trParams({'a': '${invite.coachName}', 'b': '${invite.teamName}'})
        : _inviteNotice!;
    final color = invite != null ? AppColors.primary : AppColors.warning;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.s16),
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(invite != null ? Symbols.groups_2_rounded : Symbols.info_rounded, color: color, size: 22),
        const SizedBox(width: AppSpace.s12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (invite != null)
              Text('register.invitacionEquipo'.tr,
                  style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
            if (invite != null) const SizedBox(height: AppSpace.s2),
            Text(text, style: TextStyle(fontSize: AppType.bodySm, height: 1.4, color: AppColors.textPrimary)),
          ]),
        ),
      ]),
    );
  }

  // ── Navigation helpers ────────────────────────────────────────────
  void _goToStep(int step) {
    _animController.reset();
    setState(() => _step = step);
    _animController.forward();
  }

  // ── Validation ────────────────────────────────────────────────────
  bool get _emailValid => Validators.isEmail(_emailCtrl.text);

  // Mismas reglas que la API (PasswordPolicy): 8–128, una letra y un número.
  bool get _pwLength => Validators.passwordHasLength(_passwordCtrl.text);
  bool get _pwHasLetter => Validators.passwordHasLetter(_passwordCtrl.text);
  bool get _pwHasNumber => Validators.passwordHasNumber(_passwordCtrl.text);
  bool get _pwMatches =>
      _confirmCtrl.text.isNotEmpty && _confirmCtrl.text == _passwordCtrl.text;
  bool get _pwValid =>
      Validators.newPassword(_passwordCtrl.text) == null && _pwMatches;

  bool get _isAthlete => (_selectedRole ?? 'Deportista') == 'Deportista';

  String? get _nameError => Validators.fullName(_nameCtrl.text);
  String? get _lastNameError => Validators.lastName(_lastNameCtrl.text);

  /// Nombre completo (de Google o de la invitación) repartido en nombres y apellidos.
  void _fillName(String full) {
    final parts = splitPersonName(full);
    _nameCtrl.text = parts.first;
    _lastNameCtrl.text = parts.last;
    // Si no se pudo sacar el apellido, se pide desde ya.
    if (parts.last.isEmpty) _lastNameTouched = true;
  }

  String get _fullName => '${_nameCtrl.text.trim()} ${_lastNameCtrl.text.trim()}'.trim();

  bool get _profileValid =>
      _nameError == null &&
      _lastNameError == null &&
      _selectedRole != null &&
      (!_isAthlete || _selectedCategory != null) &&
      _acceptTerms;

  void _startResendCooldown([int seconds = _resendCooldown]) {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = seconds);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _resendSeconds--);
      if (_resendSeconds <= 0) t.cancel();
    });
  }

  // Step 1 (verificación de correo)
  Future<void> _sendCode({bool resend = false}) async {
    if (_loading || !_emailValid) return;
    final email = _emailCtrl.text.trim();
    _emailCtrl.text = email;
    setState(() {
      _loading = true;
      _errorMessage = null;
      _emailExists = false;
    });

    // Verificar primero si ya existe un usuario registrado con ese email,
    // para no dejar avanzar al usuario si el correo ya está en uso.
    try {
      final emailCheck = await UserService().validateEmail(email);
      if (emailCheck != null) {
        final message = emailCheck['message']?.toString();
        final stateCode = emailCheck['stateCode'];
        final exists = emailCheck['exists'] == true ||
            emailCheck['isRegistered'] == true ||
            emailCheck['available'] == false ||
            stateCode == 409 ||
            (message != null &&
                (message.toLowerCase().contains('existe un usuario') ||
                    message.toLowerCase().contains('already exists') ||
                    message.toLowerCase().contains('já existe')));
        if (exists) {
          if (!mounted) return;
          setState(() {
            _loading = false;
            _emailExists = true;
          });
          return;
        }
      }
    } catch (_) {
      // Si la verificación falla por un error de red, continuamos con el
      // envío del código; el backend volverá a validar en el registro final.
    }

    // El backend genera y envía el código.
    final result = await EmailService().sendCodeVerify(
      toEmail: _emailCtrl.text.trim(),
      minutesValid: 10,
    );
    if (!mounted) return;
    setState(() => _loading = false);

    bool ok = false;
    String? apiMessage;
    if (result != null && result.isNotEmpty) {
      final first = result.first;
      if (first is Map) {
        final stateCode = first['stateCode'];
        apiMessage = first['message']?.toString();
        if (stateCode == null) {
          ok = true;
        } else if (stateCode is int) {
          ok = stateCode >= 200 && stateCode < 300;
        } else {
          final parsed = int.tryParse(stateCode.toString());
          ok = parsed != null && parsed >= 200 && parsed < 300;
        }
      } else {
        ok = true;
      }
    } else if (result != null) {
      // Respuesta 2xx con body no-JSON (ej. texto plano "Código enviado")
      ok = true;
    }

    if (ok) {
      _codeCtrl.clear();
      _lastVerifiedCode = '';
      _startResendCooldown();
      unawaited(RegisterDraft.save(RegisterDraft(
        email: email,
        role: _selectedRole,
        inviteToken: TeamInvitationService.launchToken,
        sentAt: DateTime.now(),
      )));
      if (!resend) _goToStep(1);
      _codeFocus.requestFocus();
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar(
            resend ? 'register.teEnviamosCodigoNuevo'.tr : 'register.codigoEnviado'.trParams({'a': '$email'}),
            type: NoticeType.success),
      );
    } else {
      setState(() => _errorMessage =
          apiMessage ?? 'register.noPudoEnviarCodigo'.tr);
    }
  }

  Future<void> _verifyCode() async {
    final code = _codeCtrl.text.trim();
    if (code.length < _codeLength || _loading) return;
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    final result = await EmailService().validateCode(
      toEmail: _emailCtrl.text.trim(),
      code: code,
      minutesValid: 10,
    );
    if (!mounted) return;
    setState(() => _loading = false);

    // Interpretar la respuesta: aunque el status HTTP sea 200, el backend
    // puede devolver un stateCode de error (ej. 400) con un message.
    bool ok = false;
    String? apiMessage;
    if (result != null && result.isNotEmpty) {
      final first = result.first;
      if (first is Map) {
        final stateCode = first['stateCode'];
        apiMessage = first['message']?.toString();
        if (stateCode == null) {
          ok = true;
        } else if (stateCode is int) {
          ok = stateCode >= 200 && stateCode < 300;
        } else {
          final parsed = int.tryParse(stateCode.toString());
          ok = parsed != null && parsed >= 200 && parsed < 300;
        }
      } else {
        ok = true;
      }
    }

    if (ok) {
      _resendTimer?.cancel();
      unawaited(RegisterDraft.clear());
      _goToStep(2);
    } else {
      setState(() => _errorMessage = apiMessage ??
          'register.codigoNoEsCorrecto'.tr);
      _codeCtrl.clear();
      _lastVerifiedCode = '';
      _codeFocus.requestFocus();
    }
  }

  Future<void> _resendCode() async {
    if (_resendSeconds > 0) return;
    await _sendCode(resend: true);
  }

  /// Tras crear la cuenta inicia sesión directamente. Si falla, lleva al
  /// login con el correo ya escrito.
  Future<void> _enterAfterRegister(
      Future<Map<String, dynamic>?> Function() login,
      {String? password}) async {
    final email = _emailCtrl.text.trim();
    Map<String, dynamic>? result;
    try {
      result = await login();
    } catch (_) {
      result = null;
    }
    if (!mounted) return;
    if (result != null && result['success'] == true && result['data'] is Map) {
      final session = context.read<SessionProvider>();
      await session
          .saveSession(Map<String, dynamic>.from(result['data'] as Map));
      await session.rememberEmail(email);
      if (!mounted) return;
      TextInput.finishAutofillContext();
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar('nu.bienvenido'.tr,
            type: NoticeType.success),
      );
      NavigationHelper.goToDashboard(context);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      AppNotice.snackBar('register.cuentaCreadaIniciaSesion'.tr,
          type: NoticeType.success),
    );
    Navigator.of(context)
        .pushReplacementNamed('/', arguments: {'email': email});
  }

  // ── Registro ──────────────────────────────────────────────────────
  Future<void> _register() async {
    if (_loading || !_profileValid) return;
    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      final result = await UserService().addInfoUser(
        name: _fullName,
        firstName: _nameCtrl.text.trim(),
        lastName: _lastNameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        password: _passwordCtrl.text,
        rol: _selectedRole ?? 'Deportista',
        category: _isAthlete ? _selectedCategory : null,
        countryCode: _country.countryCode,
        inviteToken: TeamInvitationService.launchToken,
        acceptTerms: _acceptTerms,
      );

      if (!mounted) return;

      if (result != null && result['success'] == true) {
        // La invitación ya quedó en sus notificaciones: no volver a abrir el registro.
        TeamInvitationService.launchToken = null;
        BiomedLaunch.clear();
        final email = _emailCtrl.text.trim();
        final password = _passwordCtrl.text;
        await _enterAfterRegister(
            () => AuthService.instance.signIn(email, password),
            password: password);
        if (mounted) setState(() => _loading = false);
      } else {
        setState(() => _loading = false);
        final message = (result != null && result['message'] != null)
            ? result['message'] as String
            : 'register.noPudoCrearCuenta'.tr;
        setState(() => _errorMessage = message);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage =
            'register.errorConexionVerificaTu'.tr;
      });
    }
  }

  // ── Registro con Google ───────────────────────────────────────────

  /// Mapea el rol seleccionado (texto) a su UUID correspondiente en el backend.
  String _rolToUuid(String rol) {
    switch (rol.toLowerCase()) {
      case 'entrenador':
        return '00000000-0000-0000-0000-000000000002';
      case 'deportista':
        return '00000000-0000-0000-0000-000000000003';
      case 'biomedico':
        return AppConstants.roleBiomedicalId;
      default:
        return rol;
    }
  }

  /// Paso 1: autentica con Google, verifica el correo y pasa al perfil.
  Future<void> _registerWithGoogleStart() async {
    setState(() {
      _googleLoading = true;
      _errorMessage = null;
    });

    final result = await _googleAuth.verifyEmailWithGoogle();
    if (!mounted) return;
    setState(() => _googleLoading = false);

    // El usuario canceló el selector de cuentas.
    if (result['cancelled'] == true) return;

    if (result['success'] == true && result['emailVerified'] == true) {
      _googleIdToken = result['idToken'] as String?;
      _isGoogleFlow = true;
      // Prellenar correo y nombre con los datos de la cuenta de Google.
      _emailCtrl.text = (result['email'] as String?) ?? _emailCtrl.text;
      final displayName = result['displayName'] as String?;
      if (displayName != null && displayName.isNotEmpty) {
        _fillName(displayName);
      }
      // Avanzar al paso de perfil para seleccionar el rol.
      _goToStep(3);
    } else {
      final emailVerified = result['emailVerified'];
      setState(() => _errorMessage = (result['message'] as String?) ??
          (emailVerified == false
              ? 'register.tuCorreoGoogleNo'.tr
              : 'register.noPudoRegistrarCon'.tr));
    }
  }

  /// Paso 2: completa el registro con Google en el backend.
  Future<void> _registerWithGoogleFinish() async {
    if (_loading || !_profileValid) return;
    final idToken = _googleIdToken;
    if (idToken == null) {
      setState(() =>
          _errorMessage = 'register.sesionGoogleExpiroVuelve'.tr);
      return;
    }

    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    final result = await _googleAuth.registerWithGoogle(
      idToken: idToken,
      name: _fullName,
      firstName: _nameCtrl.text.trim(),
      lastName: _lastNameCtrl.text.trim(),
      rol: _rolToUuid(_selectedRole ?? 'Deportista'),
      countryCode: _country.countryCode,
      inviteToken: TeamInvitationService.launchToken,
      category: _isAthlete ? _selectedCategory : null,
      acceptTerms: _acceptTerms,
    );

    if (!mounted) return;

    if (result['success'] == true) {
      TeamInvitationService.launchToken = null;
      BiomedLaunch.clear();
      await _enterAfterRegister(
          () => AuthService.instance.loginWithGoogle(idToken));
      if (mounted) setState(() => _loading = false);
    } else {
      setState(() => _loading = false);
      setState(() => _errorMessage = (result['message'] as String?) ??
          'register.noPudoCrearCuenta'.tr);
    }
  }

  // ── Reusable widgets ──────────────────────────────────────────────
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

  // ── Progress stepper ──────────────────────────────────────────────
  Widget _buildStepper() {
    const totalSteps = 4;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: List.generate(totalSteps * 2 - 1, (index) {
        // Even indices → dot, odd → connector line
        if (index.isOdd) {
          final stepIndex = index ~/ 2;
          final isCompleted = stepIndex < _step;
          return Expanded(
            child: Container(
              height: 2,
              margin: const EdgeInsets.symmetric(horizontal: AppSpace.s2),
              color: isCompleted ? AppColors.primary : AppColors.border,
            ),
          );
        }
        final i = index ~/ 2;
        final isActive = i == _step;
        final isCompleted = i < _step;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: isActive ? 16 : 12,
          height: isActive ? 16 : 12,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isCompleted
                ? AppColors.primary
                : isActive
                    ? AppColors.primary
                    : AppColors.border,
            border: isActive
                ? Border.all(color: AppColors.primary30, width: 3)
                : null,
          ),
        );
      }),
    );
  }

  // ── Navigation buttons ────────────────────────────────────────────
  Widget _buildNavButtons({
    required VoidCallback? onNext,
    VoidCallback? onBack,
    String? nextLabel,
    bool loading = false,
  }) {
    return Row(
      children: [
        if (onBack != null)
          Expanded(
            child: SizedBox(
              height: 50,
              child: AppButton.secondary(onPressed: loading ? null : onBack, child: Text('register.atras'.tr,
                    style: TextStyle(fontWeight: FontWeight.w600))),
            ),
          ),
        if (onBack != null) const SizedBox(width: AppSpace.s12),
        Expanded(
          flex: onBack != null ? 2 : 1,
          child: SizedBox(
            height: 50,
            child: AppButton.primary(onPressed: loading ? null : onNext, expand: true, child: loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: AppColors.white,
                      ),
                    )
                  : Text(nextLabel ?? 'dx.siguiente'.tr)),
          ),
        ),
      ],
    );
  }

  // ── Step body builders ────────────────────────────────────────────
  Widget _messageBox(String message,
      {bool error = true, IconData? icon, Widget? action}) {
    final color = error ? AppColors.error : AppColors.primary;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
        decoration: BoxDecoration(
          color: error ? AppColors.errorBg : AppColors.primary.withOpacity(0.08),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon ?? Symbols.error_rounded, color: color, size: 18),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message,
                    style: TextStyle(
                      color: error ? AppColors.error : AppColors.textPrimary,
                      fontSize: AppType.body,
                      fontWeight: FontWeight.w500,
                      height: 1.4,
                    ),
                  ),
                  if (action != null) ...[
                    const SizedBox(height: AppSpace.s6),
                    action,
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepHeader(IconData icon, String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.primary10,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 32, color: AppColors.primary),
          ),
        ),
        const SizedBox(height: AppSpace.s16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
              fontSize: AppType.title,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary),
        ),
        const SizedBox(height: AppSpace.s6),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: TextStyle(
              color: AppColors.textSecondary, fontSize: AppType.body, height: 1.4),
        ),
        const SizedBox(height: AppSpace.s24),
      ],
    );
  }

  Widget _buildStep0Email() {
    final typed = _emailCtrl.text.trim();
    final emailError =
        typed.isNotEmpty && !_emailValid ? Validators.email(typed) : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label('login.correo'.tr),
        const SizedBox(height: AppSpace.s2),
        AutofillGroup(
          child: TextFormField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.send,
            autofillHints: const [AutofillHints.email],
            autocorrect: false,
            enableSuggestions: false,
            enabled: !_loading,
            onChanged: (_) => setState(() {
              _errorMessage = null;
              _emailExists = false;
            }),
            onFieldSubmitted: (_) => _sendCode(),
            decoration: _inputDecoration(
              hint: 'anagonzalez@email.com',
              prefixIcon: Symbols.email_rounded,
            ).copyWith(errorText: emailError),
          ),
        ),
        const SizedBox(height: AppSpace.s6),
        Text(
          'register.teEnviaremosCodigoPara'.tr,
          style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary),
        ),
        if (_emailExists) ...[
          const SizedBox(height: AppSpace.s12),
          _messageBox(
            'register.yaExisteCuentaCon'.tr,
            error: false,
            icon: Symbols.info_rounded,
            action: Wrap(
              spacing: AppSpace.s16,
              children: [
                InkWell(
                  onTap: () => Navigator.of(context).pushReplacementNamed('/',
                      arguments: {'email': _emailCtrl.text.trim()}),
                  child: Text('ih.iniciarSesion'.tr,
                      style: TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700)),
                ),
                InkWell(
                  onTap: () =>
                      Navigator.of(context).pushNamed('/forgot-password'),
                  child: Text('register.recuperarContrasena'.tr,
                      style: TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ],
        if (_errorMessage != null) ...[
          const SizedBox(height: AppSpace.s12),
          _messageBox(_errorMessage!),
        ],
        const SizedBox(height: AppSpace.s24),
        _buildNavButtons(
          onNext: _emailValid && !_emailExists ? _sendCode : null,
          nextLabel: 'register.enviarCodigo'.tr,
          loading: _loading,
        ),
        const SizedBox(height: AppSpace.s24),

        // ── Social divider ────────────────────────────────────────
        Row(
          children: [
            Expanded(child: Divider(color: AppColors.border)),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpace.s12),
              child: Text('register.registrateCon'.tr,
                  style:
                      TextStyle(fontSize: AppType.body, color: AppColors.textSecondary)),
            ),
            Expanded(child: Divider(color: AppColors.border)),
          ],
        ),
        const SizedBox(height: AppSpace.s16),
        SizedBox(
          height: 48,
          child: AppButton.secondary(onPressed: (_googleLoading || _loading)
                ? null
                : _registerWithGoogleStart, color: AppColors.textPrimary, child: _googleLoading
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
                      Text('login.google'.tr),
                    ],
                  )),
        ),
      ],
    );
  }

  // ── Step 1: Verificación de correo ────────────────────────────────
  Widget _buildCodeBoxes() {
    final code = _codeCtrl.text;
    final focused = _codeFocus.hasFocus;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(_codeLength, (i) {
        final filled = i < code.length;
        final current = focused &&
            (i == code.length || (i == _codeLength - 1 && code.length == _codeLength));
        return AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 44,
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: _errorMessage != null
                  ? AppColors.error
                  : current
                      ? AppColors.primary
                      : AppColors.borderStrong,
              width: current ? 1.5 : 1,
            ),
          ),
          child: Text(
            filled ? code[i] : '',
            style: const TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w700),
          ),
        );
      }),
    );
  }

  Widget _buildStep1Code() {
    final email =
        _emailCtrl.text.trim().isEmpty ? 'register.tuCorreo'.tr : _emailCtrl.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _stepHeader(Symbols.mark_email_read_rounded, 'register.verificaTuCorreo'.tr,
            'register.escribePegaCodigo6'.trParams({'a': '$email'})),
        // Un campo transparente encima de las casillas recibe el teclado,
        // el pegado y el autocompletado; borrar retrocede de casilla.
        Semantics(
          label: 'register.codigoVerificacion6Digitos'.tr,
          child: Stack(
            children: [
              _buildCodeBoxes(),
              Positioned.fill(
                child: Focus(
                  onFocusChange: (_) => setState(() {}),
                  child: TextField(
                    controller: _codeCtrl,
                    focusNode: _codeFocus,
                    autofocus: true,
                    enabled: !_loading,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    maxLength: _codeLength,
                    showCursor: false,
                    cursorColor: Colors.transparent,
                    enableInteractiveSelection: true,
                    // Texto invisible (se ve en las casillas). 16 px evita que
                    // Safari en iPhone haga zoom al enfocar el campo.
                    style: const TextStyle(
                        color: Colors.transparent, fontSize: AppType.bodyLg, height: 1),
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(_codeLength),
                    ],
                    onChanged: (_) {
                      if (_errorMessage != null) {
                        setState(() => _errorMessage = null);
                      }
                    },
                    // Sin fondo ni bordes: el tema de la app los pone a todos
                    // los campos y aquí taparían las casillas del código.
                    decoration: const InputDecoration(
                      counterText: '',
                      filled: false,
                      fillColor: Colors.transparent,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                      isCollapsed: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.s8),
        Center(
          child: TextButton.icon(
            onPressed: () async {
              final data = await Clipboard.getData(Clipboard.kTextPlain);
              final digits =
                  (data?.text ?? '').replaceAll(RegExp(r'[^0-9]'), '');
              if (digits.length >= _codeLength) {
                _codeCtrl.text = digits.substring(0, _codeLength);
              } else if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  AppNotice.snackBar('register.noHayCodigo6'.tr,
                      type: NoticeType.warning),
                );
              }
            },
            icon: const Icon(Symbols.content_paste_rounded, size: 18),
            label: Text('register.pegarCodigo'.tr),
          ),
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: AppSpace.s4),
          _messageBox(_errorMessage!),
        ],
        const SizedBox(height: AppSpace.s8),
        Center(
          child: _resendSeconds > 0
              ? Text(
                  'register.puedesPedirOtroCodigo'.trParams({'a': '${_resendSeconds}'}),
                  style: TextStyle(
                      fontSize: AppType.bodySm, color: AppColors.textSecondary),
                )
              : TextButton(
                  onPressed: _loading ? null : _resendCode,
                  child: Text(
                    'register.reenviarCodigo'.tr,
                    style: TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
        ),
        Text(
          'register.noTeLlegaRevisa'.tr,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpace.s20),
        _buildNavButtons(
          onBack: () {
            _resendTimer?.cancel();
            unawaited(RegisterDraft.clear());
            setState(() {
              _resendSeconds = 0;
              _errorMessage = null;
            });
            _goToStep(0);
          },
          nextLabel: 'register.verificar'.tr,
          loading: _loading,
          onNext: _codeCtrl.text.length == _codeLength ? _verifyCode : null,
        ),
      ],
    );
  }

  Widget _buildStrengthMeter() {
    final strength = Validators.passwordStrength(_passwordCtrl.text);
    final labels = ['', 'register.fuerzaDebil'.tr, 'register.fuerzaAceptable'.tr, 'register.fuerzaBuena'.tr, 'register.fuerzaFuerte'.tr];
    final colors = [
      AppColors.border,
      AppColors.error,
      AppColors.warning,
      AppColors.primary,
      AppColors.success,
    ];
    return Row(
      children: [
        Expanded(
          child: Row(
            children: List.generate(4, (i) {
              return Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 4,
                  margin: EdgeInsets.only(right: i < AppSpace.s2 ? AppSpace.s4 : 0),
                  decoration: BoxDecoration(
                    color: i < strength ? colors[strength] : AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(AppRadius.xs),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(width: AppSpace.s8),
        SizedBox(
          width: 70,
          child: Text(
            labels[strength],
            textAlign: TextAlign.right,
            style: TextStyle(
                fontSize: AppType.label,
                fontWeight: FontWeight.w600,
                color: colors[strength]),
          ),
        ),
      ],
    );
  }

  Widget _buildStep2Password() {
    final confirmError = _confirmCtrl.text.isNotEmpty && !_pwMatches
        ? 'register.contrasenasNoCoinciden'.tr
        : null;
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _stepHeader(Symbols.lock_outline_rounded, 'register.creaTuContrasena'.tr,
              'register.usarasParaIniciarSesion'.tr),
          // Campo oculto con el correo para que el gestor de contraseñas
          // guarde la cuenta completa.
          Offstage(
            child: TextField(
              controller: _emailCtrl,
              readOnly: true,
              autofillHints: const [AutofillHints.username],
            ),
          ),
          _label('register.contrasena'.tr),
          TextFormField(
            controller: _passwordCtrl,
            obscureText: !_showPassword,
            autofillHints: const [AutofillHints.newPassword],
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.next,
            onFieldSubmitted: (_) => _confirmFocus.requestFocus(),
            onChanged: (_) => setState(() {}),
            decoration: _inputDecoration(
              hint: '••••••••',
              prefixIcon: Symbols.lock_outline_rounded,
              suffixIcon: IconButton(
                tooltip:
                    _showPassword ? 'login.ocultar'.tr : 'login.mostrar'.tr,
                icon: Icon(
                  _showPassword
                      ? Symbols.visibility_off_rounded
                      : Symbols.visibility_rounded,
                  color: AppColors.iconMuted,
                  size: 20,
                ),
                onPressed: () => setState(() => _showPassword = !_showPassword),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.s8),
          _buildStrengthMeter(),
          const SizedBox(height: AppSpace.s12),
          _buildRequirement('register.entre8128Caracteres'.tr, _pwLength),
          const SizedBox(height: AppSpace.s6),
          _buildRequirement('register.menosLetra'.tr, _pwHasLetter),
          const SizedBox(height: AppSpace.s6),
          _buildRequirement('register.menosNumero'.tr, _pwHasNumber),
          const SizedBox(height: AppSpace.s6),
          Text(
            'register.simbolos'.tr,
            style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpace.s16),
          _label('register.confirmaTuContrasena'.tr),
          TextFormField(
            controller: _confirmCtrl,
            focusNode: _confirmFocus,
            obscureText: !_showConfirm,
            autofillHints: const [AutofillHints.newPassword],
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() {}),
            onFieldSubmitted: (_) {
              if (_pwValid) _goToStep(3);
            },
            decoration: _inputDecoration(
              hint: '••••••••',
              prefixIcon: Symbols.lock_reset_rounded,
              suffixIcon: _pwMatches
                  ? Icon(Symbols.check_circle_rounded, fill: 1,
                      color: AppColors.success, size: 20)
                  : IconButton(
                      tooltip: _showConfirm
                          ? 'login.ocultar'.tr
                          : 'login.mostrar'.tr,
                      icon: Icon(
                        _showConfirm
                            ? Symbols.visibility_off_rounded
                            : Symbols.visibility_rounded,
                        color: AppColors.iconMuted,
                        size: 20,
                      ),
                      onPressed: () =>
                          setState(() => _showConfirm = !_showConfirm),
                    ),
            ).copyWith(errorText: confirmError),
          ),
          const SizedBox(height: AppSpace.s24),
          _buildNavButtons(
            // El correo ya está verificado: volver lleva a cambiar de correo.
            onBack: () => _goToStep(0),
            onNext: _pwValid ? () => _goToStep(3) : null,
          ),
        ],
      ),
    );
  }

  Widget _buildRequirement(String text, bool met) {
    return Row(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: met ? AppColors.successFill : AppColors.surfaceVariant,
          ),
          child: Icon(
            met ? Symbols.check_rounded : Symbols.close_rounded,
            size: 12,
            color: met ? AppColors.white : AppColors.iconMuted,
          ),
        ),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: AppType.body,
              color: met ? AppColors.success : AppColors.textSecondary,
              fontWeight: met ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ),
      ],
    );
  }

  Widget _roleCard(String role, IconData icon, String subtitle) {
    final selected = _selectedRole == role;
    // Con invitación a un equipo la cuenta debe ser del rol invitado.
    final locked = _invite != null && role != (_invite!.asCoach ? 'Entrenador' : 'Deportista');
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: locked
              ? null
              : () => setState(() {
                    _selectedRole = role;
                    if (role != 'Deportista') _selectedCategory = null;
                  }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(AppSpace.s12),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.primary.withOpacity(0.08)
                  : AppColors.white,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: selected ? AppColors.primary : AppColors.borderStrong,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Opacity(
              opacity: locked ? 0.45 : 1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon,
                          size: 20,
                          color: selected
                              ? AppColors.primary
                              : AppColors.iconMuted),
                      const Spacer(),
                      if (selected)
                        Icon(Symbols.check_circle_rounded, fill: 1,
                            size: 18, color: AppColors.primary),
                    ],
                  ),
                  const SizedBox(height: AppSpace.s8),
                  Text(
                      switch (role) {
                        'Entrenador' => 'nav.entrenador'.tr,
                        'Biomedico' => 'register.bio.titulo'.tr,
                        _ => 'nav.deportista'.tr,
                      },
                      style: TextStyle(
                          fontSize: AppType.body,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary)),
                  const SizedBox(height: AppSpace.s2),
                  Text(subtitle,
                      style: TextStyle(
                          fontSize: AppType.label, color: AppColors.textSecondary)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showLegalSheet(String title, String body) {
    showAppModal(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(c).size.height * 0.75),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s20, AppSpace.s20, AppSpace.s12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: AppType.bodyLg, fontWeight: FontWeight.w800)),
                const SizedBox(height: AppSpace.s12),
                Text(body,
                    style: const TextStyle(fontSize: AppType.body, height: 1.5)),
                const SizedBox(height: AppSpace.s16),
                TextButton(
                  onPressed: () => Navigator.of(c).pop(),
                  child: Text('register.entendido'.tr),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String get _termsSummary => 'register.terminosResumen'.tr;

  static String get _privacySummary => 'register.privacidadResumen'.tr;

  Widget _buildConsent() {
    final linkStyle = TextStyle(
      fontSize: AppType.bodySm,
      height: 1.4,
      color: AppColors.primary,
      fontWeight: FontWeight.w700,
      decoration: TextDecoration.underline,
      decorationColor: AppColors.primary,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 28,
          height: 28,
          child: Checkbox(
            value: _acceptTerms,
            activeColor: AppColors.primary,
            onChanged: (v) => setState(() => _acceptTerms = v ?? false),
          ),
        ),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpace.s4),
            child: Wrap(
              children: [
                GestureDetector(
                  onTap: () => setState(() => _acceptTerms = !_acceptTerms),
                  child: Text('register.acepto'.tr,
                      style: TextStyle(fontSize: AppType.bodySm, height: 1.4)),
                ),
                GestureDetector(
                  onTap: () =>
                      _showLegalSheet('register.terminosCondiciones'.tr, _termsSummary),
                  child: Text('register.terminosCondiciones2'.tr,
                      style: linkStyle),
                ),
                GestureDetector(
                  onTap: () => setState(() => _acceptTerms = !_acceptTerms),
                  child: Text('register.autorizo'.tr,
                      style: TextStyle(fontSize: AppType.bodySm, height: 1.4)),
                ),
                GestureDetector(
                  onTap: () => _showLegalSheet(
                      'register.tratamientoDatosPersonales'.tr, _privacySummary),
                  child: Text('register.tratamientoMisDatosPersonales'.tr,
                      style: linkStyle),
                ),
                Text('register.ley15812012'.tr,
                    style: TextStyle(fontSize: AppType.bodySm, height: 1.4)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStep3Profile() {
    final nameError = _nameTouched ? _nameError : null;
    final lastNameError = _lastNameTouched ? _lastNameError : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _stepHeader(Symbols.person_outline_rounded, 'register.ultimoPaso'.tr,
            'register.completaTuPerfilPara'.tr),
        // Nombres y apellidos por separado: así la cuenta queda bien escrita
        // y se encuentra por apellido (convocatorias, resultados).
        LayoutBuilder(builder: (context, box) {
          final first = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _label('register.nombres'.tr),
            TextFormField(
              controller: _nameCtrl,
              keyboardType: TextInputType.name,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.givenName],
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _nameTouched = true),
              decoration: _inputDecoration(
                hint: 'register.ejNombres'.tr,
                prefixIcon: Symbols.person_outline_rounded,
              ).copyWith(errorText: nameError),
            ),
          ]);
          final last = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _label('register.apellidos'.tr),
            TextFormField(
              controller: _lastNameCtrl,
              keyboardType: TextInputType.name,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.familyName],
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _lastNameTouched = true),
              decoration: _inputDecoration(
                hint: 'register.ejApellidos'.tr,
                prefixIcon: Symbols.badge_rounded,
              ).copyWith(errorText: lastNameError),
            ),
          ]);
          if (box.maxWidth < 480) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              first,
              const SizedBox(height: AppSpace.s12),
              last,
            ]);
          }
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: first),
            const SizedBox(width: AppSpace.s12),
            Expanded(child: last),
          ]);
        }),
        const SizedBox(height: AppSpace.s16),

        _label('register.comoUsarasBocciaCoaching'.tr),
        Row(
          children: [
            _roleCard('Deportista', Symbols.sports_handball_rounded,
                'register.entrenoCompito'.tr),
            const SizedBox(width: AppSpace.s12),
            _roleCard('Entrenador', Symbols.sports_rounded,
                'register.dirijoDeportistas'.tr),
          ],
        ),
        // Equipo biomédico: solo con invitación de una entidad.
        if (_invite == null) ...[
          const SizedBox(height: AppSpace.s12),
          if (_showBiomed || _isBiomed)
            Row(children: [
              _roleCard('Biomedico', Symbols.health_and_safety_rounded,
                  'register.bio.sub'.tr),
            ])
          else
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() {
                  _showBiomed = true;
                  _selectedRole = 'Biomedico';
                  _selectedCategory = null;
                }),
                icon: const Icon(Symbols.health_and_safety_rounded, size: 18),
                label: Text('register.bio.pregunta'.tr),
              ),
            ),
          if (_isBiomed)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.s8),
              child: Text('register.bio.ayuda'.tr,
                  style: TextStyle(fontSize: AppType.bodySm, height: 1.4, color: AppColors.textSecondary)),
            ),
        ],
        if (_isAthlete) ...[
          const SizedBox(height: AppSpace.s16),
          _label('register.categoriaCompites'.tr),
          Wrap(
            spacing: AppSpace.s8,
            runSpacing: AppSpace.s8,
            children: _categories.map((c) {
              final selected = _selectedCategory == c;
              return ChoiceChip(
                label: Text(c),
                selected: selected,
                showCheckmark: false,
                selectedColor: AppColors.primaryFill,
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: selected ? AppColors.white : AppColors.textPrimary,
                ),
                side: BorderSide(
                    color:
                        selected ? AppColors.primary : AppColors.borderStrong),
                onSelected: (_) => setState(() => _selectedCategory = c),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpace.s4),
          Text(
            'register.siAunNoTienes'.tr,
            style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
          ),
        ],
        const SizedBox(height: AppSpace.s16),

        _label('register.pais'.tr, required: false),
        LocationPicker(
          initial: _country,
          showSubdivision: false,
          showCity: false,
          decoration: (label, icon, {hint}) =>
              _inputDecoration(hint: 'register.seleccionaTuPais'.tr, prefixIcon: icon),
          onChanged: (v) => setState(() => _country = v),
        ),
        const SizedBox(height: AppSpace.s16),
        _buildConsent(),
        const SizedBox(height: AppSpace.s20),

        if (_errorMessage != null) ...[
          _messageBox(_errorMessage!),
          const SizedBox(height: AppSpace.s12),
        ],

        _buildNavButtons(
          onBack: _isGoogleFlow
              ? () {
                  setState(() {
                    _isGoogleFlow = false;
                    _googleIdToken = null;
                  });
                  _goToStep(0);
                }
              : () => _goToStep(2),
          nextLabel: 'register.crearCuenta'.tr,
          onNext: (_profileValid && !_loading)
              ? (_isGoogleFlow ? _registerWithGoogleFinish : _register)
              : null,
          loading: _loading,
        ),
      ],
    );
  }

  // ── Build ─────────────────────────────────────────────────────────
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
      mobileHeaderExtra: Column(
        children: [
          SizedBox(height: topPadding + 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => Navigator.of(context).pushReplacementNamed('/'),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Symbols.arrow_back_rounded,
                        color: AppColors.white, size: 18, semanticLabel: 'bn.volver'.tr),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      // En "Crear cuenta" el logo del fondo gira y crece.
      expandedArt: true,
      fadeIn: _fadeIn,
      slideUp: _slideUp,
      content: _buildRegisterForm(context),
    );
  }

  Widget _buildRegisterForm(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    // Ocultar el título y el enlace de inicio de sesión en los pasos 2, 3 y 4
    // (_step 1, 2 y 3), tanto en móvil como en desktop/tablet.
    final showHeader = _step == 0;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(AppSpace.s24, AppSpace.s24, AppSpace.s24, AppSpace.s24 + bottomPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showHeader) ...[
            Text(
              'ob.creaCuenta'.tr,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: AppType.headline,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: AppSpace.s4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'register.yaTienesUsuario'.tr,
                  style:
                      TextStyle(fontSize: AppType.body, color: AppColors.textSecondary),
                ),
                GestureDetector(
                  onTap: () => Navigator.of(context).pushReplacementNamed('/'),
                  child: Text(
                    'register.iniciaSesion'.tr,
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
            const SizedBox(height: AppSpace.s20),
          ],
          if (_invite != null || _inviteNotice != null) _buildInviteBanner(),
          _buildStepper(),
          const SizedBox(height: AppSpace.s24),
          if (_step == 0) _buildStep0Email(),
          if (_step == 1) _buildStep1Code(),
          if (_step == 2) _buildStep2Password(),
          if (_step == 3) _buildStep3Profile(),
        ],
      ),
    );
  }
}
