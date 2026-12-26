import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

import '../../../core/network/app_messenger.dart';
import '../../../core/services/competition_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../widgets/competition_entry_editor.dart';

/// Pestañas de la tabla: las cuatro clasificaciones, parejas y equipos.
const _tabs = ['bc1', 'bc2', 'bc3', 'bc4', 'parejas', 'equipos'];

String _tabLabel(String tab) => switch (tab) {
      'parejas' => 'comp.parejas'.tr,
      'equipos' => 'comp.equipos'.tr,
      _ => tab.toUpperCase(),
    };

/// Participantes de una competencia por categoría, de todas las delegaciones,
/// con el puesto de cada uno y los del propio equipo resaltados.
///
/// Quien la gestiona agrega y corrige (cada participante se guarda al
/// agregarlo) y con «Guardar resultados» los puestos de sus atletas pasan al
/// palmarés. El atleta convocado ([athlete]) la ve en solo lectura.
class CompetitionResultsScreen extends StatefulWidget {
  final String competitionId;
  final String name;
  final String? orgId;
  final bool athlete;

  const CompetitionResultsScreen({
    super.key,
    required this.competitionId,
    required this.name,
    this.orgId,
    this.athlete = false,
  });

  @override
  State<CompetitionResultsScreen> createState() => _CompetitionResultsScreenState();
}

class _CompetitionResultsScreenState extends State<CompetitionResultsScreen> with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: _tabs.length, vsync: this);
  CompetitionBoard? _board;
  String? _error;
  String _branch = 'unica';
  String _pairs = 'parejas_bc3';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _tab.addListener(() {
      if (!_tab.indexIsChanging && mounted) setState(_pickSubdivision);
    });
    _load(first: true);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  String get _tabKey => _tabs[_tab.index];
  bool get _individual => _tabKey.startsWith('bc');
  String get _event => _tabKey == 'parejas' ? _pairs : _tabKey;
  String get _entryBranch => _individual ? _branch : 'unica';

  Future<void> _load({bool first = false}) async {
    final r = await CompetitionService.instance.board(widget.competitionId);
    if (!mounted) return;
    setState(() {
      _error = r.ok ? null : r.error;
      if (r.data != null) _board = r.data;
      if (first && r.data != null) {
        _tab.index = _initialTab(r.data!);
        _pickSubdivision();
      }
    });
  }

  /// Abre donde está el propio equipo; si no, donde hay participantes; si no,
  /// en la primera categoría de la competencia.
  int _initialTab(CompetitionBoard b) {
    int of(CompetitionEntry e) => _tabs.indexOf(e.event.startsWith('parejas') ? 'parejas' : e.event);
    final entry = b.entries.where((e) => e.mine).firstOrNull ?? b.entries.firstOrNull;
    if (entry != null) return of(entry).clamp(0, _tabs.length - 1);
    final cats = competitionCategoryList(b.competition.category);
    return cats.isEmpty ? 0 : _tabs.indexOf(cats.first.toLowerCase());
  }

  /// Al cambiar de pestaña, si la rama elegida está vacía pasa a una con gente.
  void _pickSubdivision() {
    final b = _board;
    if (b == null) return;
    if (_individual && b.of(_event, _branch).isEmpty) {
      final own = b.entries.where((e) => e.event == _event && e.mine).firstOrNull;
      final any = own ?? b.entries.where((e) => e.event == _event).firstOrNull;
      if (any != null) _branch = any.branch;
    } else if (_tabKey == 'parejas' && b.of(_pairs, 'unica').isEmpty) {
      final any = b.entries.where((e) => e.event.startsWith('parejas')).firstOrNull;
      if (any != null) _pairs = any.event;
    }
  }

  // ── Acciones ──────────────────────────────────────────────────────

  List<String> get _delegations {
    final seen = <String>{};
    return [
      for (final e in _board?.entries ?? const <CompetitionEntry>[])
        if (seen.add(e.delegation.toLowerCase())) e.delegation,
    ]..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }

  void _update(CompetitionBoard board) {
    if (mounted) setState(() => _board = board);
  }

  Future<void> _edit([CompetitionEntry? entry]) => showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => CompetitionEntryDialog(
          competitionId: widget.competitionId,
          event: entry?.event ?? _event,
          branch: entry?.branch ?? _entryBranch,
          entry: entry,
          delegations: () => _delegations,
          onSaved: _update,
        ),
      );

  Future<void> _publish() async {
    setState(() => _saving = true);
    final r = await CompetitionService.instance.publishEntries(widget.competitionId);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (r.data != null) _board = r.data;
    });
    AppMessenger.show(r.ok ? (r.message ?? 'competitions.resultadosRegistradosPalmares'.tr) : r.error!, isError: !r.ok);
  }

  // ── Pantalla ──────────────────────────────────────────────────────

  bool get _canEdit => _board?.canEdit ?? false;

  /// Hay algo que guardar: cambios pendientes o una competencia aún sin cerrar.
  bool get _canPublish {
    final b = _board;
    return b != null && b.canEdit && b.entries.isNotEmpty && (b.competition.resultsPending || b.competition.status != 'done');
  }

  Widget _publishButton({bool small = false}) => AppButton.primary(
        onPressed: _canPublish && !_saving ? _publish : null,
        loading: _saving,
        size: small ? AppButtonSize.sm : AppButtonSize.md,
        child: Text(small ? 'comun.guardar'.tr : 'comp.guardarResultados'.tr),
      );

  @override
  Widget build(BuildContext context) {
    // Con el menú fijo (escritorio) sigue a la vista; en celular y tablet va la flecha para volver.
    final menu = AppScaffold.usesPersistentDrawer(context) && widget.orgId == null;
    final phone = MediaQuery.sizeOf(context).width < 700;
    return AppScaffold(
      maxContentWidth: AppContentWidth.wide,
      backgroundColor: AppColors.background,
      drawer: menu
          ? AppDrawer(activeRoute: widget.athlete ? AppDrawerRoute.misCompetencias : AppDrawerRoute.competencias)
          : null,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('comp.res.titulo'.tr, style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w600)),
          Text(widget.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w400, color: AppColors.textSecondary)),
        ]),
        actions: [
          if (_canEdit)
            Padding(padding: const EdgeInsets.only(right: AppSpace.s12), child: Center(child: _publishButton(small: phone))),
        ],
      ),
      bottomNavigationBar: _canEdit && phone
          ? Container(
              decoration: BoxDecoration(color: AppColors.surface, border: Border(top: BorderSide(color: AppColors.border))),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
                  child: AppButton.primary(
                    onPressed: _edit,
                    expand: true,
                    icon: const Icon(Symbols.add_rounded, size: 18),
                    child: Text(competitionAddLabel(_event)),
                  ),
                ),
              ),
            )
          : null,
      body: SafeArea(child: LayoutBuilder(builder: (context, c) => _body(c.maxWidth))),
    );
  }

  Widget _body(double width) {
    final b = _board;
    if (b == null) {
      if (_error == null) return const Center(child: CircularProgressIndicator());
      return ListView(padding: const EdgeInsets.all(AppSpace.s24), children: [
        Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm)),
      ]);
    }
    final wide = width >= 700;
    final panel = width >= 1040;
    final entries = b.of(_event, _entryBranch);
    final table = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (b.canEdit && b.competition.resultsPending) ...[_pendingNote(), const SizedBox(height: AppSpace.s12)],
      if (wide) _tableCard(entries, inline: panel) else ..._phoneList(entries),
    ]);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(wide ? AppSpace.s24 : 0, wide ? AppSpace.s20 : 0, wide ? AppSpace.s24 : 0, AppSpace.s32),
        children: [
          if (!wide) ...[
            Material(color: AppColors.surface, child: _tabBar(b)),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, 0),
              child: table,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, 0),
              child: _summary(b),
            ),
          ] else if (panel)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: table),
              const SizedBox(width: AppSpace.s16),
              SizedBox(width: 300, child: _summary(b)),
            ])
          else ...[
            table,
            const SizedBox(height: AppSpace.s16),
            _summary(b),
          ],
        ],
      ),
    );
  }

  Widget _pendingNote() => Container(
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(color: AppColors.warningContainer, borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Symbols.info_rounded, size: 18, color: AppColors.warning),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text('comp.res.pendiente'.tr,
                style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary, height: 1.4)),
          ),
        ]),
      );

  Widget _tabBar(CompetitionBoard b) {
    int count(String tab) => b.entries.where((e) => tab == 'parejas' ? e.event.startsWith('parejas') : e.event == tab).length;
    return TabBar(
      controller: _tab,
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      labelColor: AppColors.primaryStrong,
      unselectedLabelColor: AppColors.textSecondary,
      indicatorColor: AppColors.primary,
      dividerColor: AppColors.border,
      labelStyle: const TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700),
      unselectedLabelStyle: const TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w500),
      labelPadding: const EdgeInsets.symmetric(horizontal: AppSpace.s12),
      tabs: [
        for (final t in _tabs) Tab(text: count(t) == 0 ? _tabLabel(t) : '${_tabLabel(t)} ${count(t)}'),
      ],
    );
  }

  /// Rama en los individuales y clase en parejas; los equipos no se dividen.
  Widget? _subdivision() {
    if (_tabKey == 'equipos') return null;
    final options = _individual
        ? [for (final b in competitionBranches) (b, 'comp.res.rama.$b'.tr)]
        : [for (final e in const ['parejas_bc3', 'parejas_bc4']) (e, competitionEventLabel(e))];
    return Semantics(
      container: true,
      label: _individual ? 'comp.res.rama'.tr : null,
      child: SegmentedButton<String>(
        showSelectedIcon: false,
        segments: [
          for (final (v, label) in options) ButtonSegment(value: v, label: Text(label, maxLines: 1, softWrap: false)),
        ],
        selected: {_individual ? _branch : _pairs},
        onSelectionChanged: (v) => setState(() => _individual ? _branch = v.first : _pairs = v.first),
      ),
    );
  }

  String _countText(int n) => n == 1 ? 'comp.res.participante1'.tr : 'comp.res.participantes'.trParams({'n': '$n'});

  Widget _empty() => Padding(
        padding: const EdgeInsets.all(AppSpace.s24),
        child: Text('comp.res.vacio'.tr,
            textAlign: TextAlign.center, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
      );

  BoxDecoration get _cardBox => BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      );

  // ── Celular ───────────────────────────────────────────────────────

  List<Widget> _phoneList(List<CompetitionEntry> entries) {
    final mine = entries.where((e) => e.mine).toList();
    final sub = _subdivision();
    return [
      if (sub != null) ...[sub, const SizedBox(height: AppSpace.s12)],
      if (mine.isNotEmpty) ...[
        Container(
          padding: const EdgeInsets.all(AppSpace.s12),
          decoration: BoxDecoration(color: AppColors.headerGradientTop, borderRadius: BorderRadius.circular(AppRadius.lg)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(widget.athlete ? 'comp.res.misResultados'.tr : 'comp.res.miEquipoCategoria'.tr,
                style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600, color: AppColors.onColorMuted)),
            for (final e in mine)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.s8),
                child: Row(children: [
                  CompetitionPlace(e.position, size: 32),
                  const SizedBox(width: AppSpace.s12),
                  Expanded(
                    child: Text(e.names,
                        style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w600, color: AppColors.white)),
                  ),
                  const SizedBox(width: AppSpace.s8),
                  Text('comp.res.deN'.trParams({'n': '${entries.length}'}),
                      style: TextStyle(fontSize: AppType.label, color: AppColors.onColorMuted)),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: AppSpace.s12),
      ],
      Container(
        decoration: _cardBox,
        clipBehavior: Clip.antiAlias,
        child: entries.isEmpty
            ? _empty()
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(
                  padding: const EdgeInsets.all(AppSpace.s12),
                  child: Text(_countText(entries.length),
                      style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
                ),
                for (final e in entries) _phoneRow(e),
              ]),
      ),
    ];
  }

  Widget _phoneRow(CompetitionEntry e) {
    final group = e.members.length > 1;
    return Material(
      color: e.mine ? AppColors.primaryContainer : AppColors.surface,
      child: InkWell(
        onTap: _canEdit ? () => _edit(e) : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
          child: Row(children: [
            CompetitionPlace(e.position),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(group ? e.delegation : e.names,
                    style: TextStyle(
                        fontSize: AppType.body,
                        fontWeight: e.mine ? FontWeight.w700 : FontWeight.w600,
                        color: AppColors.textStrong)),
                const SizedBox(height: AppSpace.s2),
                Text(group ? e.members.map((m) => m.fullName).join('\n') : e.delegation,
                    style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary, height: 1.4)),
              ]),
            ),
            const SizedBox(width: AppSpace.s8),
            _status(e, compact: true),
          ]),
        ),
      ),
    );
  }

  /// «Mi equipo», «En Boccia Coaching» o «Sin cuenta».
  Widget _status(CompetitionEntry e, {bool compact = false}) {
    if (e.mine) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
        decoration: BoxDecoration(color: AppColors.primaryFill, borderRadius: BorderRadius.circular(AppRadius.full)),
        child: Text(widget.athlete ? 'comp.res.tu'.tr : 'comp.res.miEquipo'.tr,
            style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600, color: AppColors.white)),
      );
    }
    if (e.members.any((m) => m.registered)) {
      return Tooltip(
        message: 'comp.res.registrado'.tr,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Symbols.check_rounded, size: 16, color: AppColors.success),
          if (!compact) ...[
            const SizedBox(width: AppSpace.s2),
            Flexible(
              child: Text('comp.res.registrado'.tr,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600, color: AppColors.success)),
            ),
          ],
        ]),
      );
    }
    if (compact) return const SizedBox.shrink();
    return Text('comp.res.sinCuenta'.tr, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary));
  }

  // ── Tablet y escritorio ───────────────────────────────────────────

  /// Columnas de la tabla; en parejas y equipos nombre y apellido van juntos.
  Widget _cells({required Widget place, required List<Widget> names, required Widget delegation, required Widget status, Widget? action}) =>
      Row(children: [
        SizedBox(width: 58, child: Align(alignment: Alignment.centerLeft, child: place)),
        for (final n in names) Expanded(flex: names.length == 1 ? 6 : 3, child: Padding(padding: const EdgeInsets.only(right: AppSpace.s8), child: n)),
        Expanded(flex: 3, child: Padding(padding: const EdgeInsets.only(right: AppSpace.s8), child: delegation)),
        SizedBox(width: 150, child: Align(alignment: Alignment.centerLeft, child: status)),
        SizedBox(width: 44, child: action),
      ]);

  Widget _tableCard(List<CompetitionEntry> entries, {required bool inline}) {
    final sub = _subdivision();
    final individual = _individual;
    Widget head(String t) => Text(t,
        style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600, color: AppColors.textSecondary));
    Widget cell(String t, {bool bold = false}) => Text(t,
        style: TextStyle(
            fontSize: AppType.body, fontWeight: bold ? FontWeight.w700 : FontWeight.w500, color: AppColors.textStrong, height: 1.4));
    // En escritorio los individuales se agregan en la misma tabla.
    final quickAdd = inline && _canEdit && individual;
    return Container(
      decoration: _cardBox,
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _tabBar(_board!),
        Padding(
          padding: const EdgeInsets.all(AppSpace.s12),
          child: Wrap(
            spacing: AppSpace.s12,
            runSpacing: AppSpace.s8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (sub != null) sub else Text(_countText(entries.length), style: TextStyle(color: AppColors.textSecondary)),
              if (_canEdit && !quickAdd)
                AppButton.secondary(
                  onPressed: _edit,
                  icon: const Icon(Symbols.add_rounded, size: 18),
                  child: Text(competitionAddLabel(_event)),
                )
              else if (sub != null)
                Text(_countText(entries.length),
                    style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
            ],
          ),
        ),
        if (quickAdd)
          Container(
            padding: const EdgeInsets.all(AppSpace.s12),
            decoration: BoxDecoration(
              color: AppColors.background,
              border: Border.symmetric(horizontal: BorderSide(color: AppColors.border)),
            ),
            child: CompetitionEntryEditor(
              // Al cambiar de categoría empieza en blanco.
              key: ValueKey('$_event/$_entryBranch'),
              competitionId: widget.competitionId,
              event: _event,
              branch: _entryBranch,
              delegations: () => _delegations,
              onSaved: _update,
              inline: true,
            ),
          ),
        if (entries.isEmpty)
          _empty()
        else ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
            child: _cells(
              place: head('comp.puestoLabel'.tr),
              names: individual ? [head('comp.res.nombre'.tr), head('comp.res.apellido'.tr)] : [head('comp.res.nombre'.tr)],
              delegation: head('comp.res.delegacion'.tr),
              status: head('comp.res.estado'.tr),
            ),
          ),
          for (final e in entries)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s4),
              constraints: const BoxConstraints(minHeight: 52),
              decoration: BoxDecoration(
                color: e.mine ? AppColors.primaryContainer : null,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: _cells(
                place: CompetitionPlace(e.position),
                names: individual && e.members.isNotEmpty
                    ? [cell(e.members.first.firstName, bold: e.mine), cell(e.members.first.lastName, bold: e.mine)]
                    : [cell(e.members.map((m) => m.fullName).join('\n'), bold: e.mine)],
                delegation: Text(e.delegation, style: TextStyle(fontSize: AppType.body, color: AppColors.textPrimary)),
                status: _status(e),
                action: _canEdit
                    ? IconButton(
                        onPressed: () => _edit(e),
                        tooltip: 'comp.res.editarA'.trParams({'nombre': e.names}),
                        icon: Icon(Symbols.edit_rounded, size: 18, color: AppColors.textSecondary),
                      )
                    : null,
              ),
            ),
        ],
      ]),
    );
  }

  /// Puestos del propio equipo en toda la competencia, y quién falta.
  Widget _summary(CompetitionBoard b) {
    final mine = b.entries.where((e) => e.mine).toList();
    final placed = {for (final e in mine) ...e.members.map((m) => m.userId).whereType<String>()};
    final missing = widget.athlete ? const <CompetitionAthlete>[] : b.competition.athletes.where((a) => !placed.contains(a.athleteId)).toList();
    Widget line(Widget child) => Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s8),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
          child: child,
        );
    return Container(
      decoration: _cardBox,
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.all(AppSpace.s16),
          child: Text(widget.athlete ? 'comp.res.misResultados'.tr : 'comp.res.miEquipoCompetencia'.tr,
              style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
        ),
        if (mine.isEmpty)
          line(Text('comp.res.sinMios'.tr, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary))),
        for (final e in mine)
          line(Row(children: [
            CompetitionPlace(e.position),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(e.names, style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
                Text(
                  [
                    competitionEventLabel(e.event),
                    if (e.branch != 'unica') 'comp.res.rama.${e.branch}'.tr.toLowerCase(),
                    'comp.res.deN'.trParams({'n': '${b.of(e.event, e.branch).length}'}),
                  ].join(' · '),
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                ),
              ]),
            ),
          ])),
        if (missing.isNotEmpty)
          line(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('comp.res.faltan'.tr,
                style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
            const SizedBox(height: AppSpace.s4),
            Text(missing.map((a) => a.name).join(', '),
                style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary, height: 1.4)),
          ])),
      ]),
    );
  }
}

/// Puesto en un cuadro: oro, plata y bronce con su color; guion si no se sabe.
class CompetitionPlace extends StatelessWidget {
  final int? position;
  final double size;
  const CompetitionPlace(this.position, {super.key, this.size = 34});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (position) {
      1 => (AppColors.tint(AppColors.medalGold), AppColors.onTint(AppColors.medalGold)),
      2 => (AppColors.tint(AppColors.medalSilver), AppColors.onTint(AppColors.medalSilver)),
      3 => (AppColors.tint(AppColors.medalBronze), AppColors.onTint(AppColors.medalBronze)),
      _ => (AppColors.surfaceVariant, AppColors.textPrimary),
    };
    return Semantics(
      label: position == null ? 'comp.sinResultado'.tr : 'comp.puesto'.trParams({'n': '$position'}),
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(AppSpace.s4),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.md)),
        child: FittedBox(
          child: Text(position == null ? '—' : 'comp.res.puestoN'.trParams({'n': '$position'}),
              style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700, color: fg)),
        ),
      ),
    );
  }
}
