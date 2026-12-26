import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../../../data/models/team.dart';
import '../../../data/providers/session_provider.dart';
import '../../../data/providers/team_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/user_avatar.dart';
import 'team_coaches_screen.dart';
import 'team_training_settings_screen.dart';

import '../../../shared/widgets/app_notice.dart';
import '../../../core/features/feature_keys.dart';
import '../../../shared/widgets/feature_lock.dart';
import '../../../shared/widgets/master_detail.dart';
import 'team_form_screen.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../data/providers/feature_provider.dart';
class TeamsScreen extends StatefulWidget {
  const TeamsScreen({super.key});

  @override
  State<TeamsScreen> createState() => _TeamsScreenState();
}

class _TeamsScreenState extends State<TeamsScreen> {
  String? _selectedTeamId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadTeams());
  }

  Future<void> _loadTeams() async {
    final session = context.read<SessionProvider>().session;
    if (session == null) return;
    await context.read<TeamProvider>().fetchTeams(session.userId);
  }

  // ── Scaffold ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final teamProvider = context.watch<TeamProvider>();

    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        centerTitle: false,
        leading: IconButton(tooltip: 'bn.volver'.tr,
          icon: Icon(Symbols.arrow_back_rounded, color: AppColors.textSecondary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'teams.misEquipos'.tr,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: AppType.titleSm,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: ResponsiveUtils.constrainedContainer(
          child: RefreshIndicator(
            onRefresh: _loadTeams,
            color: AppColors.primary,
            child: _buildBody(teamProvider),
          ),
        ),
      ),
    );
  }

  // ── Body según estado ─────────────────────────────────────────────────────

  Widget _buildBody(TeamProvider provider) {
    if (provider.isLoading) return _buildLoading();
    if (provider.hasError) return _buildError(provider.errorMessage);
    return _buildContent(provider.teams);
  }

  Widget _buildLoading() {
    return Center(
      child: CircularProgressIndicator(color: AppColors.primary),
    );
  }

  Widget _buildError(String? message) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: AppColors.errorBg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Symbols.wifi_off_rounded,
                      size: 36,
                      color: AppColors.error,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s20),
                  Text(
                    'teams.sinConexion'.tr,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: AppType.bodyLg,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s8),
                  Text(
                    message ?? 'organization.noPudieronCargarEquipos'.tr,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: AppType.bodySm,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s24),
                  SizedBox(
                    width: double.infinity,
                    child: AppButton.primary(onPressed: _loadTeams, icon: const Icon(Symbols.refresh_rounded), expand: true, child: Text(
                        'ic.reintentar'.tr,
                        style: TextStyle(fontWeight: FontWeight.bold),
                      )),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(List<Team> teams) {
    final bottomPad = MediaQuery.of(context).padding.bottom;

    return ListView(
      padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s20, AppSpace.s16, AppSpace.s16 + bottomPad),
      children: [
        // ── Encabezado de sección ────────────────────────────────────
        Row(
          children: [
            Text(
              'teams.equiposActivos'.tr,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: AppType.body,
                color: AppColors.textPrimary,
              ),
            ),
            const Spacer(),
            if (teams.isNotEmpty)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
                decoration: BoxDecoration(
                  color: AppColors.primary10,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                ),
                child: Text(
                  '${teams.length}',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: AppType.label,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpace.s12),

        // ── Lista o estado vacío ────────────────────────────────────
        if (teams.isEmpty)
          _buildEmptyState()
        else
          ...teams.map((team) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.s12),
                child: _TeamCard(
                  team: team,
                  isSelected: _selectedTeamId == team.teamId,
                  onTap: () {
                    setState(() => _selectedTeamId = team.teamId);
                    Navigator.of(context).pop(team);
                  },
                ),
              )),

        const SizedBox(height: AppSpace.s24),

        // ── Sección administración ──────────────────────────────────
        Text(
          'teams.administracion'.tr,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: AppType.body,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: AppSpace.s12),
        _AdminCard(
          title: 'nav.crearEquipo'.tr,
          subtitle: 'teams.registraNuevoEquipoBoccia'.tr,
          icon: Symbols.add_circle_rounded,
          onTap: () => _openTeamForm(),
        ),
        const SizedBox(height: AppSpace.s12),
        _AdminCard(
          title: 'nav.administrarEquipos'.tr,
          subtitle: 'teams.editaMiembrosConfiguracion'.tr,
          icon: Symbols.settings_rounded,
          onTap: () => _showManageTeamsSheet(teams),
        ),
        const SizedBox(height: AppSpace.s12),
        _AdminCard(
          title: 'teamCoaches.entrenadoresEquipo'.tr,
          subtitle: 'teams.invitaOtrosEntrenadoresTrabajar'.tr,
          icon: Symbols.sports_rounded,
          onTap: () => _openCoaches(teams),
        ),
        if (!context.watch<FeatureProvider>().isHidden(FeatureKeys.coachTrainingRules)) ...[
          const SizedBox(height: AppSpace.s12),
          _AdminCard(
            title: 'teamTrainingSettings.reglasEntrenamiento'.tr,
            subtitle: 'teams.ubicacionEscenarioFotosEvidencia'.tr,
            icon: Symbols.rule_rounded,
            onTap: () => _openTrainingRules(teams),
          ),
        ],
      ],
    );
  }

  // ── Crear / Editar equipo ─────────────────────────────────────────────────

  Future<void> _openTeamForm({Team? team}) async {
    // Ventana flotante en tablet y escritorio.
    final result = await openAdaptive<bool>(context, (_) => TeamFormScreen(team: team), maxWidth: 860);
    if (result == true && mounted) {
      await _loadTeams();
    }
  }

  Future<void> _openCoaches(List<Team> teams) async {
    if (teams.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(AppNotice.snackBar('teams.primeroCreaEquipo'.tr));
      return;
    }
    final selected = teams.where((t) => t.teamId == _selectedTeamId).firstOrNull ?? teams.first;
    final left = await openAdaptive<bool>(
      context,
      (_) => TeamCoachesScreen(teams: teams, initialTeam: selected),
      maxWidth: 720,
    );
    // Si salió de un equipo, la lista de equipos cambia.
    if (left == true && mounted) await _loadTeams();
  }

  Future<void> _openTrainingRules(List<Team> teams) async {
    if (!FeatureGate.check(context, FeatureKeys.coachTrainingRules)) return;
    if (teams.isEmpty) return;
    var team = teams.length == 1 ? teams.first : null;
    team ??= await showAppModal<Team>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          Padding(
            padding: EdgeInsets.fromLTRB(AppSpace.s20, 0, AppSpace.s20, AppSpace.s8),
            child: Text('teams.equipo'.tr, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodyLg)),
          ),
          for (final t in teams)
            ListTile(
              leading: Icon(Symbols.groups_rounded, color: AppColors.primary),
              title: Text(t.nameTeam),
              trailing: const Icon(Symbols.chevron_right_rounded),
              onTap: () => Navigator.pop(ctx, t),
            ),
        ]),
      ),
    );
    if (team == null || !mounted) return;
    await openAdaptive<void>(context, (_) => TeamTrainingSettingsScreen(team: team!));
  }

  void _showManageTeamsSheet(List<Team> teams) {
    if (teams.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar('teams.aunNoTienesEquipos'.tr),
      );
      return;
    }
    showAppModal(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: AppSpace.s8),
              Padding(
                padding: EdgeInsets.all(AppSpace.s16),
                child: Text(
                  'eq.editarTitulo'.tr,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: AppType.bodyLg,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Divider(height: 1, color: AppColors.border),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: teams.length,
                  itemBuilder: (_, i) {
                    final team = teams[i];
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppColors.primary10,
                        child: Text(
                          team.nameTeam.isNotEmpty
                              ? team.nameTeam[0].toUpperCase()
                              : '?',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      title: Text(
                        team.nameTeam,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'teams.integrantes'.trParams({'a': '${team.memberCount}'}),
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: AppType.label,
                        ),
                      ),
                      trailing: Icon(Symbols.edit_rounded,
                          color: AppColors.primary, size: 20),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _openTeamForm(team: team);
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpace.s8),
            ],
          ),
        );
      },
    );
  }

  // ── Estado vacío ──────────────────────────────────────────────────────────

  Widget _buildEmptyState() {
    return Container(
      margin: const EdgeInsets.only(top: AppSpace.s8, bottom: AppSpace.s8),
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s48, horizontal: AppSpace.s24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: AppColors.surfaceVariant,
          width: 1.5,
          style: BorderStyle.solid,
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppColors.primary10,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Symbols.group_off_rounded,
              size: 34,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: AppSpace.s16),
          Text(
            'teams.sinEquipoAsignado'.tr,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.bold,
              fontSize: AppType.body,
            ),
          ),
          const SizedBox(height: AppSpace.s8),
          Text(
            'teams.aunNoTienesNingun'.tr,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: AppType.bodySm,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Tarjeta de equipo ─────────────────────────────────────────────────────

class _TeamCard extends StatelessWidget {
  final Team team;
  final bool isSelected;
  final VoidCallback onTap;

  const _TeamCard({
    required this.team,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(AppSpace.s16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: isSelected
              ? Border.all(color: AppColors.primary, width: 2)
              : Border.all(color: AppColors.border, width: 1),
          boxShadow: AppShadow.sm,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Avatar
            _buildAvatar(),
            const SizedBox(width: AppSpace.s12),

            // Info principal
            Expanded(child: _buildInfo()),

            const SizedBox(width: AppSpace.s12),

            // Contador de miembros + check
            _buildTrailing(),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatar() {
    if (team.image != null && team.image!.isNotEmpty) {
      return AppImage(
        source: team.image,
        width: 52,
        height: 52,
        borderRadius: BorderRadius.circular(AppRadius.md),
        fallback: _fallback(),
      );
    }
    return _fallback();
  }

  Widget _fallback() {
    final initial =
        team.nameTeam.isNotEmpty ? team.nameTeam[0].toUpperCase() : '?';
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: AppColors.primary10,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Center(
        child: Text(
          initial,
          style: TextStyle(
            color: AppColors.primary,
            fontWeight: FontWeight.bold,
            fontSize: AppType.title,
          ),
        ),
      ),
    );
  }

  Widget _buildInfo() {
    final location = [team.country, team.region]
        .where((s) => s != null && s.isNotEmpty)
        .join(' · ');
    final categories = team.enabledCategories;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          team.nameTeam,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: AppType.body,
            color: AppColors.textPrimary,
          ),
        ),
        if (location.isNotEmpty) ...[
          const SizedBox(height: AppSpace.s2),
          Row(
            children: [
              Icon(Symbols.location_on_rounded,
                  size: 12, color: AppColors.iconMuted),
              const SizedBox(width: AppSpace.s2),
              Flexible(
                child: Text(
                  location,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: AppType.label,
                  ),
                ),
              ),
            ],
          ),
        ],
        if (categories.isNotEmpty) ...[
          const SizedBox(height: AppSpace.s8),
          Wrap(
            spacing: AppSpace.s4,
            runSpacing: AppSpace.s4,
            children: categories.map((c) => _CategoryChip(label: c)).toList(),
          ),
        ],
      ],
    );
  }

  Widget _buildTrailing() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (isSelected)
          Icon(Symbols.check_circle_rounded, fill: 1,
              color: AppColors.primary, size: 26)
        else ...[
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Symbols.group_rounded,
                    size: 14, color: AppColors.iconMuted),
                const SizedBox(width: AppSpace.s4),
                Text(
                  '${team.memberCount}',
                  style: TextStyle(
                    fontSize: AppType.label,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

// ── Chip de categoría ─────────────────────────────────────────────────────

class _CategoryChip extends StatelessWidget {
  final String label;
  const _CategoryChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s2),
      decoration: BoxDecoration(
        color: AppColors.primary10,
        borderRadius: BorderRadius.circular(AppRadius.xs),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: AppColors.primary,
          fontSize: AppType.caption,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

// ── Tarjeta de administración ─────────────────────────────────────────────

class _AdminCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const _AdminCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(AppSpace.s16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border, width: 1),
          boxShadow: AppShadow.sm,
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.primary10,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Center(
                child: Icon(icon, color: AppColors.primary, size: 22),
              ),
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
                      fontSize: AppType.body,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: AppType.label,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Symbols.arrow_forward_ios_rounded,
              size: 14,
              color: AppColors.iconMuted,
            ),
          ],
        ),
      ),
    );
  }
}
