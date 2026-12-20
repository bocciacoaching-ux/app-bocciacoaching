import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/models/team.dart';
import '../../data/providers/team_provider.dart';
import '../../data/providers/session_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/routes/app_routes.dart';
import 'user_avatar.dart';

import 'app_notice.dart';
import '../../core/theme/app_dimens.dart';
import 'app_button.dart';

/// Modelo de datos para un equipo en el selector (legacy / datos estáticos).
class TeamOption {
  final String name;
  final String country;
  final String flag;
  final String subtitle;
  final int athletes;

  const TeamOption({
    required this.name,
    required this.country,
    required this.flag,
    required this.subtitle,
    required this.athletes,
  });
}

/// End-drawer de cambio de equipo, compartido por todas las pantallas.
///
/// Obtiene los equipos directamente del [TeamProvider] (datos reales de la API).
///
/// Parámetros:
/// - [onTeamSelected]  → callback con el [Team] seleccionado;
///                       cierra el drawer automáticamente.
/// - [showAdminSection]→ si es `true` muestra la sección "Administración"
///                       con las opciones de crear y administrar equipos.
///                       Por defecto es `true`.
/// - [onLeaveTeam]     → callback que se ejecuta cuando un atleta pulsa
///                       "Abandonar equipo". Si es `null` no se muestra.
class TeamEndDrawer extends StatelessWidget {
  final ValueChanged<Team> onTeamSelected;
  final bool showAdminSection;
  final VoidCallback? onLeaveTeam;

  const TeamEndDrawer({
    super.key,
    required this.onTeamSelected,
    this.showAdminSection = true,
    this.onLeaveTeam,
  });

  @override
  Widget build(BuildContext context) {
    final teamProvider = context.watch<TeamProvider>();
    final teams = teamProvider.teams;
    final selectedTeam = teamProvider.selectedTeam;

    return Drawer(
      backgroundColor: AppColors.background,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Header ────────────────────────────────────────────────
            Container(
              color: AppColors.surface,
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.s20, AppSpace.s20, AppSpace.s8, AppSpace.s20),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.primary10,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Icon(
                      Icons.group_outlined,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: AppSpace.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cambiar equipo',
                          style: TextStyle(
                            fontSize: AppType.bodyLg,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textStrong,
                          ),
                        ),
                        Text(
                          'Selecciona tu equipo activo',
                          style: TextStyle(
                              fontSize: AppType.label,
                              color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close,
                        color: AppColors.textPrimary, size: 20),
                  ),
                ],
              ),
            ),
            // ── Línea de acento ───────────────────────────────────────
            Container(height: 3, color: AppColors.primaryFill),

            // ── Lista ─────────────────────────────────────────────────
            Expanded(
              child: teamProvider.isLoading
                  ? Center(
                      child:
                          CircularProgressIndicator(color: AppColors.primary),
                    )
                  : teams.isEmpty
                      ? _buildEmptyTeams(context)
                      : ListView(
                          padding: const EdgeInsets.only(
                              top: AppSpace.s20, bottom: AppSpace.s16),
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                  AppSpace.s16, 0, AppSpace.s16, AppSpace.s8),
                              child: Text(
                                'EQUIPOS ACTIVOS',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: AppType.label,
                                  color: AppColors.textSecondary,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ),
                            ...teams.map((team) => _TeamItem(
                                  team: team,
                                  isSelected:
                                      selectedTeam?.teamId == team.teamId,
                                  onTap: () {
                                    Navigator.of(context).pop();
                                    onTeamSelected(team);
                                  },
                                  onEdit: showAdminSection
                                      ? () async {
                                          Navigator.of(context).pop();
                                          final result =
                                              await Navigator.of(context)
                                                  .pushNamed(
                                            AppRoutes.teamForm,
                                            arguments: team,
                                          );
                                          if (result == true &&
                                              context.mounted) {
                                            final session = context
                                                .read<SessionProvider>()
                                                .session;
                                            if (session != null) {
                                              context
                                                  .read<TeamProvider>()
                                                  .fetchTeams(session.userId);
                                            }
                                          }
                                        }
                                      : null,
                                )),
                            if (showAdminSection) ...[
                              const SizedBox(height: AppSpace.s24),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                    AppSpace.s16, 0, AppSpace.s16, AppSpace.s8),
                                child: Text(
                                  'ADMINISTRACIÓN',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: AppType.label,
                                    color: AppColors.textSecondary,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                              ),
                              _AdminItem(
                                icon: Icons.add_circle_outline,
                                label: 'Crear nuevo equipo',
                                onTap: () async {
                                  Navigator.of(context).pop();
                                  final result = await Navigator.of(context)
                                      .pushNamed(AppRoutes.teamForm);
                                  if (result == true && context.mounted) {
                                    final session =
                                        context.read<SessionProvider>().session;
                                    if (session != null) {
                                      context
                                          .read<TeamProvider>()
                                          .fetchTeams(session.userId);
                                    }
                                  }
                                },
                              ),
                              _AdminItem(
                                icon: Icons.settings_outlined,
                                label: 'Administrar equipos',
                                onTap: () {
                                  Navigator.of(context).pop();
                                  Navigator.of(context).pushNamed('/teams');
                                },
                              ),
                            ],
                            // ── Opciones de atleta (abandonar equipo) ──
                            if (!showAdminSection && selectedTeam != null) ...[
                              const SizedBox(height: AppSpace.s24),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                    AppSpace.s16, 0, AppSpace.s16, AppSpace.s8),
                                child: Text(
                                  'OPCIONES',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: AppType.label,
                                    color: AppColors.textSecondary,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                              ),
                              _AdminItem(
                                icon: Icons.exit_to_app_rounded,
                                label: 'Abandonar equipo',
                                isDanger: true,
                                onTap: () {
                                  Navigator.of(context).pop();
                                  if (onLeaveTeam != null) {
                                    onLeaveTeam!();
                                  } else {
                                    _showLeaveTeamDialog(context, selectedTeam);
                                  }
                                },
                              ),
                            ],
                          ],
                        ),
            ),
          ],
        ),
      ),
    );
  }

  void _showLeaveTeamDialog(BuildContext context, Team team) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        title: const Text(
          'Abandonar equipo',
          style:
              TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.titleSm),
        ),
        content: Text(
          '¿Estás seguro de que deseas abandonar el equipo '
          '"${team.nameTeam}"? Esta acción no se puede deshacer.',
          style:
              TextStyle(fontSize: AppType.body, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          AppButton.danger(
              onPressed: () {
                Navigator.of(ctx).pop();
                // TODO: Llamar al endpoint de la API para abandonar el equipo.
                ScaffoldMessenger.of(context).showSnackBar(
                  AppNotice.snackBar(
                      'Has abandonado el equipo "${team.nameTeam}"'),
                );
              },
              child: const Text('Abandonar')),
        ],
      ),
    );
  }

  Widget _buildEmptyTeams(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.primary10,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.group_off_rounded,
                size: 34,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: AppSpace.s16),
            Text(
              'Sin equipos',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: AppType.body,
              ),
            ),
            const SizedBox(height: AppSpace.s8),
            Text(
              showAdminSection
                  ? 'Aún no tienes equipos asignados.\nCrea uno para empezar.'
                  : 'Cuando tu entrenador te invite,\nverás la invitación en tus notificaciones.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: AppType.bodySm,
                height: 1.5,
              ),
            ),
            if (showAdminSection) ...[
              const SizedBox(height: AppSpace.s24),
              SizedBox(
                width: double.infinity,
                child: AppButton.primary(
                    onPressed: () async {
                      Navigator.of(context).pop();
                      final result = await Navigator.of(context)
                          .pushNamed(AppRoutes.teamForm);
                      if (result == true && context.mounted) {
                        final session = context.read<SessionProvider>().session;
                        if (session != null) {
                          context
                              .read<TeamProvider>()
                              .fetchTeams(session.userId);
                        }
                      }
                    },
                    icon: const Icon(Icons.add, size: 18),
                    child: const Text('Crear nuevo equipo')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Ítem de equipo ─────────────────────────────────────────────────────────
class _TeamItem extends StatelessWidget {
  final Team team;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback? onEdit;

  const _TeamItem({
    required this.team,
    required this.isSelected,
    required this.onTap,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final place = [team.country, team.region]
        .where((s) => s != null && s.isNotEmpty)
        .join(' · ');
    final count = team.memberCount;
    final athletes = '$count ${count == 1 ? 'atleta' : 'atletas'}';
    final detail = [place, athletes].where((s) => s.isNotEmpty).join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.s12, vertical: AppSpace.s2),
      child: Row(
        children: [
          // Elegir el equipo: toda la fila (salvo el lápiz).
          Expanded(
            child: Semantics(
              button: true,
              selected: isSelected,
              label: '${team.nameTeam}, $detail'
                  '${isSelected ? '. Equipo activo' : ''}',
              excludeSemantics: true,
              child: Material(
                color: isSelected ? AppColors.surface : Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  side: BorderSide(
                    color: isSelected ? AppColors.border : Colors.transparent,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpace.s12),
                    child: Row(
                      children: [
                        _buildAvatar(),
                        const SizedBox(width: AppSpace.s12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                team.nameTeam,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: AppType.body,
                                  height: 1.25,
                                  color: AppColors.textStrong,
                                ),
                              ),
                              const SizedBox(height: AppSpace.s2),
                              // Lugar y número de atletas en líneas propias,
                              // para que no se corte en medio del «·».
                              for (final line in [place, athletes])
                                if (line.isNotEmpty)
                                  Text(
                                    line,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: AppType.label,
                                      height: 1.35,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpace.s8),
                        isSelected
                            ? Icon(Icons.check_circle,
                                color: AppColors.primary, size: 22)
                            : Icon(Icons.radio_button_unchecked,
                                color: AppColors.iconMuted, size: 22),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Editar: botón aparte de 44 px, separado del círculo.
          if (onEdit != null) ...[
            const SizedBox(width: AppSpace.s4),
            IconButton(
              onPressed: onEdit,
              tooltip: 'Editar ${team.nameTeam}',
              constraints: const BoxConstraints.tightFor(width: 44, height: 44),
              icon: Icon(Icons.edit_outlined,
                  color: AppColors.textSecondary, size: 20),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAvatar() {
    if (team.image != null && team.image!.isNotEmpty) {
      return AppImage(
        source: team.image,
        width: 36,
        height: 36,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        fallback: _fallbackAvatar(),
      );
    }
    return _fallbackAvatar();
  }

  Widget _fallbackAvatar() {
    // Sin logo: la bandera del país del equipo; si no tiene país, la inicial.
    final flag = team.flag;
    if (flag.isNotEmpty) {
      return Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Text(flag,
            style: const TextStyle(fontSize: AppType.title, height: 1)),
      );
    }
    final initial =
        team.nameTeam.isNotEmpty ? team.nameTeam[0].toUpperCase() : '?';
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: isSelected ? AppColors.primary10 : AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Center(
        child: Text(
          initial,
          style: TextStyle(
            color: isSelected ? AppColors.primary : AppColors.textSecondary,
            fontWeight: FontWeight.w600,
            fontSize: AppType.bodyLg,
          ),
        ),
      ),
    );
  }
}

// ── Ítem de administración ─────────────────────────────────────────────────
class _AdminItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isDanger;

  const _AdminItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isDanger = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color accentColor = isDanger ? AppColors.error : AppColors.primary;
    final Color bgColor = isDanger ? AppColors.errorBg : AppColors.primary10;

    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.s12, vertical: AppSpace.s4),
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.s12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Center(
                    child: Icon(icon, color: accentColor, size: 20),
                  ),
                ),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: AppType.body,
                      color: isDanger ? AppColors.error : AppColors.textPrimary,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 20, color: accentColor),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
