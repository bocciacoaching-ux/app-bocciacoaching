import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/services/athlete_service.dart';
import '../../../core/services/team_invitation_service.dart';
import '../../../core/theme/app_colors.dart';
import 'macrocycle_style.dart';

// ════════════════════════════════════════════════════════════════════
// Modales para sumar deportistas al equipo: registrar e invitar.
// ════════════════════════════════════════════════════════════════════

/// Registra un deportista nuevo (con su acceso a la app) en el equipo.
/// Devuelve `true` si se registró.
Future<bool> showAddAthleteDialog(
  BuildContext context, {
  required String? teamId,
  required String? teamName,
  required String? coachId,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _AddAthleteDialog(teamId: teamId, teamName: teamName, coachId: coachId),
  );
  return ok == true;
}

/// Invita por correo a un deportista, tenga o no cuenta: si no la tiene, le llega
/// un correo para crearla y, al registrarse, ve la invitación en sus notificaciones.
/// Devuelve el mensaje para mostrar si se envió la invitación (o null si se cerró).
Future<String?> showInviteAthleteDialog(
  BuildContext context, {
  required String? teamId,
  required String? teamName,
  required String? coachId,
}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _InviteAthleteDialog(teamId: teamId, teamName: teamName, coachId: coachId),
    );

// ── Piezas comunes ───────────────────────────────────────────────────

final _emailRe = RegExp(r'^[\w.+-]+@([\w-]+\.)+[\w-]{2,}$');

String _fmtDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

InputDecoration _dec(String label, IconData icon, {String? hint, Widget? suffix, String? helper}) => InputDecoration(
      labelText: label,
      hintText: hint,
      helperText: helper,
      helperMaxLines: 2,
      prefixIcon: Icon(icon, size: 20, color: AppColors.neutral5),
      suffixIcon: suffix,
      filled: true,
      fillColor: AppColors.surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.neutral7),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.error, width: 1.6),
      ),
    );

/// Marco del modal: encabezado con el degradado de la marca, cuerpo con
/// scroll y pie con las acciones.
class BrandDialog extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget body;
  final List<Widget> actions;
  final bool busy;

  const BrandDialog({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.body,
    required this.actions,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final narrow = size.width < 600;
    return Dialog(
      insetPadding: EdgeInsets.symmetric(horizontal: narrow ? 12 : 32, vertical: 24),
      backgroundColor: AppColors.background,
      surfaceTintColor: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 580, maxHeight: size.height * 0.92),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 18, 8, 18),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.headerGradientTop, AppColors.headerGradientBottom],
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                    ),
                    child: Icon(icon, color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
                        const SizedBox(height: 3),
                        Text(subtitle,
                            style: TextStyle(fontSize: 12.5, height: 1.35, color: Colors.white.withValues(alpha: 0.85))),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    // Sin valor: el marco lo usan diálogos que devuelven tipos distintos
                    // (bool al registrar/invitar, el archivo en la hoja de vida).
                    onPressed: busy ? null : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
            if (busy) const LinearProgressIndicator(minHeight: 2, color: AppColors.secondary),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
                child: body,
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.neutral8)),
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.end, children: actions),
            ),
          ],
        ),
      ),
    );
  }
}

/// Franja del equipo al que se suma el deportista.
class _TeamBanner extends StatelessWidget {
  final String? teamName;
  const _TeamBanner({required this.teamName});

  @override
  Widget build(BuildContext context) {
    final has = (teamName ?? '').trim().isNotEmpty;
    final color = has ? AppColors.primary : AppColors.warning;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: has ? AppColors.primary10 : AppColors.warningBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(children: [
        Icon(has ? Icons.shield_outlined : Icons.warning_amber_rounded, size: 20, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Text.rich(
            has
                ? TextSpan(children: [
                    const TextSpan(text: 'Equipo: '),
                    TextSpan(text: teamName!.trim(), style: const TextStyle(fontWeight: FontWeight.w800)),
                  ])
                : const TextSpan(text: 'No hay un equipo seleccionado. Elige uno antes de continuar.'),
            style: TextStyle(fontSize: 13, color: has ? AppColors.headerGradientTop : AppColors.warning),
          ),
        ),
      ]),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  const _ErrorBanner(this.message);

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: AppColors.errorBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.25)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.error_outline_rounded, size: 20, color: AppColors.error),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: const TextStyle(fontSize: 13, color: AppColors.error))),
        ]),
      );
}

Widget _section(String title, IconData icon, String? subtitle, Widget child) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MacroSectionTitle(title: title, icon: icon, subtitle: subtitle),
          MacroCard(child: child),
        ],
      ),
    );

/// Dos campos en fila en pantallas anchas; uno debajo del otro en móvil.
Widget _pair(BuildContext context, Widget a, Widget b) => LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 420) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: 12), b]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: a),
        const SizedBox(width: 12),
        Expanded(child: b),
      ]);
    });

ButtonStyle get _primaryStyle => FilledButton.styleFrom(
      backgroundColor: AppColors.actionPrimaryDefault,
      foregroundColor: AppColors.actionPrimaryInverted,
      disabledBackgroundColor: AppColors.actionPrimaryDisabled,
      minimumSize: const Size(0, 46),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
    );

ButtonStyle get _secondaryStyle => TextButton.styleFrom(
      foregroundColor: AppColors.neutral3,
      minimumSize: const Size(0, 46),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );

Widget _spinner() => const SizedBox(
      width: 18,
      height: 18,
      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
    );

// ════════════════════════════════════════════════════════════════════
// Registrar deportista
// ════════════════════════════════════════════════════════════════════

class _AddAthleteDialog extends StatefulWidget {
  final String? teamId;
  final String? teamName;
  final String? coachId;
  const _AddAthleteDialog({required this.teamId, required this.teamName, required this.coachId});

  @override
  State<_AddAthleteDialog> createState() => _AddAthleteDialogState();
}

class _AddAthleteDialogState extends State<_AddAthleteDialog> {
  final _formKey = GlobalKey<FormState>();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _dni = TextEditingController();
  final _address = TextEditingController();

  DateTime? _seniority;
  bool _active = true;
  bool _showPassword = false;
  bool _saving = false;
  bool _done = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_firstName, _lastName, _email, _password, _dni, _address]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Contraseña fácil de dictar: sin caracteres que se confundan (0/O, 1/l).
  void _generatePassword() {
    const chars = 'abcdefghjkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    final p = List.generate(10, (_) => chars[r.nextInt(chars.length)]).join();
    setState(() {
      _password.text = p;
      _showPassword = true;
    });
  }

  Future<void> _pickSeniority() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _seniority ?? DateTime(now.year - 1, now.month),
      firstDate: DateTime(1970),
      lastDate: now,
      helpText: 'Inicio en la boccia',
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(colorScheme: Theme.of(ctx).colorScheme.copyWith(primary: AppColors.primary)),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _seniority = picked);
  }

  Future<void> _submit() async {
    if (_saving) return;
    if (widget.teamId == null || (widget.coachId ?? '').isEmpty) {
      setState(() => _error = 'Selecciona un equipo antes de registrar al deportista.');
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    Map<String, dynamic>? result;
    try {
      result = await AthleteService().addAthlete(
        firstName: _firstName.text.trim(),
        lastName: _lastName.text.trim(),
        email: _email.text.trim(),
        password: _password.text,
        dni: _dni.text.trim().isEmpty ? null : _dni.text.trim(),
        address: _address.text.trim().isEmpty ? null : _address.text.trim(),
        seniority: _seniority,
        status: _active,
        coachId: widget.coachId!,
        teamId: widget.teamId,
      );
    } catch (_) {
      result = null;
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (result != null) {
        _done = true;
      } else {
        _error = 'No se pudo registrar al deportista. Revisa que el correo no esté en uso e intenta de nuevo.';
      }
    });
  }

  Future<void> _copyAccess() async {
    await Clipboard.setData(ClipboardData(
      text: 'Boccia Coaching\nUsuario: ${_email.text.trim()}\nContraseña: ${_password.text}',
    ));
    if (mounted) showMacroSnack(context, 'Datos de acceso copiados', success: true);
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return _successView();
    return PopScope(
      canPop: !_saving,
      child: BrandDialog(
        icon: Icons.person_add_alt_1_rounded,
        title: 'Registrar deportista',
        subtitle: 'Crea su cuenta y súmalo a tu equipo en un solo paso.',
        busy: _saving,
        body: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _TeamBanner(teamName: widget.teamName),
              const SizedBox(height: 16),
              if (_error != null) _ErrorBanner(_error!),
              _section(
                'Datos personales',
                Icons.badge_outlined,
                null,
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _pair(
                    context,
                    TextFormField(
                      controller: _firstName,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      decoration: _dec('Nombres *', Icons.person_outline),
                      validator: (v) => (v ?? '').trim().isEmpty ? 'Escribe el nombre' : null,
                    ),
                    TextFormField(
                      controller: _lastName,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      decoration: _dec('Apellidos *', Icons.person_outline),
                      validator: (v) => (v ?? '').trim().isEmpty ? 'Escribe el apellido' : null,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _pair(
                    context,
                    TextFormField(
                      controller: _dni,
                      textInputAction: TextInputAction.next,
                      decoration: _dec('Documento', Icons.credit_card_outlined),
                    ),
                    TextFormField(
                      controller: _address,
                      textInputAction: TextInputAction.next,
                      decoration: _dec('Dirección', Icons.home_outlined),
                    ),
                  ),
                ]),
              ),
              _section(
                'Acceso a la app',
                Icons.lock_person_outlined,
                'Con estos datos el deportista inicia sesión.',
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    textInputAction: TextInputAction.next,
                    decoration: _dec('Correo electrónico *', Icons.alternate_email_rounded),
                    validator: (v) {
                      final s = (v ?? '').trim();
                      if (s.isEmpty) return 'Escribe el correo';
                      if (!_emailRe.hasMatch(s)) return 'Correo no válido';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _password,
                    obscureText: !_showPassword,
                    decoration: _dec(
                      'Contraseña *',
                      Icons.key_outlined,
                      helper: 'Mínimo 6 caracteres. Podrá cambiarla desde su perfil.',
                      suffix: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          tooltip: 'Generar contraseña',
                          icon: const Icon(Icons.auto_awesome_outlined, size: 20, color: AppColors.primary),
                          onPressed: _generatePassword,
                        ),
                        IconButton(
                          tooltip: _showPassword ? 'Ocultar' : 'Mostrar',
                          icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                              size: 20, color: AppColors.neutral5),
                          onPressed: () => setState(() => _showPassword = !_showPassword),
                        ),
                      ]),
                    ),
                    validator: (v) {
                      if ((v ?? '').isEmpty) return 'Escribe o genera una contraseña';
                      if (v!.length < 6) return 'Mínimo 6 caracteres';
                      return null;
                    },
                  ),
                ]),
              ),
              _section(
                'Trayectoria',
                Icons.sports_handball_outlined,
                null,
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _OptionTile(
                    icon: Icons.event_outlined,
                    title: 'Inicio en la boccia',
                    subtitle: _seniority == null ? 'Sin fecha' : _fmtDate(_seniority!),
                    onTap: _pickSeniority,
                    trailing: _seniority == null
                        ? const Icon(Icons.chevron_right_rounded, color: AppColors.neutral5)
                        : IconButton(
                            tooltip: 'Quitar fecha',
                            icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.neutral5),
                            onPressed: () => setState(() => _seniority = null),
                          ),
                  ),
                  const SizedBox(height: 10),
                  _OptionTile(
                    icon: _active ? Icons.check_circle_outline_rounded : Icons.pause_circle_outline_rounded,
                    iconColor: _active ? AppColors.success : AppColors.neutral5,
                    title: 'Deportista activo',
                    subtitle: _active ? 'Aparece en entrenamientos y evaluaciones' : 'Queda registrado pero inactivo',
                    onTap: () => setState(() => _active = !_active),
                    trailing: Switch(
                      value: _active,
                      activeThumbColor: AppColors.primary,
                      onChanged: (v) => setState(() => _active = v),
                    ),
                  ),
                ]),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            style: _secondaryStyle,
            onPressed: _saving ? null : () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            style: _primaryStyle,
            onPressed: _saving ? null : _submit,
            icon: _saving ? _spinner() : const Icon(Icons.check_rounded, size: 20),
            label: Text(_saving ? 'Registrando…' : 'Registrar'),
          ),
        ],
      ),
    );
  }

  Widget _successView() {
    final name = '${_firstName.text.trim()} ${_lastName.text.trim()}'.trim();
    return BrandDialog(
      icon: Icons.verified_rounded,
      title: 'Deportista registrado',
      subtitle: (widget.teamName ?? '').trim().isEmpty
          ? 'Ya forma parte de tu equipo.'
          : 'Ya forma parte de ${widget.teamName!.trim()}.',
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(color: AppColors.successBg, shape: BoxShape.circle),
            child: const Icon(Icons.check_rounded, color: AppColors.success, size: 36),
          ),
        ),
        const SizedBox(height: 12),
        Text(name,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
        const SizedBox(height: 16),
        MacroCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Datos de acceso',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.headerGradientTop)),
            const SizedBox(height: 10),
            _AccessRow(icon: Icons.alternate_email_rounded, label: 'Usuario', value: _email.text.trim()),
            const SizedBox(height: 8),
            _AccessRow(icon: Icons.key_outlined, label: 'Contraseña', value: _password.text),
            const SizedBox(height: 12),
            const Text(
              'Compártelos con el deportista para que inicie sesión. Podrá cambiar la contraseña desde su perfil.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ]),
        ),
        const SizedBox(height: 8),
      ]),
      actions: [
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primary,
            side: const BorderSide(color: AppColors.primary40),
            minimumSize: const Size(0, 46),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onPressed: _copyAccess,
          icon: const Icon(Icons.copy_rounded, size: 18),
          label: const Text('Copiar acceso'),
        ),
        const SizedBox(width: 8),
        FilledButton(
          style: _primaryStyle,
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Listo'),
        ),
      ],
    );
  }
}

class _OptionTile extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget trailing;

  const _OptionTile({
    required this.icon,
    this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.trailing,
  });

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
            constraints: const BoxConstraints(minHeight: 56),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.neutral8),
            ),
            child: Row(children: [
              Icon(icon, size: 22, color: iconColor ?? AppColors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                  Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ]),
              ),
              trailing,
            ]),
          ),
        ),
      );
}

class _AccessRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _AccessRow({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(10)),
        child: Row(children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 10),
          SizedBox(
            width: 84,
            child: Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
          ),
          Expanded(
            child: SelectableText(value,
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          ),
        ]),
      );
}

// ════════════════════════════════════════════════════════════════════
// Invitar deportista
// ════════════════════════════════════════════════════════════════════

class _InviteAthleteDialog extends StatefulWidget {
  final String? teamId;
  final String? teamName;
  final String? coachId;
  const _InviteAthleteDialog({required this.teamId, required this.teamName, required this.coachId});

  @override
  State<_InviteAthleteDialog> createState() => _InviteAthleteDialogState();
}

class _InviteAthleteDialogState extends State<_InviteAthleteDialog> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _name = TextEditingController();
  final _message = TextEditingController();
  bool _sending = false;
  String? _error;

  // Invitaciones del equipo que siguen sin responder.
  List<PendingTeamInvitation>? _pending;
  String? _pendingError;
  final Set<String> _busyIds = {};

  @override
  void initState() {
    super.initState();
    _loadPending();
  }

  @override
  void dispose() {
    _email.dispose();
    _name.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _loadPending() async {
    final teamId = widget.teamId;
    if (teamId == null) return;
    final r = await TeamInvitationService.instance.pending(teamId);
    if (!mounted) return;
    setState(() {
      _pending = r.data ?? _pending ?? const [];
      _pendingError = r.ok ? null : r.error;
    });
  }

  Future<void> _submit() async {
    if (_sending) return;
    if (widget.teamId == null) {
      setState(() => _error = 'Selecciona un equipo antes de enviar la invitación.');
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    final r = await TeamInvitationService.instance.invite(
      teamId: widget.teamId!,
      email: _email.text,
      name: _name.text,
      message: _message.text,
    );
    if (!mounted) return;
    if (r.ok && r.data != null) {
      final d = r.data!;
      final fallback = d.hasAccount
          ? 'Invitación enviada. ${d.athleteName ?? d.email} la verá en sus notificaciones.'
          : 'Le enviamos un correo a ${d.email} para que cree su cuenta. Al hacerlo verá la invitación.';
      Navigator.of(context).pop(r.message ?? fallback);
      return;
    }
    setState(() {
      _sending = false;
      _error = r.error ?? 'No se pudo enviar la invitación.';
    });
  }

  Future<void> _resend(PendingTeamInvitation p) async {
    setState(() => _busyIds.add(p.invitationId));
    final r = await TeamInvitationService.instance.resend(widget.teamId!, p.invitationId);
    if (!mounted) return;
    setState(() => _busyIds.remove(p.invitationId));
    showMacroSnack(context, r.ok ? (r.message ?? 'Invitación reenviada.') : r.error!, success: r.ok, error: !r.ok);
    if (r.ok) _loadPending();
  }

  Future<void> _cancel(PendingTeamInvitation p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Cancelar invitación'),
        content: Text(p.hasAccount
            ? '${p.displayName} ya no verá la invitación en sus notificaciones.'
            : 'El enlace del correo enviado a ${p.email} dejará de funcionar.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Volver')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(c).pop(true),
            child: const Text('Cancelar invitación'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busyIds.add(p.invitationId));
    final r = await TeamInvitationService.instance.cancel(widget.teamId!, p.invitationId);
    if (!mounted) return;
    setState(() {
      _busyIds.remove(p.invitationId);
      if (r.ok) _pending = _pending?.where((x) => x.invitationId != p.invitationId).toList();
    });
    showMacroSnack(context, r.ok ? (r.message ?? 'Invitación cancelada.') : r.error!, success: r.ok, error: !r.ok);
  }

  @override
  Widget build(BuildContext context) {
    final pending = _pending ?? const <PendingTeamInvitation>[];
    return PopScope(
      canPop: !_sending,
      child: BrandDialog(
        icon: Icons.mark_email_unread_outlined,
        title: 'Invitar deportista',
        subtitle: 'Tenga o no cuenta en Boccia Coaching, le llegará la invitación a tu equipo.',
        busy: _sending,
        body: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _TeamBanner(teamName: widget.teamName),
              const SizedBox(height: 16),
              if (_error != null) _ErrorBanner(_error!),
              _section(
                'Invitación',
                Icons.send_outlined,
                null,
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _pair(
                    context,
                    TextFormField(
                      controller: _email,
                      autofocus: true,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      textInputAction: TextInputAction.next,
                      decoration: _dec('Correo del deportista *', Icons.alternate_email_rounded,
                          hint: 'nombre@correo.com'),
                      validator: (v) {
                        final s = (v ?? '').trim();
                        if (s.isEmpty) return 'Escribe el correo';
                        if (!_emailRe.hasMatch(s)) return 'Correo no válido';
                        return null;
                      },
                    ),
                    TextFormField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      maxLength: 100,
                      decoration: _dec('Nombre (opcional)', Icons.person_outline_rounded,
                          helper: 'Para saludarlo en el correo si aún no tiene cuenta.'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _message,
                    minLines: 3,
                    maxLines: 5,
                    maxLength: 300,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: _dec('Mensaje (opcional)', Icons.chat_bubble_outline_rounded,
                        hint: '¡Hola! Te invito a entrenar con nosotros.'),
                  ),
                ]),
              ),
              const _HowItWorks(),
              if (widget.teamId != null && (pending.isNotEmpty || _pendingError != null)) ...[
                const SizedBox(height: 16),
                _section(
                  'Invitaciones pendientes',
                  Icons.schedule_send_outlined,
                  pending.isEmpty ? null : '${pending.length} sin responder',
                  _pendingError != null && pending.isEmpty
                      ? Text(_pendingError!, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary))
                      : Column(children: [
                          for (var i = 0; i < pending.length; i++) ...[
                            if (i > 0) const Divider(height: 16),
                            _PendingRow(
                              item: pending[i],
                              busy: _busyIds.contains(pending[i].invitationId),
                              onResend: () => _resend(pending[i]),
                              onCancel: () => _cancel(pending[i]),
                            ),
                          ],
                        ]),
                ),
              ],
              const SizedBox(height: 8),
            ],
          ),
        ),
        actions: [
          TextButton(
            style: _secondaryStyle,
            onPressed: _sending ? null : () => Navigator.of(context).pop(),
            child: const Text('Cerrar'),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            style: _primaryStyle,
            onPressed: _sending ? null : _submit,
            icon: _sending ? _spinner() : const Icon(Icons.send_rounded, size: 18),
            label: Text(_sending ? 'Enviando…' : 'Enviar invitación'),
          ),
        ],
      ),
    );
  }
}

/// Una invitación pendiente: con cuenta (en sus notificaciones) o sin cuenta (correo enviado).
class _PendingRow extends StatelessWidget {
  final PendingTeamInvitation item;
  final bool busy;
  final VoidCallback onResend;
  final VoidCallback onCancel;
  const _PendingRow({required this.item, required this.busy, required this.onResend, required this.onCancel});

  @override
  Widget build(BuildContext context) {
    final p = item;
    final (IconData icon, Color color, String status) = p.hasAccount
        ? (Icons.notifications_active_outlined, AppColors.primary, 'Tiene cuenta · en sus notificaciones')
        : p.expired
            ? (Icons.timer_off_outlined, AppColors.error, 'Sin cuenta · la invitación venció')
            : (Icons.mark_email_unread_outlined, AppColors.warning, 'Sin cuenta · esperando que la cree');
    return Row(children: [
      Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
        child: Icon(icon, size: 18, color: color),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          if (p.displayName != p.email)
            Text(p.email,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          const SizedBox(height: 2),
          Text('$status · ${_fmtDate(p.sentAt)}${p.sentCount > 1 ? ' · ${p.sentCount} envíos' : ''}',
              style: TextStyle(fontSize: 11.5, color: color, fontWeight: FontWeight.w600)),
        ]),
      ),
      if (busy)
        const Padding(
          padding: EdgeInsets.all(12),
          child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
        )
      else ...[
        IconButton(
          tooltip: p.hasAccount ? 'Recordar invitación' : 'Reenviar correo',
          onPressed: onResend,
          icon: const Icon(Icons.refresh_rounded, size: 20, color: AppColors.primary),
        ),
        IconButton(
          tooltip: 'Cancelar invitación',
          onPressed: onCancel,
          icon: const Icon(Icons.close_rounded, size: 20, color: AppColors.neutral5),
        ),
      ],
    ]);
  }
}

/// Pasos de la invitación: qué pasa después de enviarla.
class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    const steps = [
      (Icons.notifications_active_outlined, 'Si ya tiene cuenta, recibe la invitación en la app'),
      (Icons.person_add_alt_1_outlined, 'Si no tiene, le llega un correo para crearla con ese mismo correo'),
      (Icons.how_to_reg_outlined, 'La acepta desde sus notificaciones'),
      (Icons.groups_2_outlined, 'Aparece en tus deportistas'),
    ];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.secondary10,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.secondary40),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('¿Cómo funciona?',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.headerGradientTop)),
        const SizedBox(height: 10),
        for (var i = 0; i < steps.length; i++) ...[
          Row(children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
              child: Text('${i + 1}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white)),
            ),
            const SizedBox(width: 10),
            Icon(steps[i].$1, size: 18, color: AppColors.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(steps[i].$2, style: const TextStyle(fontSize: 13, color: AppColors.textPrimary))),
          ]),
          if (i < steps.length - 1) const SizedBox(height: 8),
        ],
      ]),
    );
  }
}
