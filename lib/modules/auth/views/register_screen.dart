import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/services/user_service.dart';
import '../../../core/services/email_service.dart';
import '../../../core/services/google_auth_service.dart';
import '../../../core/services/team_invitation_service.dart';
import 'widgets/responsive_auth_layout.dart';

import '../../../shared/widgets/app_notice.dart';
import '../../../data/models/geo.dart';
import '../../../shared/widgets/location_picker.dart';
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
  final _nameCtrl = TextEditingController();
  bool _showPassword = false;

  // Step 3 selections
  String? _selectedRole = 'Deportista';
  String? _selectedCategory = 'BC3';

  /// País de residencia (ISO 3166-1). El resto de la ubicación se completa en el perfil.
  GeoLocation _country = GeoLocation.empty;

  final List<String> _roles = ['Deportista', 'Entrenador'];
  final List<String> _categories = ['BC1', 'BC2', 'BC3', 'BC4'];

  // Verification code (6 digits)
  final List<TextEditingController> _codeCtrls =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _codeNodes = List.generate(6, (_) => FocusNode());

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
    _loadInvite();

    // Auto-focus siguiente casilla y auto-validación cuando se completan los 6 dígitos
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
    _nameCtrl.dispose();
    for (final c in _codeCtrls) {
      c.dispose();
    }
    for (final n in _codeNodes) {
      n.dispose();
    }
    super.dispose();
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
            'claimed' => 'Esta invitación ya se usó. Si ya tienes cuenta, inicia sesión para verla.',
            'expired' => 'La invitación de ${info.coachName} venció. Pídele que te la reenvíe.',
            _ => 'La invitación de ${info.coachName} fue cancelada.',
          });
      return;
    }
    setState(() {
      _invite = info;
      if (_emailCtrl.text.trim().isEmpty) _emailCtrl.text = info.email;
      if (_nameCtrl.text.trim().isEmpty && (info.name ?? '').trim().isNotEmpty) _nameCtrl.text = info.name!.trim();
      _selectedRole = 'Deportista';
    });
  }

  Widget _buildInviteBanner() {
    final invite = _invite;
    final text = invite != null
        ? '${invite.coachName} te invitó a unirte a ${invite.teamName}. Crea tu cuenta como Deportista '
            'y verás la invitación en tus notificaciones para aceptarla.'
        : _inviteNotice!;
    final color = invite != null ? AppColors.primary : AppColors.warning;
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(invite != null ? Icons.groups_2_outlined : Icons.info_outline_rounded, color: color, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (invite != null)
              const Text('Invitación a un equipo',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
            if (invite != null) const SizedBox(height: 3),
            Text(text, style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.textPrimary)),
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
  bool get _emailValid {
    final v = _emailCtrl.text.trim();
    return RegExp(r"^[^@\s]+@[^@\s]+\.[^@\s]+$").hasMatch(v);
  }

  bool get _pwAtLeast8 => _passwordCtrl.text.trim().length >= 8;
  bool get _pwHasNumber => RegExp(r'\d').hasMatch(_passwordCtrl.text);
  bool get _pwNoSpecial =>
      RegExp(r'^[a-zA-Z0-9]+$').hasMatch(_passwordCtrl.text);
  bool get _pwValid => _pwAtLeast8 && _pwHasNumber && _pwNoSpecial;

  // Step 1 (verificación de correo)
  Future<void> _sendCode() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    final email = _emailCtrl.text.trim();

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
                message.toLowerCase().contains('existe un usuario'));
        if (exists) {
          if (!mounted) return;
          setState(() {
            _loading = false;
            _errorMessage = 'Ya existe un usuario con ese email';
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
      _goToStep(1);
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar('Código enviado a ${_emailCtrl.text.trim()}', type: NoticeType.success),
      );
    } else {
      setState(() => _errorMessage =
          apiMessage ?? 'No se pudo enviar el código. Inténtalo de nuevo.');
    }
  }

  Future<void> _verifyCode() async {
    final code = _codeCtrls.map((c) => c.text.trim()).join();
    if (code.length < 6) return;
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
      _goToStep(2);
    } else {
      setState(
          () => _errorMessage = apiMessage ?? 'Código inválido o expirado.');
    }
  }

  Future<void> _resendCode() async {
    for (final c in _codeCtrls) {
      c.clear();
    }
    _codeNodes.first.requestFocus();
    await _sendCode();
  }

  // ── Registro ──────────────────────────────────────────────────────
  Future<void> _register() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      final result = await UserService().addInfoUser(
        name: _nameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        password: _passwordCtrl.text,
        rol: _selectedRole ?? 'Deportista',
        category: _selectedCategory,
        countryCode: _country.countryCode,
        inviteToken: TeamInvitationService.launchToken,
      );

      if (!mounted) return;
      setState(() => _loading = false);

      if (result != null && result['success'] == true) {
        // La invitación ya quedó en sus notificaciones: no volver a abrir el registro.
        TeamInvitationService.launchToken = null;
        ScaffoldMessenger.of(context).showSnackBar(
          AppNotice.snackBar('¡Cuenta creada exitosamente!', type: NoticeType.success),
        );
        Navigator.of(context).pushReplacementNamed('/');
      } else {
        final message = (result != null && result['message'] != null)
            ? result['message'] as String
            : 'No se pudo crear la cuenta. Inténtalo de nuevo.';
        setState(() => _errorMessage = message);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage =
            'Error de conexión. Verifica tu internet e inténtalo de nuevo.';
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
        _nameCtrl.text = displayName;
      }
      // Avanzar al paso de perfil para seleccionar el rol.
      _goToStep(3);
    } else {
      final emailVerified = result['emailVerified'];
      setState(() => _errorMessage = (result['message'] as String?) ??
          (emailVerified == false
              ? 'Tu correo de Google no está verificado. Usa una cuenta verificada.'
              : 'No se pudo registrar con Google. Inténtalo de nuevo.'));
    }
  }

  /// Paso 2: completa el registro con Google en el backend.
  Future<void> _registerWithGoogleFinish() async {
    final idToken = _googleIdToken;
    if (idToken == null) {
      setState(() =>
          _errorMessage = 'La sesión de Google expiró. Vuelve a intentarlo.');
      return;
    }

    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    final result = await _googleAuth.registerWithGoogle(
      idToken: idToken,
      name: _nameCtrl.text.trim(),
      rol: _rolToUuid(_selectedRole ?? 'Deportista'),
      countryCode: _country.countryCode,
      inviteToken: TeamInvitationService.launchToken,
    );

    if (!mounted) return;
    setState(() => _loading = false);

    if (result['success'] == true) {
      TeamInvitationService.launchToken = null;
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar('¡Cuenta creada exitosamente!', type: NoticeType.success),
      );
      Navigator.of(context).pushReplacementNamed('/');
    } else {
      setState(() => _errorMessage = (result['message'] as String?) ??
          'No se pudo crear la cuenta. Inténtalo de nuevo.');
    }
  }

  void _showSelectionSheet(BuildContext ctx, String title, List<String> items,
      ValueChanged<String> onSelected) {
    // En pantallas grandes (desktop/tablet) usar un diálogo modal/pop up en
    // lugar del bottom sheet.
    final isLargeScreen = MediaQuery.of(ctx).size.width >= 800;
    if (isLargeScreen) {
      showDialog(
        context: ctx,
        builder: (c) {
          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(title,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 16)),
                  ),
                  const Divider(height: 1),
                  ...items.map((it) => ListTile(
                        title: Text(it),
                        onTap: () {
                          Navigator.of(c).pop();
                          onSelected(it);
                        },
                      )),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          );
        },
      );
      return;
    }

    showModalBottomSheet(
      context: ctx,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (c) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.neutral7,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 16)),
              ),
              const Divider(height: 1),
              ...items.map((it) => ListTile(
                    title: Text(it),
                    onTap: () {
                      Navigator.of(c).pop();
                      onSelected(it);
                    },
                  )),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  // ── Reusable widgets ──────────────────────────────────────────────
  InputDecoration _inputDecoration({
    required String hint,
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      prefixIcon: Icon(prefixIcon, color: AppColors.neutral5, size: 20),
      hintText: hint,
      hintStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 14),
      filled: true,
      fillColor: AppColors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.inputBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.inputBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.error),
      ),
      suffixIcon: suffixIcon,
    );
  }

  Widget _label(String text, {bool required = true}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text.rich(
        TextSpan(children: [
          TextSpan(
            text: text,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          if (required)
            const TextSpan(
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
              margin: const EdgeInsets.symmetric(horizontal: 2),
              color: isCompleted ? AppColors.primary : AppColors.neutral7,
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
                    : AppColors.neutral7,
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
    String nextLabel = 'Siguiente',
    bool loading = false,
  }) {
    return Row(
      children: [
        if (onBack != null)
          Expanded(
            child: SizedBox(
              height: 50,
              child: OutlinedButton(
                onPressed: loading ? null : onBack,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Atrás',
                    style: TextStyle(fontWeight: FontWeight.w600)),
              ),
            ),
          ),
        if (onBack != null) const SizedBox(width: 12),
        Expanded(
          flex: onBack != null ? 2 : 1,
          child: SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: loading ? null : onNext,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.actionPrimaryDefault,
                foregroundColor: AppColors.white,
                disabledBackgroundColor: AppColors.actionPrimaryDisabled,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: AppColors.white,
                      ),
                    )
                  : Text(nextLabel),
            ),
          ),
        ),
      ],
    );
  }

  // ── Step body builders ────────────────────────────────────────────
  Widget _buildStep0Email() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label('Tu correo electrónico'),
        const SizedBox(height: 2),
        TextFormField(
          controller: _emailCtrl,
          keyboardType: TextInputType.emailAddress,
          onChanged: (_) => setState(() => _errorMessage = null),
          decoration: _inputDecoration(
            hint: 'anagonzalez@email.com',
            prefixIcon: Icons.email_outlined,
          ),
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.errorBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.error.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline,
                    color: AppColors.error, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(
                      color: AppColors.error,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 24),
        _buildNavButtons(
          onNext: _emailValid ? _sendCode : null,
          loading: _loading,
        ),
        const SizedBox(height: 28),

        // ── Social divider ────────────────────────────────────────
        Row(
          children: [
            const Expanded(child: Divider(color: AppColors.neutral7)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text('O regístrate con',
                  style:
                      TextStyle(fontSize: 14, color: AppColors.textSecondary)),
            ),
            const Expanded(child: Divider(color: AppColors.neutral7)),
          ],
        ),
        const SizedBox(height: 18),
        Center(
          child: SizedBox(
            height: 48,
            width: 48,
            child: OutlinedButton(
              onPressed: _googleLoading ? null : _registerWithGoogleStart,
              style: OutlinedButton.styleFrom(
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                side: const BorderSide(color: AppColors.neutral7),
              ),
              child: _googleLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: AppColors.primary,
                      ),
                    )
                  : SvgPicture.asset(
                      'assets/images/google-logo.svg',
                      width: 24,
                      height: 24,
                    ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Step 1: Verificación de correo ────────────────────────────────
  Widget _buildStep1Code() {
    final email =
        _emailCtrl.text.trim().isEmpty ? 'tu correo' : _emailCtrl.text.trim();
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
            child: const Icon(Icons.mark_email_read_outlined,
                size: 32, color: AppColors.primary),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Verifica tu correo',
          textAlign: TextAlign.center,
          style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary),
        ),
        const SizedBox(height: 6),
        Text(
          'Ingresa el código de 6 dígitos que\nenviamos a $email.',
          textAlign: TextAlign.center,
          style: const TextStyle(
              color: AppColors.textSecondary, fontSize: 14, height: 1.4),
        ),
        const SizedBox(height: 24),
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
                keyboardType: TextInputType.number,
                maxLength: 1,
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  counterText: '',
                  filled: true,
                  fillColor: AppColors.white,
                  contentPadding: EdgeInsets.zero,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.inputBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.inputBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide:
                        const BorderSide(color: AppColors.primary, width: 1.5),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 16),
        Center(
          child: TextButton(
            onPressed: _loading ? null : _resendCode,
            child: const Text(
              'Reenviar código',
              style: TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.errorBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.error.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline,
                    color: AppColors.error, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(
                      color: AppColors.error,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        _buildNavButtons(
          onBack: () => _goToStep(0),
          nextLabel: 'Verificar',
          loading: _loading,
          onNext: _codeCtrls.every((c) => c.text.trim().isNotEmpty)
              ? _verifyCode
              : null,
        ),
      ],
    );
  }

  Widget _buildStep2Password() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Icono representativo
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.primary10,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.lock_outline,
                size: 32, color: AppColors.primary),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Crea tu contraseña',
          textAlign: TextAlign.center,
          style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary),
        ),
        const SizedBox(height: 6),
        const Text(
          'La usarás más adelante para iniciar sesión.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
        ),
        const SizedBox(height: 24),

        _label('Tu contraseña'),
        TextFormField(
          controller: _passwordCtrl,
          obscureText: !_showPassword,
          onChanged: (_) => setState(() {}),
          decoration: _inputDecoration(
            hint: '••••••••',
            prefixIcon: Icons.lock_outline,
            suffixIcon: IconButton(
              icon: Icon(
                _showPassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                color: AppColors.neutral5,
                size: 20,
              ),
              onPressed: () => setState(() => _showPassword = !_showPassword),
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Password requirements
        _buildRequirement('Mínimo 8 caracteres', _pwAtLeast8),
        const SizedBox(height: 6),
        _buildRequirement('Al menos 1 número', _pwHasNumber),
        const SizedBox(height: 6),
        _buildRequirement('Sin caracteres especiales', _pwNoSpecial),

        const SizedBox(height: 28),
        _buildNavButtons(
          onBack: () => _goToStep(0),
          onNext: _pwValid ? () => _goToStep(3) : null,
        ),
      ],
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
            color: met ? AppColors.success : AppColors.neutral8,
          ),
          child: Icon(
            met ? Icons.check : Icons.close,
            size: 12,
            color: met ? AppColors.white : AppColors.neutral5,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 14,
              color: met ? AppColors.success : AppColors.textSecondary,
              fontWeight: met ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStep3Profile() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Icono representativo
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.primary10,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.person_outline,
                size: 32, color: AppColors.primary),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          '¡Último paso!',
          textAlign: TextAlign.center,
          style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary),
        ),
        const SizedBox(height: 6),
        const Text(
          'Completa tu perfil para personalizar\ntu experiencia.',
          textAlign: TextAlign.center,
          style: TextStyle(
              color: AppColors.textSecondary, fontSize: 14, height: 1.4),
        ),
        const SizedBox(height: 24),

        _label('Nombre'),
        TextFormField(
          controller: _nameCtrl,
          keyboardType: TextInputType.name,
          textCapitalization: TextCapitalization.words,
          onChanged: (_) => setState(() {}),
          decoration: _inputDecoration(
            hint: 'Tu nombre completo',
            prefixIcon: Icons.person_outline,
          ),
        ),
        const SizedBox(height: 16),

        _label('Rol en Boccia Coaching'),
        _buildSelector(
          icon: Icons.badge_outlined,
          value: _selectedRole ?? _roles.first,
          onTap: () => _showSelectionSheet(context, 'Selecciona rol', _roles,
              (v) => setState(() => _selectedRole = v)),
        ),
        const SizedBox(height: 16),

        _label('Categoría'),
        _buildSelector(
          icon: Icons.sports_outlined,
          value: _selectedCategory ?? _categories.first,
          onTap: () => _showSelectionSheet(context, 'Selecciona categoría',
              _categories, (v) => setState(() => _selectedCategory = v)),
        ),
        const SizedBox(height: 16),

        _label('País', required: false),
        LocationPicker(
          initial: _country,
          showSubdivision: false,
          showCity: false,
          decoration: (label, icon, {hint}) => _inputDecoration(hint: 'Selecciona tu país', prefixIcon: icon),
          onChanged: (v) => setState(() => _country = v),
        ),
        const SizedBox(height: 28),

        if (_errorMessage != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.errorBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.error.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline,
                    color: AppColors.error, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(
                      color: AppColors.error,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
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
          nextLabel: 'Finalizar',
          onNext: (_nameCtrl.text.trim().isNotEmpty &&
                  _selectedRole != null &&
                  _selectedCategory != null &&
                  !_loading)
              ? (_isGoogleFlow ? _registerWithGoogleFinish : _register)
              : null,
          loading: _loading,
        ),
      ],
    );
  }

  Widget _buildSelector({
    required IconData icon,
    required String value,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        height: 50,
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.inputBorder),
        ),
        child: Row(
          children: [
            Icon(icon, color: AppColors.neutral5, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(value,
                  style: const TextStyle(
                      color: AppColors.textPrimary, fontSize: 14)),
            ),
            const Icon(Icons.keyboard_arrow_down_rounded,
                color: AppColors.neutral5, size: 22),
          ],
        ),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;

    return ResponsiveAuthLayout(
      logo: SvgPicture.asset(
        'assets/images/isologo-h-crema.svg',
        height: 80,
        fit: BoxFit.contain,
      ),
      mobileHeaderExtra: Column(
        children: [
          SizedBox(height: topPadding + 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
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
                    child: const Icon(Icons.arrow_back,
                        color: AppColors.white, size: 18),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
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
      padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + bottomPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showHeader) ...[
            const Text(
              'Crea tu cuenta',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  '¿Ya tienes usuario? ',
                  style:
                      TextStyle(fontSize: 14, color: AppColors.textSecondary),
                ),
                GestureDetector(
                  onTap: () => Navigator.of(context).pushReplacementNamed('/'),
                  child: const Text(
                    'Inicia sesión',
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.underline,
                      decorationColor: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
          ],
          if (_invite != null || _inviteNotice != null) _buildInviteBanner(),
          _buildStepper(),
          const SizedBox(height: 24),
          if (_step == 0) _buildStep0Email(),
          if (_step == 1) _buildStep1Code(),
          if (_step == 2) _buildStep2Password(),
          if (_step == 3) _buildStep3Profile(),
        ],
      ),
    );
  }
}
