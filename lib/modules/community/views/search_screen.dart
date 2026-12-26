import 'package:get/get.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/services/feed_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/feed.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../widgets/feed_widgets.dart';
import '../widgets/trending_tags.dart';
import 'tag_screen.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

Future<void> openFeedSearch(BuildContext context, {String query = ''}) => Navigator.of(context)
    .push(MaterialPageRoute(builder: (_) => CommunitySearchScreen(initialQuery: query)));

/// Buscador de la comunidad: etiquetas, personas y publicaciones.
/// "#texto" busca solo etiquetas; "@texto", solo personas.
class CommunitySearchScreen extends StatefulWidget {
  final String initialQuery;
  const CommunitySearchScreen({super.key, this.initialQuery = ''});

  @override
  State<CommunitySearchScreen> createState() => _CommunitySearchScreenState();
}

enum _Tab {
  all,
  posts,
  tags,
  people;

  String get label => switch (this) {
        _Tab.all => 'sa.todo'.tr,
        _Tab.posts => 'publicProfile.publicaciones'.tr,
        _Tab.tags => 'ss.etiquetas'.tr,
        _Tab.people => 'ss.personas'.tr,
      };
}

class _CommunitySearchScreenState extends State<CommunitySearchScreen> {
  final _svc = FeedService.instance;
  late final TextEditingController _query = TextEditingController(text: widget.initialQuery);
  final _scroll = ScrollController();
  Timer? _debounce;
  int _request = 0;

  _Tab _tab = _Tab.all;
  bool _loading = false;
  String? _error;
  List<FeedTag> _tags = const [];
  List<FeedPerson> _people = [];
  final List<FeedPost> _posts = [];
  DateTime? _next;
  bool _loadingMore = false;

  // Sin texto: etiquetas de la semana y personas sugeridas.
  List<FeedTag> _trending = const [];
  List<FeedPerson> _suggested = [];
  bool _loadingHome = true;

  String get _text => _query.text.trim();
  bool get _searching => _text.replaceFirst(RegExp(r'^[#@]+'), '').trim().length >= 2;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 600) _loadMore();
    });
    _loadHome();
    if (_searching) _search();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadHome() async {
    final (t, p) = await (_svc.tags(), _svc.people()).wait;
    if (!mounted) return;
    setState(() {
      _loadingHome = false;
      if (t.ok) _trending = t.data!;
      if (p.ok) _suggested = p.data!;
    });
  }

  void _onChanged(String _) {
    _debounce?.cancel();
    setState(() {});
    _debounce = Timer(const Duration(milliseconds: 350), _search);
  }

  Future<void> _search() async {
    final id = ++_request;
    if (!_searching) {
      setState(() {
        _loading = false;
        _error = null;
        _tags = const [];
        _people = [];
        _posts.clear();
        _next = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final r = await _svc.search(_text);
    if (!mounted || id != _request) return;
    setState(() {
      _loading = false;
      if (!r.ok) {
        _error = r.error;
        return;
      }
      _tags = r.data!.tags;
      _people = r.data!.people;
      _posts
        ..clear()
        ..addAll(r.data!.posts);
      _next = r.data!.nextBefore;
    });
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _loading || _next == null || !_searching || _tab == _Tab.tags || _tab == _Tab.people) return;
    final id = _request;
    setState(() => _loadingMore = true);
    final r = await _svc.search(_text, before: _next);
    if (!mounted || id != _request) return;
    setState(() {
      _loadingMore = false;
      if (r.ok) {
        final known = _posts.map((p) => p.id).toSet();
        _posts.addAll(r.data!.posts.where((p) => !known.contains(p.id)));
        _next = r.data!.nextBefore;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      maxContentWidth: AppContentWidth.compact,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        title: Text('search.buscar'.tr, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodyLg)),
        centerTitle: true,
      ),
      body: Column(children: [
        Container(
          color: AppColors.surface,
          padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s8),
          child: TextField(
            controller: _query,
            autofocus: widget.initialQuery.isEmpty,
            onChanged: _onChanged,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) {
              _debounce?.cancel();
              _search();
            },
            decoration: InputDecoration(
              hintText: 'search.personasEtiquetasPublicaciones'.tr,
              prefixIcon: const Icon(Symbols.search_rounded),
              suffixIcon: _query.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'signatureEditor.borrar'.tr,
                      icon: const Icon(Symbols.close_rounded, size: 20),
                      onPressed: () {
                        _query.clear();
                        _debounce?.cancel();
                        _search();
                      },
                    ),
              isDense: true,
              filled: true,
              fillColor: AppColors.background,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.xl), borderSide: BorderSide.none),
            ),
          ),
        ),
        if (_searching) _tabs(),
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s12, AppSpace.s32),
            children: _searching ? _results() : _home(),
          ),
        ),
      ]),
    );
  }

  Widget _tabs() => Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border(bottom: BorderSide(color: AppColors.border)),
        ),
        child: Row(children: [
          for (final t in _Tab.values)
            Expanded(
              child: InkWell(
                onTap: () => setState(() => _tab = t),
                child: Container(
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: _tab == t ? AppColors.primary : Colors.transparent, width: 2.5),
                    ),
                  ),
                  child: Text(t.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppType.label,
                        fontWeight: FontWeight.w800,
                        color: _tab == t ? AppColors.textPrimary : AppColors.textSecondary,
                      )),
                ),
              ),
            ),
        ]),
      );

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.s6, AppSpace.s12, AppSpace.s6, AppSpace.s6),
        child: Text(title,
            style: TextStyle(
                fontSize: AppType.caption, fontWeight: FontWeight.w800, letterSpacing: .6, color: AppColors.textSecondary)),
      );

  Widget _box(List<Widget> children) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            children[i],
          ],
        ]),
      );

  Widget _note(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s32, horizontal: AppSpace.s20),
        child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary, height: 1.4)),
      );

  Widget _personTile(List<FeedPerson> list, int i) => FeedPersonTile(
        list[i],
        onChanged: (u) => setState(() => list[i] = u),
      );

  Widget _postCard(FeedPost post) => FeedPostCard(
        key: ValueKey(post.id),
        post: post,
        onChanged: (u) => setState(() {
          final i = _posts.indexWhere((x) => x.id == u.id);
          if (i >= 0) _posts[i] = u;
        }),
        onDeleted: () => setState(() => _posts.removeWhere((x) => x.id == post.id)),
        onBlocked: (userId) => setState(() {
          _posts.removeWhere((x) => x.author.userId == userId);
          _people.removeWhere((x) => x.person.userId == userId);
        }),
      );

  /// Sin texto: etiquetas de la semana y personas sugeridas.
  List<Widget> _home() {
    if (_loadingHome) {
      return const [Padding(padding: EdgeInsets.all(AppSpace.s40), child: Center(child: CircularProgressIndicator()))];
    }
    return [
      if (_trending.isNotEmpty) ...[
        _section('search.etiquetasSemana'.tr),
        _box([for (final t in _trending) FeedTagTile(t)]),
      ],
      if (_suggested.isNotEmpty) ...[
        _section('search.sugerenciasParaTi'.tr),
        _box([for (var i = 0; i < _suggested.length; i++) _personTile(_suggested, i)]),
      ],
      if (_trending.isEmpty && _suggested.isEmpty)
        _note('search.buscaPersonasPorSu'.tr),
    ];
  }

  List<Widget> _results() {
    if (_loading) {
      return const [Padding(padding: EdgeInsets.all(AppSpace.s40), child: Center(child: CircularProgressIndicator()))];
    }
    if (_error != null) {
      return [
        _note(_error!),
        Center(child: AppButton.secondary(onPressed: _search, child: Text('ic.reintentar'.tr))),
      ];
    }
    final more = _loadingMore
        ? const Padding(padding: EdgeInsets.all(AppSpace.s16), child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
        : const SizedBox.shrink();
    switch (_tab) {
      case _Tab.tags:
        return _tags.isEmpty
            ? [_note('search.noHayEtiquetasEmpiecen'.tr)]
            : [const SizedBox(height: AppSpace.s8), _box([for (final t in _tags) FeedTagTile(t)])];
      case _Tab.people:
        return _people.isEmpty
            ? [_note('search.noEncontramosNadieCon'.tr)]
            : [const SizedBox(height: AppSpace.s8), _box([for (var i = 0; i < _people.length; i++) _personTile(_people, i)])];
      case _Tab.posts:
        return _posts.isEmpty
            ? [_note('search.noHayPublicacionesCon'.tr)]
            : [const SizedBox(height: AppSpace.s8), for (final p in _posts) _postCard(p), more];
      case _Tab.all:
        if (_tags.isEmpty && _people.isEmpty && _posts.isEmpty) {
          return [_note('search.noEncontramosNadaCon'.trParams({'a': '$_text'}))];
        }
        return [
          if (_tags.isNotEmpty) ...[
            _section('ETIQUETAS'),
            _box([for (final t in _tags.take(3)) FeedTagTile(t)]),
            if (_tags.length > 3) _seeAll('search.verEtiquetas'.trParams({'a': '${_tags.length}'}), _Tab.tags),
          ],
          if (_people.isNotEmpty) ...[
            _section('PERSONAS'),
            _box([for (var i = 0; i < _people.length && i < 3; i++) _personTile(_people, i)]),
            if (_people.length > 3) _seeAll('search.verPersonas'.trParams({'a': '${_people.length}'}), _Tab.people),
          ],
          if (_posts.isNotEmpty) ...[
            _section('PUBLICACIONES'),
            for (final p in _posts) _postCard(p),
            more,
          ],
        ];
    }
  }

  Widget _seeAll(String label, _Tab tab) => Align(
        alignment: Alignment.centerLeft,
        child: TextButton(onPressed: () => setState(() => _tab = tab), child: Text(label)),
      );
}

/// Buscador para la barra superior en pantallas anchas: muestra etiquetas y
/// personas mientras se escribe; Enter abre todos los resultados.
class CommunitySearchBox extends StatefulWidget {
  final double width;
  const CommunitySearchBox({super.key, this.width = 320});

  @override
  State<CommunitySearchBox> createState() => _CommunitySearchBoxState();
}

class _CommunitySearchBoxState extends State<CommunitySearchBox> {
  final _query = TextEditingController();
  final _focus = FocusNode();
  final _link = LayerLink();
  OverlayEntry? _entry;
  Timer? _debounce;
  int _request = 0;
  bool _loading = false;
  FeedSearchResult? _result;

  String get _text => _query.text.trim();
  bool get _valid => _text.replaceFirst(RegExp(r'^[#@]+'), '').trim().length >= 2;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _hide();
    _focus.removeListener(_onFocus);
    _focus.dispose();
    _query.dispose();
    super.dispose();
  }

  void _onFocus() {
    if (_focus.hasFocus) {
      if (_valid && _result != null) _show();
    } else {
      // Da tiempo a que un toque en la lista se procese antes de cerrarla.
      Future<void>.delayed(const Duration(milliseconds: 200), () {
        if (mounted && !_focus.hasFocus) _hide();
      });
    }
  }

  void _onChanged(String _) {
    _debounce?.cancel();
    if (!_valid) {
      _request++;
      _result = null;
      _loading = false;
      _hide();
      setState(() {});
      return;
    }
    setState(() => _loading = true);
    _show();
    _debounce = Timer(const Duration(milliseconds: 300), _search);
  }

  Future<void> _search() async {
    final id = ++_request;
    final r = await FeedService.instance.search(_text, posts: false);
    if (!mounted || id != _request) return;
    setState(() {
      _loading = false;
      _result = r.data;
    });
    if (_focus.hasFocus && _valid) _show();
  }

  void _show() {
    if (_entry != null) {
      _entry!.markNeedsBuild();
      return;
    }
    final entry = OverlayEntry(
      builder: (_) => Positioned(
        width: widget.width + 40,
        child: CompositedTransformFollower(
          link: _link,
          showWhenUnlinked: false,
          targetAnchor: Alignment.bottomRight,
          followerAnchor: Alignment.topRight,
          offset: const Offset(0, 6),
          child: TextFieldTapRegion(child: _panel()),
        ),
      ),
    );
    _entry = entry;
    Overlay.of(context).insert(entry);
  }

  void _hide() {
    _entry?.remove();
    _entry = null;
  }

  void _openAll() {
    final q = _text;
    if (q.isEmpty) return;
    _hide();
    _focus.unfocus();
    openFeedSearch(context, query: q);
  }

  void _go(VoidCallback open) {
    _hide();
    _focus.unfocus();
    open();
  }

  Widget _panel() {
    final tags = _result?.tags ?? const <FeedTag>[];
    final people = _result?.people ?? const <FeedPerson>[];
    Widget label(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s12, AppSpace.s2),
          child: Text(t,
              style: TextStyle(
                  fontSize: AppType.caption, fontWeight: FontWeight.w800, letterSpacing: .6, color: AppColors.textSecondary)),
        );
    return Material(
      elevation: AppElevation.lg,
      color: AppColors.surface,
      shadowColor: const Color(0x55000000),
      borderRadius: BorderRadius.circular(AppRadius.md),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 440),
        child: ListView(shrinkWrap: true, padding: EdgeInsets.zero, children: [
          if (_loading && _result == null)
            const Padding(
              padding: EdgeInsets.all(AppSpace.s16),
              child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
            ),
          if (tags.isNotEmpty) ...[
            label('ETIQUETAS'),
            for (final t in tags.take(3))
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8),
                child: FeedTagTile(t, onTap: () => _go(() => openFeedTag(context, t.tag))),
              ),
          ],
          if (people.isNotEmpty) ...[
            label('PERSONAS'),
            for (final p in people.take(4))
              InkWell(
                onTap: () => _go(() => openFeedProfile(context, p.person.userId)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s6),
                  child: Row(children: [
                    FeedAvatar(p.person, radius: 16),
                    const SizedBox(width: AppSpace.s8),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(p.person.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w800)),
                        Text(p.person.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                      ]),
                    ),
                  ]),
                ),
              ),
          ],
          if (!_loading && _result != null && tags.isEmpty && people.isEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s12, AppSpace.s6),
              child: Text('search.sinEtiquetasNiPersonas'.tr,
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            ),
          const Divider(height: 1),
          InkWell(
            onTap: _openAll,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
              child: Row(children: [
                Icon(Symbols.search_rounded, size: 17, color: AppColors.primary),
                const SizedBox(width: AppSpace.s8),
                Expanded(
                  child: Text('search.verTodosResultados'.trParams({'a': '$_text'}),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: AppColors.primary)),
                ),
                Icon(Symbols.keyboard_return_rounded, size: 15, color: AppColors.primary),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => CompositedTransformTarget(
        link: _link,
        child: SizedBox(
          width: widget.width,
          height: 38,
          child: TextField(
            controller: _query,
            focusNode: _focus,
            onChanged: _onChanged,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _openAll(),
            style: const TextStyle(fontSize: AppType.bodySm),
            decoration: InputDecoration(
              hintText: 'search.buscarPersonasEtiquetasPublicaci'.tr,
              hintStyle: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary),
              prefixIcon: const Icon(Symbols.search_rounded, size: 19),
              prefixIconConstraints: const BoxConstraints(minWidth: 38),
              isDense: true,
              filled: true,
              fillColor: AppColors.background,
              contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.xl), borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.xl),
                borderSide: BorderSide(color: AppColors.primary, width: 1.5),
              ),
            ),
          ),
        ),
      );
}
