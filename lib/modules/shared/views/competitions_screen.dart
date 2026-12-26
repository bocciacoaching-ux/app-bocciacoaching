import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/i18n/i18n_dates.dart';
import '../../../core/network/app_messenger.dart';
import '../../../core/services/competition_service.dart';
import '../../../core/services/organization_service.dart';
import '../../../core/services/team_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/date_range_pick.dart';
import '../../../shared/widgets/location_picker.dart';
import '../../../core/services/team_invitation_service.dart';
import '../widgets/competition_matches_dialog.dart';
import 'competition_results_screen.dart';
import '../../../shared/widgets/notification_ui.dart';
import '../../../shared/widgets/profile_menu_button.dart';
import '../../../shared/widgets/team_end_drawer.dart';
import '../../../shared/widgets/team_selector_chip.dart';
import '../../../data/providers/team_provider.dart';

// Etiquetas de nivel, estado y medalla en el idioma de la app.
String _nivelTr(String level) => 'comp.nivel.$level'.tr;

/// Rango de fechas corto: «12 – 16 mar 2027» o «28 mar – 2 abr 2027».
String competitionRangeText(DateTime start, DateTime? end) {
  final e = end ?? start;
  if (DateUtils.isSameDay(start, e)) return fechaCorta(start);
  if (start.year == e.year && start.month == e.month) return '${start.day} – ${fechaCorta(e)}';
  if (start.year == e.year) return '${fechaCorta(start, year: false)} – ${fechaCorta(e)}';
  return '${fechaCorta(start)} – ${fechaCorta(e)}';
}

/// Días que dura (inclusive): «1 día», «5 días».
String competitionDaysText(DateTime start, DateTime? end) {
  final n = DateUtils.dateOnly(end ?? start).difference(DateUtils.dateOnly(start)).inDays + 1;
  return n == 1 ? 'comp.nDias1'.tr : 'comp.nDias'.trParams({'n': '$n'});
}

/// Para abrir las competencias de una entidad (desde su módulo).
class CompetitionsArgs {
  final String orgId;
  final String orgName;
  const CompetitionsArgs({required this.orgId, required this.orgName});
}

/// Competencias (torneos): crear, convocar atletas (les llega notificación) y
/// registrar resultados, que alimentan el palmarés de cada atleta.
/// Sin [args] son las del entrenador; con [args], las de la entidad.
/// En celular van en una columna; en tablet en dos y en escritorio en tres.
class CompetitionsScreen extends StatefulWidget {
  final CompetitionsArgs? args;
  const CompetitionsScreen({super.key, this.args});

  @override
  State<CompetitionsScreen> createState() => _CompetitionsScreenState();
}

class _CompetitionsScreenState extends State<CompetitionsScreen> {
  List<Competition>? _items;
  String? _error;
  String _tab = 'scheduled';
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  String? get _orgId => widget.args?.orgId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await CompetitionService.instance.list(orgId: _orgId);
    if (!mounted) return;
    setState(() {
      _items = r.data;
      _error = r.ok ? null : r.error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final fromEntity = widget.args != null;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final selectedTeam = fromEntity ? null : context.watch<TeamProvider>().selectedTeam;
    return AppScaffold(
      key: _scaffoldKey,
      maxContentWidth: AppContentWidth.wide,
      backgroundColor: AppColors.background,
      drawer: fromEntity ? null : const AppDrawer(activeRoute: AppDrawerRoute.competencias),
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        // Desde el menú lleva la misma barra que las demás secciones: equipo,
        // notificaciones y perfil. Desde una entidad, el título con su nombre.
        title: fromEntity
            ? Text('${'comp.titulo'.tr} · ${widget.args!.orgName}', style: const TextStyle(fontWeight: FontWeight.w600))
            : TeamSelectorChip(
                teamName: selectedTeam?.nameTeam ?? 'tablero.sinEquipo'.tr,
                teamFlag: selectedTeam?.flag ?? '',
                teamSubtitle: selectedTeam?.country ?? '',
                teamImageUrl: selectedTeam?.image,
                onTap: () => _scaffoldKey.currentState?.openEndDrawer(),
              ),
        actions: fromEntity
            ? null
            : [
                NotificationBell(),
                const ProfileMenuButton(),
                const SizedBox(width: AppSpace.s8),
              ],
      ),
      endDrawer: fromEntity
          ? null
          : TeamEndDrawer(onTeamSelected: (team) => context.read<TeamProvider>().selectTeam(team)),
      // En tablet y escritorio el botón va en el encabezado de la página.
      floatingActionButton: wide
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _edit(null),
              backgroundColor: AppColors.primaryFill,
              foregroundColor: Colors.white,
              icon: const Icon(Symbols.add_rounded),
              label: Text('comp.nueva'.tr),
            ),
      body: SafeArea(child: RefreshIndicator(onRefresh: _load, child: LayoutBuilder(builder: (context, c) => _body(c.maxWidth)))),
    );
  }

  Widget _body(double width) {
    final cols = width >= 1100 ? 3 : (width >= 700 ? 2 : 1);
    final pad = cols == 1 ? AppSpace.s16 : AppSpace.s24;
    final header = cols == 1 ? null : _header(cols == 3);
    if (_error != null) {
      return ListView(padding: EdgeInsets.all(pad), children: [
        if (header != null) header,
        Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm)),
      ]);
    }
    final items = _items;
    if (items == null) return const Center(child: CircularProgressIndicator());
    if (items.isEmpty) {
      return ListView(padding: EdgeInsets.all(pad), children: [
        if (header != null) header,
        const SizedBox(height: AppSpace.s32),
        Icon(Symbols.emoji_events_rounded, size: 56, color: AppColors.iconMuted),
        const SizedBox(height: AppSpace.s12),
        Text(
          'comp.vacio'.tr,
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm, height: 1.5),
        ),
      ]);
    }
    final shown = items.where((c) => c.status == _tab).toList();
    // Próximas: la más cercana primero; realizadas y canceladas: la más reciente primero.
    shown.sort((a, b) {
      final da = a.startDate ?? DateTime(2000), db = b.startDate ?? DateTime(2000);
      return _tab == 'scheduled' ? da.compareTo(db) : db.compareTo(da);
    });
    // Columnas independientes (tipo mosaico) para que una tarjeta alta no deje huecos.
    final columns = List.generate(cols, (_) => <Widget>[]);
    for (var i = 0; i < shown.length; i++) {
      columns[i % cols].add(Padding(padding: const EdgeInsets.only(bottom: AppSpace.s12), child: _card(shown[i])));
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(pad, cols == 1 ? AppSpace.s12 : AppSpace.s20, pad, 96),
      children: [
        if (header != null) header,
        if (cols == 1)
          _tabs(items, expand: true)
        else
          Wrap(
            spacing: AppSpace.s16,
            runSpacing: AppSpace.s12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [_tabs(items, expand: false), if (cols == 3) _stats(items)],
          ),
        const SizedBox(height: AppSpace.s16),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.s32),
            child: Text('comp.vacioTab'.tr,
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm)),
          )
        else
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < cols; i++) ...[
              if (i > 0) const SizedBox(width: AppSpace.s16),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: columns[i])),
            ],
          ]),
      ],
    );
  }

  Widget _header(bool desktop) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.s16),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('comp.titulo'.tr,
                  style: TextStyle(fontSize: desktop ? 26 : 24, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
              const SizedBox(height: AppSpace.s4),
              Text('comp.subtitulo'.tr, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
            ]),
          ),
          const SizedBox(width: AppSpace.s16),
          AppButton.primary(
            onPressed: () => _edit(null),
            icon: const Icon(Symbols.add_rounded, size: 18),
            child: Text('comp.nueva'.tr),
          ),
        ]),
      );

  Widget _tabs(List<Competition> items, {required bool expand}) {
    int count(String s) => items.where((c) => c.status == s).length;
    final seg = SegmentedButton<String>(
      showSelectedIcon: false,
      segments: [
        for (final (s, label) in [
          ('scheduled', 'comp.proximas'.tr),
          ('done', 'comp.realizadas'.tr),
          ('cancelled', 'comp.canceladas'.tr),
        ])
          ButtonSegment(value: s, label: Text('$label ${count(s)}', maxLines: 1, softWrap: false)),
      ],
      selected: {_tab},
      onSelectionChanged: (v) => setState(() => _tab = v.first),
    );
    return expand ? SizedBox(width: double.infinity, child: seg) : seg;
  }

  Widget _stats(List<Competition> items) {
    final now = DateTime.now();
    final upcoming = items.where((c) => c.status == 'scheduled').toList();
    final convoked = {for (final c in upcoming) ...c.athletes.map((a) => a.athleteId)}.length;
    final medals = items
        .where((c) => c.status == 'done' && c.startDate?.year == now.year)
        .expand((c) => c.athletes)
        .where((a) => a.medal != null && a.medal != 'participacion')
        .length;
    Widget tile(String value, String label, Color color) => Container(
          constraints: const BoxConstraints(minWidth: 130),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s8),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.border),
          ),
          child: Semantics(
            label: '$label: $value',
            excludeSemantics: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(value, style: TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w700, color: color)),
              Text(label, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            ]),
          ),
        );
    return Wrap(spacing: AppSpace.s12, runSpacing: AppSpace.s8, children: [
      tile('${upcoming.length}', 'comp.proximas'.tr, AppColors.primaryStrong),
      tile('$convoked', 'comp.statConvocados'.tr, AppColors.textStrong),
      tile('$medals', 'comp.statMedallas'.trParams({'a': '${now.year}'}), AppColors.warning),
    ]);
  }

  Widget _chip(String text, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.full)),
        child: Text(text, style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600, color: fg)),
      );

  /// Bloque de fecha: mes arriba y días abajo (MAR / 12–16).
  Widget _dateBlock(Competition c) {
    final s = c.startDate;
    final done = c.status != 'scheduled';
    final e = c.endDate ?? s;
    String month = '';
    String days = '—';
    if (s != null && e != null) {
      month = s.month == e.month || e.isBefore(s)
          ? mesCorto(s.month)
          : '${mesCorto(s.month)}–${mesCorto(e.month)}';
      days = DateUtils.isSameDay(s, e) || e.isBefore(s) ? '${s.day}' : '${s.day}–${e.day}';
    }
    return Container(
      width: 62,
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s6, horizontal: AppSpace.s2),
      decoration: BoxDecoration(
        color: done ? AppColors.surfaceVariant : AppColors.primaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(children: [
        Text(month.replaceAll('.', '').toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: AppType.caption,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: done ? AppColors.textSecondary : AppColors.primaryStrong)),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(days, style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
        ),
      ]),
    );
  }

  String _whenText(Competition c) {
    final s = c.startDate;
    if (s == null) return '';
    if (c.status != 'scheduled') return '${s.year}';
    final today = DateUtils.dateOnly(DateTime.now());
    final start = DateUtils.dateOnly(s);
    final end = DateUtils.dateOnly(c.endDate ?? s);
    final n = start.difference(today).inDays;
    final rel = n > 1
        ? 'comp.enNDias'.trParams({'n': '$n'})
        : n == 1
            ? 'comp.manana'.tr
            : (!end.isBefore(today) ? (n == 0 ? 'comp.hoy'.tr : 'comp.enCurso'.tr) : fechaCorta(s));
    return '$rel · ${competitionDaysText(s, c.endDate)}';
  }

  /// Iniciales de los convocados; los que no tienen cuenta van con borde gris.
  Widget _avatars(List<({String name, bool guest})> list) {
    const shown = 4;
    final colors = [AppColors.primaryContainer, AppColors.successContainer, AppColors.warningBg, AppColors.surfaceVariant];
    String initials(String name) {
      final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
      if (parts.isEmpty) return '?';
      return (parts.first[0] + (parts.length > 1 ? parts[1][0] : '')).toUpperCase();
    }

    final take = list.take(shown).toList();
    return ExcludeSemantics(
      child: SizedBox(
        width: 26.0 + (take.length - 1) * 18,
        height: 26,
        child: Stack(children: [
          for (var i = 0; i < take.length; i++)
            Positioned(
              left: i * 18.0,
              child: Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: take[i].guest ? AppColors.surfaceVariant : colors[i % colors.length],
                  shape: BoxShape.circle,
                  border: take[i].guest
                      ? Border.all(color: AppColors.iconMuted, width: 1.5)
                      : Border.all(color: AppColors.surface, width: 2),
                ),
                child: Text(initials(take[i].name),
                    style: TextStyle(
                        fontSize: AppType.caption,
                        fontWeight: FontWeight.w700,
                        color: take[i].guest ? AppColors.textSecondary : AppColors.primaryStrong)),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _card(Competition c) {
    final (levelBg, levelFg) = switch (c.level) {
      'nacional' => (AppColors.primaryContainer, AppColors.primaryStrong),
      'regional' => (AppColors.successContainer, AppColors.success),
      'internacional' => (AppColors.warningBg, AppColors.warning),
      _ => (AppColors.surfaceVariant, AppColors.textSecondary),
    };
    final cats = competitionCategoryLabel(c.category);
    final modality = switch (c.modality) {
      'individual' => 'comp.individual'.tr,
      'parejas' => 'comp.parejas'.tr,
      'equipos' => 'comp.equipos'.tr,
      _ => null,
    };
    final medals = c.athletes.where((a) => a.medal != null && a.medal != 'participacion').length;
    final people = [
      for (final a in c.athletes) (name: a.name, guest: false),
      for (final g in c.guests) (name: g.name, guest: true),
    ];
    final noAccount = c.guests.isEmpty ? '' : ' · ${'comp.sc.nSinCuenta'.trParams({'n': '${c.guests.length}'})}';
    final peopleText = people.isEmpty
        ? 'comp.sinConvocados'.tr
        : c.status == 'done'
            ? '${c.athletes.length} ${c.athletes.length == 1 ? 'comp.atleta'.tr : 'comp.atletas'.tr} · $medals ${medals == 1 ? 'comp.medalla1'.tr : 'comp.medallas'.tr}'
            : '${people.length} ${people.length == 1 ? 'comp.convocado'.tr : 'comp.convocados'.tr}$noAccount';
    final where = [
      if ((c.location ?? '').isNotEmpty) c.location!,
      if (_whenText(c).isNotEmpty) _whenText(c),
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(
            label: c.startDate == null ? null : competitionRangeText(c.startDate!, c.endDate),
            excludeSemantics: true,
            child: _dateBlock(c),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.name,
                  style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              const SizedBox(height: AppSpace.s6),
              Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s4, children: [
                _chip(_nivelTr(c.level), levelBg, levelFg),
                if (cats != null) _chip(cats, AppColors.surfaceVariant, AppColors.textSecondary),
                if (modality != null) _chip(modality, AppColors.surfaceVariant, AppColors.textSecondary),
                if (c.resultsPending && c.status != 'cancelled')
                  _chip('comp.res.sinGuardar'.tr, AppColors.warningBg, AppColors.warning),
                if (c.status == 'cancelled') _chip('comp.estado.cancelled'.tr, AppColors.errorContainer, AppColors.error),
              ]),
              if (where.isNotEmpty) ...[
                const SizedBox(height: AppSpace.s6),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(Symbols.place_rounded, size: 14, color: AppColors.textSecondary),
                  ),
                  const SizedBox(width: AppSpace.s4),
                  Expanded(
                    child: Text(where, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                  ),
                ]),
              ],
            ]),
          ),
          if (c.status == 'scheduled')
            PopupMenuButton<String>(
              tooltip: 'comp.masOpciones'.tr,
              icon: Icon(Symbols.more_vert_rounded, color: AppColors.iconMuted),
              onSelected: (v) {
                if (v == 'edit') _edit(c);
                if (v == 'cancel') _cancel(c);
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'edit', child: Text('comp.editar'.tr)),
                PopupMenuItem(value: 'cancel', child: Text('comp.cancelarComp'.tr)),
              ],
            ),
        ]),
        const SizedBox(height: AppSpace.s8),
        const Divider(height: 1),
        const SizedBox(height: AppSpace.s8),
        Row(children: [
          if (people.isNotEmpty) ...[_avatars(people), const SizedBox(width: AppSpace.s8)],
          Expanded(
            child: Text(peopleText,
                style: TextStyle(
                    fontSize: AppType.label,
                    fontWeight: FontWeight.w600,
                    color: people.isEmpty ? AppColors.textSecondary : AppColors.textPrimary)),
          ),
        ]),
        if (c.pendingMatches > 0 && c.status != 'cancelled') ...[
          const SizedBox(height: AppSpace.s8),
          _matchesBanner(c),
        ],
        if (c.status != 'cancelled') ...[
          const SizedBox(height: AppSpace.s8),
          // «Convocar» ocupa lo que necesita y «Registrar resultados» el resto,
          // para que su texto entre en una línea; si no entran, los botones se apilan.
          LayoutBuilder(builder: (context, box) {
            final convoke = c.status == 'scheduled'
                ? AppButton.secondary(
                    onPressed: () => _convoke(c),
                    size: AppButtonSize.sm,
                    color: AppColors.primaryStrong,
                    expand: box.maxWidth < 330,
                    icon: const Icon(Symbols.campaign_rounded, size: 18),
                    child: Text('comp.convocar'.tr),
                  )
                : null;
            final results = AppButton.secondary(
              // Se puede registrar la tabla aunque no se haya convocado a nadie.
              onPressed: () => _results(c),
              size: AppButtonSize.sm,
              color: AppColors.primaryStrong,
              expand: true,
              icon: const Icon(Symbols.military_tech_rounded, size: 18),
              child: Text(c.status == 'done' ? 'comp.corregirResultados'.tr : 'comp.registrarResultados'.tr,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            );
            if (convoke == null) return results;
            if (box.maxWidth < 330) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                results,
                const SizedBox(height: AppSpace.s8),
                convoke,
              ]);
            }
            return Row(children: [
              convoke,
              const SizedBox(width: AppSpace.s8),
              Expanded(child: results),
            ]);
          }),
        ],
      ]),
    );
  }

  /// Aviso: alguien sin cuenta podría tener una ya (coincide el nombre).
  Widget _matchesBanner(Competition c) => Material(
        color: AppColors.warningBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: AppColors.warning.withValues(alpha: 0.35)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: () => _reviewMatches(c),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
              child: Row(children: [
                Icon(Symbols.link_rounded, size: 18, color: AppColors.warning),
                const SizedBox(width: AppSpace.s8),
                Expanded(
                  child: Text(
                    c.pendingMatches == 1 ? 'comp.vin.aviso1'.tr : 'comp.vin.avisoN'.trParams({'n': '${c.pendingMatches}'}),
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textPrimary, height: 1.35),
                  ),
                ),
                const SizedBox(width: AppSpace.s8),
                Text('comp.vin.revisar'.tr,
                    style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: AppColors.warning)),
              ]),
            ),
          ),
        ),
      );

  Future<void> _reviewMatches(Competition c) async {
    await showCompetitionMatches(context, c);
    if (mounted) _load();
  }

  // ── Crear / editar ────────────────────────────────────────────────

  Future<void> _edit(Competition? c) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _EditDialog(competition: c, orgId: _orgId),
    );
    if (saved == true) {
      setState(() => _tab = 'scheduled');
      _load();
    }
  }

  Future<void> _cancel(Competition c) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('comp.cancelarComp'.tr),
        content: Text('comp.cancelarMsj'.trParams({'nombre': c.name})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('comp.no'.tr)),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('comp.siCancelar'.tr)),
        ],
      ),
    );
    if (sure != true) return;
    final r = await CompetitionService.instance.cancel(c.id);
    if (!mounted) return;
    AppMessenger.show(r.ok ? (r.message ?? 'comp.cancelada'.tr) : r.error!, isError: !r.ok);
    if (r.ok) _load();
  }

  // ── Convocatoria ──────────────────────────────────────────────────

  Future<void> _convoke(Competition c) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _ConvokeDialog(
        competition: c,
        orgId: _orgId,
        coachId: context.read<SessionProvider>().session?.userId,
      ),
    );
    if (changed == true) _load();
  }

  // ── Resultados ────────────────────────────────────────────────────

  Future<void> _results(Competition c) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => CompetitionResultsScreen(competitionId: c.id, name: c.name, orgId: _orgId),
    ));
    if (mounted) _load();
  }
}

// ════════════════════════════════════════════════════════════════════
// Diálogo: crear / editar
// ════════════════════════════════════════════════════════════════════

/// En celular ocupa la pantalla; en tablet y escritorio es un modal centrado
/// a dos columnas. Las fechas se eligen en un solo calendario y las
/// categorías pueden ser una, varias o todas.
class _EditDialog extends StatefulWidget {
  final Competition? competition;
  final String? orgId;
  const _EditDialog({this.competition, this.orgId});

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final _name = TextEditingController(text: widget.competition?.name ?? '');
  /// Sede del catálogo de división política.
  late String? _placeCode = widget.competition?.placeCode;

  /// Sede escrita a mano en competencias anteriores (sin código del catálogo).
  late String? _legacyLocation =
      (widget.competition?.placeCode ?? '').isEmpty && (widget.competition?.location ?? '').trim().isNotEmpty
          ? widget.competition!.location!.trim()
          : null;
  late final _notes = TextEditingController(text: widget.competition?.notes ?? '');
  late String _level = widget.competition?.level ?? 'local';
  late String? _modality = widget.competition?.modality;
  late DateTime? _start = widget.competition?.startDate;
  late DateTime? _end = widget.competition?.endDate;

  /// Una nueva empieza abierta a todas; una guardada, con las suyas.
  late final Set<String> _cats = widget.competition == null
      ? {...competitionClasses}
      : {...competitionCategoryList(widget.competition!.category)};

  /// Texto libre de competencias anteriores que no son clasificaciones.
  late final String? _legacyCategory = widget.competition != null &&
          competitionCategoryList(widget.competition!.category).isEmpty &&
          (widget.competition!.category ?? '').trim().isNotEmpty
      ? widget.competition!.category!.trim()
      : null;

  bool _saving = false;
  String? _error;

  bool get _all => _cats.length == competitionClasses.length;

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDates() async {
    final now = DateTime.now();
    final picked = await pickDateRange(
      context,
      start: _start,
      end: _end ?? _start,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year + 3, 12, 31),
      helpText: 'comp.fechasTitulo'.tr,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _start = picked.start;
      _end = picked.end;
      _error = null;
    });
  }

  void _toggleAll() => setState(() => _all ? _cats.clear() : _cats.addAll(competitionClasses));

  void _toggle(String c) => setState(() => _cats.contains(c) ? _cats.remove(c) : _cats.add(c));

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.length < 3) {
      setState(() => _error = 'competitions.escribeNombreCompetencia'.tr);
      return;
    }
    if (_start == null) {
      setState(() => _error = 'competitions.eligeFechaCompetencia'.tr);
      return;
    }
    if (_cats.isEmpty && _legacyCategory == null) {
      setState(() => _error = 'comp.eligeCategoria'.tr);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final r = await CompetitionService.instance.save(
      id: widget.competition?.id,
      name: name,
      level: _level,
      category: _cats.isEmpty ? _legacyCategory : competitionClasses.where(_cats.contains).join(','),
      modality: _modality,
      // Con lugar del catálogo, el servidor guarda su nombre; si no, queda la sede de antes.
      location: _placeCode == null ? _legacyLocation : null,
      placeCode: _placeCode,
      startDate: _start!,
      endDate: _end != null && !DateUtils.isSameDay(_end, _start) ? _end : null,
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      orgId: widget.orgId,
    );
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _saving = false;
        _error = r.error;
      });
      return;
    }
    AppMessenger.show(r.message ?? 'competitions.competenciaGuardada'.tr);
    Navigator.pop(context, true);
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.s6),
        child: Text(text, style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
      );

  Widget _nameField() => TextField(
        controller: _name,
        autofocus: widget.competition == null,
        maxLength: 200,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
            labelText: 'comp.nombre'.tr, hintText: 'comp.nombreHint'.tr, border: const OutlineInputBorder(), counterText: ''),
      );

  Widget _datesField() {
    final has = _start != null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      InkWell(
        onTap: _saving ? null : _pickDates,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: 'comp.fechas'.tr,
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Symbols.date_range_rounded),
          ),
          child: Text(
            has ? competitionRangeText(_start!, _end) : 'comp.fechasElegir'.tr,
            style: TextStyle(fontSize: AppType.body, color: has ? AppColors.textStrong : AppColors.textSecondary),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: AppSpace.s4, left: AppSpace.s4),
        child: Text(
          has ? '${'comp.fechasAyuda'.tr} · ${competitionDaysText(_start!, _end)}' : 'comp.fechasAyuda'.tr,
          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
        ),
      ),
    ]);
  }

  Widget _locationField() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PlaceSearchField(
          initialCode: _placeCode,
          label: 'comp.sede'.tr,
          decoration: (label, icon, {hint}) => InputDecoration(
            labelText: label,
            hintText: hint,
            border: const OutlineInputBorder(),
            prefixIcon: Icon(icon),
          ),
          onChanged: (p) => setState(() {
            _placeCode = p?.placeCode;
            if (p != null) _legacyLocation = null;
          }),
        ),
        if (_legacyLocation != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s4, left: AppSpace.s4),
            child: Text('comp.sedeAnterior'.trParams({'a': _legacyLocation ?? ''}),
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ),
      ]);

  Widget _categories() {
    Widget chip(String label, bool on, VoidCallback onTap) => FilterChip(
          label: Text(label),
          selected: on,
          onSelected: _saving ? null : (_) => onTap(),
          showCheckmark: true,
          selectedColor: AppColors.primaryContainer,
          checkmarkColor: AppColors.primaryStrong,
          labelStyle: TextStyle(
            fontWeight: on ? FontWeight.w600 : FontWeight.w500,
            color: on ? AppColors.primaryStrong : AppColors.textPrimary,
          ),
          side: BorderSide(color: on ? AppColors.primaryStrong : AppColors.border),
        );
    final help = _all
        ? 'comp.categoriasTodasAyuda'.tr
        : (_cats.isEmpty && _legacyCategory != null)
            ? 'comp.categoriaAnterior'.trParams({'a': _legacyCategory ?? ''})
            : 'comp.categoriasAyuda'.tr;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _label('comp.categorias'.tr),
      Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
        chip('comp.todas'.tr, _all, _toggleAll),
        for (final c in competitionClasses) chip(c, _cats.contains(c), () => _toggle(c)),
      ]),
      const SizedBox(height: AppSpace.s6),
      Text(help, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
    ]);
  }

  Widget _levelField() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _label('comp.nivel'.tr),
        LayoutBuilder(builder: (context, c) {
          final short = c.maxWidth < 420;
          return SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              for (final l in competitionLevels)
                ButtonSegment(
                  value: l,
                  tooltip: _nivelTr(l),
                  label: Text(short && l == 'internacional' ? 'comp.nivelCorto.internacional'.tr : _nivelTr(l),
                      maxLines: 1, softWrap: false, overflow: TextOverflow.fade),
                ),
            ],
            selected: {_level},
            onSelectionChanged: _saving ? null : (v) => setState(() => _level = v.first),
          );
        }),
      ]);

  Widget _modalityField() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _label('comp.modalidad'.tr),
        SegmentedButton<String>(
          showSelectedIcon: false,
          emptySelectionAllowed: true,
          segments: [
            ButtonSegment(value: 'individual', label: Text('comp.individual'.tr, maxLines: 1, softWrap: false)),
            ButtonSegment(value: 'parejas', label: Text('comp.parejas'.tr, maxLines: 1, softWrap: false)),
            ButtonSegment(value: 'equipos', label: Text('comp.equipos'.tr, maxLines: 1, softWrap: false)),
          ],
          selected: {if (_modality != null) _modality!},
          onSelectionChanged: _saving ? null : (v) => setState(() => _modality = v.isEmpty ? null : v.first),
        ),
      ]);

  Widget _notesField() => TextField(
        controller: _notes,
        minLines: 2,
        maxLines: 4,
        maxLength: 1000,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: 'comp.notas'.tr,
          hintText: 'comp.notasHint'.tr,
          border: const OutlineInputBorder(),
          alignLabelWithHint: true,
          counterText: '',
        ),
      );

  Widget _form(bool wide) {
    const gap = SizedBox(height: AppSpace.s16);
    const hgap = SizedBox(width: AppSpace.s16);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _nameField(),
      gap,
      if (wide)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: _datesField()),
          hgap,
          Expanded(child: _locationField()),
        ])
      else
        _datesField(),
      gap,
      _categories(),
      gap,
      if (wide)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 5, child: _levelField()),
          hgap,
          Expanded(flex: 4, child: _modalityField()),
        ])
      else ...[
        _levelField(),
        gap,
        _modalityField(),
        gap,
        _locationField(),
      ],
      gap,
      _notesField(),
      if (_error != null) ...[
        const SizedBox(height: AppSpace.s8),
        Text(_error!, style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm)),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.competition == null ? 'comp.nueva'.tr : 'comp.editarTitulo'.tr;
    final size = MediaQuery.sizeOf(context);
    if (size.width < 600) {
      return Dialog.fullscreen(
        child: Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: AppColors.surface,
            elevation: AppElevation.none,
            leading: IconButton(
              tooltip: 'comun.cancelar'.tr,
              icon: const Icon(Symbols.close_rounded),
              onPressed: _saving ? null : () => Navigator.pop(context),
            ),
            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: AppSpace.s12),
                child: AppButton.primary(
                  onPressed: _saving ? null : _save,
                  loading: _saving,
                  size: AppButtonSize.sm,
                  child: Text('comun.guardar'.tr),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: SingleChildScrollView(padding: const EdgeInsets.all(AppSpace.s16), child: _form(false)),
          ),
        ),
      );
    }
    return Dialog(
      insetPadding: const EdgeInsets.all(AppSpace.s24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 760, maxHeight: size.height - 48),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s24, AppSpace.s16, AppSpace.s12, AppSpace.s8),
            child: Row(children: [
              Expanded(
                child: Text(title, style: TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
              ),
              IconButton(
                tooltip: 'comun.cerrar'.tr,
                icon: const Icon(Symbols.close_rounded),
                onPressed: _saving ? null : () => Navigator.pop(context),
              ),
            ]),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(AppSpace.s24, AppSpace.s8, AppSpace.s24, AppSpace.s16),
              child: _form(size.width >= 760),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s24, AppSpace.s12, AppSpace.s24, AppSpace.s16),
            child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: Text('comun.cancelar'.tr)),
              const SizedBox(width: AppSpace.s8),
              AppButton.primary(
                onPressed: _saving ? null : _save,
                loading: _saving,
                child: Text('comp.guardarCompetencia'.tr),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════
// Diálogo: convocar atletas
// ════════════════════════════════════════════════════════════════════

class _ConvokeDialog extends StatefulWidget {
  final Competition competition;
  final String? orgId;
  final String? coachId;
  const _ConvokeDialog({required this.competition, this.orgId, this.coachId});

  @override
  State<_ConvokeDialog> createState() => _ConvokeDialogState();
}

/// Convocar: los atletas propios (con cuenta) y quienes todavía no tienen
/// cuenta. En celular van en dos pestañas; en tablet y escritorio, lado a lado.
class _ConvokeDialogState extends State<_ConvokeDialog> {
  List<({String id, String name})>? _candidates;
  final Set<String> _picked = {};
  late final Set<String> _convoked = widget.competition.athletes.map((a) => a.athleteId).toSet();
  late List<CompetitionGuest> _guests = widget.competition.guests;
  bool _sending = false;
  bool _changed = false;
  String? _error;
  int _tab = 0;

  // Formulario de quien no tiene cuenta.
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  String? _category;
  bool _inviteToTeam = false;
  bool _adding = false;
  String? _guestError;

  @override
  void initState() {
    super.initState();
    _loadCandidates();
    _email.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _loadCandidates() async {
    try {
      final byId = <String, String>{};
      if (widget.orgId != null) {
        final r = await OrganizationService.instance.members(widget.orgId!);
        for (final m in r.data ?? const <OrgMember>[]) {
          if (m.role == 'athlete' && m.status == 'active' && (m.userId ?? '').isNotEmpty) byId[m.userId!] = m.name;
        }
      } else if (widget.coachId != null) {
        final teams = await TeamService().getTeamsForUser(coachId: widget.coachId!) ?? const [];
        for (final t in teams) {
          final members = await TeamService()
                  .getUsersForTeam(teamId: t.teamId, rolId: AppConstants.roleAthleteId) ??
              const [];
          for (final m in members) {
            byId[m.userId] = '${m.firstName} ${m.lastName}'.trim();
          }
        }
      }
      if (!mounted) return;
      final list = byId.entries.map((e) => (id: e.key, name: e.value)).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      setState(() => _candidates = list);
    } catch (_) {
      if (mounted) setState(() => _candidates = const []);
    }
  }

  Future<void> _send() async {
    if (_picked.isEmpty) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    final r = await CompetitionService.instance.convoke(widget.competition.id, _picked.toList());
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _sending = false;
        _error = r.error;
      });
      return;
    }
    AppMessenger.show(r.message ?? 'competitions.convocatoriaEnviada'.tr);
    Navigator.pop(context, true);
  }

  Future<void> _remove(String athleteId, String name) async {
    final r = await CompetitionService.instance.removeAthlete(widget.competition.id, athleteId);
    if (!mounted) return;
    if (!r.ok) {
      setState(() => _error = r.error);
      return;
    }
    setState(() {
      _convoked.remove(athleteId);
      _changed = true;
    });
    AppMessenger.show('competitions.yaNoEstaConvocatoria'.trParams({'a': name}));
  }

  /// Equipo al que se invita a quien no tiene cuenta: el elegido arriba.
  String? get _teamId => widget.orgId == null ? context.read<TeamProvider>().selectedTeam?.teamId : null;

  Future<void> _addGuest() async {
    final first = _first.text.trim();
    final last = _last.text.trim();
    final email = _email.text.trim();
    if (first.isEmpty || last.isEmpty) {
      setState(() => _guestError = 'comp.sc.escribeNombre'.tr);
      return;
    }
    setState(() {
      _adding = true;
      _guestError = null;
    });
    final r = await CompetitionService.instance.addGuest(
      widget.competition.id,
      firstName: first,
      lastName: last,
      category: _category,
      email: email,
    );
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _adding = false;
        _guestError = r.error;
      });
      return;
    }
    // La invitación al equipo va aparte: si falla, la convocatoria ya quedó.
    var invited = false;
    final teamId = _teamId;
    if (_inviteToTeam && email.isNotEmpty && teamId != null) {
      final inv = await TeamInvitationService.instance.invite(teamId: teamId, email: email, name: '$first $last');
      invited = inv.ok;
      if (!inv.ok && mounted) AppMessenger.show(inv.error ?? 'comp.sc.noInvito'.tr, isError: true);
    }
    if (!mounted) return;
    setState(() {
      _guests = r.data?.guests ?? _guests;
      _changed = true;
      _adding = false;
      _first.clear();
      _last.clear();
      _email.clear();
      _category = null;
      _inviteToTeam = false;
    });
    AppMessenger.show(invited ? 'comp.sc.agregadoInvitado'.tr : 'comp.sc.agregado'.tr);
  }

  Future<void> _removeGuest(CompetitionGuest g) async {
    final r = await CompetitionService.instance.removeGuest(widget.competition.id, g.id);
    if (!mounted) return;
    if (!r.ok) {
      setState(() => _guestError = r.error);
      return;
    }
    setState(() {
      _guests = r.data?.guests ?? _guests.where((x) => x.id != g.id).toList();
      _changed = true;
    });
    AppMessenger.show('competitions.yaNoEstaConvocatoria'.trParams({'a': g.name}));
  }

  // ── Mis atletas ────────────────────────────────────────────────────

  Widget _athletes() {
    final candidates = _candidates;
    if (candidates == null) {
      return const Padding(padding: EdgeInsets.all(AppSpace.s24), child: Center(child: CircularProgressIndicator()));
    }
    if (candidates.isEmpty) {
      return Text('comp.sinCandidatos'.tr, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('comp.convocarInfo'.tr, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
      const SizedBox(height: AppSpace.s8),
      for (final a in candidates)
        _convoked.contains(a.id)
            ? ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Symbols.check_circle_rounded, fill: 1, color: AppColors.success, size: 22),
                title: Text(a.name, style: TextStyle(fontSize: AppType.bodySm)),
                subtitle: Text('comp.convocadoLabel'.tr, style: TextStyle(fontSize: AppType.caption)),
                trailing: IconButton(
                  icon: Icon(Symbols.close_rounded, size: 18, color: AppColors.iconMuted),
                  tooltip: 'comp.quitarConv'.tr,
                  onPressed: _sending ? null : () => _remove(a.id, a.name),
                ),
              )
            : CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _picked.contains(a.id),
                title: Text(a.name, style: TextStyle(fontSize: AppType.bodySm)),
                onChanged: _sending ? null : (v) => setState(() => v == true ? _picked.add(a.id) : _picked.remove(a.id)),
              ),
    ]);
  }

  // ── Sin cuenta ─────────────────────────────────────────────────────

  Widget _guestForm({required bool tinted}) {
    final hasEmail = _email.text.trim().isNotEmpty;
    final canInvite = _teamId != null;
    InputDecoration deco(String label, {String? hint, IconData? icon}) => InputDecoration(
          labelText: label,
          hintText: hint,
          border: const OutlineInputBorder(),
          filled: true,
          fillColor: AppColors.surface,
          prefixIcon: icon == null ? null : Icon(icon),
          isDense: true,
        );
    return Container(
      padding: tinted ? const EdgeInsets.all(AppSpace.s16) : EdgeInsets.zero,
      decoration: tinted
          ? BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.lg))
          : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('comp.sc.agregarTitulo'.tr,
            style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
        const SizedBox(height: AppSpace.s12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: TextField(
              controller: _first,
              textCapitalization: TextCapitalization.words,
              maxLength: 100,
              decoration: deco('comp.sc.nombre'.tr).copyWith(counterText: ''),
            ),
          ),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: TextField(
              controller: _last,
              textCapitalization: TextCapitalization.words,
              maxLength: 100,
              decoration: deco('comp.sc.apellido'.tr).copyWith(counterText: ''),
            ),
          ),
        ]),
        const SizedBox(height: AppSpace.s12),
        Text('comp.sc.categoria'.tr,
            style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
        const SizedBox(height: AppSpace.s6),
        Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
          for (final cat in competitionClasses)
            ChoiceChip(
              label: Text(cat),
              selected: _category == cat,
              selectedColor: AppColors.primaryContainer,
              labelStyle: TextStyle(
                fontWeight: _category == cat ? FontWeight.w600 : FontWeight.w500,
                color: _category == cat ? AppColors.primaryStrong : AppColors.textPrimary,
              ),
              onSelected: _adding ? null : (on) => setState(() => _category = on ? cat : null),
            ),
        ]),
        const SizedBox(height: AppSpace.s12),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          maxLength: 256,
          decoration: deco('comp.sc.correo'.tr, icon: Symbols.mail_outline_rounded)
              .copyWith(counterText: '', helperText: 'comp.sc.correoAyuda'.tr, helperMaxLines: 3),
        ),
        if (canInvite) ...[
          const SizedBox(height: AppSpace.s4),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _inviteToTeam && hasEmail,
            onChanged: _adding || !hasEmail ? null : (v) => setState(() => _inviteToTeam = v),
            title: Text('comp.sc.invitar'.tr, style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600)),
            subtitle: Text(hasEmail ? 'comp.sc.invitarAyuda'.tr : 'comp.sc.invitarSinCorreo'.tr,
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ),
        ],
        if (_guestError != null) ...[
          const SizedBox(height: AppSpace.s4),
          Text(_guestError!, style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm)),
        ],
        const SizedBox(height: AppSpace.s8),
        AppButton.secondary(
          onPressed: _adding ? null : _addGuest,
          loading: _adding,
          expand: true,
          color: AppColors.primaryStrong,
          icon: const Icon(Symbols.person_add_rounded, size: 18),
          child: Text('comp.sc.agregar'.tr),
        ),
      ]),
    );
  }

  Widget _guestList() {
    if (_guests.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(top: AppSpace.s16, bottom: AppSpace.s4),
        child: Text('comp.sc.listaTitulo'.trParams({'n': '${_guests.length}'}),
            style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
      ),
      for (final g in _guests)
        ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          leading: CircleAvatar(
            radius: 18,
            backgroundColor: AppColors.surfaceVariant,
            child: Icon(Symbols.person_outline_rounded, size: 18, color: AppColors.textSecondary),
          ),
          title: Text(g.name, style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600)),
          subtitle: Text(
            [
              if (g.category != null) g.category!,
              (g.email ?? '').isEmpty ? 'comp.sc.sinCorreo'.tr : 'comp.sc.esperandoCuenta'.tr,
            ].join(' · '),
            style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
          ),
          trailing: IconButton(
            icon: Icon(Symbols.close_rounded, size: 18, color: AppColors.iconMuted),
            tooltip: 'comp.quitarConv'.tr,
            onPressed: _adding ? null : () => _removeGuest(g),
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 760;
    final title = 'comp.convocarTitulo'.trParams({'nombre': widget.competition.name});
    final error = _error == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: AppSpace.s8),
            child: Text(_error!, style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm)),
          );
    final convokeButton = AppButton.primary(
      onPressed: _sending || _picked.isEmpty ? null : _send,
      loading: _sending,
      child: Text(_picked.isEmpty ? 'comp.convocar'.tr : 'comp.convocarN'.trParams({'n': '${_picked.length}'})),
    );

    if (!wide) {
      // Celular: pestañas «Mis atletas» y «Sin cuenta», a pantalla completa.
      return Dialog.fullscreen(
        child: Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: AppColors.surface,
            elevation: AppElevation.none,
            leading: IconButton(
              tooltip: 'comun.cerrar'.tr,
              icon: const Icon(Symbols.close_rounded),
              onPressed: _sending ? null : () => Navigator.pop(context, _changed),
            ),
            title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          body: SafeArea(
            child: ListView(padding: const EdgeInsets.all(AppSpace.s16), children: [
              SegmentedButton<int>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: 0, label: Text('comp.sc.misAtletas'.tr)),
                  ButtonSegment(
                    value: 1,
                    label: Text(_guests.isEmpty
                        ? 'comp.sc.sinCuenta'.tr
                        : '${'comp.sc.sinCuenta'.tr} ${_guests.length}'),
                  ),
                ],
                selected: {_tab},
                onSelectionChanged: (v) => setState(() => _tab = v.first),
              ),
              const SizedBox(height: AppSpace.s16),
              if (_tab == 0) ...[
                _athletes(),
                if (error != null) error,
              ] else ...[
                _guestForm(tinted: false),
                _guestList(),
              ],
            ]),
          ),
          bottomNavigationBar: _tab == 0
              ? SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s12),
                    child: convokeButton,
                  ),
                )
              : null,
        ),
      );
    }

    return Dialog(
      insetPadding: const EdgeInsets.all(AppSpace.s24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 920, maxHeight: size.height - 48),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s24, AppSpace.s16, AppSpace.s12, AppSpace.s8),
            child: Row(children: [
              Expanded(
                child: Text(title, style: TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
              ),
              IconButton(
                tooltip: 'comun.cerrar'.tr,
                icon: const Icon(Symbols.close_rounded),
                onPressed: _sending ? null : () => Navigator.pop(context, _changed),
              ),
            ]),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(AppSpace.s24, AppSpace.s8, AppSpace.s24, AppSpace.s16),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('comp.sc.misAtletas'.tr,
                        style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
                    const SizedBox(height: AppSpace.s8),
                    _athletes(),
                    if (error != null) error,
                    _guestList(),
                  ]),
                ),
                const SizedBox(width: AppSpace.s24),
                Expanded(child: _guestForm(tinted: true)),
              ]),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s24, AppSpace.s12, AppSpace.s24, AppSpace.s16),
            child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(
                  onPressed: _sending ? null : () => Navigator.pop(context, _changed), child: Text('comun.cerrar'.tr)),
              const SizedBox(width: AppSpace.s8),
              convokeButton,
            ]),
          ),
        ]),
      ),
    );
  }
}
