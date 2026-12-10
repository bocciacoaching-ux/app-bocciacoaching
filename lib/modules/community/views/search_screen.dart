import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/services/feed_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/feed.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../widgets/feed_widgets.dart';
import '../widgets/trending_tags.dart';
import 'tag_screen.dart';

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
  all('Todo'),
  posts('Publicaciones'),
  tags('Etiquetas'),
  people('Personas');

  final String label;
  const _Tab(this.label);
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
        backgroundColor: AppColors.white,
        elevation: 0,
        title: const Text('Buscar', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
        centerTitle: true,
      ),
      body: Column(children: [
        Container(
          color: AppColors.white,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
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
              hintText: 'Personas, #etiquetas o publicaciones',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Borrar',
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: () {
                        _query.clear();
                        _debounce?.cancel();
                        _search();
                      },
                    ),
              isDense: true,
              filled: true,
              fillColor: AppColors.neutral9,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
            ),
          ),
        ),
        if (_searching) _tabs(),
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 32),
            children: _searching ? _results() : _home(),
          ),
        ),
      ]),
    );
  }

  Widget _tabs() => Container(
        decoration: const BoxDecoration(
          color: AppColors.white,
          border: Border(bottom: BorderSide(color: AppColors.neutral8)),
        ),
        child: Row(children: [
          for (final t in _Tab.values)
            Expanded(
              child: InkWell(
                onTap: () => setState(() => _tab = t),
                child: Container(
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: _tab == t ? AppColors.primary : Colors.transparent, width: 2.5),
                    ),
                  ),
                  child: Text(t.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: _tab == t ? AppColors.textPrimary : AppColors.textSecondary,
                      )),
                ),
              ),
            ),
        ]),
      );

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 12, 6, 6),
        child: Text(title,
            style: const TextStyle(
                fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: .6, color: AppColors.textSecondary)),
      );

  Widget _box(List<Widget> children) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.neutral8),
        ),
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            children[i],
          ],
        ]),
      );

  Widget _note(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
        child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary, height: 1.4)),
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
      return const [Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))];
    }
    return [
      if (_trending.isNotEmpty) ...[
        _section('ETIQUETAS DE LA SEMANA'),
        _box([for (final t in _trending) FeedTagTile(t)]),
      ],
      if (_suggested.isNotEmpty) ...[
        _section('SUGERENCIAS PARA TI'),
        _box([for (var i = 0; i < _suggested.length; i++) _personTile(_suggested, i)]),
      ],
      if (_trending.isEmpty && _suggested.isEmpty)
        _note('Busca personas por su nombre, etiquetas con # o cualquier palabra de una publicación.'),
    ];
  }

  List<Widget> _results() {
    if (_loading) {
      return const [Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))];
    }
    if (_error != null) {
      return [
        _note(_error!),
        Center(child: OutlinedButton(onPressed: _search, child: const Text('Reintentar'))),
      ];
    }
    final more = _loadingMore
        ? const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
        : const SizedBox.shrink();
    switch (_tab) {
      case _Tab.tags:
        return _tags.isEmpty
            ? [_note('No hay etiquetas que empiecen así.')]
            : [const SizedBox(height: 8), _box([for (final t in _tags) FeedTagTile(t)])];
      case _Tab.people:
        return _people.isEmpty
            ? [_note('No encontramos a nadie con ese nombre.')]
            : [const SizedBox(height: 8), _box([for (var i = 0; i < _people.length; i++) _personTile(_people, i)])];
      case _Tab.posts:
        return _posts.isEmpty
            ? [_note('No hay publicaciones con ese texto que puedas ver.')]
            : [const SizedBox(height: 8), for (final p in _posts) _postCard(p), more];
      case _Tab.all:
        if (_tags.isEmpty && _people.isEmpty && _posts.isEmpty) {
          return [_note('No encontramos nada con “$_text”. Prueba con otra palabra, un nombre o una #etiqueta.')];
        }
        return [
          if (_tags.isNotEmpty) ...[
            _section('ETIQUETAS'),
            _box([for (final t in _tags.take(3)) FeedTagTile(t)]),
            if (_tags.length > 3) _seeAll('Ver las ${_tags.length} etiquetas', _Tab.tags),
          ],
          if (_people.isNotEmpty) ...[
            _section('PERSONAS'),
            _box([for (var i = 0; i < _people.length && i < 3; i++) _personTile(_people, i)]),
            if (_people.length > 3) _seeAll('Ver las ${_people.length} personas', _Tab.people),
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
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 2),
          child: Text(t,
              style: const TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: .6, color: AppColors.textSecondary)),
        );
    return Material(
      elevation: 10,
      color: AppColors.white,
      shadowColor: const Color(0x55000000),
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 440),
        child: ListView(shrinkWrap: true, padding: EdgeInsets.zero, children: [
          if (_loading && _result == null)
            const Padding(
              padding: EdgeInsets.all(18),
              child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
            ),
          if (tags.isNotEmpty) ...[
            label('ETIQUETAS'),
            for (final t in tags.take(3))
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: FeedTagTile(t, onTap: () => _go(() => openFeedTag(context, t.tag))),
              ),
          ],
          if (people.isNotEmpty) ...[
            label('PERSONAS'),
            for (final p in people.take(4))
              InkWell(
                onTap: () => _go(() => openFeedProfile(context, p.person.userId)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  child: Row(children: [
                    FeedAvatar(p.person, radius: 16),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(p.person.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
                        Text(p.person.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                      ]),
                    ),
                  ]),
                ),
              ),
          ],
          if (!_loading && _result != null && tags.isEmpty && people.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(14, 14, 14, 6),
              child: Text('Sin etiquetas ni personas con ese texto.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
            ),
          const Divider(height: 1),
          InkWell(
            onTap: _openAll,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(children: [
                const Icon(Icons.search_rounded, size: 17, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Ver todos los resultados de “$_text”',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.primary)),
                ),
                const Icon(Icons.keyboard_return_rounded, size: 15, color: AppColors.primary),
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
            style: const TextStyle(fontSize: 13.5),
            decoration: InputDecoration(
              hintText: 'Buscar personas, #etiquetas o publicaciones',
              hintStyle: const TextStyle(fontSize: 13, color: AppColors.neutral5),
              prefixIcon: const Icon(Icons.search_rounded, size: 19),
              prefixIconConstraints: const BoxConstraints(minWidth: 38),
              isDense: true,
              filled: true,
              fillColor: AppColors.neutral9,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
              ),
            ),
          ),
        ),
      );
}
