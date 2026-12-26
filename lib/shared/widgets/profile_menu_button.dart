import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import '../../data/providers/session_provider.dart';
import '../../data/providers/feature_provider.dart';
import '../../data/providers/team_provider.dart';
import '../../core/theme/app_colors.dart';
import 'app_dialog.dart';
import '../../core/services/auth_service.dart';
import '../../core/routes/app_routes.dart';
import 'user_avatar.dart';
import '../../core/theme/app_dimens.dart';

/// Botón de menú de perfil compartido por todas las pantallas.
///
/// Muestra un [PopupMenuButton] con:
/// - Encabezado con avatar, nombre y email del usuario (datos reales de sesión).
/// - Badge del plan activo.
/// - Opción «Mi Perfil» → navega a /profile.
/// - Opción «Cerrar sesión» → muestra confirmación y limpia sesión.
class ProfileMenuButton extends StatefulWidget {
  const ProfileMenuButton({super.key});

  @override
  State<ProfileMenuButton> createState() => _ProfileMenuButtonState();
}

class _ProfileMenuButtonState extends State<ProfileMenuButton> {
  Future<void> _onSelected(String value) async {
    if (value == 'profile') {
      Navigator.of(context).pushNamed('/profile');
    } else if (value == 'logout') {
      final confirmed = await AppDialog.destructive(
        context,
        title: 'nav.cerrarSesion'.tr,
        message: 'nav.cerrarSesionMsj'.tr,
        confirmLabel: 'nav.cerrarSesion'.tr,
        icon: Symbols.logout_rounded,
      );
      if (!confirmed || !mounted) return;
      final teamProvider = context.read<TeamProvider>();
      // POST /v1/auth/logout + borrado local de tokens y usuario
      // (SessionProvider escucha el evento). En web cierra las demas pestanas.
      await AuthService.instance.logout(navigate: false);
      teamProvider.clear();
      if (!mounted) return;
      Navigator.of(context)
          .pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionProvider>().session;
    final fullName = session?.fullName ?? 'nav.usuario'.tr;
    final email = session?.email ?? '';
    // Plan real del usuario (GET /v1/features/me), no un texto fijo.
    final features = context.watch<FeatureProvider>();

    return PopupMenuButton<String>(
      tooltip: 'nav.menuPerfil'.tr,
      // Se abre debajo del avatar (sin taparlo), alineado a su borde derecho.
      position: PopupMenuPosition.under,
      offset: const Offset(0, AppSpace.s8),
      onSelected: _onSelected,
      onOpened: () => features.load(maxAge: const Duration(minutes: 1)),
      color: AppColors.surface,
      elevation: AppElevation.md,
      shadowColor: AppColors.shadow.withValues(alpha: 0.10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: AppColors.border),
      ),
      itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
        // ── Encabezado: info del usuario ─────────────────────────────
        PopupMenuItem<String>(
          enabled: false,
          padding: EdgeInsets.zero,
          child: SizedBox(
            width: 260,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
              child: Row(
                children: [
                  UserAvatar(
                    image: session?.image,
                    name: session?.fullName ?? '',
                    radius: 20,
                    fontSize: AppType.bodySm,
                  ),
                  const SizedBox(width: AppSpace.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fullName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: AppType.bodySm,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: AppSpace.s2),
                        Text(
                          email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        // ── Plan activo ──────────────────────────────────────────────
        PopupMenuItem<String>(
          enabled: false,
          padding: EdgeInsets.zero,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s4),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
            decoration: BoxDecoration(
              color: AppColors.primary10,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Row(
              children: [
                Icon(Symbols.card_membership_rounded, size: 16, color: AppColors.primary),
                const SizedBox(width: AppSpace.s8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      features.plan != null ? 'nav.planN'.trParams({'plan': features.plan!.name}) : 'nav.plan'.tr,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: AppType.caption,
                        color: AppColors.primary,
                      ),
                    ),
                    Text(
                      features.loaded ? features.planValidityLabel : 'nav.cargando'.tr,
                      style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const PopupMenuDivider(height: 12),
        // ── Mi Perfil ────────────────────────────────────────────────
        PopupMenuItem<String>(
          value: 'profile',
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s4),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(Symbols.person_outline_rounded, size: 18, color: AppColors.textPrimary),
              ),
              const SizedBox(width: AppSpace.s12),
              Text(
                'nav.miPerfil'.tr,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: AppType.bodySm,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(height: 12),
        // ── Cerrar sesión ────────────────────────────────────────────
        PopupMenuItem<String>(
          value: 'logout',
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s4),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.errorBg,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(Symbols.logout_rounded, size: 18, color: AppColors.error),
              ),
              const SizedBox(width: AppSpace.s12),
              Text(
                'nav.cerrarSesion'.tr,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: AppType.bodySm,
                  color: AppColors.error,
                ),
              ),
            ],
          ),
        ),
      ],
      // ── Avatar del botón (trigger) ───────────────────────────────
      // Área táctil de 44 px alrededor del avatar de 36.
      child: SizedBox(
        width: 44,
        height: 44,
        child: Center(
          child: UserAvatar(
            image: session?.image,
            name: session?.fullName ?? '',
            radius: 18,
            fontSize: AppType.body,
          ),
        ),
      ),
    );
  }
}
