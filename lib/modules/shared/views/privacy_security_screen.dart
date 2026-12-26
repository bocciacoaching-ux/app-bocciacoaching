import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_dialog.dart';
import '../../../shared/widgets/app_scaffold.dart';
import 'package:provider/provider.dart';
import '../../../core/services/auth_service.dart';
import '../../../data/providers/team_provider.dart';

import '../../../shared/widgets/app_notice.dart';
import '../../community/views/blocked_users_screen.dart';
import '../../../core/theme/app_dimens.dart';
class PrivacySecurityScreen extends StatefulWidget {
  const PrivacySecurityScreen({super.key});

  @override
  State<PrivacySecurityScreen> createState() => _PrivacySecurityScreenState();
}

class _PrivacySecurityScreenState extends State<PrivacySecurityScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _fadeIn;
  late final Animation<Offset> _slideUp;

  // ── Estado de permisos ──
  bool _locationPermission = false;
  bool _cameraPermission = true;
  bool _analyticsEnabled = true;
  bool _crashReportsEnabled = true;
  bool _marketingEmails = false;

  // ── Estado de sesiones ──
  final List<_SessionItem> _activeSessions = [
    _SessionItem(
      device: 'iPhone 15 Pro · iOS 17',
      location: 'privacySecurity.ciudadMexicoMx'.tr,
      lastActive: 'Activa ahora',
      isCurrent: true,
    ),
    _SessionItem(
      device: 'MacBook Pro · macOS 14',
      location: 'privacySecurity.ciudadMexicoMx'.tr,
      lastActive: 'Hace 2 horas',
      isCurrent: false,
    ),
    _SessionItem(
      device: 'iPad Air · iPadOS 17',
      location: 'Guadalajara, MX',
      lastActive: 'privacySecurity.hace3Dias'.tr,
      isCurrent: false,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeIn = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _slideUp = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      maxContentWidth: AppContentWidth.compact,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        scrolledUnderElevation: 1,
        shadowColor: AppColors.border,
        leading: IconButton(tooltip: 'bn.volver'.tr,
          icon: const Icon(Symbols.arrow_back_ios_new_rounded, size: 18),
          color: AppColors.textSecondary,
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'perfil.privacidad'.tr,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: AppType.bodyLg,
          ),
        ),
      ),
      body: FadeTransition(
        opacity: _fadeIn,
        child: SlideTransition(
          position: _slideUp,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
                AppSpace.s16, AppSpace.s20, AppSpace.s16, AppSpace.s20 + MediaQuery.of(context).padding.bottom),
            children: [
              // ── Banner de seguridad ─────────────────────────────────
              _securityBanner(),
              const SizedBox(height: AppSpace.s24),

              // ── Permisos del dispositivo ────────────────────────────
              _sectionTitle('privacySecurity.permisosDispositivo'.tr),
              const SizedBox(height: AppSpace.s12),
              _permissionToggle(
                icon: Symbols.location_on_rounded,
                iconColor: AppColors.chart4,
                title: 'editProfile.ubicacion'.tr,
                subtitle: 'privacySecurity.usadaParaRegistrarSede'.tr,
                value: _locationPermission,
                onChanged: (v) => setState(() => _locationPermission = v),
              ),
              const SizedBox(height: AppSpace.s8),
              _permissionToggle(
                icon: Symbols.camera_alt_rounded,
                iconColor: AppColors.chart6,
                title: 'privacySecurity.camara'.tr,
                subtitle: 'privacySecurity.necesariaParaCapturarFotos'.tr,
                value: _cameraPermission,
                onChanged: (v) => setState(() => _cameraPermission = v),
              ),
              const SizedBox(height: AppSpace.s24),

              // ── Recopilación de datos ───────────────────────────────
              _sectionTitle('privacySecurity.recopilacionDatos'.tr),
              const SizedBox(height: AppSpace.s4),
              _infoText(
                  'privacySecurity.estosDatosNosAyudan'.tr),
              const SizedBox(height: AppSpace.s12),
              _permissionToggle(
                icon: Symbols.bar_chart_rounded,
                iconColor: AppColors.chart2,
                title: 'privacySecurity.analisisUso'.tr,
                subtitle: 'privacySecurity.estadisticasAnonimasSobreComo'.tr,
                value: _analyticsEnabled,
                onChanged: (v) => setState(() => _analyticsEnabled = v),
              ),
              const SizedBox(height: AppSpace.s8),
              _permissionToggle(
                icon: Symbols.bug_report_rounded,
                iconColor: AppColors.error,
                title: 'privacySecurity.reportesErrores'.tr,
                subtitle: 'privacySecurity.envioAutomaticoFallosPara'.tr,
                value: _crashReportsEnabled,
                onChanged: (v) => setState(() => _crashReportsEnabled = v),
              ),
              const SizedBox(height: AppSpace.s8),
              _permissionToggle(
                icon: Symbols.mail_outline_rounded,
                iconColor: AppColors.chart3,
                title: 'privacySecurity.correosMarketing'.tr,
                subtitle: 'privacySecurity.novedadesPromocionesActualizacio'.tr,
                value: _marketingEmails,
                onChanged: (v) => setState(() => _marketingEmails = v),
              ),
              const SizedBox(height: AppSpace.s24),

              // ── Comunidad ───────────────────────────────────────────
              _sectionTitle('menu.comunidad'.tr),
              const SizedBox(height: AppSpace.s12),
              _legalItem(
                icon: Symbols.block_rounded,
                title: 'privacySecurity.usuariosBloqueados'.tr,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const BlockedUsersScreen()),
                ),
              ),
              const SizedBox(height: AppSpace.s24),

              // ── Sesiones activas ────────────────────────────────────
              _sectionTitle('privacySecurity.sesionesActivas'.tr),
              const SizedBox(height: AppSpace.s4),
              _infoText(
                  'privacySecurity.revisaDispositivosDondeTienes'.tr),
              const SizedBox(height: AppSpace.s12),
              ..._activeSessions.map((s) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.s8),
                    child: _sessionCard(s),
                  )),
              const SizedBox(height: AppSpace.s4),
              _dangerButton(
                label: 'privacySecurity.cerrarSesionTodosDispositivos'.tr,
                icon: Symbols.logout_rounded,
                onTap: () => _confirmCloseAllSessions(context),
              ),
              const SizedBox(height: AppSpace.s24),

              // ── Documentos legales ──────────────────────────────────
              _sectionTitle('privacySecurity.documentosLegales'.tr),
              const SizedBox(height: AppSpace.s12),
              _legalItem(
                icon: Symbols.description_rounded,
                title: 'privacySecurity.politicaPrivacidad'.tr,
                onTap: () => _showComingSoon(context),
              ),
              const SizedBox(height: AppSpace.s8),
              _legalItem(
                icon: Symbols.gavel_rounded,
                title: 'register.terminosCondiciones'.tr,
                onTap: () => _showComingSoon(context),
              ),
              const SizedBox(height: AppSpace.s8),
              _legalItem(
                icon: Symbols.cookie_rounded,
                title: 'privacySecurity.politicaCookies'.tr,
                onTap: () => _showComingSoon(context),
              ),
              const SizedBox(height: AppSpace.s24),

              // ── Zona de peligro ─────────────────────────────────────
              _sectionTitle('privacySecurity.zonaPeligro'.tr),
              const SizedBox(height: AppSpace.s12),
              _dangerButton(
                label: 'privacySecurity.eliminarMiCuenta'.tr,
                icon: Symbols.delete_forever_rounded,
                onTap: () => _confirmDeleteAccount(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Widgets privados ────────────────────────────────────────────────

  Widget _sectionTitle(String text) {
    return Text(
      text,
      style: TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: AppType.body,
        color: AppColors.textPrimary,
      ),
    );
  }

  Widget _infoText(String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: AppType.label,
        color: AppColors.textSecondary,
        height: 1.5,
      ),
    );
  }

  Widget _securityBanner() {
    return Container(
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primaryFill, AppColors.primaryFill],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.white.withAlpha((0.2 * 255).round()),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: const Icon(Symbols.shield_rounded,
                color: AppColors.white, size: 26),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'privacySecurity.tuCuentaEstaProtegida'.tr,
                  style: TextStyle(
                    color: AppColors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: AppType.body,
                  ),
                ),
                SizedBox(height: AppSpace.s4),
                Text(
                  'privacySecurity.ultimaVerificacionSeguridadHoy'.tr,
                  style: TextStyle(
                    color: AppColors.secondary,
                    fontSize: AppType.label,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _permissionToggle({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.md),
          boxShadow: AppShadow.sm,
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: iconColor.withAlpha((0.12 * 255).round()),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Center(child: Icon(icon, color: iconColor, size: 20)),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: AppType.bodySm,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: AppType.caption,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            Switch(
              value: value,
              onChanged: onChanged,
              activeThumbColor: AppColors.primary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _sessionCard(_SessionItem session) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: session.isCurrent
              ? Border.all(color: AppColors.primary, width: 1.5)
              : null,
          boxShadow: AppShadow.sm,
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: session.isCurrent
                    ? AppColors.primary10
                    : AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(
                session.device.contains('iPhone') ||
                        session.device.contains('iPad')
                    ? Symbols.phone_iphone_rounded
                    : Symbols.laptop_mac_rounded,
                color: session.isCurrent
                    ? AppColors.primary
                    : AppColors.iconMuted,
                size: 22,
              ),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          session.device,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: AppType.bodySm,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (session.isCurrent) ...[
                        const SizedBox(width: AppSpace.s6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSpace.s6, vertical: AppSpace.s2),
                          decoration: BoxDecoration(
                            color: AppColors.primary10,
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: Text(
                            'privacySecurity.actual'.tr,
                            style: TextStyle(
                              fontSize: AppType.caption,
                              color: AppColors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpace.s2),
                  Text(
                    '${session.location} · ${session.lastActive}',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: AppType.caption,
                    ),
                  ),
                ],
              ),
            ),
            if (!session.isCurrent)
              IconButton(
                icon: Icon(Symbols.logout_rounded,
                    color: AppColors.error, size: 18),
                onPressed: () => _confirmCloseSession(context, session),
                tooltip: 'nav.cerrarSesion'.tr,
              ),
          ],
        ),
      ),
    );
  }

  Widget _legalItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          padding: const EdgeInsets.all(AppSpace.s16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            boxShadow: AppShadow.sm,
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary10,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child:
                    Center(child: Icon(icon, color: AppColors.primary, size: 20)),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: AppType.body,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Icon(Symbols.arrow_forward_ios_rounded,
                  size: 14, color: AppColors.iconMuted),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dangerButton({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.errorBg,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
          child: Row(
            children: [
              Icon(icon, color: AppColors.error, size: 20),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: AppType.bodySm,
                    color: AppColors.error,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Diálogos ─────────────────────────────────────────────────────

  void _showComingSoon(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      AppNotice.snackBar('privacySecurity.proximamenteDisponible'.tr),
    );
  }

  void _confirmCloseSession(BuildContext ctx, _SessionItem session) async {
    final confirmed = await AppDialog.destructive(
      ctx,
      title: 'privacySecurity.cerrarSesionRemota'.tr,
      message: 'privacySecurity.deseasCerrarSesion'.trParams({'a': '${session.device}'}),
      confirmLabel: 'nav.cerrarSesion'.tr,
      icon: Symbols.logout_rounded,
    );
    if (confirmed && mounted) {
      setState(() => _activeSessions.remove(session));
    }
  }

  /// POST /api/v1/auth/logout-all: cierra la sesión en TODOS los
  /// dispositivos, incluido este (AuthService lleva al login).
  void _confirmCloseAllSessions(BuildContext ctx) async {
    final confirmed = await AppDialog.destructive(
      ctx,
      title: 'privacySecurity.cerrarTodasSesiones'.tr,
      message: 'privacySecurity.cerraraSesionTodosTus'.tr,
      confirmLabel: 'privacySecurity.cerrarTodas'.tr,
      icon: Symbols.devices_rounded,
    );
    if (!confirmed || !mounted) return;
    final teamProvider = context.read<TeamProvider>();
    final result = await AuthService.instance.logoutAll();
    if (result['success'] == true) {
      teamProvider.clear();
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar(result['message'] as String? ??
              'privacySecurity.noPudieronCerrarSesiones'.tr),
      );
    }
  }

  void _confirmDeleteAccount(BuildContext ctx) {
    showDialog(
      context: ctx,
      builder: (dCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        title: Text('privacySecurity.eliminarCuenta'.tr,
            style: TextStyle(
                fontWeight: FontWeight.bold, color: AppColors.error)),
        content: Text(
            'privacySecurity.estaAccionEsIrreversible'.tr),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(),
            child: Text('comun.cancelar'.tr),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(dCtx).pop();
              _showComingSoon(ctx);
            },
            child: Text('privacySecurity.eliminar'.tr,
                style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
  }
}

// ── Modelo de sesión ──────────────────────────────────────────────────

class _SessionItem {
  final String device;
  final String location;
  final String lastActive;
  final bool isCurrent;

  const _SessionItem({
    required this.device,
    required this.location,
    required this.lastActive,
    required this.isCurrent,
  });
}
