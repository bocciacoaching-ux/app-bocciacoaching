import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../../../shared/widgets/athlete_medals.dart';
import 'package:get/get.dart';
import '../../../core/features/feature_keys.dart';
import '../../../data/providers/session_provider.dart';
import '../../../data/providers/team_provider.dart';
import '../../../data/providers/feature_provider.dart';
import '../../../shared/widgets/feature_lock.dart';
import '../../../data/providers/statistics_provider.dart';
import '../../../data/providers/athlete_session_provider.dart';
import '../../../data/providers/training_session_provider.dart';
import '../../../data/providers/wellness_provider.dart';
import '../../../core/network/app_messenger.dart';
import '../../../core/utils/navigation_helper.dart';
import '../../../data/models/user_session.dart';
import '../../../core/services/biometric_service.dart';
import '../../../core/services/profile_photo_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../core/constants/app_constants.dart';
import '../../../shared/widgets/app_dialog.dart';
import '../../../shared/widgets/profile_image_picker.dart';
import '../../../shared/widgets/signature_editor.dart';
import 'change_password_screen.dart';
import 'edit_profile_screen.dart';
import 'help_support_screen.dart';
import 'notification_settings_screen.dart';
import 'privacy_security_screen.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/routes/app_routes.dart';
import '../../../shared/widgets/master_detail.dart';
import '../../../shared/widgets/theme_mode_selector.dart';
import '../../../shared/widgets/language_selector.dart';
import '../../../shared/widgets/user_avatar.dart';

import '../../../shared/widgets/app_notice.dart';
import '../../../shared/widgets/verified_badge.dart';
import '../../coach/views/verification_endorsements_screen.dart';
import 'profile_verification_screen.dart';
import 'plan_payment_screen.dart';
import 'my_organizations_screen.dart';
import 'my_shared_info_screen.dart';
import '../../athlete/views/my_teams_screen.dart';
import '../../coach/views/shared_with_me_screen.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../core/i18n/i18n_dates.dart';
import 'my_biomed_consents_screen.dart';
/// "Mi perfil": la misma pantalla para entrenador y deportista, con el
/// encabezado de marca, el plan, el rol activo y la configuración de la
/// cuenta agrupada por secciones.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  /// Cambio de rol en curso (deshabilita las opciones).
  bool _switchingRole = false;

  /// Subiendo o quitando la foto de perfil.
  bool _uploadingPhoto = false;

  // ── Biometría ──
  final BiometricService _biometricService = BiometricService();
  bool _biometricAvailable = false;
  bool _biometricEnabled = false;
  String _biometricLabel = 'register.biometria'.tr;

  @override
  void initState() {
    super.initState();
    _loadBiometricState();
    // Trae el plan actual (puede haberlo cambiado un administrador).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<FeatureProvider>().load();
    });
  }

  Future<void> _loadBiometricState() async {
    final available = await _biometricService.isBiometricAvailable();
    final enabled = await _biometricService.isBiometricEnabled();
    final label = await _biometricService.getBiometricLabel();
    if (mounted) {
      setState(() {
        _biometricAvailable = available;
        _biometricEnabled = enabled;
        _biometricLabel = label;
      });
    }
  }

  Future<void> _toggleBiometric(bool value) async {
    if (value) {
      // Al activar, verificamos que el usuario puede autenticarse.
      final authenticated = await _biometricService.authenticate(
        reason: 'profile.autenticateParaActivarDesbloqueo'.trParams({'a': '$_biometricLabel'}),
      );
      if (!authenticated) return;
    }
    await _biometricService.setBiometricEnabled(value);
    if (mounted) {
      setState(() => _biometricEnabled = value);
      _snack((value ? 'pr.activado' : 'pr.desactivado').trParams({'a': _biometricLabel}),
          success: value);
    }
  }

  // ── Datos del rol ──────────────────────────────────────────────────

  static String _initials(UserSession s) {
    final parts = s.fullName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length >= 2) return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    return parts.first.substring(0, parts.first.length.clamp(0, 2)).toUpperCase();
  }

  static String _roleLabel(String rolId) => switch (rolId) {
        AppConstants.roleCoachId => 'nav.entrenador'.tr,
        AppConstants.roleAthleteId => 'nav.deportista'.tr,
        AppConstants.roleEntityId => 'ent.entidad'.tr,
        AppConstants.roleBiomedicalId => 'bio.equipoBiomedico'.tr,
        AppConstants.roleAdminId => 'ent.rolAdminM'.tr,
        _ => 'nav.usuario'.tr,
      };

  static String _roleDescription(String rolId) => switch (rolId) {
        AppConstants.roleCoachId => 'profile.equiposEvaluacionesPlanificacion'.tr,
        AppConstants.roleAthleteId => 'profile.tuCalendarioBienestarEstadistica'.tr,
        AppConstants.roleEntityId => 'profile.miembrosEquiposRendimientoTu'.tr,
        AppConstants.roleBiomedicalId => 'bio.rolDescripcion'.tr,
        _ => 'profile.rolAsignadoTuCuenta'.tr,
      };

  static IconData _roleIcon(String rolId) => switch (rolId) {
        AppConstants.roleCoachId => Symbols.sports_rounded,
        AppConstants.roleAthleteId => Symbols.directions_run_rounded,
        AppConstants.roleEntityId => Symbols.account_balance_rounded,
        AppConstants.roleBiomedicalId => Symbols.health_and_safety_rounded,
        _ => Symbols.person_outline_rounded,
      };


  static String? _memberSince(String? createdAt) {
    final d = createdAt == null ? null : DateTime.tryParse(createdAt);
    if (d == null || d.year < 2000) return null;
    return 'pr.desde'.trParams({'a': '${mesCorto(d.month)} ${d.year}'});
  }

  // ══════════════════════════════════════════════════════════════════
  // BUILD
  // ══════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final sessionProvider = context.watch<SessionProvider>();
    final session = sessionProvider.session;
    final isAthlete = session?.isAthlete ?? false;
    final availableRoleIds = sessionProvider.availableRoleIds;
    final canSwitchRole = sessionProvider.canSwitchRole;

    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        scrolledUnderElevation: 1,
        centerTitle: true,
        title: Text('perfil.titulo'.tr,
            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: AppType.titleSm)),
        leading: Navigator.of(context).canPop()
            ? IconButton(tooltip: 'bn.volver'.tr,
                icon: Icon(Symbols.arrow_back_ios_new_rounded, size: 18, color: AppColors.textSecondary),
                onPressed: () => Navigator.of(context).pop(),
              )
            : null,
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: ResponsiveUtils.constrainedContainer(
          maxWidth: AppContentWidth.medium,
          child: LayoutBuilder(builder: (context, c) {
            final bottom = MediaQuery.of(context).padding.bottom;
            // Izquierda: quién soy, mi plan y mi rol. Derecha: ajustes de la cuenta.
            final left = <Widget>[
              _header(session),
              SizedBox(height: AppSpace.s24),

              // ── Plan ──
              _SectionTitle(title: 'perfil.miPlan'.tr, icon: Symbols.workspace_premium_rounded),
              _planCard(context),
              const PlanPaymentProfileCard(),
              SizedBox(height: AppSpace.s24),

              // ── Rol activo (solo si tiene varios) ──
              if (canSwitchRole) ...[
                _SectionTitle(
                  title: 'perfil.rolActivo'.tr,
                  icon: Symbols.swap_horiz_rounded,
                  subtitle: 'perfil.rolActivoSub'.tr,
                ),
                for (final rolId in availableRoleIds) ...[
                  _roleOption(rolId, isActive: rolId == session?.rolId, enabled: !_switchingRole),
                  SizedBox(height: AppSpace.s8),
                ],
                SizedBox(height: AppSpace.s12),
              ],

            ];
            final right = <Widget>[
              // ── Cuenta ──
              _SectionTitle(title: 'perfil.cuenta'.tr, icon: Symbols.manage_accounts_rounded),
              _Group(children: [
                _Tile(
                  icon: Symbols.edit_rounded,
                  title: 'perfil.editarInfo'.tr,
                  subtitle: isAthlete ? 'profile.datosAtleta'.tr : 'profile.datosCoach'.tr,
                  onTap: _openEditProfile,
                ),
                if (isAthlete && !context.watch<FeatureProvider>().isHidden(FeatureKeys.athleteAchievements))
                  _Tile(
                    icon: Symbols.emoji_events_rounded,
                    title: 'menu.misLogros'.tr,
                    subtitle: 'perfil.misLogrosSub'.tr,
                    onTap: () {
                      if (context.read<FeatureProvider>().isLocked(FeatureKeys.athleteAchievements)) {
                        showUpgradeSheet(context, FeatureKeys.athleteAchievements);
                      } else {
                        Get.toNamed(AppRoutes.achievements);
                      }
                    },
                  ),
                if (session?.isAthlete ?? false)
                  _Tile(
                    icon: Symbols.health_and_safety_rounded,
                    title: 'bio.cons.titulo'.tr,
                    subtitle: 'bio.cons.tileSub'.tr,
                    onTap: () => Navigator.of(context)
                        .push(MaterialPageRoute(builder: (_) => const MyBiomedConsentsScreen())),
                  ),
                if (!(session?.isEntity ?? false))
                  _Tile(
                    icon: Symbols.account_balance_rounded,
                    title: 'perfil.misEntidades'.tr,
                    subtitle: 'perfil.misEntidadesSub'.tr,
                    onTap: () => Navigator.of(context)
                        .push(MaterialPageRoute(builder: (_) => const MyOrganizationsScreen())),
                  ),
                _Tile(
                  icon: Symbols.verified_rounded,
                  title: 'perfil.verificar'.tr,
                  subtitle: 'perfil.verificarSub'.tr,
                  trailing: VerifiedSeal(size: 20),
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => ProfileVerificationScreen())),
                ),
                if (isAthlete)
                  _Tile(
                    icon: Symbols.groups_2_rounded,
                    title: 'perfil.misEquipos'.tr,
                    subtitle: 'perfil.misEquiposSub'.tr,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyTeamsScreen())),
                  ),
                _Tile(
                  icon: Symbols.handshake_rounded,
                  title: isAthlete ? 'profile.miInformacionCompartida'.tr : 'menu.compartidoConmigo'.tr,
                  subtitle: isAthlete
                      ? 'profile.apruebaQuitaLoVen'.tr
                      : 'profile.atletasOtrosEquiposTe'.tr,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => isAthlete ? MySharedInfoScreen() : SharedWithMeScreen())),
                ),
                if (!isAthlete)
                  _Tile(
                    icon: Symbols.how_to_reg_rounded,
                    title: 'perfil.avales'.tr,
                    subtitle: 'perfil.avalesSub'.tr,
                    onTap: () => Navigator.of(context)
                        .push(MaterialPageRoute(builder: (_) => VerificationEndorsementsScreen())),
                  ),
                if (isAthlete)
                  _Tile(
                    icon: Symbols.event_available_rounded,
                    title: 'menu.misDias'.tr,
                    subtitle: 'perfil.misDiasSub'.tr,
                    onTap: () => Get.toNamed(AppRoutes.availability),
                  ),
                if (isAthlete)
                  _Tile(
                    icon: Symbols.sports_baseball_rounded,
                    title: 'menu.misBoccias'.tr,
                    subtitle: (session?.categories ?? []).any((c) => c.toUpperCase().contains('BC3'))
                        ? 'profile.tusBolasSuCalibracion'.tr
                        : 'profile.marcaDurezaPesoTus'.tr,
                    onTap: () => Get.toNamed(AppRoutes.bocciaBalls),
                  ),
                _Tile(
                  icon: Symbols.photo_camera_rounded,
                  title: 'perfil.foto'.tr,
                  subtitle: (session?.image ?? '').isEmpty ? 'perfil.fotoAgregar'.tr : 'perfil.fotoCambiar'.tr,
                  onTap: _uploadingPhoto ? null : _onQuickPhotoTap,
                  trailing: _uploadingPhoto
                      ? SizedBox(
                          width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
                      : null,
                ),
                _Tile(
                  icon: Symbols.lock_outline_rounded,
                  title: 'perfil.cambiarContrasena'.tr,
                  onTap: () => _push(ChangePasswordScreen()),
                ),
                if (!isAthlete)
                  _Tile(
                    icon: Symbols.draw_rounded,
                    title: 'perfil.firma'.tr,
                    subtitle: 'perfil.firmaSub'.tr,
                    onTap: () {
                      final userId = session?.userId;
                      if (userId != null) showSignatureEditor(context, userId: userId);
                    },
                  ),
              ]),
              SizedBox(height: AppSpace.s24),

              // ── Preferencias y seguridad ──
              _SectionTitle(title: 'perfil.preferencias'.tr, icon: Symbols.tune_rounded),
              _Group(children: [
                // Tema de la app: automático (como el dispositivo), claro u oscuro.
                Column(children: [
                  _Tile(
                    icon: Symbols.contrast_rounded,
                    title: 'theme.titulo'.tr,
                    subtitle: 'theme.subtitulo'.tr,
                    trailing: SizedBox.shrink(),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(AppSpace.s12, 0, AppSpace.s12, AppSpace.s12),
                    child: ThemeModeSelector(),
                  ),
                ]),
                // Idioma de la app: automático (el del dispositivo), español, inglés o portugués.
                Column(children: [
                  _Tile(
                    icon: Symbols.language_rounded,
                    title: 'lang.titulo'.tr,
                    subtitle: 'lang.subtitulo'.tr,
                    trailing: SizedBox.shrink(),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(AppSpace.s12, 0, AppSpace.s12, AppSpace.s12),
                    child: LanguageSelector(),
                  ),
                ]),
                if (_biometricAvailable)
                  _Tile(
                    icon: Symbols.fingerprint_rounded,
                    title: 'perfil.desbloqueo'.trParams({'metodo': _biometricLabel}),
                    subtitle: _biometricEnabled ? 'comun.activado'.tr : 'comun.desactivado'.tr,
                    onTap: () => _toggleBiometric(!_biometricEnabled),
                    trailing: Switch(
                      value: _biometricEnabled,
                      onChanged: _toggleBiometric,
                      activeThumbColor: AppColors.white,
                      activeTrackColor: AppColors.primary,
                    ),
                  ),
                _Tile(
                  icon: Symbols.notifications_rounded,
                  title: 'perfil.notificaciones'.tr,
                  onTap: () => _push(NotificationSettingsScreen()),
                ),
                _Tile(
                  icon: Symbols.privacy_tip_rounded,
                  title: 'perfil.privacidad'.tr,
                  onTap: () => _push(PrivacySecurityScreen()),
                ),
              ]),
              SizedBox(height: AppSpace.s24),

              // ── Soporte ──
              _SectionTitle(title: 'perfil.soporte'.tr, icon: Symbols.support_agent_rounded),
              _Group(children: [
                _Tile(
                  icon: Symbols.help_rounded,
                  title: 'perfil.ayuda'.tr,
                  subtitle: 'perfil.ayudaSub'.tr,
                  onTap: () => _push(HelpSupportScreen()),
                ),
              ]),
              SizedBox(height: AppSpace.s24),

              // ── Cerrar sesión ──
              SizedBox(
                height: 50,
                child: AppButton.secondary(onPressed: () => _showLogoutDialog(context), icon: Icon(Symbols.logout_rounded, size: 20), color: AppColors.error, child: Text('perfil.cerrarSesion'.tr)),
              ),
              SizedBox(height: AppSpace.s16),
              Center(
                child: Text('profile.bocciaCoachingV'.trParams({'a': '${AppConstants.appVersion}'}),
                    style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
              ),
            ];
            // Celular: una columna, como siempre.
            if (c.maxWidth < 860) {
              return ListView(
                padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s24 + bottom),
                children: [...left, ...right],
              );
            }
            // Tablet y computador: dos columnas.
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(AppSpace.s24, AppSpace.s24, AppSpace.s24, AppSpace.s32 + bottom),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 380,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: left),
                  ),
                  SizedBox(width: AppSpace.s24),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: right),
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }

  // ── Encabezado de marca ────────────────────────────────────────────

  Widget _header(UserSession? session) {
    final fullName = (session?.fullName ?? '').trim();
    final email = session?.email ?? '';
    // "Montería, Córdoba, Colombia" con el catálogo; si no, el país en texto.
    final country = session?.locationText ?? '';
    final category = session?.category ?? '';
    final since = _memberSince(session?.createdAt);
    final rolId = session?.rolId ?? '';

    return Container(
      padding: EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s20, AppSpace.s20, AppSpace.s16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.headerGradientTop, AppColors.headerGradientBottom],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        boxShadow: AppShadow.glow(AppColors.headerGradientTop),
      ),
      child: Column(
        children: [
          Row(
            children: [
              _buildAvatarWithCamera(session, session != null ? _initials(session) : '?'),
              SizedBox(width: AppSpace.s16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fullName.isEmpty ? 'nav.usuario'.tr : fullName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: AppColors.white, fontSize: AppType.title, fontWeight: FontWeight.bold, height: 1.2),
                    ),
                    if (email.isNotEmpty) ...[
                      SizedBox(height: AppSpace.s4),
                      Text(email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: AppColors.onColorMuted, fontSize: AppType.bodySm)),
                    ],
                    SizedBox(height: AppSpace.s8),
                    _HeaderChip(icon: _roleIcon(rolId), label: _roleLabel(rolId), highlight: true),
                    // Medallero del atleta: una medalla por tipo con el total dentro.
                    if ((session?.isAthlete ?? false) && (session?.userId ?? '').isNotEmpty) ...[
                      SizedBox(height: AppSpace.s8),
                      AthleteMedals(athleteId: session!.userId, size: 28),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (country.isNotEmpty || category.isNotEmpty || since != null || session?.age != null || session?.yearsInSport != null) ...[
            SizedBox(height: AppSpace.s12),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: AppSpace.s8,
                runSpacing: AppSpace.s8,
                children: [
                  if (country.isNotEmpty) _HeaderChip(icon: Symbols.public_rounded, label: country),
                  if (category.isNotEmpty)
                    _HeaderChip(
                      icon: Symbols.emoji_events_rounded,
                      label: (session?.isAthlete ?? false)
                          ? 'profile.categoria'.trParams({'a': '$category'})
                          : '${session!.categories.length == 1 ? 'Categoría' : 'Categorías'} ${session.categories.join(' · ')}',
                    ),
                  if (session?.age case final a?) _HeaderChip(icon: Symbols.cake_rounded, label: 'profile.anos'.trParams({'a': '$a'})),
                  if (session?.yearsInSport case final y?)
                    _HeaderChip(
                      icon: Symbols.flag_rounded,
                      label: y == 0 ? 'profile.nuevoBoccia'.tr : (y == 1 ? 'profile.unAnoBoccia'.tr : 'profile.anosBoccia'.trParams({'a': '$y'})),
                    ),
                  if ((session?.club ?? '').isNotEmpty) _HeaderChip(icon: Symbols.shield_rounded, label: session!.club!),
                  if (since != null) _HeaderChip(icon: Symbols.calendar_today_rounded, label: since),
                ],
              ),
            ),
          ],
          SizedBox(height: AppSpace.s16),
          Row(
            children: [
              Expanded(
                child: AppButton.inverse(
                  onPressed: _openEditProfile,
                  expand: true,
                  icon: Icon(Symbols.edit_rounded, size: 18),
                  child: Text('perfil.editar'.tr),
                ),
              ),
              SizedBox(width: AppSpace.s8),
              IconButton.filled(
                tooltip: 'profile.cambiarFoto'.tr,
                onPressed: _uploadingPhoto ? null : _onQuickPhotoTap,
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.onColorOverlay,
                  foregroundColor: AppColors.white,
                  padding: EdgeInsets.all(AppSpace.s12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                ),
                icon: Icon(Symbols.photo_camera_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _openEditProfile() async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => EditProfileScreen()),
    );
    if (updated == true && mounted) setState(() {});
  }

  /// Ajustes: ventana flotante en tablet y escritorio, pantalla completa en el celular.
  void _push(Widget screen) => openAdaptive<void>(context, (_) => screen);

  // ── Plan ──────────────────────────────────────────────────────────

  /// Tarjeta del plan actual. Al tocarla muestra qué incluye (y qué está
  /// bloqueado).
  Widget _planCard(BuildContext context) {
    final features = context.watch<FeatureProvider>();
    final plan = features.plan;
    final isAthlete = context.watch<SessionProvider>().session?.isAthlete ?? false;
    final roleFeatures =
        features.featuresForRole(isAthlete ? 'Athlete' : 'Coach').where((f) => !f.isCore).toList();
    final enabled = roleFeatures.where((f) => f.enabled).length;
    final ratio = roleFeatures.isEmpty ? 0.0 : enabled / roleFeatures.length;

    return _Card(
      onTap: () {
        features.load(maxAge: Duration(seconds: 10));
        showPlanFeaturesSheet(context);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.headerGradientTop, AppColors.headerGradientBottom],
                  ),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(Symbols.workspace_premium_rounded, color: AppColors.white, size: 24),
              ),
              SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan?.name ?? (features.loaded ? 'profile.sinPlan'.tr : 'nav.cargando'.tr),
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body),
                    ),
                    SizedBox(height: AppSpace.s2),
                    Text(
                      features.loaded ? features.planValidityLabel : 'profile.consultandoTuPlan'.tr,
                      style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.label),
                    ),
                  ],
                ),
              ),
              Text('profile.verDetalle'.tr,
                  style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: AppType.label)),
              Icon(Symbols.chevron_right_rounded, color: AppColors.primary),
            ],
          ),
          if (features.loaded && roleFeatures.isNotEmpty) ...[
            SizedBox(height: AppSpace.s12),
            Row(children: [
              Text('profile.funcionalidadesIncluidas'.tr,
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              const Spacer(),
              Text('profile.de'.trParams({'a': '$enabled', 'b': '${roleFeatures.length}'}),
                  style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.bold)),
            ]),
            SizedBox(height: AppSpace.s6),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.xs),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 6,
                backgroundColor: AppColors.surfaceVariant,
                valueColor: AlwaysStoppedAnimation(AppColors.primary),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Rol ───────────────────────────────────────────────────────────

  Widget _roleOption(String rolId, {required bool isActive, required bool enabled}) {
    final label = _roleLabel(rolId);
    return _Card(
      onTap: isActive || !enabled ? null : () => _switchRole(rolId),
      borderColor: isActive ? AppColors.primary : null,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: isActive ? AppColors.primaryFill : AppColors.background,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(_roleIcon(rolId), color: isActive ? AppColors.white : AppColors.iconMuted),
          ),
          SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body)),
                SizedBox(height: AppSpace.s2),
                Text(_roleDescription(rolId),
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              ],
            ),
          ),
          if (isActive)
            _Pill(label: 'profile.activo'.tr, color: AppColors.primary)
          else if (_switchingRole)
            SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
          else if (enabled)
            Text('comun.cambiar'.tr,
                style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: AppType.bodySm)),
        ],
      ),
    );
  }

  /// Cambia el rol activo y abre el inicio de ese rol.
  Future<void> _switchRole(String rolId) async {
    final label = _roleLabel(rolId);
    final confirmed = await AppDialog.confirm(
      context,
      title: 'profile.cambiar'.trParams({'a': '$label'}),
      message: 'profile.verasAppComoPuedes'.trParams({'a': '${label.toLowerCase()}'}),
      confirmLabel: 'comun.cambiar'.tr,
      icon: Symbols.swap_horiz_rounded,
    );
    if (!confirmed || !mounted) return;

    setState(() => _switchingRole = true);
    final sessionProvider = context.read<SessionProvider>();
    // Datos que dependen del rol (equipos, estadísticas, sesiones, gate de
    // bienestar): se descartan para que el nuevo inicio los cargue.
    final teams = context.read<TeamProvider>();
    final statistics = context.read<StatisticsProvider>();
    final athleteSessions = context.read<AthleteSessionProvider>();
    final trainingSessions = context.read<TrainingSessionProvider>();
    final wellness = context.read<WellnessProvider>();

    final changed = await sessionProvider.switchRole(rolId);
    if (!mounted) return;
    setState(() => _switchingRole = false);
    if (!changed) {
      AppMessenger.show('profile.noPudoCambiarRol'.tr, isError: true);
      return;
    }
    teams.clear();
    statistics.clear();
    athleteSessions.clear();
    trainingSessions.clear();
    wellness.clear();

    AppMessenger.showAfterFrame('profile.ahoraUsasAppComo'.trParams({'a': '${label.toLowerCase()}'}));
    NavigationHelper.restartAtDashboard(context);
  }

  // ── Avatar con botón cámara (cambio rápido de foto) ──────────────

  Widget _buildAvatarWithCamera(UserSession? session, String initials) {
    final imageProvider = _avatarImageProvider(session);
    return SizedBox(
      width: 84,
      height: 84,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          GestureDetector(
            onTap: _uploadingPhoto ? null : _onQuickPhotoTap,
            child: Tooltip(
              message: 'profile.cambiarFotoPerfil'.tr,
              child: Container(
                width: 84,
                height: 84,
                padding: EdgeInsets.all(AppSpace.s2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.white.withValues(alpha: 0.9),
                ),
                child: CircleAvatar(
                  backgroundColor: AppColors.secondary,
                  backgroundImage: imageProvider,
                  onBackgroundImageError: imageProvider == null ? null : (_, __) {},
                  child: imageProvider == null
                      ? Text(initials,
                          style: TextStyle(
                              color: AppColors.primaryStrong, fontWeight: FontWeight.bold, fontSize: AppType.headline))
                      : null,
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -2,
            right: -2,
            child: Material(
              color: AppColors.secondary,
              shape: CircleBorder(side: BorderSide(color: AppColors.white, width: 2)),
              child: InkWell(
                customBorder: CircleBorder(),
                onTap: _uploadingPhoto ? null : _onQuickPhotoTap,
                child: SizedBox(
                  width: 30,
                  height: 30,
                  child: _uploadingPhoto
                      ? Padding(
                          padding: EdgeInsets.all(AppSpace.s6),
                          child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.headerGradientTop),
                        )
                      : Icon(Symbols.photo_camera_rounded, size: 16, color: AppColors.primaryStrong, semanticLabel: 'profile.cambiarFotoPerfil'.tr),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  ImageProvider? _avatarImageProvider(UserSession? session) => AppImages.provider(session?.image);

  /// Cambiar, subir o quitar la foto de perfil (cámara / galería / quitar).
  /// Funciona igual en móvil y en web: se leen los bytes del [XFile].
  Future<void> _onQuickPhotoTap() async {
    final sessionProvider = context.read<SessionProvider>();
    final session = sessionProvider.session;
    if (session == null) return;

    final hasPhoto = (session.image ?? '').isNotEmpty;
    final choice = await ProfileImagePicker.pickOrRemove(context, canRemove: hasPhoto);
    if (choice == null || !mounted) return;

    if (choice.remove) {
      final confirmed = await AppDialog.destructive(
        context,
        title: 'profile.quitarFotoPerfil'.tr,
        message: 'profile.mostraranTusInicialesLugar'.tr,
        confirmLabel: 'eq.quitar'.tr,
        icon: Symbols.no_photography_rounded,
      );
      if (!confirmed || !mounted) return;
      setState(() => _uploadingPhoto = true);
      final result = await ProfilePhotoService.instance.remove();
      if (!mounted) return;
      setState(() => _uploadingPhoto = false);
      if (result.success) {
        await sessionProvider.patchSession(image: '');
      }
      _snack(result.success ? 'profile.fotoPerfilEliminada'.tr : result.message,
          success: result.success, error: !result.success);
      return;
    }

    final file = choice.file!;
    final size = await ProfileImagePicker.sizeInBytes(file);
    if (!mounted) return;
    if (size > ProfilePhotoService.maxBytes) {
      _snack('profile.imagenEsDemasiadoGrande'.tr, error: true);
      return;
    }

    setState(() => _uploadingPhoto = true);
    Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (_) {
      if (!mounted) return;
      setState(() => _uploadingPhoto = false);
      _snack('profile.noPudoProcesarImagen'.tr, error: true);
      return;
    }

    final result = await ProfilePhotoService.instance.upload(bytes, mimeType: file.mimeType);
    if (!mounted) return;
    setState(() => _uploadingPhoto = false);

    if (result.success) {
      await sessionProvider.patchSession(image: result.image);
      if (!mounted) return;
      _snack('profile.fotoPerfilActualizada'.tr, success: true);
    } else {
      _snack(result.message ?? 'profile.noPudoActualizarFoto'.tr, error: true);
    }
  }

  void _snack(String? message, {bool error = false, bool success = false}) {
    if (message == null || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(AppNotice.snackBar(message, type: NoticeType.fromColor(error
            ? AppColors.error
            : success
                ? AppColors.success
                : AppColors.textPrimary)));
  }

  void _showLogoutDialog(BuildContext context) async {
    final confirmed = await AppDialog.destructive(
      context,
      title: 'perfil.cerrarSesion'.tr,
      message: 'perfil.cerrarSesionMsj'.tr,
      confirmLabel: 'perfil.cerrarSesion'.tr,
      icon: Symbols.logout_rounded,
    );
    if (!confirmed || !context.mounted) return;
    final teamProvider = context.read<TeamProvider>();
    // POST /v1/auth/logout + borrado local de tokens y usuario.
    await AuthService.instance.logout(navigate: false);
    teamProvider.clear();
    if (!context.mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }
}

// ════════════════════════════════════════════════════════════════════
// COMPONENTES DE LA PANTALLA (estilo de marca)
// ════════════════════════════════════════════════════════════════════

class _HeaderChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool highlight;
  const _HeaderChip({required this.icon, required this.label, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    final fg = highlight ? AppColors.headerGradientTop : AppColors.white;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
      decoration: BoxDecoration(
        color: highlight ? AppColors.secondary : AppColors.onColorOverlay,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: fg),
        SizedBox(width: AppSpace.s6),
        Text(label, style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600, color: fg)),
      ]),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final IconData icon;
  final String? subtitle;
  const _SectionTitle({required this.title, required this.icon, this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: AppSpace.s2, bottom: AppSpace.s8),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(AppRadius.sm)),
            child: Icon(icon, size: 17, color: AppColors.primary),
          ),
          SizedBox(width: AppSpace.s8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                if (subtitle != null)
                  Text(subtitle!, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta blanca con borde suave (opcionalmente tocable).
class _Card extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color? borderColor;
  const _Card({required this.child, this.onTap, this.borderColor});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.all(AppSpace.s16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: borderColor ?? AppColors.border, width: borderColor == null ? 1 : 1.5),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Grupo de opciones en una sola tarjeta, separadas por líneas.
class _Group extends StatelessWidget {
  final List<Widget> children;
  const _Group({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: 64, color: AppColors.border),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Color color;

  _Tile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.trailing,
    Color? color,
  }) : color = color ?? AppColors.primary;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: AppType.body, color: AppColors.textPrimary)),
                    if (subtitle != null) ...[
                      SizedBox(height: AppSpace.s2),
                      Text(subtitle!, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                    ],
                  ],
                ),
              ),
              SizedBox(width: AppSpace.s8),
              trailing ?? Icon(Symbols.chevron_right_rounded, color: AppColors.iconMuted),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String label;
  final Color color;
  const _Pill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.xl)),
        child: Text(label, style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.bold, color: color)),
      );
}
