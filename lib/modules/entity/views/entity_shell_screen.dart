import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../../core/i18n/i18n_dates.dart';
import '../../../core/services/organization_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../core/utils/menu_navigation.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/notification_ui.dart';
import '../../../shared/widgets/profile_menu_button.dart';
import '../../coach/widgets/coach_dashboard_widgets.dart';
import '../../shared/views/athlete_evaluation_history_screen.dart';
import '../../shared/views/competitions_screen.dart';
import '../../shared/widgets/stats_layout.dart';
import 'entity_announcements.dart';
import 'entity_members_tab.dart';
import 'entity_performance_tab.dart';
import 'entity_profile_tab.dart';
import 'entity_teams_tab.dart';
import 'entity_widgets.dart';

/// Inicio del administrador de una entidad (federación, liga, club), con la
/// misma estructura que el resto de la app: menú lateral (Inicio, Miembros,
/// Equipos, Rendimiento y Comunidad), barra blanca con el selector de la
/// entidad, notificaciones y perfil.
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
  bool _initialTabApplied = false;

  static List<String> get _titles =>
      ['menu.inicio'.tr, 'menu.miembros'.tr, 'menu.equipos'.tr, 'menu.rendimiento'.tr, 'ent.perfil'.tr];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialTabApplied) return;
    _initialTabApplied = true;
    _tab = DashboardTab.initialIndexOf(context).clamp(0, 4);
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

  AppDrawerRoute get _route => switch (_tab) {
        1 => AppDrawerRoute.entidadMiembros,
        2 => AppDrawerRoute.entidadEquipos,
        3 => AppDrawerRoute.entidadRendimiento,
        4 => AppDrawerRoute.entidadPerfil,
        _ => AppDrawerRoute.inicio,
      };

  Future<void> _pickOrg() async {
    final orgs = _orgs ?? const [];
    if (orgs.length < 2) return;
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('ent.cambiarEntidad'.tr),
        children: [
          for (var i = 0; i < orgs.length; i++)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, i),
              child: Text(orgs[i].name, style: TextStyle(fontWeight: i == _orgIndex ? FontWeight.w700 : FontWeight.w400)),
            ),
        ],
      ),
    );
    if (picked != null && mounted) setState(() => _orgIndex = picked);
  }

  @override
  Widget build(BuildContext context) {
    final org = _org;
    Widget body;
    if (_orgs == null) {
      body = Center(
        child: _error == null
            ? CircularProgressIndicator(color: AppColors.primary)
            : EntityError(message: _error!, onRetry: _load),
      );
    } else if (org == null) {
      body = EntityEmpty(
        icon: Symbols.account_balance_rounded,
        title: 'ent.sinEntidadTitulo'.tr,
        text: 'ent.sinEntidadTexto'.tr,
      );
    } else {
      body = switch (_tab) {
        1 => EntityMembersTab(key: ValueKey('members-${org.id}-$_reload'), org: org, onChanged: _changed),
        2 => EntityTeamsTab(key: ValueKey('teams-${org.id}-$_reload'), org: org, onChanged: _changed),
        3 => EntityPerformanceTab(key: ValueKey('perf-${org.id}'), org: org),
        4 => EntityProfileTab(key: ValueKey('profile-${org.id}'), org: org, onSaved: _load),
        _ => EntityHomeTab(key: ValueKey('home-${org.id}-$_reload'), org: org, onNavigate: _goTo, onChanged: _changed),
      };
    }

    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: !AppScaffold.usesPersistentDrawer(context),
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        titleSpacing: AppSpace.s8,
        title: _OrgChip(
          name: org?.name ?? 'ent.entidad'.tr,
          overline: org == null ? 'ent.entidad'.tr : '${orgKindTr(org.kind)} · ${_titles[_tab]}',
          canSwitch: (_orgs?.length ?? 0) > 1,
          logo: org?.logo,
          onTap: _pickOrg,
        ),
        actions: [
          NotificationBell(),
          const ProfileMenuButton(),
          const SizedBox(width: AppSpace.s8),
        ],
      ),
      drawer: AppDrawer(activeRoute: _route, onEntitySection: _goTo),
      body: SafeArea(top: false, bottom: false, child: body),
    );
  }
}

/// Selector de la entidad en la barra, con el mismo aspecto que el selector de equipo.
class _OrgChip extends StatelessWidget {
  final String name;
  final String overline;
  final bool canSwitch;
  final String? logo;
  final VoidCallback onTap;
  const _OrgChip({required this.name, required this.overline, required this.canSwitch, required this.onTap, this.logo});

  ImageProvider? get _logoImage {
    final data = logo;
    if (data == null || data.isEmpty) return null;
    final comma = data.indexOf(',');
    try {
      return MemoryImage(base64Decode(comma >= 0 ? data.substring(comma + 1) : data));
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
        button: canSwitch,
        label: '${'ent.entidad'.tr}: $name${canSwitch ? '. ${'ent.cambiarEntidadCorto'.tr}' : ''}',
        excludeSemantics: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Material(
            color: AppColors.surface,
            shape: StadiumBorder(side: BorderSide(color: AppColors.border)),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: canSwitch ? onTap : null,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.s4, AppSpace.s4, AppSpace.s12, AppSpace.s4),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: AppColors.primary10,
                      shape: BoxShape.circle,
                      image: _logoImage == null ? null : DecorationImage(image: _logoImage!, fit: BoxFit.cover),
                    ),
                    child: _logoImage != null ? null : Icon(Symbols.account_balance_rounded, size: 18, color: AppColors.primary),
                  ),
                  const SizedBox(width: AppSpace.s8),
                  Flexible(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(overline, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                      Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                    ]),
                  ),
                  if (canSwitch) ...[
                    const SizedBox(width: AppSpace.s4),
                    Icon(Symbols.expand_more_rounded, size: 20, color: AppColors.iconMuted),
                  ],
                ]),
              ),
            ),
          ),
        ),
      );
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
  OrgPerformance? _perf;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final service = OrganizationService.instance;
    final homeF = service.home(widget.org.id);
    final perfF = service.performance(widget.org.id);
    final home = await homeF;
    final perf = await perfF;
    if (!mounted) return;
    setState(() {
      _home = home.data ?? _home;
      _perf = perf.data ?? _perf;
      _error = home.error;
    });
  }

  void _openAthlete(OrgPerformanceRow a) => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => AthleteEvaluationHistoryScreen(athleteId: a.userId, athleteName: a.name),
      ));

  @override
  Widget build(BuildContext context) {
    final h = _home;
    if (h == null) {
      return Center(
        child: _error == null ? CircularProgressIndicator(color: AppColors.primary) : EntityError(message: _error!, onRetry: _load),
      );
    }
    final perf = _perf;
    final hero = _hero(h);
    final kpis = _kpis(h, perf);
    final actions = _quickActions(h.organization);
    final attention = _attention(h, perf);
    final teams = _teams(h);
    final roster = _roster(perf);

    return RefreshIndicator(
      onRefresh: _load,
      child: LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth >= 760;
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
              AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s24 + MediaQuery.of(context).padding.bottom),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1440),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  hero,
                  const SizedBox(height: AppSpace.s12),
                  if (!h.organization.isCurrent) ...[
                    EntityNotice(
                      tone: EntityTone.warning,
                      text: 'ent.paqueteNoVigente'.tr,
                    ),
                    const SizedBox(height: AppSpace.s4),
                  ],
                  kpis,
                  const SizedBox(height: AppSpace.s12),
                  actions,
                  const SizedBox(height: AppSpace.s20),
                  if (wide)
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: attention),
                      const SizedBox(width: AppSpace.s16),
                      Expanded(child: teams),
                    ])
                  else ...[
                    attention,
                    const SizedBox(height: AppSpace.s16),
                    teams,
                  ],
                  const SizedBox(height: AppSpace.s16),
                  roster,
                ]),
              ),
            ),
          ],
        );
      }),
    );
  }

  // Encabezado con el mismo estilo del inicio del entrenador.
  Widget _hero(OrgHome h) {
    final o = h.organization;
    final firstName = context.watch<SessionProvider>().session?.firstName ?? '';
    final now = DateTime.now();
    final athletes = o.athletesUsed;
    final coaches = o.coachesUsed;
    final byCategory = <String, int>{};
    for (final a in _perf?.athletes ?? const <OrgPerformanceRow>[]) {
      final c = (a.category ?? '').trim().toUpperCase();
      if (c.isNotEmpty) byCategory[c] = (byCategory[c] ?? 0) + 1;
    }
    final categories = byCategory.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    final chips = [
      '$athletes ${athletes == 1 ? 'atleta' : 'atletas'}',
      '$coaches ${coaches == 1 ? 'entrenador' : 'entrenadores'}',
      '${h.teams.length} ${h.teams.length == 1 ? 'equipo' : 'equipos'}',
      for (final e in categories.take(4)) '${e.key} · ${e.value}',
    ];
    final package = Container(
      constraints: const BoxConstraints(minWidth: 220),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
      decoration: BoxDecoration(color: AppColors.onColorOverlay, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text('${'ent.tuPaquete'.tr}${o.planName == null ? '' : ' · ${o.planName!.toUpperCase()}'}',
            style: const TextStyle(fontSize: AppType.caption, letterSpacing: 0.4, color: AppColors.onColorMuted)),
        const SizedBox(height: AppSpace.s2),
        Text('${o.athletesUsed}/${o.athleteSeats} ${'ent.atletasWord'.tr}',
            style: const TextStyle(fontSize: AppType.headline, fontWeight: FontWeight.bold, color: Colors.white)),
        Text(
          '${o.coachesUsed}/${o.coachSeats} ${'ent.entrenadoresWord'.tr}'
          '${o.endsAt == null ? '' : ' · ${'ent.vence'.trParams({'fecha': entityDate(o.endsAt!)})}'}',
          style: const TextStyle(fontSize: AppType.label, color: Colors.white),
        ),
      ]),
    );
    return Container(
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        gradient: LinearGradient(
          colors: [AppColors.headerGradientTop, AppColors.headerGradientBottom],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Wrap(
        spacing: AppSpace.s16,
        runSpacing: AppSpace.s12,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(firstName.isEmpty ? 'ent.hola'.tr : 'ent.holaNombre'.trParams({'nombre': firstName.split(' ').first}),
                  style: const TextStyle(fontSize: AppType.title, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: AppSpace.s4),
              Text(
                [
                  o.name,
                  if ((o.country ?? '').isNotEmpty) o.country!,
                  fechaLarga(now),
                ].join(' · '),
                style: const TextStyle(fontSize: AppType.bodySm, color: AppColors.onColorMuted),
              ),
              const SizedBox(height: AppSpace.s8),
              Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
                for (final c in chips)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
                    decoration: BoxDecoration(color: AppColors.onColorOverlay, borderRadius: BorderRadius.circular(AppRadius.md)),
                    child: Text(c, style: const TextStyle(fontSize: AppType.label, color: Colors.white)),
                  ),
              ]),
            ]),
          ),
          package,
        ],
      ),
    );
  }

  Widget _kpis(OrgHome h, OrgPerformance? perf) {
    final k = h.kpis;
    final o = h.organization;
    final avg = k.averageEffectiveness;
    final prevAvg = k.averageEffectivenessPrevious;
    final evalDiff = k.evaluations - k.evaluationsPrevious;
    final pending = k.sessionsPlanned - k.sessionsDone;
    // Tendencia: promedio de la efectividad de las últimas evaluaciones de cada atleta.
    final trends = (perf?.athletes ?? const <OrgPerformanceRow>[]).map((a) => a.trend).where((t) => t.length > 1).toList();
    final spark = <double>[];
    if (trends.isNotEmpty) {
      final n = trends.map((t) => t.length).reduce((a, b) => a > b ? a : b);
      for (var i = 0; i < n; i++) {
        final vals = [
          for (final t in trends)
            if (t.length - n + i >= 0) t[t.length - n + i],
        ];
        if (vals.isNotEmpty) spark.add(vals.reduce((a, b) => a + b) / vals.length);
      }
    }
    return CoachKpiGrid([
      CoachKpi(
        Symbols.insights_rounded,
        AppColors.chart3,
        'ent.efectividadProm'.tr,
        avg == null ? '—' : '${avg.toStringAsFixed(0)} %',
        avg == null
            ? 'ent.sinEvalDias'.trParams({'n': '${k.days}'})
            : (prevAvg == null
                ? 'ent.evalUltimos'.trParams({'n': '${k.days}'})
                : '${avg >= prevAvg ? '▲' : '▼'} ${(avg - prevAvg).abs().toStringAsFixed(0)} ${'ent.ptsVs'.tr}'),
        tone: avg == null || prevAvg == null || (avg - prevAvg).abs() < 1 ? 0 : (avg > prevAvg ? 1 : -1),
        spark: spark,
      ),
      CoachKpi(
        Symbols.assignment_turned_in_rounded,
        AppColors.primary,
        'ent.evalDias'.trParams({'n': '${k.days}'}),
        '${k.evaluations}',
        k.evaluations == 0 && k.evaluationsPrevious == 0
            ? 'ent.sinEvalRecientes'.tr
            : '${evalDiff >= 0 ? '▲' : '▼'} ${evalDiff.abs()} ${'ent.vsAnterior'.tr}',
        tone: evalDiff == 0 ? 0 : (evalDiff > 0 ? 1 : -1),
      ),
      CoachKpi(
        Symbols.task_alt_rounded,
        AppColors.success,
        'ent.sesionesDias'.trParams({'n': '${k.days}'}),
        '${k.sessionsDone}/${k.sessionsPlanned}',
        k.sessionsPlanned == 0 ? 'ent.sinSesionesProg'.tr : (pending > 0 ? 'ent.porHacer'.trParams({'n': '$pending'}) : 'ent.todasHechas'.tr),
        tone: k.sessionsPlanned > 0 && pending <= 0 ? 1 : 0,
      ),
      CoachKpi(
        Symbols.pause_circle_rounded,
        AppColors.error,
        'ent.sinActividad'.tr,
        '${k.inactiveAthletes}',
        k.inactiveAthletes == 0 ? 'ent.todosEntrenan'.tr : 'ent.atletasSinActividad'.tr,
        tone: k.inactiveAthletes > 0 ? -1 : 1,
      ),
      CoachKpi(
        Symbols.groups_2_rounded,
        AppColors.primary,
        'ent.cuposAtleta'.tr,
        '${o.athletesUsed}/${o.athleteSeats}',
        o.athletesLeft == 0 ? 'ent.sinCuposLibres'.tr : '${o.athletesLeft} ${o.athletesLeft == 1 ? 'ent.libre'.tr : 'ent.libres'.tr}',
        tone: o.athletesLeft == 0 ? -1 : 0,
      ),
      CoachKpi(
        Symbols.sports_rounded,
        AppColors.warning,
        'ent.cuposEntrenador'.tr,
        '${o.coachesUsed}/${o.coachSeats}',
        o.coachesLeft == 0 ? 'ent.sinCuposLibres'.tr : '${o.coachesLeft} ${o.coachesLeft == 1 ? 'ent.libre'.tr : 'ent.libres'.tr}',
        tone: o.coachesLeft == 0 ? -1 : 0,
      ),
    ]);
  }

  Widget _quickActions(OrgSummary o) {
    final actions = <(IconData, String, VoidCallback?)>[
      (
        Symbols.person_add_rounded,
        'ent.invitarMiembro'.tr,
        o.isCurrent ? () => showInviteMemberDialog(context, o, onDone: widget.onChanged) : null,
      ),
      (
        Symbols.campaign_rounded,
        'ent.enviarAviso'.tr,
        () => showEntityAnnouncementDialog(context, o),
      ),
      (
        Symbols.emoji_events_rounded,
        'comp.titulo'.tr,
        () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => CompetitionsScreen(args: CompetitionsArgs(orgId: o.id, orgName: o.name)))),
      ),
      (Symbols.flag_rounded, 'ent.crearEquipo'.tr, () => widget.onNavigate(2)),
      (Symbols.groups_2_rounded, 'menu.miembros'.tr, () => widget.onNavigate(1)),
      (Symbols.insights_rounded, 'menu.rendimiento'.tr, () => widget.onNavigate(3)),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final (i, a) in actions.indexed) ...[
          if (i > 0) const SizedBox(width: AppSpace.s8),
          AppButton.secondary(
            onPressed: a.$3,
            icon: Icon(a.$1, size: 18),
            size: AppButtonSize.sm,
            color: AppColors.primaryStrong,
            child: Text(a.$2),
          ),
        ],
      ]),
    );
  }

  Widget _attention(OrgHome h, OrgPerformance? perf) {
    final items = <(Color, String, String, VoidCallback)>[];
    for (final t in h.teams.where((t) => t.coachName == null)) {
      items.add((AppColors.error, t.name, 'ent.sinEntrenadorACargo'.tr, () => widget.onNavigate(2)));
    }
    final rows = perf?.athletes ?? const <OrgPerformanceRow>[];
    for (final a in rows.where((a) => a.teams.isEmpty)) {
      items.add((AppColors.warning, a.name, 'ent.noEstaEnEquipo'.tr, () => widget.onNavigate(2)));
    }
    for (final a in rows.where((a) => a.teams.isNotEmpty && a.evaluations == 0 && a.sessionsDone == 0)) {
      items.add((AppColors.warning, a.name, 'ent.sinEvalNiSesiones'.trParams({'n': '${h.kpis.days}'}), () => _openAthlete(a)));
    }
    if (h.pendingInvitations > 0) {
      items.add((
        AppColors.primary,
        '${h.pendingInvitations} ${h.pendingInvitations == 1 ? 'ent.invitacion'.tr : 'ent.invitaciones'.tr}',
        'ent.sinResponder'.tr,
        () => widget.onNavigate(1),
      ));
    }
    final shown = items.take(6).toList();
    return StatsCard(
      title: 'ent.requierenAtencion'.tr,
      subtitle: 'ent.requierenSub'.tr,
      action: TextButton(onPressed: () => widget.onNavigate(1), child: Text('ent.verMiembros'.tr)),
      child: shown.isEmpty
          ? StatsMessage(icon: Symbols.verified_rounded, text: 'ent.todoEnOrden'.tr)
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, it) in shown.indexed) ...[
                if (i > 0) Divider(height: 1, color: AppColors.background),
                InkWell(
                  onTap: it.$4,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
                    child: Row(children: [
                      Container(width: 10, height: 10, decoration: BoxDecoration(color: it.$1, shape: BoxShape.circle)),
                      const SizedBox(width: AppSpace.s12),
                      Expanded(
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(text: it.$2, style: const TextStyle(fontWeight: FontWeight.w700)),
                            TextSpan(text: ' ${it.$3}'),
                          ]),
                          style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary),
                        ),
                      ),
                    ]),
                  ),
                ),
              ],
            ]),
    );
  }

  Widget _teams(OrgHome h) {
    final assigned = (h.organization.athletesUsed - h.athletesWithoutTeam).clamp(0, 1 << 30);
    return StatsCard(
      title: 'menu.equipos'.tr,
      subtitle: h.teams.isEmpty
          ? 'ent.sinEquipos'.tr
          : '${h.teams.length} ${h.teams.length == 1 ? 'ent.equipo1'.tr : 'ent.equiposN'.tr} · $assigned ${'ent.atletasAsignados'.tr}',
      action: TextButton(onPressed: () => widget.onNavigate(2), child: Text('ent.verEquipos'.tr)),
      child: h.teams.isEmpty
          ? StatsMessage(
              icon: Symbols.flag_rounded,
              text: 'ent.creaEquipoTexto'.tr,
              action: TextButton(onPressed: () => widget.onNavigate(2), child: Text('ent.crearEquipo'.tr)),
            )
          : Column(children: [
              for (final (i, t) in h.teams.take(6).indexed) ...[
                if (i > 0) Divider(height: 1, color: AppColors.background),
                EntityListTile(
                  leading: EntityAvatar(text: t.name),
                  title: t.name,
                  subtitle: '${t.coachName ?? 'ent.sinEntrenador'.tr} · ${t.athleteCount} '
                      '${t.athleteCount == 1 ? 'comp.atleta'.tr : 'comp.atletas'.tr}',
                  trailing: t.coachName == null
                      ? EntityTag(text: 'ent.asignar'.tr, tone: EntityTone.warning)
                      : (t.categories.isEmpty ? null : EntityTag(text: t.categories.join(' · '), tone: EntityTone.success)),
                  onTap: () => widget.onNavigate(2),
                ),
              ],
            ]),
    );
  }

  Widget _roster(OrgPerformance? perf) {
    final rows = perf?.athletes ?? const <OrgPerformanceRow>[];
    return StatsCard(
      title: 'ent.rendimientoAtletas'.tr,
      subtitle: 'ent.rosterSub'.trParams({'n': '${perf?.kpis.days ?? 30}'}),
      action: TextButton(onPressed: () => widget.onNavigate(3), child: Text('ent.verRendimiento'.tr)),
      child: perf == null
          ? const Padding(padding: EdgeInsets.all(AppSpace.s24), child: Center(child: CircularProgressIndicator()))
          : rows.isEmpty
              ? StatsMessage(
                  icon: Symbols.insights_rounded, text: 'ent.rosterVacio'.tr)
              : PerformanceTable(rows: rows.take(8).toList(), onAthlete: _openAthlete),
    );
  }
}
