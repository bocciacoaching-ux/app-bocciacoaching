import 'package:get/get.dart';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/services.dart';

import '../../../core/services/athlete_service.dart';
import '../../../core/services/team_invitation_service.dart';
import '../../../core/theme/app_colors.dart';
import 'macrocycle_style.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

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

/// Invita por correo a otro entrenador a ser entrenador del equipo (solo el
/// responsable). Tenga o no cuenta, la invitación le llega igual que a un deportista.
Future<String?> showInviteCoachDialog(
  BuildContext context, {
  required String teamId,
  required String? teamName,
}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _InviteAthleteDialog(teamId: teamId, teamName: teamName, coachId: null, asCoach: true),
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
      prefixIcon: Icon(icon, size: 20, color: AppColors.iconMuted),
      suffixIcon: suffix,
      filled: true,
      fillColor: AppColors.surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: AppColors.primary, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: AppColors.error, width: 1.6),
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
      insetPadding: EdgeInsets.symmetric(horizontal: narrow ? AppSpace.s12 : AppSpace.s32, vertical: AppSpace.s24),
      backgroundColor: AppColors.background,
      surfaceTintColor: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 580, maxHeight: size.height * 0.92),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s16, AppSpace.s8, AppSpace.s16),
              decoration: BoxDecoration(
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
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                    ),
                    child: Icon(icon, color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: AppSpace.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w800, color: Colors.white)),
                        const SizedBox(height: AppSpace.s2),
                        Text(subtitle,
                            style: TextStyle(fontSize: AppType.label, height: 1.35, color: AppColors.onColorMuted)),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'comun.cerrar'.tr,
                    // Sin valor: el marco lo usan diálogos que devuelven tipos distintos
                    // (bool al registrar/invitar, el archivo en la hoja de vida).
                    onPressed: busy ? null : () => Navigator.of(context).pop(),
                    icon: const Icon(Symbols.close_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
            if (busy) LinearProgressIndicator(minHeight: 2, color: AppColors.secondary),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s8),
                child: body,
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.border)),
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
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
      decoration: BoxDecoration(
        color: has ? AppColors.primary10 : AppColors.warningBg,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(children: [
        Icon(has ? Symbols.shield_rounded : Symbols.warning_amber_rounded, size: 20, color: color),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: Text.rich(
            has
                ? TextSpan(children: [
                    TextSpan(text: 'athleteAddDialogs.equipo'.tr),
                    TextSpan(text: teamName!.trim(), style: const TextStyle(fontWeight: FontWeight.w800)),
                  ])
                : TextSpan(text: 'athleteAddDialogs.noHayEquipoSeleccionado'.tr),
            style: TextStyle(fontSize: AppType.bodySm, color: has ? AppColors.primaryStrong : AppColors.warning),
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
        margin: const EdgeInsets.only(bottom: AppSpace.s12),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.errorBg,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.25)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Symbols.error_rounded, size: 20, color: AppColors.error),
          const SizedBox(width: AppSpace.s8),
          Expanded(child: Text(message, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.error))),
        ]),
      );
}

Widget _section(String title, IconData icon, String? subtitle, Widget child) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s16),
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
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: AppSpace.s12), b]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: a),
        const SizedBox(width: AppSpace.s12),
        Expanded(child: b),
      ]);
    });

ButtonStyle get _secondaryStyle => TextButton.styleFrom(
      foregroundColor: AppColors.textSecondary,
      minimumSize: const Size(0, 46),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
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
      helpText: 'editProfile.inicioBoccia'.tr,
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
      setState(() => _error = 'athleteAddDialogs.seleccionaEquipoAntesRegistrar'.tr);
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
        _error = 'athleteAddDialogs.noPudoRegistrarDeportista'.tr;
      }
    });
  }

  Future<void> _copyAccess() async {
    await Clipboard.setData(ClipboardData(
      text: 'athleteAddDialogs.bocciaCoachingNusuarioNcontrasen'.trParams({'a': '${_email.text.trim()}', 'b': '${_password.text}'}),
    ));
    if (mounted) showMacroSnack(context, 'athleteAddDialogs.datosAccesoCopiados'.tr, success: true);
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return _successView();
    return PopScope(
      canPop: !_saving,
      child: BrandDialog(
        icon: Symbols.person_add_rounded,
        title: 'athleteAddDialogs.registrarDeportista'.tr,
        subtitle: 'athleteAddDialogs.creaSuCuentaSumalo'.tr,
        busy: _saving,
        body: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _TeamBanner(teamName: widget.teamName),
              const SizedBox(height: AppSpace.s16),
              if (_error != null) _ErrorBanner(_error!),
              _section(
                'editProfile.datosPersonales'.tr,
                Symbols.badge_rounded,
                null,
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _pair(
                    context,
                    TextFormField(
                      controller: _firstName,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      decoration: _dec('aad.nombres'.tr, Symbols.person_outline_rounded),
                      validator: (v) => (v ?? '').trim().isEmpty ? 'athleteAddDialogs.escribeNombre'.tr : null,
                    ),
                    TextFormField(
                      controller: _lastName,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      decoration: _dec('aad.apellidos'.tr, Symbols.person_outline_rounded),
                      validator: (v) => (v ?? '').trim().isEmpty ? 'athleteAddDialogs.escribeApellido'.tr : null,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s12),
                  _pair(
                    context,
                    TextFormField(
                      controller: _dni,
                      textInputAction: TextInputAction.next,
                      decoration: _dec('aad.documento'.tr, Symbols.credit_card_rounded),
                    ),
                    TextFormField(
                      controller: _address,
                      textInputAction: TextInputAction.next,
                      decoration: _dec('tablero.direccion'.tr, Symbols.home_rounded),
                    ),
                  ),
                ]),
              ),
              _section(
                'athleteAddDialogs.accesoApp'.tr,
                Symbols.lock_person_rounded,
                'athleteAddDialogs.conEstosDatosDeportista'.tr,
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    textInputAction: TextInputAction.next,
                    decoration: _dec('athleteAddDialogs.correoElectronico'.tr, Symbols.alternate_email_rounded),
                    validator: (v) {
                      final s = (v ?? '').trim();
                      if (s.isEmpty) return 'athleteAddDialogs.escribeCorreo'.tr;
                      if (!_emailRe.hasMatch(s)) return 'editProfile.correoNoValido'.tr;
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpace.s12),
                  TextFormField(
                    controller: _password,
                    obscureText: !_showPassword,
                    decoration: _dec(
                      'athleteAddDialogs.contrasena'.tr,
                      Symbols.key_rounded,
                      helper: 'athleteAddDialogs.minimo6CaracteresPodra'.tr,
                      suffix: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          tooltip: 'athleteAddDialogs.generarContrasena'.tr,
                          icon: Icon(Symbols.auto_awesome_rounded, size: 20, color: AppColors.primary),
                          onPressed: _generatePassword,
                        ),
                        IconButton(
                          tooltip: _showPassword ? 'athleteAddDialogs.ocultar'.tr : 'athleteAddDialogs.mostrar'.tr,
                          icon: Icon(_showPassword ? Symbols.visibility_off_rounded : Symbols.visibility_rounded,
                              size: 20, color: AppColors.iconMuted),
                          onPressed: () => setState(() => _showPassword = !_showPassword),
                        ),
                      ]),
                    ),
                    validator: (v) {
                      if ((v ?? '').isEmpty) return 'athleteAddDialogs.escribeGeneraContrasena'.tr;
                      if (v!.length < 6) return 'athleteAddDialogs.minimo6Caracteres'.tr;
                      return null;
                    },
                  ),
                ]),
              ),
              _section(
                'dx.trayectoria'.tr,
                Symbols.sports_handball_rounded,
                null,
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _OptionTile(
                    icon: Symbols.event_rounded,
                    title: 'editProfile.inicioBoccia'.tr,
                    subtitle: _seniority == null ? 'pf.sinFecha'.tr : _fmtDate(_seniority!),
                    onTap: _pickSeniority,
                    trailing: _seniority == null
                        ? Icon(Symbols.chevron_right_rounded, color: AppColors.iconMuted)
                        : IconButton(
                            tooltip: 'pf.quitarFecha'.tr,
                            icon: Icon(Symbols.close_rounded, size: 18, color: AppColors.iconMuted),
                            onPressed: () => setState(() => _seniority = null),
                          ),
                  ),
                  const SizedBox(height: AppSpace.s8),
                  _OptionTile(
                    icon: _active ? Symbols.check_circle_rounded : Symbols.pause_circle_rounded,
                    iconColor: _active ? AppColors.success : AppColors.iconMuted,
                    title: 'athleteAddDialogs.deportistaActivo'.tr,
                    subtitle: _active ? 'athleteAddDialogs.apareceEntrenamientosEvaluacione'.tr : 'athleteAddDialogs.quedaRegistradoPeroInactivo'.tr,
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
            child: Text('comun.cancelar'.tr),
          ),
          const SizedBox(width: AppSpace.s8),
          AppButton.primary(
            onPressed: _saving ? null : _submit,
            icon: _saving ? _spinner() : const Icon(Symbols.check_rounded, size: 20),
            child: Text(_saving ? 'athleteAddDialogs.registrando'.tr : 'athleteAddDialogs.registrar'.tr),
          ),
        ],
      ),
    );
  }

  Widget _successView() {
    final name = '${_firstName.text.trim()} ${_lastName.text.trim()}'.trim();
    return BrandDialog(
      icon: Symbols.verified_rounded,
      title: 'athleteAddDialogs.deportistaRegistrado'.tr,
      subtitle: (widget.teamName ?? '').trim().isEmpty
          ? 'athleteAddDialogs.yaFormaParteTu'.tr
          : 'athleteAddDialogs.yaFormaParte'.trParams({'a': '${widget.teamName!.trim()}'}),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: AppColors.successBg, shape: BoxShape.circle),
            child: Icon(Symbols.check_rounded, color: AppColors.success, size: 36),
          ),
        ),
        const SizedBox(height: AppSpace.s12),
        Text(name,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
        const SizedBox(height: AppSpace.s16),
        MacroCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('athleteAddDialogs.datosAcceso'.tr,
                style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w800, color: AppColors.primaryStrong)),
            const SizedBox(height: AppSpace.s8),
            _AccessRow(icon: Symbols.alternate_email_rounded, label: 'nav.usuario'.tr, value: _email.text.trim()),
            const SizedBox(height: AppSpace.s8),
            _AccessRow(icon: Symbols.key_rounded, label: 'register.contrasena'.tr, value: _password.text),
            const SizedBox(height: AppSpace.s12),
            Text(
              'athleteAddDialogs.compartelosConDeportistaPara'.tr,
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
            ),
          ]),
        ),
        const SizedBox(height: AppSpace.s8),
      ]),
      actions: [
        AppButton.secondary(onPressed: _copyAccess, icon: const Icon(Symbols.content_copy_rounded, size: 18), child: Text('athleteAddDialogs.copiarAcceso'.tr)),
        const SizedBox(width: AppSpace.s8),
        AppButton.primary(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text('athleteAddDialogs.listo'.tr),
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
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s6, AppSpace.s8),
            constraints: const BoxConstraints(minHeight: 56),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(children: [
              Icon(icon, size: 22, color: iconColor ?? AppColors.primary),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title,
                      style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                  Text(subtitle, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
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
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
        decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Row(children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: AppSpace.s8),
          SizedBox(
            width: 84,
            child: Text(label, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ),
          Expanded(
            child: SelectableText(value,
                style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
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

  /// true = invitar a un entrenador del equipo en vez de un deportista.
  final bool asCoach;
  const _InviteAthleteDialog({required this.teamId, required this.teamName, required this.coachId, this.asCoach = false});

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
      // Cada formulario muestra las invitaciones de su rol.
      _pending = r.data?.where((p) => p.asCoach == widget.asCoach).toList() ?? _pending ?? const [];
      _pendingError = r.ok ? null : r.error;
    });
  }

  Future<void> _submit() async {
    if (_sending) return;
    if (widget.teamId == null) {
      setState(() => _error = 'athleteAddDialogs.seleccionaEquipoAntesEnviar'.tr);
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
      asCoach: widget.asCoach,
    );
    if (!mounted) return;
    if (r.ok && r.data != null) {
      final d = r.data!;
      final fallback = d.hasAccount
          ? 'athleteAddDialogs.invitacionEnviadaVeraSus'.trParams({'a': '${d.athleteName ?? d.email}'})
          : 'athleteAddDialogs.leEnviamosCorreoPara'.trParams({'a': '${d.email}'});
      Navigator.of(context).pop(r.message ?? fallback);
      return;
    }
    setState(() {
      _sending = false;
      _error = r.error ?? 'athleteAddDialogs.noPudoEnviarInvitacion'.tr;
    });
  }

  Future<void> _resend(PendingTeamInvitation p) async {
    setState(() => _busyIds.add(p.invitationId));
    final r = await TeamInvitationService.instance.resend(widget.teamId!, p.invitationId);
    if (!mounted) return;
    setState(() => _busyIds.remove(p.invitationId));
    showMacroSnack(context, r.ok ? (r.message ?? 'mi.invitacionReenviada'.tr) : r.error!, success: r.ok, error: !r.ok);
    if (r.ok) _loadPending();
  }

  Future<void> _cancel(PendingTeamInvitation p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('mi.cancelarInvitacion'.tr),
        content: Text(p.hasAccount
            ? 'athleteAddDialogs.yaNoVeraInvitacion'.trParams({'a': '${p.displayName}'})
            : 'athleteAddDialogs.enlaceCorreoEnviadoDejara'.trParams({'a': '${p.email}'})),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text('bn.volver'.tr)),
          AppButton.danger(onPressed: () => Navigator.of(c).pop(true), child: Text('mi.cancelarInvitacion'.tr)),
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
    showMacroSnack(context, r.ok ? (r.message ?? 'athleteAddDialogs.invitacionCancelada'.tr) : r.error!, success: r.ok, error: !r.ok);
  }

  @override
  Widget build(BuildContext context) {
    final pending = _pending ?? const <PendingTeamInvitation>[];
    return PopScope(
      canPop: !_sending,
      child: BrandDialog(
        icon: widget.asCoach ? Symbols.sports_rounded : Symbols.mark_email_unread_rounded,
        title: widget.asCoach ? 'athleteAddDialogs.invitarEntrenador'.tr : 'athleteAddDialogs.invitarDeportista'.tr,
        subtitle: widget.asCoach
            ? 'aad.invitacionEntrenador'.trParams({'a': widget.teamName ?? 'aad.tuEquipo'.tr})
            : 'athleteAddDialogs.tengaNoCuentaBoccia'.tr,
        busy: _sending,
        body: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _TeamBanner(teamName: widget.teamName),
              const SizedBox(height: AppSpace.s16),
              if (_error != null) _ErrorBanner(_error!),
              _section(
                'athleteAddDialogs.invitacion'.tr,
                Symbols.send_rounded,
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
                      decoration: _dec(widget.asCoach ? 'athleteAddDialogs.correoEntrenador'.tr : 'athleteAddDialogs.correoDeportista'.tr,
                          Symbols.alternate_email_rounded,
                          hint: 'aad.correoHint'.tr),
                      validator: (v) {
                        final s = (v ?? '').trim();
                        if (s.isEmpty) return 'athleteAddDialogs.escribeCorreo'.tr;
                        if (!_emailRe.hasMatch(s)) return 'editProfile.correoNoValido'.tr;
                        return null;
                      },
                    ),
                    TextFormField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      maxLength: 100,
                      decoration: _dec('aad.nombreOpc'.tr, Symbols.person_outline_rounded,
                          helper: 'athleteAddDialogs.paraSaludarloCorreoSi'.tr),
                    ),
                  ),
                  const SizedBox(height: AppSpace.s12),
                  TextFormField(
                    controller: _message,
                    minLines: 3,
                    maxLines: 5,
                    maxLength: 300,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: _dec('dataShare.mensajeOpcional'.tr, Symbols.chat_bubble_outline_rounded,
                        hint: widget.asCoach
                            ? 'athleteAddDialogs.holaTeInvitoEntrenar'.tr
                            : 'athleteAddDialogs.holaTeInvitoEntrenar2'.tr),
                  ),
                ]),
              ),
              if (widget.asCoach) ...[const _CoachPermissions(), const SizedBox(height: AppSpace.s12)],
              _HowItWorks(asCoach: widget.asCoach),
              if (widget.teamId != null && (pending.isNotEmpty || _pendingError != null)) ...[
                const SizedBox(height: AppSpace.s16),
                _section(
                  'aad.invPendientes'.tr,
                  Symbols.schedule_send_rounded,
                  pending.isEmpty ? null : 'athleteAddDialogs.sinResponder'.trParams({'a': '${pending.length}'}),
                  _pendingError != null && pending.isEmpty
                      ? Text(_pendingError!, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary))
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
              const SizedBox(height: AppSpace.s8),
            ],
          ),
        ),
        actions: [
          TextButton(
            style: _secondaryStyle,
            onPressed: _sending ? null : () => Navigator.of(context).pop(),
            child: Text('comun.cerrar'.tr),
          ),
          const SizedBox(width: AppSpace.s8),
          AppButton.primary(
            onPressed: _sending ? null : _submit,
            icon: _sending ? _spinner() : const Icon(Symbols.send_rounded, size: 18),
            child: Text(_sending ? 'createTicket.enviando'.tr : 'mi.enviarInvitacion'.tr),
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
        ? (Symbols.notifications_active_rounded, AppColors.primary, 'athleteAddDialogs.tieneCuentaSusNotificaciones'.tr)
        : p.expired
            ? (Symbols.timer_off_rounded, AppColors.error, 'athleteAddDialogs.sinCuentaInvitacionVencio'.tr)
            : (Symbols.mark_email_unread_rounded, AppColors.warning, 'athleteAddDialogs.sinCuentaEsperandoCree'.tr);
    return Row(children: [
      Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
        child: Icon(icon, size: 18, color: color),
      ),
      const SizedBox(width: AppSpace.s12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          if (p.displayName != p.email)
            Text(p.email,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          const SizedBox(height: AppSpace.s2),
          Text('$status · ${_fmtDate(p.sentAt)}${p.sentCount > 1 ? ' · ${p.sentCount} envíos' : ''}',
              style: TextStyle(fontSize: AppType.caption, color: color, fontWeight: FontWeight.w600)),
        ]),
      ),
      if (busy)
        const Padding(
          padding: EdgeInsets.all(AppSpace.s12),
          child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
        )
      else ...[
        IconButton(
          tooltip: p.hasAccount ? 'athleteAddDialogs.recordarInvitacion'.tr : 'athleteAddDialogs.reenviarCorreo'.tr,
          onPressed: onResend,
          icon: Icon(Symbols.refresh_rounded, size: 20, color: AppColors.primary),
        ),
        IconButton(
          tooltip: 'mi.cancelarInvitacion'.tr,
          onPressed: onCancel,
          icon: Icon(Symbols.close_rounded, size: 20, color: AppColors.iconMuted),
        ),
      ],
    ]);
  }
}

/// Pasos de la invitación: qué pasa después de enviarla.
class _HowItWorks extends StatelessWidget {
  final bool asCoach;
  const _HowItWorks({this.asCoach = false});

  @override
  Widget build(BuildContext context) {
    final steps = [
      (Symbols.notifications_active_rounded, 'athleteAddDialogs.siYaTieneCuenta'.tr),
      (
        Symbols.person_add_rounded,
        asCoach
            ? 'athleteAddDialogs.siNoTieneLe'.tr
            : 'athleteAddDialogs.siNoTieneLe2'.tr
      ),
      (Symbols.how_to_reg_rounded, 'athleteAddDialogs.aceptaDesdeSusNotificaciones'.tr),
      asCoach
          ? (Symbols.groups_2_rounded, 'athleteAddDialogs.apareceEntrenadoresEquipo'.tr)
          : (Symbols.groups_2_rounded, 'athleteAddDialogs.apareceTusDeportistas'.tr),
    ];
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.secondary10,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.secondary40),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('athleteAddDialogs.comoFunciona'.tr,
            style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w800, color: AppColors.primaryStrong)),
        const SizedBox(height: AppSpace.s8),
        for (var i = 0; i < steps.length; i++) ...[
          Row(children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.primaryFill, shape: BoxShape.circle),
              child: Text('${i + 1}',
                  style: const TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w800, color: Colors.white)),
            ),
            const SizedBox(width: AppSpace.s8),
            Icon(steps[i].$1, size: 18, color: AppColors.primary),
            const SizedBox(width: AppSpace.s8),
            Expanded(child: Text(steps[i].$2, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary))),
          ]),
          if (i < steps.length - 1) const SizedBox(height: AppSpace.s8),
        ],
      ]),
    );
  }
}

/// Lo que podrá hacer un entrenador invitado al equipo.
class _CoachPermissions extends StatelessWidget {
  const _CoachPermissions();

  @override
  Widget build(BuildContext context) {
    final items = [
      (true, 'aad.puedeGestionar'.tr),
      (true, 'aad.puedePlanear'.tr),
      (true, 'aad.puedeInvitar'.tr),
      (false, 'aad.noPuedeEntrenadores'.tr),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('athleteAddDialogs.aceptarPodra'.tr,
          style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
      const SizedBox(height: AppSpace.s8),
      for (final (ok, text) in items)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.s4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(ok ? Symbols.check_rounded : Symbols.close_rounded, size: 18, color: ok ? AppColors.success : AppColors.error),
            const SizedBox(width: AppSpace.s8),
            Expanded(child: Text(text, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary))),
          ]),
        ),
    ]);
  }
}
