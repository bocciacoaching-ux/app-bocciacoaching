import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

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

  static const _titles = ['Inicio', 'Miembros', 'Equipos', 'Rendimiento', 'Perfil'];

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
        title: const Text('Cambiar de entidad'),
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
      body = const EntityEmpty(
        icon: Icons.account_balance_outlined,
        title: 'Aún no administras ninguna entidad',
        text: 'Cuando el equipo de Boccia Coaching te asigne una federación, liga o club, aparecerá aquí.',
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
          name: org?.name ?? 'Entidad',
          overline: org == null ? 'Entidad' : '${orgKindLabel(org.kind)} · ${_titles[_tab]}',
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
        label: 'Entidad: $name${canSwitch ? '. Cambiar entidad' : ''}',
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
                    child: _logoImage != null ? null : Icon(Icons.account_balance_outlined, size: 18, color: AppColors.primary),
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
                    Icon(Icons.expand_more_rounded, size: 20, color: AppColors.iconMuted),
                  ],
                ]),
              ),
            ),
          ),
        ),
      );
}

// ── Inicio ──────────────────────────────────────────────────────────

const _weekdays = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];
const _monthsLong = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];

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
                    const EntityNotice(
                      tone: EntityTone.warning,
                      text: 'El paquete no está vigente: los miembros usan su plan propio y no puedes invitar. Escríbenos para renovarlo.',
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
        Text('TU PAQUETE${o.planName == null ? '' : ' · ${o.planName!.toUpperCase()}'}',
            style: const TextStyle(fontSize: AppType.caption, letterSpacing: 0.4, color: AppColors.onColorMuted)),
        const SizedBox(height: AppSpace.s2),
        Text('${o.athletesUsed}/${o.athleteSeats} atletas',
            style: const TextStyle(fontSize: AppType.headline, fontWeight: FontWeight.bold, color: Colors.white)),
        Text(
          '${o.coachesUsed}/${o.coachSeats} entrenadores'
          '${o.endsAt == null ? '' : ' · vence ${entityDate(o.endsAt!)}'}',
          style: const TextStyle(fontSize: AppType.label, color: Colors.white),
        ),
      ]),
    );
    return Container(
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        gradient: LinearGradient(
          colors: [const Color(0xFF2F5D78), AppColors.primaryFill],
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
              Text(firstName.isEmpty ? '¡Hola!' : '¡Hola, ${firstName.split(' ').first}!',
                  style: const TextStyle(fontSize: AppType.title, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: AppSpace.s4),
              Text(
                [
                  o.name,
                  if ((o.country ?? '').isNotEmpty) o.country!,
                  '${_weekdays[now.weekday - 1]} ${now.day} de ${_monthsLong[now.month - 1]}',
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
        Icons.insights_rounded,
        AppColors.chart3,
        'Efectividad promedio',
        avg == null ? '—' : '${avg.toStringAsFixed(0)} %',
        avg == null
            ? 'Sin evaluaciones en ${k.days} días'
            : (prevAvg == null
                ? 'Evaluaciones de los últimos ${k.days} días'
                : '${avg >= prevAvg ? '▲' : '▼'} ${(avg - prevAvg).abs().toStringAsFixed(0)} pts vs período anterior'),
        tone: avg == null || prevAvg == null || (avg - prevAvg).abs() < 1 ? 0 : (avg > prevAvg ? 1 : -1),
        spark: spark,
      ),
      CoachKpi(
        Icons.assignment_turned_in_outlined,
        AppColors.primary,
        'Evaluaciones · ${k.days} días',
        '${k.evaluations}',
        k.evaluations == 0 && k.evaluationsPrevious == 0
            ? 'Sin evaluaciones recientes'
            : '${evalDiff >= 0 ? '▲' : '▼'} ${evalDiff.abs()} vs período anterior',
        tone: evalDiff == 0 ? 0 : (evalDiff > 0 ? 1 : -1),
      ),
      CoachKpi(
        Icons.task_alt_rounded,
        AppColors.success,
        'Sesiones · ${k.days} días',
        '${k.sessionsDone}/${k.sessionsPlanned}',
        k.sessionsPlanned == 0 ? 'Sin sesiones programadas' : (pending > 0 ? '$pending por hacer' : 'Todas hechas'),
        tone: k.sessionsPlanned > 0 && pending <= 0 ? 1 : 0,
      ),
      CoachKpi(
        Icons.pause_circle_outline_rounded,
        AppColors.error,
        'Sin actividad',
        '${k.inactiveAthletes}',
        k.inactiveAthletes == 0 ? 'Todos entrenan o se evalúan' : 'Atletas sin evaluar ni entrenar',
        tone: k.inactiveAthletes > 0 ? -1 : 1,
      ),
      CoachKpi(
        Icons.groups_2_outlined,
        AppColors.primary,
        'Cupos de atleta',
        '${o.athletesUsed}/${o.athleteSeats}',
        o.athletesLeft == 0 ? 'Sin cupos libres' : '${o.athletesLeft} ${o.athletesLeft == 1 ? 'libre' : 'libres'}',
        tone: o.athletesLeft == 0 ? -1 : 0,
      ),
      CoachKpi(
        Icons.sports_outlined,
        AppColors.warning,
        'Cupos de entrenador',
        '${o.coachesUsed}/${o.coachSeats}',
        o.coachesLeft == 0 ? 'Sin cupos libres' : '${o.coachesLeft} ${o.coachesLeft == 1 ? 'libre' : 'libres'}',
        tone: o.coachesLeft == 0 ? -1 : 0,
      ),
    ]);
  }

  Widget _quickActions(OrgSummary o) {
    final actions = <(IconData, String, VoidCallback?)>[
      (
        Icons.person_add_alt_1_outlined,
        'Invitar miembro',
        o.isCurrent ? () => showInviteMemberDialog(context, o, onDone: widget.onChanged) : null,
      ),
      (
        Icons.campaign_outlined,
        'Enviar aviso',
        () => showEntityAnnouncementDialog(context, o),
      ),
      (
        Icons.emoji_events_outlined,
        'Competencias',
        () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => CompetitionsScreen(args: CompetitionsArgs(orgId: o.id, orgName: o.name)))),
      ),
      (Icons.flag_outlined, 'Crear equipo', () => widget.onNavigate(2)),
      (Icons.groups_2_outlined, 'Miembros', () => widget.onNavigate(1)),
      (Icons.insights_outlined, 'Rendimiento', () => widget.onNavigate(3)),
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
      items.add((AppColors.error, t.name, 'no tiene entrenador a cargo.', () => widget.onNavigate(2)));
    }
    final rows = perf?.athletes ?? const <OrgPerformanceRow>[];
    for (final a in rows.where((a) => a.teams.isEmpty)) {
      items.add((AppColors.warning, a.name, 'no está en ningún equipo.', () => widget.onNavigate(2)));
    }
    for (final a in rows.where((a) => a.teams.isNotEmpty && a.evaluations == 0 && a.sessionsDone == 0)) {
      items.add((AppColors.warning, a.name, 'sin evaluaciones ni sesiones en ${h.kpis.days} días.', () => _openAthlete(a)));
    }
    if (h.pendingInvitations > 0) {
      items.add((
        AppColors.primary,
        '${h.pendingInvitations} ${h.pendingInvitations == 1 ? 'invitación' : 'invitaciones'}',
        'sin responder.',
        () => widget.onNavigate(1),
      ));
    }
    final shown = items.take(6).toList();
    return StatsCard(
      title: 'Requieren atención',
      subtitle: 'Equipos, invitaciones y actividad',
      action: TextButton(onPressed: () => widget.onNavigate(1), child: const Text('Ver miembros')),
      child: shown.isEmpty
          ? const StatsMessage(icon: Icons.verified_outlined, text: 'Todo en orden: nada necesita atención.')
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
      title: 'Equipos',
      subtitle: h.teams.isEmpty
          ? 'Aún no hay equipos'
          : '${h.teams.length} ${h.teams.length == 1 ? 'equipo' : 'equipos'} · $assigned atletas asignados',
      action: TextButton(onPressed: () => widget.onNavigate(2), child: const Text('Ver equipos')),
      child: h.teams.isEmpty
          ? StatsMessage(
              icon: Icons.flag_outlined,
              text: 'Crea un equipo, asígnale un entrenador y agrega atletas.',
              action: TextButton(onPressed: () => widget.onNavigate(2), child: const Text('Crear equipo')),
            )
          : Column(children: [
              for (final (i, t) in h.teams.take(6).indexed) ...[
                if (i > 0) Divider(height: 1, color: AppColors.background),
                EntityListTile(
                  leading: EntityAvatar(text: t.name),
                  title: t.name,
                  subtitle: '${t.coachName ?? 'Sin entrenador'} · ${t.athleteCount} '
                      '${t.athleteCount == 1 ? 'atleta' : 'atletas'}',
                  trailing: t.coachName == null
                      ? const EntityTag(text: 'Asignar', tone: EntityTone.warning)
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
      title: 'Rendimiento de los atletas',
      subtitle: 'Últimos ${perf?.kpis.days ?? 30} días · toca un atleta para ver sus evaluaciones',
      action: TextButton(onPressed: () => widget.onNavigate(3), child: const Text('Ver rendimiento')),
      child: perf == null
          ? const Padding(padding: EdgeInsets.all(AppSpace.s24), child: Center(child: CircularProgressIndicator()))
          : rows.isEmpty
              ? const StatsMessage(
                  icon: Icons.insights_outlined, text: 'Cuando tus atletas acepten la invitación verás aquí su rendimiento.')
              : PerformanceTable(rows: rows.take(8).toList(), onAthlete: _openAthlete),
    );
  }
}
