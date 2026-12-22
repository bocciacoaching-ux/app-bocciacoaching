import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/organization_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../core/utils/navigation_helper.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_dialog.dart';
import 'entity_widgets.dart';
import 'entity_members_tab.dart';
import 'entity_performance_tab.dart';
import 'entity_teams_tab.dart';

/// Inicio del administrador de una entidad (federación, liga, club):
/// Inicio, Miembros, Equipos, Rendimiento y Perfil. En el teléfono las
/// secciones van abajo; en tablet y escritorio, a la izquierda.
class EntityShellScreen extends StatefulWidget {
  const EntityShellScreen({super.key});

  @override
  State<EntityShellScreen> createState() => _EntityShellScreenState();
}

class _EntityShellScreenState extends State<EntityShellScreen> {
  final _service = OrganizationService.instance;
  List<OrgSummary>? _orgs;
  String? _error;
  int _orgIndex = 0;
  int _tab = 0;
  int _reload = 0;

  static const _tabs = [
    (Icons.home_outlined, Icons.home_rounded, 'Inicio'),
    (Icons.groups_2_outlined, Icons.groups_2_rounded, 'Miembros'),
    (Icons.flag_outlined, Icons.flag_rounded, 'Equipos'),
    (Icons.insights_outlined, Icons.insights_rounded, 'Rendimiento'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Perfil'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await _service.mine();
    if (!mounted) return;
    setState(() {
      _error = r.error;
      _orgs = r.data ?? _orgs;
      if (_orgIndex >= (_orgs?.length ?? 0)) _orgIndex = 0;
    });
  }

  OrgSummary? get _org => (_orgs == null || _orgs!.isEmpty) ? null : _orgs![_orgIndex];

  /// Cambios en una sección (invitar, crear equipo...) refrescan las demás.
  void _changed() {
    setState(() => _reload++);
    _load();
  }

  void _goTo(int tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) {
    final org = _org;
    final wide = MediaQuery.sizeOf(context).width >= 720;
    Widget body;
    if (_orgs == null) {
      body = Center(
        child: _error == null
            ? CircularProgressIndicator(color: AppColors.primary)
            : EntityError(message: _error!, onRetry: _load),
      );
    } else if (org == null && _tab != 4) {
      body = const EntityEmpty(
        icon: Icons.account_balance_outlined,
        title: 'Aún no administras ninguna entidad',
        text: 'Cuando el equipo de Boccia Coaching te asigne una federación, liga o club, aparecerá aquí.',
      );
    } else if (_tab == 4 || org == null) {
      body = const _EntityProfileTab();
    } else {
      body = switch (_tab) {
        0 => EntityHomeTab(key: ValueKey('home-${org.id}-$_reload'), org: org, onNavigate: _goTo, onChanged: _changed),
        1 => EntityMembersTab(key: ValueKey('members-${org.id}-$_reload'), org: org, onChanged: _changed),
        2 => EntityTeamsTab(key: ValueKey('teams-${org.id}-$_reload'), org: org, onChanged: _changed),
        _ => EntityPerformanceTab(key: ValueKey('perf-${org.id}'), org: org),
      };
    }

    final header = _Header(
      orgs: _orgs ?? const [],
      index: _orgIndex,
      title: _tabs[_tab].$3,
      onPick: (i) => setState(() => _orgIndex = i),
    );

    if (wide) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Row(children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.headerGradientTop, AppColors.headerGradientBottom],
              ),
            ),
            child: SafeArea(
              right: false,
              child: NavigationRail(
                backgroundColor: Colors.transparent,
                extended: MediaQuery.sizeOf(context).width >= 1100,
                minExtendedWidth: 210,
                selectedIndex: _tab,
                onDestinationSelected: _goTo,
                indicatorColor: AppColors.white.withValues(alpha: 0.16),
                selectedIconTheme: IconThemeData(color: AppColors.white),
                unselectedIconTheme: IconThemeData(color: AppColors.white.withValues(alpha: 0.7)),
                selectedLabelTextStyle: TextStyle(color: AppColors.white, fontWeight: FontWeight.w700),
                unselectedLabelTextStyle: TextStyle(color: AppColors.white.withValues(alpha: 0.75)),
                labelType: MediaQuery.sizeOf(context).width >= 1100 ? NavigationRailLabelType.none : NavigationRailLabelType.all,
                destinations: [
                  for (final t in _tabs)
                    NavigationRailDestination(icon: Icon(t.$1), selectedIcon: Icon(t.$2), label: Text(t.$3)),
                ],
              ),
            ),
          ),
          Expanded(child: Column(children: [header, Expanded(child: body)])),
        ]),
      );
    }
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(children: [header, Expanded(child: body)]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _goTo,
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.primaryContainer,
        destinations: [
          for (final t in _tabs) NavigationDestination(icon: Icon(t.$1), selectedIcon: Icon(t.$2), label: t.$3),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final List<OrgSummary> orgs;
  final int index;
  final String title;
  final ValueChanged<int> onPick;

  const _Header({required this.orgs, required this.index, required this.title, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final org = orgs.isEmpty ? null : orgs[index];
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.headerGradientTop, AppColors.headerGradientBottom],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s12, AppSpace.s20, AppSpace.s16),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  org == null ? 'Entidad' : '${orgKindLabel(org.kind)} · ${org.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.white.withValues(alpha: 0.8), fontSize: AppType.label),
                ),
                const SizedBox(height: AppSpace.s2),
                Text(title,
                    style: TextStyle(color: AppColors.white, fontSize: AppType.title, fontWeight: FontWeight.w800)),
              ]),
            ),
            if (orgs.length > 1)
              PopupMenuButton<int>(
                tooltip: 'Cambiar de entidad',
                icon: Icon(Icons.swap_horiz_rounded, color: AppColors.white),
                onSelected: onPick,
                itemBuilder: (_) => [
                  for (var i = 0; i < orgs.length; i++) PopupMenuItem(value: i, child: Text(orgs[i].name)),
                ],
              ),
          ]),
        ),
      ),
    );
  }
}

// ── Inicio ──────────────────────────────────────────────────────────

class EntityHomeTab extends StatefulWidget {
  final OrgSummary org;
  final ValueChanged<int> onNavigate;
  final VoidCallback onChanged;

  const EntityHomeTab({super.key, required this.org, required this.onNavigate, required this.onChanged});

  @override
  State<EntityHomeTab> createState() => _EntityHomeTabState();
}

class _EntityHomeTabState extends State<EntityHomeTab> {
  OrgHome? _home;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await OrganizationService.instance.home(widget.org.id);
    if (!mounted) return;
    setState(() {
      _home = r.data ?? _home;
      _error = r.error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final h = _home;
    if (h == null) {
      return Center(
        child: _error == null ? CircularProgressIndicator(color: AppColors.primary) : EntityError(message: _error!, onRetry: _load),
      );
    }
    final o = h.organization;
    final k = h.kpis;
    return RefreshIndicator(
      onRefresh: _load,
      child: EntityPage(children: [
        EntitySectionTitle(
          'Tu paquete${o.planName == null ? '' : ' · ${o.planName}'}'
          '${o.endsAt == null ? '' : ' · vence ${entityDate(o.endsAt!)}'}',
        ),
        if (!o.isCurrent)
          const EntityNotice(
            tone: EntityTone.warning,
            text: 'El paquete no está vigente: los miembros usan su plan propio y no puedes invitar. Escríbenos para renovarlo.',
          ),
        Row(children: [
          Expanded(child: QuotaCard(label: 'Entrenadores', used: o.coachesUsed, total: o.coachSeats)),
          const SizedBox(width: AppSpace.s12),
          Expanded(child: QuotaCard(label: 'Atletas', used: o.athletesUsed, total: o.athleteSeats)),
        ]),
        const SizedBox(height: AppSpace.s12),
        Row(children: [
          Expanded(
            child: AppButton.primary(
              onPressed: o.isCurrent ? () => showInviteMemberDialog(context, o, onDone: widget.onChanged) : null,
              icon: const Icon(Icons.person_add_alt_1_outlined),
              expand: true,
              child: const Text('Invitar'),
            ),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: AppButton.secondary(
              onPressed: () => widget.onNavigate(2),
              icon: const Icon(Icons.add_rounded),
              expand: true,
              child: const Text('Crear equipo'),
            ),
          ),
        ]),
        EntitySectionTitle('Últimos ${k.days} días'),
        KpiGrid(kpis: k),
        if (h.pendingInvitations > 0 || h.athletesWithoutTeam > 0) ...[
          const SizedBox(height: AppSpace.s12),
          if (h.pendingInvitations > 0)
            EntityNotice(
              tone: EntityTone.info,
              text: '${h.pendingInvitations} ${h.pendingInvitations == 1 ? 'invitación pendiente' : 'invitaciones pendientes'}.',
              action: TextButton(onPressed: () => widget.onNavigate(1), child: const Text('Ver')),
            ),
          if (h.athletesWithoutTeam > 0)
            EntityNotice(
              tone: EntityTone.warning,
              text: '${h.athletesWithoutTeam} ${h.athletesWithoutTeam == 1 ? 'atleta sin equipo' : 'atletas sin equipo'}.',
              action: TextButton(onPressed: () => widget.onNavigate(2), child: const Text('Asignar')),
            ),
        ],
        const EntitySectionTitle('Equipos'),
        if (h.teams.isEmpty)
          const EntityEmpty(
            icon: Icons.flag_outlined,
            title: 'Aún no hay equipos',
            text: 'Crea un equipo, asígnale un entrenador y agrega atletas de la entidad.',
            compact: true,
          )
        else
          EntityCard(
            child: Column(children: [
              for (final t in h.teams)
                EntityListTile(
                  leading: EntityAvatar(text: t.name),
                  title: t.name,
                  subtitle: '${t.coachName == null ? 'Sin entrenador' : 'Entr. ${t.coachName}'} · '
                      '${t.athleteCount} ${t.athleteCount == 1 ? 'atleta' : 'atletas'}',
                  trailing: t.coachName == null ? const EntityTag(text: 'Asignar', tone: EntityTone.warning) : null,
                  onTap: () => widget.onNavigate(2),
                ),
            ]),
          ),
      ]),
    );
  }
}

// ── Perfil ──────────────────────────────────────────────────────────

class _EntityProfileTab extends StatelessWidget {
  const _EntityProfileTab();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SessionProvider>();
    final s = provider.session;
    final others = provider.availableRoleIds.where((r) => r != AppConstants.roleEntityId).toList();
    return EntityPage(children: [
      EntityCard(
        child: Row(children: [
          EntityAvatar(text: s?.fullName ?? '?', size: 52),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s?.fullName ?? '', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.bodyLg)),
              Text(s?.email ?? '', style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm)),
              const SizedBox(height: AppSpace.s4),
              const EntityTag(text: 'Administrador de entidad', tone: EntityTone.info),
            ]),
          ),
        ]),
      ),
      if (others.isNotEmpty) ...[
        const EntitySectionTitle('Usar la app como'),
        for (final r in others)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.s8),
            child: EntityCard(
              child: EntityListTile(
                leading: Icon(r == AppConstants.roleCoachId ? Icons.sports_outlined : Icons.directions_run_rounded,
                    color: AppColors.primary),
                title: r == AppConstants.roleCoachId ? 'Entrenador' : 'Deportista',
                subtitle: 'Cambiar de rol',
                onTap: () async {
                  final label = r == AppConstants.roleCoachId ? 'entrenador' : 'deportista';
                  final ok = await AppDialog.confirm(context,
                      title: 'Cambiar a $label',
                      message: 'Verás la app como $label. Puedes volver desde tu perfil.',
                      confirmLabel: 'Cambiar',
                      icon: Icons.swap_horiz_rounded);
                  if (!ok || !context.mounted) return;
                  if (await context.read<SessionProvider>().switchRole(r) && context.mounted) {
                    NavigationHelper.restartAtDashboard(context);
                  }
                },
              ),
            ),
          ),
      ],
      const SizedBox(height: AppSpace.s16),
      AppButton.secondary(
        onPressed: () async {
          final ok = await AppDialog.confirm(context,
              title: 'Cerrar sesión', message: '¿Quieres salir de tu cuenta?', confirmLabel: 'Salir', icon: Icons.logout_rounded);
          if (ok) await AuthService.instance.logout();
        },
        icon: const Icon(Icons.logout_rounded),
        expand: true,
        child: const Text('Cerrar sesión'),
      ),
    ]);
  }
}
