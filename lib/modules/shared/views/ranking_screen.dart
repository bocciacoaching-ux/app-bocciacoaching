import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../../core/i18n/i18n_dates.dart';
import '../../../core/network/app_messenger.dart';
import '../../../core/services/ranking_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/notification_ui.dart';
import '../../../shared/widgets/profile_menu_button.dart';
import '../widgets/ranking_widgets.dart';
import 'edit_profile_screen.dart';

/// Ranking mundial y del país del usuario. El atleta ve su fila resaltada; el
/// entrenador, primero los puestos de sus atletas. En pantallas anchas las dos
/// listas van lado a lado.
class RankingScreen extends StatefulWidget {
  const RankingScreen({super.key});

  @override
  State<RankingScreen> createState() => _RankingScreenState();
}

class _RankingScreenState extends State<RankingScreen> {
  /// Filas por página: la lista mundial pasa de cien y no debe obligar a bajar tanto.
  static const _pageRows = 20;

  bool _athlete = false;
  RankingScope _scope = RankingScope.world;
  RankingList _list = (event: 'bc3', branch: 'femenina');

  MyRanking? _me;
  bool _ready = false;
  String? _error;
  final Map<RankingScope, RankingResult<RankingBoard>> _boards = {};
  final Map<RankingScope, List<AthleteRanking>> _athletes = {};
  final Map<RankingScope, int> _page = {};
  final Map<RankingScope, GlobalKey> _listTop = {for (final s in RankingScope.values) s: GlobalKey()};
  final Map<RankingScope, GlobalKey> _myRow = {for (final s in RankingScope.values) s: GlobalKey()};

  /// Cambia con cada carga: una respuesta de la lista anterior no pisa la nueva.
  int _request = 0;

  @override
  void initState() {
    super.initState();
    final session = context.read<SessionProvider>().session;
    _athlete = session?.isAthlete ?? false;
    final category = (session?.category ?? '').split(',').first.trim().toLowerCase();
    if (RegExp(r'^bc[1-4]$').hasMatch(category)) _list = (event: category, branch: 'femenina');
    _start();
  }

  Future<void> _start() async {
    final me = await RankingService.instance.mine();
    if (!mounted) return;
    if (!me.ok) {
      setState(() {
        _ready = true;
        _error = me.error;
      });
      return;
    }
    setState(() {
      _ready = true;
      _error = null;
      // La primera vez abre en su lista; al refrescar conserva la elegida.
      if (_me == null && _athlete && me.data?.list != null) _list = me.data!.list!;
      _me = me.data;
    });
    await Future.wait([_loadBoards(), if (!_athlete) _loadAthletes()]);
  }

  Future<void> _loadBoards() async {
    final request = ++_request;
    await Future.wait([
      for (final scope in RankingScope.values)
        // Sin país en el perfil no hay ranking nacional que pedir.
        if (scope == RankingScope.world || _me?.countryCode != null)
          RankingService.instance.board(scope, _list).then((r) {
            if (mounted && request == _request) setState(() => _boards[scope] = r);
          }),
    ]);
  }

  Future<void> _loadAthletes() async {
    for (final scope in RankingScope.values) {
      final r = await RankingService.instance.myAthletes(scope);
      if (!mounted) return;
      setState(() => _athletes[scope] = r.data ?? const []);
    }
  }

  Future<void> _select(RankingList list) async {
    if (list == _list) return;
    setState(() {
      _list = list;
      _boards.clear();
      _page.clear();
    });
    await _loadBoards();
  }

  /// Abre la lista del atleta en la página donde está su fila.
  Future<void> _openAthlete(RankingScope scope, AthleteRanking a) async {
    await _select(a.list);
    if (!mounted || _list != a.list) return;
    final rows = _boards[scope]?.data?.rows ?? const <RankingRow>[];
    // Dos de mis atletas pueden compartir puesto: cualquiera de las filas sirve, están juntas.
    final i = rows.indexWhere((r) => r.myAthlete && r.position == a.spot.position);
    if (i >= 0) _goToPage(scope, i ~/ _pageRows);
  }

  void _goToPage(RankingScope scope, int page) {
    setState(() => _page[scope] = page);
    _reveal(_listTop[scope]!, 0);
  }

  void _reveal(GlobalKey key, double alignment) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = key.currentContext;
      if (target == null || !target.mounted) return;
      Scrollable.ensureVisible(target,
          alignment: alignment,
          duration: MediaQuery.disableAnimationsOf(target) ? Duration.zero : const Duration(milliseconds: 350),
          curve: Curves.easeOut);
    });
  }

  String get _countryLabel => _me?.countryName ?? 'rk.miPais'.tr;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < ResponsiveUtils.tabletBreakpoint;
    final mine = _athlete ? _boards[_scope]?.data?.mine : null;
    return AppScaffold(
      maxContentWidth: AppContentWidth.medium,
      backgroundColor: AppColors.background,
      drawer: const AppDrawer(activeRoute: AppDrawerRoute.ranking),
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        title: Text('menu.ranking'.tr, style: const TextStyle(fontWeight: FontWeight.w600)),
        actions: [NotificationBell(), const ProfileMenuButton(), const SizedBox(width: AppSpace.s8)],
      ),
      // En el teléfono, mi puesto queda a la vista aunque esté lejos en la lista.
      bottomNavigationBar: compact && mine != null && mine.position > 6 ? _myPlaceBar(mine) : null,
      body: SafeArea(child: RefreshIndicator(onRefresh: _start, child: _body())),
    );
  }

  Widget _body() {
    if (!_ready) return const Center(child: CircularProgressIndicator());
    if (_error != null && _me == null) {
      return ListView(padding: const EdgeInsets.all(AppSpace.s24), children: [_errorView(_error!, _start)]);
    }
    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 900;
      final tablet = c.maxWidth >= ResponsiveUtils.tabletBreakpoint;
      final me = _me;
      return SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s32),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (tablet && _athlete && me != null && (me.world != null || me.country != null)) ...[
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: RankingSpotTile(label: 'rk.tuPuestoMundial'.tr, spot: me.world)),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                  child: RankingSpotTile(
                      label: 'rk.tuPuestoEn'.trParams({'p': _countryLabel}), spot: me.country)),
            ]),
            const SizedBox(height: AppSpace.s16),
          ],
          if (wide) ...[
            Align(alignment: Alignment.centerRight, child: _listButton()),
            const SizedBox(height: AppSpace.s12),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: _column(RankingScope.world, title: 'rk.mundial'.tr)),
              const SizedBox(width: AppSpace.s20),
              Expanded(child: _column(RankingScope.country, title: _countryLabel)),
            ]),
          ] else ...[
            if (tablet)
              Row(children: [Expanded(child: _tabs()), const SizedBox(width: AppSpace.s12), _listButton()])
            else ...[
              _tabs(),
              const SizedBox(height: AppSpace.s12),
              _listButton(expand: true),
            ],
            const SizedBox(height: AppSpace.s12),
            _column(_scope),
          ],
        ]),
      );
    });
  }

  Widget _tabs() => SegmentedButton<RankingScope>(
        showSelectedIcon: false,
        expandedInsets: EdgeInsets.zero,
        style: SegmentedButton.styleFrom(
          minimumSize: const Size(0, 48),
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.textPrimary,
          selectedBackgroundColor: AppColors.primaryFill,
          selectedForegroundColor: AppColors.onColor,
          side: BorderSide(color: AppColors.border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        ),
        segments: [
          ButtonSegment(value: RankingScope.world, label: Text('rk.mundial'.tr)),
          ButtonSegment(
              value: RankingScope.country, label: Text(_countryLabel, maxLines: 1, overflow: TextOverflow.ellipsis)),
        ],
        selected: {_scope},
        onSelectionChanged: (s) => setState(() => _scope = s.first),
      );

  Widget _listButton({bool expand = false}) => OutlinedButton(
        onPressed: _pickList,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.textPrimary,
          side: BorderSide(color: AppColors.borderStrong),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        ),
        child: Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, children: [
          if (expand)
            Expanded(child: Text(rankingListLabel(_list), overflow: TextOverflow.ellipsis))
          else
            Text(rankingListLabel(_list)),
          const SizedBox(width: AppSpace.s8),
          Icon(Icons.expand_more, size: 20, color: AppColors.textSecondary),
        ]),
      );

  Future<void> _pickList() async {
    final picked = await showAppModal<RankingList>(
      context: context,
      maxWidth: 420,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(AppSpace.s8, 0, AppSpace.s8, AppSpace.s16),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s16, 0, AppSpace.s16, AppSpace.s8),
            child: Text('rk.eligeCategoria'.tr,
                style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
          ),
          for (final l in rankingLists)
            ListTile(
              title: Text(rankingListLabel(l)),
              selected: l == _list,
              trailing: l == _list ? Icon(Icons.check, color: AppColors.primary) : null,
              onTap: () => Navigator.of(ctx).pop(l),
            ),
        ],
      ),
    );
    if (picked != null && mounted) _select(picked);
  }

  // ── Una lista ───────────────────────────────────────────────────────

  Widget _column(RankingScope scope, {String? title}) {
    final country = scope == RankingScope.country;
    final content = <Widget>[];
    if (country && _me?.countryCode == null) {
      content.add(_profileCard());
    } else {
      final result = _boards[scope];
      final board = result?.data;
      final athletes = _athletes[scope] ?? const <AthleteRanking>[];
      if (athletes.isNotEmpty) {
        content
          ..add(_heading('rk.misAtletas'.tr))
          ..add(RankingCard(children: [
            for (final (i, a) in athletes.indexed)
              RankingRowTile(
                position: a.spot.position,
                name: a.name,
                subtitle: '${rankingListLabel(a.list)} · ${'rk.deTotal'.trParams({'n': '${a.spot.total}'})}',
                movement: a.spot.movement,
                isNew: a.spot.isNew,
                onTap: () => _openAthlete(scope, a),
                last: i == athletes.length - 1,
              ),
          ]))
          ..add(const SizedBox(height: AppSpace.s16))
          ..add(_heading('rk.listaCompleta'.tr));
      }
      if (result == null) {
        content.add(const Padding(
            padding: EdgeInsets.all(AppSpace.s32), child: Center(child: CircularProgressIndicator())));
      } else if (board == null) {
        content.add(_errorView(result.error ?? 'rk.errorCargar'.tr, _loadBoards));
      } else if (board.date == null || board.rows.isEmpty) {
        content.add(_info(country && rankingIsIndividual(_list) ? 'rk.vacioPais'.tr : 'rk.vacio'.tr));
      } else {
        content.addAll(_board(scope, board));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (title != null) _heading(title),
      ...content,
    ]);
  }

  static bool rankingIsIndividual(RankingList l) => l.branch != 'unica';

  List<Widget> _board(RankingScope scope, RankingBoard board) {
    final country = scope == RankingScope.country;
    final individual = rankingIsIndividual(_list);
    final myList = _me?.list;
    final forMe = _athlete && individual && (myList == null || myList == _list);
    final total = board.rows.length;
    final page = (_page[scope] ?? 0).clamp(0, (total - 1) ~/ _pageRows);
    final rows = board.rows.skip(page * _pageRows).take(_pageRows).toList();
    final compact = MediaQuery.sizeOf(context).width < ResponsiveUtils.tabletBreakpoint;
    final myRowElsewhere = _athlete && board.mine != null && !rows.any((r) => r.mine);
    return [
      Text(
        [board.source ?? '', fechaCorta(board.date!)].where((s) => s.isNotEmpty).join(', '),
        style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
      ),
      if (board.fromWorld)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.s4),
          child: Text('rk.delMundial'.trParams({'p': _countryLabel}),
              style: TextStyle(fontSize: AppType.label, height: 1.4, color: AppColors.textSecondary)),
        ),
      const SizedBox(height: AppSpace.s8),
      if (forMe && board.claimPending) ...[_info('rk.avisoPendiente'.tr), const SizedBox(height: AppSpace.s12)],
      if (forMe && board.canClaim) ...[_claimCard(board), const SizedBox(height: AppSpace.s12)],
      RankingCard(key: _listTop[scope], children: [
        for (final (i, r) in rows.indexed)
          RankingRowTile(
            // En parejas y equipos puede haber varias filas mías: la clave va solo en la primera.
            key: identical(r, board.mine) ? _myRow[scope] : null,
            position: r.position,
            name: r.name,
            subtitle: country ? (r.region ?? '') : (r.country == r.name ? '' : r.country),
            points: r.points == null ? null : rankingPoints(r.points),
            movement: r.movement,
            isNew: r.isNew,
            tag: r.mine ? (individual ? 'rk.tu'.tr : 'rk.tuPais'.tr) : (r.myAthlete ? 'rk.tuAtleta'.tr : null),
            last: i == rows.length - 1,
          ),
      ]),
      if (total > _pageRows)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.s12),
          child: RankingPager(
            from: page * _pageRows + 1,
            to: page * _pageRows + rows.length,
            total: total,
            onPrevious: page == 0 ? null : () => _goToPage(scope, page - 1),
            onNext: (page + 1) * _pageRows >= total ? null : () => _goToPage(scope, page + 1),
          ),
        ),
      // En el teléfono este botón ya está en la barra fija de abajo.
      if (!compact && myRowElsewhere)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.s8),
          child: AppButton.tertiary(onPressed: () => _goToMyRow(scope), child: Text('rk.irAMiPuesto'.tr)),
        ),
    ];
  }

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.s8),
        child: Text(text,
            style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
      );

  Widget _panel(List<Widget> children) => RankingCard(children: [
        Padding(
          padding: const EdgeInsets.all(AppSpace.s16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
        ),
      ]);

  Widget _info(String text) =>
      _panel([Text(text, style: TextStyle(fontSize: AppType.body, height: 1.5, color: AppColors.textSecondary))]);

  Widget _errorView(String message, Future<void> Function() retry) => Column(children: [
        Text(message, textAlign: TextAlign.center, style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm)),
        const SizedBox(height: AppSpace.s12),
        AppButton.secondary(onPressed: retry, size: AppButtonSize.sm, child: Text('rk.reintentar'.tr)),
      ]);

  // ── Mi puesto ───────────────────────────────────────────────────────

  Widget _myPlaceBar(RankingRow mine) {
    final points = mine.points == null ? null : 'rk.puntosN'.trParams({'n': rankingPoints(mine.points)});
    return Material(
      color: AppColors.headerGradientTop,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s8),
          child: Row(children: [
            Text('${mine.position}',
                style: const TextStyle(fontSize: AppType.headline, fontWeight: FontWeight.w700, color: AppColors.onColor)),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('rk.tuPuesto'.tr, style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.onColor)),
                if (points != null)
                  Text(points, style: const TextStyle(fontSize: AppType.label, color: AppColors.onColorMuted)),
              ]),
            ),
            OutlinedButton(
              onPressed: () => _goToMyRow(_scope),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.onColor,
                minimumSize: const Size(0, 44),
                side: const BorderSide(color: AppColors.onColorMuted),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
              ),
              child: Text('rk.irAMiPuesto'.tr),
            ),
          ]),
        ),
      ),
    );
  }

  void _goToMyRow(RankingScope scope) {
    final i = _boards[scope]?.data?.rows.indexWhere((r) => r.mine) ?? -1;
    if (i < 0) return;
    setState(() => _page[scope] = i ~/ _pageRows);
    _reveal(_myRow[scope]!, 0.4);
  }

  /// Falta el país (y quizá la categoría o la rama) para saber qué mostrar.
  Widget _profileCard() {
    final me = _me;
    Widget line(String label, String? value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
          child: Row(children: [
            Expanded(child: Text(label, style: TextStyle(color: AppColors.textPrimary))),
            Text(value ?? 'rk.falta'.tr,
                style: TextStyle(
                    fontWeight: FontWeight.w700, color: value == null ? AppColors.warning : AppColors.textPrimary)),
          ]),
        );
    return _panel([
      Text('rk.perfilTitulo'.tr,
          style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
      const SizedBox(height: AppSpace.s4),
      Text('rk.perfilTexto'.tr, style: TextStyle(height: 1.4, color: AppColors.textSecondary)),
      const SizedBox(height: AppSpace.s8),
      line('rk.pais'.tr, me?.countryName),
      if (_athlete) ...[
        line('rk.categoria'.tr, me?.event?.toUpperCase()),
        line('rk.rama'.tr, me?.branch == null ? null : 'comp.res.rama.${me!.branch}'.tr),
      ],
      const SizedBox(height: AppSpace.s12),
      AppButton.primary(
        expand: true,
        onPressed: () async {
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EditProfileScreen()));
          if (mounted) {
            _me = null;
            await _start();
          }
        },
        child: Text('rk.completar'.tr),
      ),
    ]);
  }

  Widget _claimCard(RankingBoard board) => _panel([
        Text('rk.noAparecesTitulo'.tr,
            style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
        const SizedBox(height: AppSpace.s4),
        Text('rk.noAparecesTexto'.tr, style: TextStyle(height: 1.4, color: AppColors.textSecondary)),
        const SizedBox(height: AppSpace.s12),
        AppButton.secondary(onPressed: () => _claim(board), child: Text('rk.estoyEnLista'.tr)),
      ]);

  Future<void> _claim(RankingBoard board) async {
    final row = await showAppModal<RankingRow>(
      context: context,
      builder: (_) => _ClaimPicker(rows: board.rows),
    );
    if (row == null || !mounted) return;
    final r = await RankingService.instance.claim(row.id);
    AppMessenger.show(r.ok ? 'rk.avisoEnviado'.tr : r.error!, isError: !r.ok);
    if (mounted && r.ok) await _loadBoards();
  }
}

/// "¿Cuál eres?": el atleta toca su nombre en la lista.
class _ClaimPicker extends StatefulWidget {
  final List<RankingRow> rows;
  const _ClaimPicker({required this.rows});

  @override
  State<_ClaimPicker> createState() => _ClaimPickerState();
}

class _ClaimPickerState extends State<_ClaimPicker> {
  String _text = '';

  static String _plain(String s) {
    const from = 'áàâãäéèêëíìîïóòôõöúùûüñç', to = 'aaaaaeeeeiiiiooooouuuunc';
    return s.toLowerCase().split('').map((c) {
      final i = from.indexOf(c);
      return i < 0 ? c : to[i];
    }).join();
  }

  @override
  Widget build(BuildContext context) {
    final words = _plain(_text).split(' ').where((w) => w.isNotEmpty);
    final rows = widget.rows.where((r) {
      final t = _plain('${r.name} ${r.country ?? ''}');
      return words.every(t.contains);
    }).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, 0, AppSpace.s16, AppSpace.s16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('rk.cualEres'.tr,
            style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
        const SizedBox(height: AppSpace.s12),
        TextField(
          onChanged: (v) => setState(() => _text = v),
          decoration: InputDecoration(labelText: 'rk.buscaNombre'.tr, prefixIcon: const Icon(Icons.search)),
        ),
        const SizedBox(height: AppSpace.s8),
        Flexible(
          child: rows.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(AppSpace.s24),
                  child: Text('rk.nadieCoincide'.tr,
                      textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
                )
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: rows.length,
                  itemBuilder: (_, i) => RankingRowTile(
                    position: rows[i].position,
                    name: rows[i].name,
                    subtitle: rows[i].country,
                    onTap: () => Navigator.of(context).pop(rows[i]),
                  ),
                ),
        ),
      ]),
    );
  }
}
