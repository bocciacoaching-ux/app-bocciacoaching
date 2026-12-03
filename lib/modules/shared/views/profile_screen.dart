import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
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

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  /// Cambio de rol en curso (deshabilita las opciones).
  bool _switchingRole = false;

  /// Flag para saber si estamos subiendo una nueva foto rápida.
  bool _uploadingPhoto = false;

  // ── Biometría ──
  final BiometricService _biometricService = BiometricService();
  bool _biometricAvailable = false;
  bool _biometricEnabled = false;
  String _biometricLabel = 'Biometría';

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
      // Al activar, verificamos que el usuario puede autenticarse
      final authenticated = await _biometricService.authenticate(
        reason: 'Autentícate para activar el desbloqueo con $_biometricLabel',
      );
      if (!authenticated) return;
    }
    await _biometricService.setBiometricEnabled(value);
    if (mounted) {
      setState(() => _biometricEnabled = value);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            value
                ? '$_biometricLabel activado correctamente'
                : '$_biometricLabel desactivado',
          ),
        ),
      );
    }
  }

  /// Devuelve las iniciales del nombre completo (máx. 2 letras).
  static String _initials(UserSession s) {
    final parts = s.fullName.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return parts.first
        .substring(0, parts.first.length.clamp(0, 2))
        .toUpperCase();
  }

  /// Etiqueta legible del rol.
  static String _roleLabel(String rolId) {
    switch (rolId) {
      case AppConstants.roleCoachId:
        return 'Entrenador';
      case AppConstants.roleAthleteId:
        return 'Deportista';
      case AppConstants.roleAdminId:
        return 'Administrador';
      default:
        return 'Usuario';
    }
  }

  static String _roleDescription(String rolId) {
    switch (rolId) {
      case AppConstants.roleCoachId:
        return 'Equipos, evaluaciones y planificación';
      case AppConstants.roleAthleteId:
        return 'Tu calendario, bienestar y estadísticas';
      default:
        return 'Rol asignado a tu cuenta';
    }
  }

  static IconData _roleIcon(String rolId) {
    switch (rolId) {
      case AppConstants.roleCoachId:
        return Icons.sports_outlined;
      case AppConstants.roleAthleteId:
        return Icons.directions_run_rounded;
      default:
        return Icons.person_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionProvider>().session;
    final initials = session != null ? _initials(session) : '?';
    final fullName = session?.fullName ?? 'Usuario';
    final email = session?.email ?? '';
    final sessionProvider = context.watch<SessionProvider>();
    final activeRoleId = session?.rolId;
    final availableRoleIds = sessionProvider.availableRoleIds;
    final canSwitchRole = sessionProvider.canSwitchRole;
    final country = session?.country ?? '';
    final category = session?.category ?? '';

    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: const Text('Mi Perfil',
            style: TextStyle(
                color: AppColors.textPrimary, fontWeight: FontWeight.bold)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textSecondary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: ResponsiveUtils.constrainedContainer(
          maxWidth: AppContentWidth.compact,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
                16, 16, 16, 16 + MediaQuery.of(context).padding.bottom),
            children: [
            // ── User info card ─────────────────────────────────────────
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(10),
                boxShadow: const [
                  BoxShadow(
                    color: Color.fromRGBO(0, 0, 0, 0.03),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  // Avatar con botón cámara
                  _buildAvatarWithCamera(session, initials),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fullName,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          email,
                          style: const TextStyle(
                              color: AppColors.neutral4, fontSize: 12),
                        ),
                        if (country.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            country,
                            style: const TextStyle(
                                color: AppColors.neutral5, fontSize: 12),
                          ),
                        ],
                        if (category.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.primary10,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              'Categoría: $category',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        // Botón "Editar perfil"
                        SizedBox(
                          height: 32,
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final updated =
                                  await Navigator.of(context).push<bool>(
                                MaterialPageRoute(
                                  builder: (_) => const EditProfileScreen(),
                                ),
                              );
                              if (updated == true && mounted) {
                                setState(() {});
                              }
                            },
                            icon: const Icon(Icons.edit_outlined, size: 14),
                            label: const Text('Editar perfil'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              side: const BorderSide(
                                  color: AppColors.primary, width: 1.2),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                              textStyle: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            // ── Plan activo ────────────────────────────────────────────
            const Text('Plan activo',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 12),
            // Plan real (GET /v1/features/me): se actualiza al abrir el
            // perfil, al volver a la app y al tocar la tarjeta.
            _planCard(context),
            const SizedBox(height: 24),

            // ── Rol activo: roles asignados en el backend (token) ─────
            const Text('Rol activo',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 4),
            Text(
              canSwitchRole
                  ? 'Tu cuenta tiene varios roles. Elige con cuál quieres usar la app.'
                  : 'Tu cuenta tiene un solo rol asignado.',
              style: const TextStyle(
                  fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            ...availableRoleIds.map((rolId) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _roleOption(
                    rolId,
                    isActive: rolId == activeRoleId,
                    enabled: canSwitchRole && !_switchingRole,
                  ),
                )),
            const SizedBox(height: 24),
            // Settings section
            const Text('Configuración',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 12),

            // ── Desbloqueo biométrico ──
            if (_biometricAvailable) _biometricToggle(),
            if (_biometricAvailable) const SizedBox(height: 12),

            _settingItem(
              title: 'Foto de perfil',
              icon: Icons.photo_camera_outlined,
              onTap: () {
                if (!_uploadingPhoto) _onQuickPhotoTap();
              },
            ),
            const SizedBox(height: 12),
            _settingItem(
              title: 'Cambiar contraseña',
              icon: Icons.lock_outline,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const ChangePasswordScreen(),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            if (!(context.watch<SessionProvider>().session?.isAthlete ?? true)) ...[
              _settingItem(
                title: 'Firma para informes',
                icon: Icons.draw_outlined,
                onTap: () {
                  final userId = context.read<SessionProvider>().session?.userId;
                  if (userId != null) showSignatureEditor(context, userId: userId);
                },
              ),
              const SizedBox(height: 12),
            ],
            _settingItem(
              title: 'Notificaciones',
              icon: Icons.notifications_outlined,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const NotificationSettingsScreen(),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            _settingItem(
              title: 'Privacidad y seguridad',
              icon: Icons.privacy_tip_outlined,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const PrivacySecurityScreen(),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            _settingItem(
              title: 'Ayuda y soporte',
              icon: Icons.help_outline,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const HelpSupportScreen(),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            _settingItem(
              title: 'Cerrar sesión',
              icon: Icons.logout,
              iconColor: AppColors.error,
              onTap: () {
                _showLogoutDialog(context);
              },
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    ),
  );
}

  /// Tarjeta del plan actual. Al tocarla muestra qué incluye (y qué está
  /// bloqueado, con invitación a cambiar de plan).
  Widget _planCard(BuildContext context) {
    final features = context.watch<FeatureProvider>();
    final plan = features.plan;
    final isAthlete =
        context.watch<SessionProvider>().session?.isAthlete ?? false;
    final roleFeatures = features
        .featuresForRole(isAthlete ? 'Athlete' : 'Coach')
        .where((f) => !f.isCore)
        .toList();
    final enabled = roleFeatures.where((f) => f.enabled).length;

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          features.load(maxAge: const Duration(seconds: 10));
          showPlanFeaturesSheet(context);
        },
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.neutral8),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.primary10,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Center(
                  child: Icon(Icons.card_membership,
                      color: AppColors.primary, size: 24),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan?.name ?? (features.loaded ? 'Sin plan' : 'Cargando…'),
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      features.loaded
                          ? [
                              features.planValidityLabel,
                              if (roleFeatures.isNotEmpty)
                                '$enabled de ${roleFeatures.length} funcionalidades',
                            ].join(' · ')
                          : 'Consultando tu plan…',
                      style: const TextStyle(
                          color: AppColors.neutral4, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios,
                  size: 16, color: AppColors.neutral5),
            ],
          ),
        ),
      ),
    );
  }

  Widget _roleOption(String rolId,
      {required bool isActive, required bool enabled}) {
    final label = _roleLabel(rolId);
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: isActive || !enabled ? null : () => _switchRole(rolId),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isActive ? AppColors.primary : AppColors.neutral8,
              width: isActive ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isActive ? AppColors.primary10 : AppColors.neutral9,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(_roleIcon(rolId),
                    color: isActive ? AppColors.primary : AppColors.neutral4),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(_roleDescription(rolId),
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              if (isActive)
                const Icon(Icons.check_circle,
                    color: AppColors.primary, size: 24)
              else if (_switchingRole)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else if (enabled)
                const Text('Cambiar',
                    style: TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                        fontSize: 13)),
            ],
          ),
        ),
      ),
    );
  }

  /// Cambia el rol activo y abre el inicio de ese rol.
  Future<void> _switchRole(String rolId) async {
    final label = _roleLabel(rolId);
    final confirmed = await AppDialog.confirm(
      context,
      title: 'Cambiar a $label',
      message: 'Verás la app como ${label.toLowerCase()}. Puedes volver a '
          'cambiar cuando quieras desde tu perfil.',
      confirmLabel: 'Cambiar',
      icon: Icons.swap_horiz_rounded,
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
      AppMessenger.show('No se pudo cambiar de rol. Inténtalo de nuevo.',
          isError: true);
      return;
    }
    teams.clear();
    statistics.clear();
    athleteSessions.clear();
    trainingSessions.clear();
    wellness.clear();

    AppMessenger.showAfterFrame('Ahora usas la app como ${label.toLowerCase()}');
    NavigationHelper.restartAtDashboard(context);
  }

  // ── Avatar con botón cámara (cambio rápido de foto) ──────────────
  Widget _buildAvatarWithCamera(UserSession? session, String initials) {
    final imageProvider = _avatarImageProvider(session);
    return SizedBox(
      width: 72,
      height: 72,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          GestureDetector(
            onTap: _uploadingPhoto ? null : _onQuickPhotoTap,
            child: Tooltip(
              message: 'Cambiar foto de perfil',
              child: CircleAvatar(
                radius: 32,
                backgroundColor: AppColors.secondary,
                backgroundImage: imageProvider,
                child: imageProvider == null
                    ? Text(
                        initials,
                        style: const TextStyle(
                          color: AppColors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 20,
                        ),
                      )
                    : null,
              ),
            ),
          ),
          Positioned(
            bottom: -2,
            right: -2,
            child: Material(
              color: AppColors.primary,
              shape: const CircleBorder(
                side: BorderSide(color: AppColors.white, width: 2),
              ),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _uploadingPhoto ? null : _onQuickPhotoTap,
                child: SizedBox(
                  width: 28,
                  height: 28,
                  child: _uploadingPhoto
                      ? const Padding(
                          padding: EdgeInsets.all(6),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.white,
                          ),
                        )
                      : const Icon(
                          Icons.photo_camera_rounded,
                          size: 16,
                          color: AppColors.white,
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  ImageProvider? _avatarImageProvider(UserSession? session) {
    final value = session?.image;
    if (value == null || value.isEmpty) return null;
    if (value.startsWith('http://') || value.startsWith('https://')) {
      return NetworkImage(value);
    }
    final base64Str = value.contains(',') ? value.split(',').last : value;
    try {
      return MemoryImage(base64Decode(base64Str));
    } catch (_) {
      return null;
    }
  }

  /// Cambiar, subir o quitar la foto de perfil (cámara / galería / quitar).
  /// Funciona igual en móvil y en web: se leen los bytes del [XFile].
  Future<void> _onQuickPhotoTap() async {
    final sessionProvider = context.read<SessionProvider>();
    final session = sessionProvider.session;
    if (session == null) return;

    final hasPhoto = (session.image ?? '').isNotEmpty;
    final choice =
        await ProfileImagePicker.pickOrRemove(context, canRemove: hasPhoto);
    if (choice == null || !mounted) return;

    if (choice.remove) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Quitar foto de perfil'),
          content: const Text(
              'Se mostrarán tus iniciales en lugar de la foto. ¿Deseas continuar?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              child: const Text('Quitar'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      setState(() => _uploadingPhoto = true);
      final result = await ProfilePhotoService.instance.remove();
      if (!mounted) return;
      setState(() => _uploadingPhoto = false);
      if (result.success) {
        await sessionProvider.patchSession(image: '');
      }
      _photoSnack(result.success ? 'Foto de perfil eliminada' : result.message);
      return;
    }

    final file = choice.file!;
    final size = await ProfileImagePicker.sizeInBytes(file);
    if (!mounted) return;
    if (size > ProfilePhotoService.maxBytes) {
      _photoSnack('La imagen es demasiado grande (máx. 2 MB).', error: true);
      return;
    }

    setState(() => _uploadingPhoto = true);
    Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (_) {
      if (!mounted) return;
      setState(() => _uploadingPhoto = false);
      _photoSnack('No se pudo procesar la imagen seleccionada.', error: true);
      return;
    }

    final result =
        await ProfilePhotoService.instance.upload(bytes, mimeType: file.mimeType);
    if (!mounted) return;
    setState(() => _uploadingPhoto = false);

    if (result.success) {
      await sessionProvider.patchSession(image: result.image);
      if (!mounted) return;
      _photoSnack('Foto de perfil actualizada');
    } else {
      _photoSnack(result.message ?? 'No se pudo actualizar la foto de perfil.',
          error: true);
    }
  }

  void _photoSnack(String? message, {bool error = false}) {
    if (message == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? AppColors.error : AppColors.success,
      ),
    );
  }

  Widget _biometricToggle() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        boxShadow: const [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.03),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primary.withAlpha((0.12 * 255).round()),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Center(
              child:
                  Icon(Icons.fingerprint, color: AppColors.primary, size: 24),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Desbloqueo con $_biometricLabel',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 2),
                Text(
                  _biometricEnabled ? 'Activado' : 'Desactivado',
                  style: TextStyle(
                    color: _biometricEnabled
                        ? AppColors.primary
                        : AppColors.neutral5,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: _biometricEnabled,
            onChanged: _toggleBiometric,
            activeThumbColor: AppColors.primary,
          ),
        ],
      ),
    );
  }

  Widget _settingItem({
    required String title,
    required IconData icon,
    Color iconColor = AppColors.primary,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(10),
          boxShadow: const [
            BoxShadow(
              color: Color.fromRGBO(0, 0, 0, 0.03),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: iconColor.withAlpha((0.12 * 255).round()),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Icon(icon, color: iconColor, size: 24),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14)),
            ),
            const Icon(Icons.arrow_forward_ios,
                size: 16, color: AppColors.neutral5),
          ],
        ),
      ),
    );
  }

  void _showLogoutDialog(BuildContext context) async {
    final confirmed = await AppDialog.destructive(
      context,
      title: 'Cerrar sesión',
      message: '¿Estás seguro de que deseas cerrar sesión?',
      confirmLabel: 'Cerrar sesión',
      icon: Icons.logout_rounded,
    );
    if (!confirmed || !context.mounted) return;
    final teamProvider = context.read<TeamProvider>();
    // POST /v1/auth/logout + borrado local de tokens y usuario.
    await AuthService.instance.logout(navigate: false);
    teamProvider.clear();
    if (!context.mounted) return;
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }
}
