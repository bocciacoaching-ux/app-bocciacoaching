import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/services/achievement_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/achievement.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/athlete_medals.dart';
import '../../../shared/widgets/location_picker.dart';
import '../../coach/widgets/macrocycle_style.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/notification_ui.dart';
import '../../../shared/widgets/profile_menu_button.dart';

/// Argumentos para ver los logros de un atleta (entrenador, solo lectura).
class AchievementsArgs {
  final String athleteId;
  final String? athleteName;
  const AchievementsArgs({required this.athleteId, this.athleteName});
}

/// "Mis logros": medallas y torneos del atleta, por nivel, con el
/// entrenador a cargo. Con [args] muestra los de otro atleta en solo lectura.
class AchievementsScreen extends StatefulWidget {
  final AchievementsArgs? args;
  const AchievementsScreen({super.key, this.args});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  final _service = AchievementService.instance;
  AchievementsSummary? _data;
  List<AchievementCoach> _coaches = const [];
  List<AchievementTeam> _teams = const [];
  String? _error;
  bool _loading = true;
  AchievementLevel? _filter;

  bool get _isOwn => widget.args == null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _data == null;
      _error = null;
    });
    final res = _isOwn ? await _service.mine() : await _service.ofAthlete(widget.args!.athleteId);
    if (_isOwn && res.ok) {
      // Se recargan siempre: un logro nuevo puede sumar un equipo o club.
      final (c, t) = await (_service.coaches(), _service.teams()).wait;
      if (c.ok) _coaches = c.data ?? const [];
      if (t.ok) _teams = t.data ?? const [];
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res.ok) {
        _data = res.data;
        if (res.data != null) MedalTallyStore.instance.put(MedalTally.fromSummary(res.data!));
      } else {
        _error = res.error;
      }
    });
  }

  Future<void> _openEditor([Achievement? a]) async {
    final saved = await showAppModal<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AchievementEditor(initial: a, coaches: _coaches, teams: _teams),
    );
    if (saved == true && mounted) {
      showMacroSnack(context, (a == null ? 'ach.agregado' : 'ach.actualizado').tr, success: true);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.args?.athleteName ?? _data?.athleteName;
    return AppScaffold(
      maxContentWidth: AppContentWidth.medium,
      backgroundColor: AppColors.background,
      drawer: _isOwn ? const AppDrawer(activeRoute: AppDrawerRoute.logros) : null,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        title: Text(
          _isOwn ? 'menu.misLogros'.tr : 'ach.logrosDe'.trParams({'a': name ?? ''}),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        actions: _isOwn
            ? [NotificationBell(), const ProfileMenuButton(), const SizedBox(width: AppSpace.s8)]
            : null,
      ),
      floatingActionButton: _isOwn && _data != null
          ? FloatingActionButton.extended(
              onPressed: () => _openEditor(),
              backgroundColor: AppColors.primaryFill,
              foregroundColor: Colors.white,
              icon: const Icon(Symbols.emoji_events_rounded),
              label: Text('communityProfileEdit.agregarLogro'.tr),
            )
          : null,
      body: SafeArea(
        child: RefreshIndicator(onRefresh: _load, child: _body()),
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return Center(child: CircularProgressIndicator(color: AppColors.primary));
    }
    final data = _data;
    if (data == null) {
      return ListView(
        padding: const EdgeInsets.all(AppSpace.s24),
        children: [
          const SizedBox(height: AppSpace.s64),
          Icon(Symbols.info_rounded, size: 48, color: AppColors.iconMuted),
          const SizedBox(height: AppSpace.s12),
          Text(_error ?? 'bn.sinDatos'.tr, textAlign: TextAlign.center),
          const SizedBox(height: AppSpace.s16),
          Center(
            child: AppButton.primary(onPressed: _load, icon: const Icon(Symbols.refresh_rounded), child: Text('ic.reintentar'.tr)),
          ),
        ],
      );
    }

    final items = _filter == null ? data.items : data.items.where((e) => e.level == _filter).toList();
    final byYear = <int, List<Achievement>>{};
    for (final a in items) {
      byYear.putIfAbsent(a.eventDate.year, () => []).add(a);
    }
    final years = byYear.keys.toList()..sort((a, b) => b.compareTo(a));

    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, 96),
      children: [
        MacroHeader(
          title: _isOwn ? 'achievements.miPalmares'.tr : 'achievements.palmares'.tr,
          subtitle: _isOwn
              ? 'achievements.tusMedallasTorneosCon'.tr
              : data.athleteName,
          icon: Symbols.emoji_events_rounded,
          chips: [
            MacroHeaderChip(icon: Symbols.emoji_events_rounded, label: 'achievements.oro'.trParams({'a': '${data.gold}'}), highlight: data.gold > 0),
            MacroHeaderChip(icon: Symbols.emoji_events_rounded, label: 'achievements.plata'.trParams({'a': '${data.silver}'})),
            MacroHeaderChip(icon: Symbols.emoji_events_rounded, label: 'achievements.bronce'.trParams({'a': '${data.bronze}'})),
            MacroHeaderChip(icon: Symbols.stadium_rounded, label: 'achievements.torneos'.trParams({'a': '${data.tournaments}'})),
          ],
        ),
        const SizedBox(height: AppSpace.s16),
        _LevelSummary(byLevel: data.byLevel, selected: _filter, onSelect: (l) => setState(() => _filter = l)),
        const SizedBox(height: AppSpace.s8),
        if (data.byTeam.isNotEmpty && (data.byTeam.length > 1 || !data.byTeam.first.current)) ...[
          const SizedBox(height: AppSpace.s8),
          MacroSectionTitle(
            title: 'achievements.porEquipo'.tr,
            icon: Symbols.shield_rounded,
            subtitle: _isOwn
                ? 'achievements.tusLogrosSonTuyos'.tr
                : 'achievements.logrosConTodosEquipos'.tr,
          ),
          _TeamTallyList(teams: data.byTeam),
          const SizedBox(height: AppSpace.s8),
        ],
        if (items.isEmpty)
          _Empty(isOwn: _isOwn, filtered: _filter != null, onAdd: () => _openEditor())
        else
          for (final y in years) ...[
            MacroSectionTitle(
              title: '$y',
              icon: Symbols.event_rounded,
              subtitle: '${byYear[y]!.length} ${byYear[y]!.length == 1 ? 'torneo' : 'torneos'}',
            ),
            LayoutBuilder(builder: (context, c) {
              final cols = c.maxWidth >= 720 ? 2 : 1;
              const gap = 12.0;
              final w = (c.maxWidth - gap * (cols - 1)) / cols;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final a in byYear[y]!)
                    SizedBox(
                      width: w,
                      child: _AchievementCard(a: a, onTap: _isOwn ? () => _openEditor(a) : null),
                    ),
                ],
              );
            }),
            const SizedBox(height: AppSpace.s8),
          ],
      ],
    );
  }
}

// ── Resumen por nivel (también filtro) ─────────────────────────────────

class _LevelSummary extends StatelessWidget {
  final Map<String, int> byLevel;
  final AchievementLevel? selected;
  final ValueChanged<AchievementLevel?> onSelect;
  const _LevelSummary({required this.byLevel, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpace.s8,
      runSpacing: AppSpace.s8,
      children: [
        ChoiceChip(
          label: Text('tk.filTodos'.tr),
          selected: selected == null,
          onSelected: (_) => onSelect(null),
          selectedColor: AppColors.primary10,
          labelStyle: TextStyle(
            color: selected == null ? AppColors.primary : AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        for (final l in AchievementLevel.values)
          ChoiceChip(
            avatar: Icon(l.icon, size: 16, color: selected == l ? l.color : AppColors.iconMuted),
            label: Text('${l.label} · ${byLevel[l.key] ?? 0}'),
            selected: selected == l,
            onSelected: (v) => onSelect(v ? l : null),
            selectedColor: l.color.withValues(alpha: 0.14),
            labelStyle: TextStyle(
              color: selected == l ? l.color : AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  final bool isOwn;
  final bool filtered;
  final VoidCallback onAdd;
  const _Empty({required this.isOwn, required this.filtered, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return MacroCard(
      margin: const EdgeInsets.only(top: AppSpace.s12),
      padding: const EdgeInsets.all(AppSpace.s24),
      child: Column(
        children: [
          Icon(Symbols.emoji_events_rounded, size: 48, color: AppColors.iconMuted),
          const SizedBox(height: AppSpace.s8),
          Text(
            filtered
                ? 'achievements.noHayLogrosEste'.tr
                : isOwn
                    ? 'achievements.aunNoRegistrasLogros'.tr
                    : 'achievements.esteAtletaAunNo'.tr,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
          ),
          if (isOwn && !filtered) ...[
            const SizedBox(height: AppSpace.s12),
            AppButton.primary(onPressed: onAdd, icon: const Icon(Symbols.add_rounded), child: Text('communityProfileEdit.agregarLogro'.tr)),
          ],
        ],
      ),
    );
  }
}

// ── Tarjeta de un logro ─────────────────────────────────────────────────

class MedalBadge extends StatelessWidget {
  final Medal medal;
  final int? position;
  final double size;
  const MedalBadge({super.key, required this.medal, this.position, this.size = 48});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.fillOf(medal.color);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: medal.isMedal
            ? LinearGradient(
                colors: [Color.lerp(c, Colors.white, 0.35)!, c],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        color: medal.isMedal ? null : AppColors.primary10,
        border: Border.all(color: medal.isMedal ? Color.lerp(c, Colors.black, 0.15)! : AppColors.primary, width: 2),
      ),
      alignment: Alignment.center,
      child: medal.isMedal
          ? Icon(Symbols.emoji_events_rounded, color: Colors.white, size: size * 0.5)
          : position != null
              ? Text('$position.º',
                  style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800, fontSize: size * 0.3))
              : Icon(Symbols.stadium_rounded, color: AppColors.primary, size: size * 0.46),
    );
  }
}

class _AchievementCard extends StatelessWidget {
  final Achievement a;
  final VoidCallback? onTap;
  const _AchievementCard({required this.a, this.onTap});

  static const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

  @override
  Widget build(BuildContext context) {
    final d = a.eventDate;
    final meta = [
      '${d.day} ${_months[d.month - 1]} ${d.year}',
      if ((a.location ?? '').isNotEmpty && a.location != a.placeName) a.location!,
      if ((a.placeName ?? '').isNotEmpty) a.placeName!,
    ].join(' · ');
    return MacroCard(
      accent: a.medal.isMedal ? a.medal.color : a.level.color,
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MedalBadge(medal: a.medal, position: a.position),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.tournament,
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.body, color: AppColors.textPrimary)),
                const SizedBox(height: AppSpace.s2),
                Text(a.resultLabel, style: TextStyle(color: a.medal.isMedal ? a.medal.color : AppColors.primary, fontWeight: FontWeight.w600)),
                const SizedBox(height: AppSpace.s4),
                Text(meta, style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.label)),
                const SizedBox(height: AppSpace.s8),
                Wrap(
                  spacing: AppSpace.s6,
                  runSpacing: AppSpace.s6,
                  children: [
                    MacroTag(label: a.level.label, color: a.level.color, icon: a.level.icon),
                    if ((a.category ?? '').isNotEmpty) MacroTag(label: a.category!, color: AppColors.textSecondary),
                    if ((a.modality ?? '').isNotEmpty)
                      MacroTag(label: kAchievementModalities[a.modality] ?? a.modality!, color: AppColors.textSecondary),
                  ],
                ),
                if ((a.teamName ?? '').isNotEmpty) ...[
                  const SizedBox(height: AppSpace.s8),
                  Row(
                    children: [
                      Icon(Symbols.shield_rounded, size: 16, color: AppColors.iconMuted),
                      const SizedBox(width: AppSpace.s6),
                      Expanded(
                        child: Text('achievements.con'.trParams({'a': '${a.teamName}'}),
                            style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.label)),
                      ),
                    ],
                  ),
                ],
                if (a.coachNames.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.s8),
                  Row(
                    children: [
                      Icon(Symbols.sports_rounded, size: 16, color: AppColors.iconMuted),
                      const SizedBox(width: AppSpace.s6),
                      Expanded(
                        child: Text(
                            '${a.coachNames.length == 1 ? 'Entrenador' : 'Entrenadores'}: ${a.coachNames.join(', ')}',
                            style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.label)),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (onTap != null) Icon(Symbols.edit_rounded, size: 18, color: AppColors.iconMuted),
        ],
      ),
    );
  }
}

// ── Editor ──────────────────────────────────────────────────────────────

class _AchievementEditor extends StatefulWidget {
  final Achievement? initial;
  final List<AchievementCoach> coaches;
  final List<AchievementTeam> teams;
  const _AchievementEditor({this.initial, required this.coaches, this.teams = const []});

  @override
  State<_AchievementEditor> createState() => _AchievementEditorState();
}

class _AchievementEditorState extends State<_AchievementEditor> {
  static const _other = '__other__';
  static const _none = '__none__';

  final _form = GlobalKey<FormState>();
  late final TextEditingController _tournament;
  late final TextEditingController _location;
  late final TextEditingController _position;
  late final TextEditingController _coachName;
  late final TextEditingController _teamName;
  late final TextEditingController _notes;
  String? _placeCode;
  late DateTime _date;
  late AchievementLevel _level;
  late Medal _medal;
  String? _category;
  String? _modality;
  /// Entrenadores de la app marcados (ids) y los escritos a mano (sin cuenta).
  final Set<String> _coaches = {};
  final List<String> _freeCoaches = [];
  late String _teamChoice;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final a = widget.initial;
    _tournament = TextEditingController(text: a?.tournament ?? '');
    _location = TextEditingController(text: a?.location ?? '');
    _position = TextEditingController(text: a?.position?.toString() ?? '');
    _notes = TextEditingController(text: a?.notes ?? '');
    _placeCode = a?.placeCode;
    _date = a?.eventDate ?? DateTime.now();
    _level = a?.level ?? AchievementLevel.local;
    _medal = a?.medal ?? Medal.oro;
    _category = kBocciaCategories.contains(a?.category) ? a?.category : null;
    _modality = kAchievementModalities.containsKey(a?.modality) ? a?.modality : null;
    _coachName = TextEditingController();
    final refs = a == null
        ? const <AchievementCoachRef>[]
        : a.coaches.isNotEmpty
            ? a.coaches
            : [if ((a.coachName ?? '').isNotEmpty || a.coachId != null) AchievementCoachRef(id: a.coachId, name: a.coachName ?? '')];
    for (final r in refs) {
      if (r.id != null && widget.coaches.any((c) => c.id == r.id)) {
        _coaches.add(r.id!);
      } else if (r.name.trim().isNotEmpty) {
        _freeCoaches.add(r.name.trim());
      }
    }
    if (a == null) {
      final current = widget.coaches.where((c) => c.current).toList();
      if (current.length == 1) _coaches.add(current.first.id);
    }

    // Equipo o club: de la lista (actual o de logros anteriores) o escrito.
    _teamName = TextEditingController();
    final byId = a?.teamId == null ? null : widget.teams.where((t) => t.teamId == a!.teamId).firstOrNull;
    final byName = (a?.teamName ?? '').trim().isEmpty
        ? null
        : widget.teams.where((t) => t.name.toLowerCase() == a!.teamName!.trim().toLowerCase()).firstOrNull;
    if (byId != null) {
      _teamChoice = _teamValue(byId);
    } else if (byName != null) {
      _teamChoice = _teamValue(byName);
    } else if ((a?.teamName ?? '').trim().isNotEmpty) {
      _teamChoice = _other;
      _teamName.text = a!.teamName!.trim();
    } else {
      final current = widget.teams.where((t) => t.current).toList();
      _teamChoice = a == null && current.length == 1 ? _teamValue(current.first) : _none;
    }
  }

  static String _teamValue(AchievementTeam t) => t.teamId != null ? 'id:${t.teamId}' : 'name:${t.name}';

  @override
  void dispose() {
    _tournament.dispose();
    _location.dispose();
    _position.dispose();
    _coachName.dispose();
    _teamName.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1980),
      lastDate: DateTime.now().add(const Duration(days: 366)),
    );
    if (d != null) setState(() => _date = d);
  }

  /// Pasa el nombre escrito a la lista de entrenadores sin cuenta.
  void _addFreeCoach() {
    final name = _coachName.text.trim();
    if (name.length < 3) return;
    final exists = _freeCoaches.any((n) => n.toLowerCase() == name.toLowerCase()) ||
        widget.coaches.any((c) => c.name.toLowerCase() == name.toLowerCase() && _coaches.contains(c.id));
    setState(() {
      if (!exists) _freeCoaches.add(name);
      _coachName.clear();
    });
  }

  /// Entrenadores de la app agrupados por equipo; los de logros anteriores al final.
  List<(String, List<AchievementCoach>)> get _coachGroups {
    final groups = <String, List<AchievementCoach>>{};
    for (final c in widget.coaches.where((c) => c.current)) {
      (groups[(c.teamName ?? '').trim().isEmpty ? 'perfil.misEquipos'.tr : c.teamName!.trim()] ??= []).add(c);
    }
    final past = widget.coaches.where((c) => !c.current).toList();
    return [
      for (final e in groups.entries) (e.key, e.value),
      if (past.isNotEmpty) ('achievements.logrosAnteriores'.tr, past),
    ];
  }

  Widget _coachSelector() {
    Widget tile(AchievementCoach c) {
      final on = _coaches.contains(c.id);
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.s6),
        child: Material(
          color: on ? AppColors.primary10 : AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            side: BorderSide(color: on ? AppColors.primary : AppColors.border),
          ),
          child: CheckboxListTile(
            value: on,
            onChanged: (v) => setState(() => v == true ? _coaches.add(c.id) : _coaches.remove(c.id)),
            dense: true,
            activeColor: AppColors.primary,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
            secondary: CircleAvatar(
              radius: 17,
              backgroundColor: AppColors.primary20,
              backgroundImage: (c.image ?? '').startsWith('http') ? NetworkImage(c.image!) : null,
              child: (c.image ?? '').startsWith('http')
                  ? null
                  : Text(_initials(c.name), style: const TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700)),
            ),
            title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: c.current || (c.teamName ?? '').isEmpty ? null : Text('achievements.anterior'.trParams({'a': '${c.teamName}'})),
          ),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: EdgeInsets.only(bottom: AppSpace.s8),
        child: Text(
          'achievements.marcaTodosTeAcompanaron'.tr,
          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
        ),
      ),
      for (final (group, coaches) in _coachGroups) ...[
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.s6, bottom: AppSpace.s6),
          child: Text(group.toUpperCase(),
              style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: AppColors.textSecondary, letterSpacing: 0.3)),
        ),
        for (final c in coaches) tile(c),
      ],
      if (widget.coaches.isEmpty)
        Padding(
          padding: EdgeInsets.only(bottom: AppSpace.s6),
          child: Text('achievements.cuandoPertenezcasEquipoPodras'.tr,
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ),
      if (_freeCoaches.isNotEmpty) ...[
        Padding(
          padding: EdgeInsets.only(top: AppSpace.s6, bottom: AppSpace.s6),
          child: Text('achievements.sinCuentaApp'.tr,
              style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: AppColors.textSecondary, letterSpacing: 0.3)),
        ),
        Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
          for (final n in _freeCoaches)
            InputChip(label: Text(n), onDeleted: () => setState(() => _freeCoaches.remove(n))),
        ]),
      ],
      const SizedBox(height: AppSpace.s8),
      TextFormField(
        controller: _coachName,
        textCapitalization: TextCapitalization.words,
        maxLength: 150,
        onFieldSubmitted: (_) => _addFreeCoach(),
        decoration: _dec('achievements.agregarEntrenadorPorNombre'.tr, icon: Symbols.person_add_alt_rounded, hint: 'achievements.siNoEstaApp'.tr).copyWith(
          counterText: '',
          suffixIcon: IconButton(
            tooltip: 'eq.agregar'.tr,
            icon: const Icon(Symbols.add_circle_rounded),
            onPressed: _addFreeCoach,
          ),
        ),
      ),
    ]);
  }

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return (parts.first[0] + (parts.length > 1 ? parts[1][0] : '')).toUpperCase();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    _addFreeCoach();
    final coaches = <AchievementCoachRef>[
      for (final c in widget.coaches)
        if (_coaches.contains(c.id)) AchievementCoachRef(id: c.id, name: c.name, teamName: c.teamName),
      for (final n in _freeCoaches) AchievementCoachRef(name: n),
    ];
    if (coaches.length > 8) {
      setState(() => _error = 'achievements.puedesMarcarMaximo8'.tr);
      return;
    }
    String? teamId;
    String? teamName;
    if (_teamChoice == _other) {
      teamName = _teamName.text.trim().isEmpty ? null : _teamName.text.trim();
    } else if (_teamChoice != _none) {
      final t = widget.teams.firstWhere((t) => _teamValue(t) == _teamChoice);
      teamId = t.teamId;
      teamName = t.name;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final res = await AchievementService.instance.save(Achievement(
      id: widget.initial?.id,
      tournament: _tournament.text.trim(),
      eventDate: _date,
      level: _level,
      location: _location.text.trim().isEmpty ? null : _location.text.trim(),
      placeCode: _placeCode,
      category: _category,
      modality: _modality,
      medal: _medal,
      position: int.tryParse(_position.text.trim()),
      coachId: coaches.isEmpty ? null : coaches.first.id,
      coachName: coaches.isEmpty ? null : coaches.first.name,
      coaches: coaches,
      teamId: teamId,
      teamName: teamName,
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    ));
    if (!mounted) return;
    if (res.ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _saving = false;
        _error = res.error;
      });
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('communityProfileEdit.eliminarLogro'.tr),
        content: Text('bocciaCalibration.eliminar'.trParams({'a': '${widget.initial!.tournament}'})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('comun.cancelar'.tr)),
          AppButton.danger(onPressed: () => Navigator.pop(ctx, true), child: Text('privacySecurity.eliminar'.tr)),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _saving = true);
    final res = await AchievementService.instance.delete(widget.initial!.id!);
    if (!mounted) return;
    if (res.ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _saving = false;
        _error = res.error;
      });
    }
  }

  InputDecoration _dec(String label, {IconData? icon, String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: icon == null ? null : Icon(icon, size: 20),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        isDense: true,
      );

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.s12, bottom: AppSpace.s8),
        child: Text(t, style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
      );

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 700;
    Widget pair(Widget a, Widget b) => wide
        ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: a),
            const SizedBox(width: AppSpace.s12),
            Expanded(child: b),
          ])
        : Column(children: [a, const SizedBox(height: AppSpace.s12), b]);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Container(
          margin: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + AppSpace.s24),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
          ),
          child: Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: Form(
              key: _form,
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s12, AppSpace.s20, AppSpace.s24),
                children: [
                  const SizedBox(height: AppSpace.s12),
                  Row(
                    children: [
                      MedalBadge(medal: _medal, size: 40),
                      const SizedBox(width: AppSpace.s12),
                      Expanded(
                        child: Text(widget.initial == null ? 'achievements.nuevoLogro'.tr : 'achievements.editarLogro'.tr,
                            style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w700)),
                      ),
                      if (widget.initial != null)
                        IconButton(
                          tooltip: 'privacySecurity.eliminar'.tr,
                          onPressed: _saving ? null : _delete,
                          icon: Icon(Symbols.delete_outline_rounded, color: AppColors.error),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.s16),
                  TextFormField(
                    controller: _tournament,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: _dec('ach.torneo'.tr, icon: Symbols.stadium_rounded, hint: 'achievements.ejCampeonatoNacionalBoccia'.tr),
                    validator: (v) => (v ?? '').trim().length < 3 ? 'achievements.escribeNombreTorneo'.tr : null,
                  ),
                  const SizedBox(height: AppSpace.s12),
                  pair(
                    InkWell(
                      onTap: _pickDate,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      child: InputDecorator(
                        decoration: _dec('ae.fecha'.tr, icon: Symbols.event_rounded),
                        child: Text('${_date.day.toString().padLeft(2, '0')}/${_date.month.toString().padLeft(2, '0')}/${_date.year}'),
                      ),
                    ),
                    PlaceSearchField(
                      initialCode: _placeCode,
                      label: 'lp.ciudad'.tr,
                      decoration: (label, icon, {hint}) => _dec(label, icon: icon, hint: hint),
                      onChanged: (p) => _placeCode = p?.placeCode,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s12),
                  TextFormField(
                    controller: _location,
                    textCapitalization: TextCapitalization.words,
                    decoration: _dec('teamMacrocycle.sedeEscenarioOpcional'.tr, icon: Symbols.stadium_rounded),
                  ),
                  _label('achievements.nivelTorneo'.tr),
                  Wrap(
                    spacing: AppSpace.s8,
                    runSpacing: AppSpace.s8,
                    children: [
                      for (final l in AchievementLevel.values)
                        ChoiceChip(
                          avatar: Icon(l.icon, size: 16, color: _level == l ? l.color : AppColors.iconMuted),
                          label: Text(l.label),
                          selected: _level == l,
                          onSelected: (_) => setState(() => _level = l),
                          selectedColor: l.color.withValues(alpha: 0.14),
                          labelStyle: TextStyle(
                              color: _level == l ? l.color : AppColors.textSecondary, fontWeight: FontWeight.w600),
                        ),
                    ],
                  ),
                  _label('achievements.resultado'.tr),
                  Wrap(
                    spacing: AppSpace.s8,
                    runSpacing: AppSpace.s8,
                    children: [
                      for (final m in Medal.values)
                        ChoiceChip(
                          avatar: Icon(m.isMedal ? Symbols.emoji_events_rounded : Symbols.stadium_rounded,
                              size: 16, color: m.color),
                          label: Text(m.label),
                          selected: _medal == m,
                          onSelected: (_) => setState(() => _medal = m),
                          selectedColor: m.color.withValues(alpha: 0.16),
                          labelStyle: TextStyle(
                              color: _medal == m ? AppColors.textPrimary : AppColors.textSecondary,
                              fontWeight: FontWeight.w600),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.s12),
                  pair(
                    TextFormField(
                      controller: _position,
                      keyboardType: TextInputType.number,
                      decoration: _dec('ach.puestoOpcional'.tr, icon: Symbols.format_list_numbered_rounded),
                      validator: (v) {
                        final t = (v ?? '').trim();
                        if (t.isEmpty) return null;
                        final n = int.tryParse(t);
                        return n == null || n < 1 || n > 500 ? 'achievements.puestoNoValido'.tr : null;
                      },
                    ),
                    DropdownButtonFormField<String?>(
                      initialValue: _category,
                      decoration: _dec('editProfile.categoria'.tr, icon: Symbols.category_rounded),
                      items: [
                        DropdownMenuItem(value: null, child: Text('achievements.sinCategoria'.tr)),
                        for (final c in kBocciaCategories) DropdownMenuItem(value: c, child: Text(c)),
                      ],
                      onChanged: (v) => setState(() => _category = v),
                    ),
                  ),
                  _label('comp.modalidad'.tr),
                  Wrap(
                    spacing: AppSpace.s8,
                    children: [
                      for (final e in kAchievementModalities.entries)
                        ChoiceChip(
                          label: Text(e.value),
                          selected: _modality == e.key,
                          onSelected: (v) => setState(() => _modality = v ? e.key : null),
                          selectedColor: AppColors.primary10,
                        ),
                    ],
                  ),
                  _label('achievements.equipoClub'.tr),
                  DropdownButtonFormField<String>(
                    initialValue: _teamChoice,
                    isExpanded: true,
                    decoration: _dec('achievements.conEquipoCompitio'.tr, icon: Symbols.shield_rounded),
                    items: [
                      DropdownMenuItem(value: _none, child: Text('tablero.sinEquipo'.tr)),
                      for (final t in widget.teams)
                        DropdownMenuItem(
                          value: _teamValue(t),
                          child: Text(t.current ? t.name : 'achievements.anterior'.trParams({'a': '${t.name}'}), overflow: TextOverflow.ellipsis),
                        ),
                      DropdownMenuItem(value: _other, child: Text('achievements.otroEquipoClubSeleccion'.tr)),
                    ],
                    onChanged: (v) => setState(() => _teamChoice = v ?? _none),
                  ),
                  if (_teamChoice == _other) ...[
                    const SizedBox(height: AppSpace.s12),
                    TextFormField(
                      controller: _teamName,
                      textCapitalization: TextCapitalization.words,
                      maxLength: 150,
                      decoration: _dec('achievements.nombreEquipoClub'.tr, icon: Symbols.groups_2_rounded,
                          hint: 'achievements.ejClubBocciaMonteria'.tr),
                      validator: (v) =>
                          _teamChoice == _other && (v ?? '').trim().length < 2 ? 'athleteAddDialogs.escribeNombre'.tr : null,
                    ),
                  ],
                  Padding(
                    padding: EdgeInsets.only(top: AppSpace.s6),
                    child: Text('achievements.logroEsTuyoSigue'.tr,
                        style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                  ),
                  _label('achievements.entrenadoresCompartenEsteLogro'.tr),
                  _coachSelector(),
                  const SizedBox(height: AppSpace.s12),
                  TextFormField(
                    controller: _notes,
                    maxLines: 3,
                    maxLength: 1000,
                    decoration: _dec('comp.notas'.tr, hint: 'achievements.rivalesMarcadorAnecdotas'.tr),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.s8),
                      child: Text(_error!, style: TextStyle(color: AppColors.error)),
                    ),
                  const SizedBox(height: AppSpace.s4),
                  Row(
                    children: [
                      Expanded(
                        child: AppButton.secondary(onPressed: _saving ? null : () => Navigator.pop(context), child: Text('comun.cancelar'.tr)),
                      ),
                      const SizedBox(width: AppSpace.s12),
                      Expanded(
                        child: AppButton.primary(onPressed: _saving ? null : _save, icon: _saving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Symbols.check_rounded), child: Text('comun.guardar'.tr)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Medallas por equipo o club ──────────────────────────────────────────

class _TeamTallyList extends StatelessWidget {
  final List<AchievementTeamTally> teams;
  const _TeamTallyList({required this.teams});

  @override
  Widget build(BuildContext context) {
    return MacroCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s6),
      child: Column(
        children: [
          for (var i = 0; i < teams.length; i++) ...[
            if (i > 0) Divider(height: 1, color: AppColors.border),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
              child: Row(children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: teams[i].isUnassigned ? AppColors.surfaceVariant : AppColors.primary10,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(teams[i].isUnassigned ? Symbols.help_rounded : Symbols.shield_rounded,
                      size: 20, color: teams[i].isUnassigned ? AppColors.iconMuted : AppColors.primary),
                ),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(
                        child: Text(teams[i].name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                      ),
                      if (teams[i].current) ...[
                        const SizedBox(width: AppSpace.s6),
                        MacroTag(label: 'privacySecurity.actual'.tr, color: AppColors.primary),
                      ],
                    ]),
                    Text('${teams[i].tournaments} ${teams[i].tournaments == 1 ? 'torneo' : 'torneos'}',
                        style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                  ]),
                ),
                const SizedBox(width: AppSpace.s8),
                MedalTallyRow(
                  tally: MedalTally(
                    athleteId: '',
                    gold: teams[i].gold,
                    silver: teams[i].silver,
                    bronze: teams[i].bronze,
                    tournaments: teams[i].tournaments,
                  ),
                  size: 22,
                  fixedSlots: true,
                ),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}
