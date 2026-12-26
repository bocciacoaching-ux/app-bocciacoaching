import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

import '../../../core/services/biomed_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/notification_ui.dart';
import '../../../shared/widgets/profile_menu_button.dart';
import '../../entity/views/entity_widgets.dart' show EntityAvatar, EntityEmpty, EntityError;
import '../../wellness/wellness_followup.dart';
import '../widgets/biomed_widgets.dart';
import 'biomed_athlete_detail.dart';

/// Inicio del profesional del equipo biomédico: sus atletas por prioridad y,
/// en pantallas anchas, la ficha del elegido al lado.
class BiomedShellScreen extends StatefulWidget {
  const BiomedShellScreen({super.key});

  @override
  State<BiomedShellScreen> createState() => _BiomedShellScreenState();
}

class _BiomedShellScreenState extends State<BiomedShellScreen> {
  final _service = BiomedService.instance;
  List<BiomedMembership>? _orgs;
  int _orgIndex = 0;
  List<BiomedAthleteRow>? _athletes;
  String? _error;
  String? _selected;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  BiomedMembership? get _org => (_orgs == null || _orgs!.isEmpty) ? null : _orgs![_orgIndex.clamp(0, _orgs!.length - 1)];

  Future<void> _load() async {
    final r = await _service.myMemberships();
    if (!mounted) return;
    setState(() {
      _orgs = r.data ?? _orgs;
      _error = r.error;
    });
    await _loadAthletes();
  }

  Future<void> _loadAthletes() async {
    final org = _org;
    if (org == null) return;
    final r = await _service.athletes(org.organizationId);
    if (!mounted) return;
    setState(() {
      _athletes = r.data ?? _athletes;
      _error = r.error;
    });
  }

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
              child: Text(orgs[i].organizationName,
                  style: TextStyle(fontWeight: i == _orgIndex ? FontWeight.w700 : FontWeight.w400)),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _orgIndex = picked;
      _athletes = null;
      _selected = null;
    });
    _loadAthletes();
  }

  void _open(BiomedAthleteRow a, bool wide) {
    final org = _org;
    if (org == null) return;
    if (wide) {
      setState(() => _selected = a.athleteId);
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => BiomedAthleteScreen(
        orgId: org.organizationId,
        athleteId: a.athleteId,
        athleteName: a.name,
        onChanged: _loadAthletes,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final org = _org;
    Widget body;
    if (_orgs == null) {
      body = Center(
        child: _error == null ? CircularProgressIndicator(color: AppColors.primary) : EntityError(message: _error!, onRetry: _load),
      );
    } else if (org == null) {
      body = EntityEmpty(icon: Symbols.health_and_safety_rounded, title: 'bio.sinEntidadTitulo'.tr, text: 'bio.sinEntidadTexto'.tr);
    } else {
      body = LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth >= 900;
        final list = _AthleteList(
          rows: _athletes,
          error: _error,
          query: _query,
          selected: wide ? _selected : null,
          onQuery: (q) => setState(() => _query = q),
          onRefresh: _loadAthletes,
          onOpen: (a) => _open(a, wide),
        );
        if (!wide) return list;
        final rows = _athletes ?? const <BiomedAthleteRow>[];
        BiomedAthleteRow? selected;
        for (final a in rows) {
          if (a.athleteId == _selected) selected = a;
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(width: 360, child: list),
          VerticalDivider(width: 1, color: AppColors.border),
          Expanded(
            child: selected == null
                ? EntityEmpty(icon: Symbols.person_search_rounded, title: 'bio.eligeAtleta'.tr, text: 'bio.eligeAtletaTexto'.tr)
                : BiomedAthleteDetailView(
                    key: ValueKey('${org.organizationId}-${selected.athleteId}'),
                    orgId: org.organizationId,
                    athleteId: selected.athleteId,
                    athleteName: selected.name,
                    onChanged: _loadAthletes,
                  ),
          ),
        ]);
      });
    }

    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: !AppScaffold.usesPersistentDrawer(context),
        backgroundColor: AppColors.surface,
        titleSpacing: AppSpace.s8,
        title: _OrgChip(
          overline: org == null ? 'bio.equipoBiomedico'.tr : specialtyLabel(org.specialty),
          name: org?.organizationName ?? 'bio.equipoBiomedico'.tr,
          logo: org?.organizationLogo,
          canSwitch: (_orgs?.length ?? 0) > 1,
          onTap: _pickOrg,
        ),
        actions: [
          NotificationBell(),
          const ProfileMenuButton(),
          const SizedBox(width: AppSpace.s8),
        ],
      ),
      drawer: const AppDrawer(activeRoute: AppDrawerRoute.inicio),
      body: SafeArea(top: false, bottom: false, child: body),
    );
  }
}

class _OrgChip extends StatelessWidget {
  final String overline;
  final String name;
  final String? logo;
  final bool canSwitch;
  final VoidCallback onTap;
  const _OrgChip({required this.overline, required this.name, required this.canSwitch, required this.onTap, this.logo});

  @override
  Widget build(BuildContext context) => Semantics(
        button: canSwitch,
        label: '$overline: $name${canSwitch ? '. ${'ent.cambiarEntidadCorto'.tr}' : ''}',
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
                  EntityAvatar(text: name, size: 32, image: logo),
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

/// Lista de atletas con contadores, buscador y una fila por atleta.
class _AthleteList extends StatelessWidget {
  final List<BiomedAthleteRow>? rows;
  final String? error;
  final String query;
  final String? selected;
  final ValueChanged<String> onQuery;
  final Future<void> Function() onRefresh;
  final ValueChanged<BiomedAthleteRow> onOpen;
  const _AthleteList({
    required this.rows,
    required this.error,
    required this.query,
    required this.selected,
    required this.onQuery,
    required this.onRefresh,
    required this.onOpen,
  });

  static bool _hasPain(BiomedAthleteRow a) =>
      a.activeProblems.isNotEmpty || (a.followUp?.hasPain ?? false) || (a.musclePain != null && a.musclePain! <= 2);

  @override
  Widget build(BuildContext context) {
    final all = rows;
    if (all == null) {
      return Center(
        child: error == null ? CircularProgressIndicator(color: AppColors.primary) : EntityError(message: error!, onRetry: onRefresh),
      );
    }
    final q = query.trim().toLowerCase();
    final visible = q.isEmpty ? all : all.where((a) => a.name.toLowerCase().contains(q)).toList();
    final granted = all.where((a) => a.granted).toList();
    final red = granted.where((a) => a.readinessLevel == 'Red').length;
    final pain = granted.where(_hasPain).length;
    final missing = granted.where((a) => !a.answeredToday).length;
    final pending = all.length - granted.length;
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(padding: const EdgeInsets.all(AppSpace.s16), children: [
        Row(children: [
          _Stat(value: red, label: 'bio.stat.rojo'.tr, color: AppColors.readinessRed),
          const SizedBox(width: AppSpace.s8),
          _Stat(value: pain, label: 'bio.stat.dolor'.tr, color: AppColors.warning),
          const SizedBox(width: AppSpace.s8),
          _Stat(value: missing, label: 'bio.stat.sinResponder'.tr, color: AppColors.textStrong),
        ]),
        const SizedBox(height: AppSpace.s16),
        Row(children: [
          Expanded(
            child: Text('bio.misAtletas'.tr,
                style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
          ),
          Text('bio.porPrioridad'.tr, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ]),
        const SizedBox(height: AppSpace.s8),
        TextField(
          onChanged: onQuery,
          decoration: InputDecoration(
            hintText: 'bio.buscarAtleta'.tr,
            prefixIcon: const Icon(Symbols.search_rounded),
            isDense: true,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: AppSpace.s12),
        if (all.isEmpty)
          EntityEmpty(icon: Symbols.groups_2_rounded, title: 'bio.sinAtletasTitulo'.tr, text: 'bio.sinAtletasTexto'.tr, compact: true)
        else
          for (final a in visible)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.s8),
              child: _AthleteRow(athlete: a, selected: a.athleteId == selected, onTap: () => onOpen(a)),
            ),
        if (pending > 0)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s8),
            child: Text('bio.pendientesAutorizar'.trParams({'n': '$pending'}),
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  final int value;
  final String label;
  final Color color;
  const _Stat({required this.value, required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Expanded(
        child: BioCard(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$value', style: TextStyle(fontSize: AppType.headline, fontWeight: FontWeight.w700, color: color)),
            Text(label, maxLines: 2, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ]),
        ),
      );
}

class _AthleteRow extends StatelessWidget {
  final BiomedAthleteRow athlete;
  final bool selected;
  final VoidCallback onTap;
  const _AthleteRow({required this.athlete, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final a = athlete;
    final color = !a.granted
        ? AppColors.border
        : a.answeredToday
            ? readinessColor(a.readinessLevel)
            : AppColors.iconMuted;
    final meta = [
      if (a.category != null) a.category!,
      if (!a.granted)
        a.consent == 'pending' ? 'bio.pendienteAutorizacion'.tr : 'bio.sinAutorizacion'.tr
      else if (a.answeredToday)
        'bio.respondioHoy'.tr
      else if (a.lastWellnessDate != null)
        'bio.ultimoEl'.trParams({'a': bioDate(a.lastWellnessDate!)})
      else
        'bio.sinResponder'.tr,
    ].join(' · ');
    String? alert;
    if (a.granted) {
      if (a.activeProblems.isNotEmpty) {
        final p = a.activeProblems.first;
        alert = '${p.title} · ${availabilityLabel(p.availability).toLowerCase()}';
      } else if (a.followUp?.hasPain ?? false) {
        alert = 'bio.dolorEn'.trParams({'a': painAreasText(a.followUp!.painAreas)});
      } else if (a.answeredToday) {
        alert = 'bio.sinAlertas'.tr;
      }
    }
    return BioCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      borderColor: selected ? AppColors.primary : null,
      borderWidth: selected ? 2 : 1,
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(width: 6, color: color),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.s12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(a.name,
                        style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
                  ),
                  if (a.granted && a.totalScore != null)
                    Text('${a.totalScore}/25',
                        style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: readinessColor(a.readinessLevel))),
                  if (!a.granted) Icon(Symbols.lock_outline_rounded, size: 16, color: AppColors.iconMuted),
                ]),
                const SizedBox(height: AppSpace.s2),
                Text(meta, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                if (alert != null) ...[
                  const SizedBox(height: AppSpace.s2),
                  Text(alert, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary)),
                ],
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
