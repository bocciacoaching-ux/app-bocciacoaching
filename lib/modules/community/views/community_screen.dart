import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/services/feed_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/feed.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/profile_menu_button.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../widgets/feed_widgets.dart';
import '../widgets/trending_tags.dart';
import 'people_screen.dart';
import 'post_compose_screen.dart';
import 'search_screen.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

/// Comunidad: feed con publicaciones de quienes sigues, tu equipo, tu región,
/// tu país y lo global.
class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final _svc = FeedService.instance;
  final _scroll = ScrollController();

  FeedFilter _filter = FeedFilter.all;
  final List<FeedPost> _posts = [];
  DateTime? _next;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  FeedComposeOptions? _options;
  List<FeedPerson>? _suggestions;
  List<FeedTag> _trending = const [];
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _load();
    _loadSide();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.position.extentAfter < 600) _loadMore();
  }

  Future<void> _loadSide() async {
    final (o, s, t) = await (_svc.composeOptions(), _svc.people(), _svc.tags()).wait;
    if (!mounted) return;
    setState(() {
      if (o.ok) _options = o.data;
      if (s.ok) _suggestions = s.data;
      if (t.ok) _trending = t.data!;
    });
  }

  Future<void> _load() async {
    final id = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    final r = await _svc.feed(filter: _filter);
    if (!mounted || id != _requestId) return;
    setState(() {
      _loading = false;
      if (!r.ok) {
        _error = r.error;
        return;
      }
      _posts
        ..clear()
        ..addAll(r.data!.items);
      _next = r.data!.nextBefore;
    });
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _loading || _next == null) return;
    final id = _requestId;
    setState(() => _loadingMore = true);
    final r = await _svc.feed(filter: _filter, before: _next);
    if (!mounted || id != _requestId) return;
    setState(() {
      _loadingMore = false;
      if (r.ok) {
        final known = _posts.map((p) => p.id).toSet();
        _posts.addAll(r.data!.items.where((p) => !known.contains(p.id)));
        _next = r.data!.nextBefore;
      }
    });
  }

  void _setFilter(FeedFilter f) {
    if (f == _filter) return;
    setState(() => _filter = f);
    _load();
  }

  Future<void> _compose() async {
    final created = await Navigator.of(context).push<FeedPost?>(
      MaterialPageRoute(builder: (_) => PostComposeScreen(options: _options)),
    );
    if (created == null || !mounted) return;
    setState(() => _posts.insert(0, created));
    if (_scroll.hasClients) _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  String _chipLabel(FeedFilter f) => switch (f) {
        FeedFilter.regional => _options?.subdivisionName ?? f.label,
        FeedFilter.national => _options?.countryName ?? f.label,
        _ => f.label,
      };

  Widget _card(FeedPost post) => FeedPostCard(
        key: ValueKey(post.id),
        post: post,
        onChanged: _replace,
        onDeleted: () => setState(() => _posts.removeWhere((x) => x.id == post.id)),
        // Al bloquear a alguien desaparece todo lo suyo.
        onBlocked: (userId) => setState(() {
          _posts.removeWhere((x) => x.author.userId == userId);
          _suggestions?.removeWhere((x) => x.person.userId == userId);
        }),
      );

  void _replace(FeedPost p) {
    final i = _posts.indexWhere((x) => x.id == p.id);
    if (i < 0) return;
    // En Guardados, lo que se deja de guardar sale de la lista.
    if (_filter == FeedFilter.saved && !p.saved) {
      setState(() => _posts.removeAt(i));
      return;
    }
    setState(() => _posts[i] = p);
  }

  Future<void> _openSearch() async {
    await openFeedSearch(context);
    if (mounted && _filter == FeedFilter.following) _load();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionProvider>().session;
    return AppScaffold(
      key: _scaffoldKey,
      maxContentWidth: AppContentWidth.wide,
      backgroundColor: AppColors.background,
      drawer: const AppDrawer(activeRoute: AppDrawerRoute.comunidad),
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        scrolledUnderElevation: 1,
        leading: AppScaffold.usesPersistentDrawer(context)
            ? null
            : IconButton(tooltip: 'Abrir menú',
                icon: Icon(Icons.menu, color: AppColors.textSecondary),
                onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              ),
        title: const Text('Comunidad', style: AppTextStyles.titleLarge),
        centerTitle: true,
        actions: [
          // Pantallas anchas: buscador con sugerencias; en las demás, la lupa abre la búsqueda.
          if (AppScaffold.availableWidth(context) >= 900)
            const Padding(
              padding: EdgeInsets.only(right: AppSpace.s6),
              child: Center(child: CommunitySearchBox(width: 300)),
            )
          else
            IconButton(
              tooltip: 'Buscar personas, etiquetas o publicaciones',
              icon: Icon(Icons.search_rounded, color: AppColors.primary),
              onPressed: _openSearch,
            ),
          if (session != null)
            IconButton(
              tooltip: 'Mis publicaciones',
              icon: Icon(Icons.account_circle_outlined, color: AppColors.primary),
              onPressed: () => openFeedProfile(context, session.userId),
            ),
          const ProfileMenuButton(),
          const SizedBox(width: AppSpace.s8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _compose,
        backgroundColor: AppColors.primaryFill,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.edit_outlined),
        label: const Text('Publicar'),
      ),
      body: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 1040;
        final feed = _feed(session?.userId, wide);
        if (!wide) return feed;
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Align(alignment: Alignment.topCenter, child: SizedBox(width: 660, child: feed))),
          SizedBox(
            width: 320,
            child: ListView(padding: const EdgeInsets.fromLTRB(0, AppSpace.s16, AppSpace.s16, AppSpace.s24), children: [
              TrendingTagsCard(_trending),
              _suggestionsCard(),
              const SizedBox(height: AppSpace.s12),
              _infoCard(),
            ]),
          ),
        ]);
      }),
    );
  }

  Widget _feed(String? myId, bool wide) => RefreshIndicator(
        onRefresh: () async {
          await Future.wait([_load(), _loadSide()]);
        },
        child: ListView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s12, 96),
          children: [
            _composerBar(),
            const SizedBox(height: AppSpace.s8),
            _filters(),
            const SizedBox(height: AppSpace.s8),
            if (_filter == FeedFilter.saved && !_loading && _error == null && _posts.isNotEmpty)
              Padding(
                padding: EdgeInsets.fromLTRB(AppSpace.s6, 0, AppSpace.s6, AppSpace.s8),
                child: Row(children: [
                  Icon(Icons.lock_outline_rounded, size: 14, color: AppColors.textSecondary),
                  SizedBox(width: AppSpace.s6),
                  Expanded(
                    child: Text('Solo tú ves lo que guardas.',
                        style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                  ),
                ]),
              ),
            if (_loading)
              const Padding(padding: EdgeInsets.all(AppSpace.s40), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              _message(Icons.cloud_off_rounded, _error!, action: ('Reintentar', _load))
            else if (_posts.isEmpty) ...[
              _message(
                Icons.forum_outlined,
                switch (_filter) {
                  FeedFilter.following => 'Aún no sigues a nadie o no han publicado. Busca entrenadores, atletas y clubes para seguir.',
                  FeedFilter.saved =>
                    'Aún no has guardado publicaciones. Toca el marcador de una publicación para verla aquí después.',
                  FeedFilter.team => 'Nadie ha publicado en tus equipos todavía.',
                  FeedFilter.regional when _options?.subdivisionCode == null =>
                    'Agrega tu departamento o estado en tu perfil para ver lo de tu región.',
                  FeedFilter.national when _options?.countryCode == null =>
                    'Agrega tu país en tu perfil para ver lo de tu país.',
                  _ => 'Todavía no hay publicaciones aquí. ¡Sé el primero en compartir algo!',
                },
                action: switch (_filter) {
                  FeedFilter.following => (
                      'Buscar personas',
                      () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PeopleScreen()))
                    ),
                  FeedFilter.saved => ('Ver todo', () => _setFilter(FeedFilter.all)),
                  _ => ('Publicar', _compose),
                },
              ),
              if (!wide && _filter != FeedFilter.saved) _suggestionsCard(),
            ] else ...[
              for (var i = 0; i < _posts.length; i++) ...[
                _card(_posts[i]),
                if (!wide && i == 2 && (_suggestions?.isNotEmpty ?? false)) _suggestionsCard(compact: true),
              ],
              if (_loadingMore)
                const Padding(padding: EdgeInsets.all(AppSpace.s20), child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
              else if (_next == null && _posts.length > 3)
                Padding(
                  padding: EdgeInsets.all(AppSpace.s20),
                  child: Text('Estás al día ✨', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
                ),
            ],
          ],
        ),
      );

  Widget _composerBar() {
    final session = context.read<SessionProvider>().session;
    final name = session == null ? '' : '${session.firstName} ${session.lastName}'.trim();
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(children: [
        UserAvatar(image: session?.image, name: name.isEmpty ? 'Yo' : name, radius: 19),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: InkWell(
            onTap: _compose,
            borderRadius: BorderRadius.circular(AppRadius.xl),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.border),
                borderRadius: BorderRadius.circular(AppRadius.xl),
              ),
              child: Text('¿Qué quieres compartir con la comunidad?',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm)),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Publicar con imagen',
          onPressed: _compose,
          icon: Icon(Icons.image_outlined, color: AppColors.primary),
        ),
      ]),
    );
  }

  Widget _filters() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final f in FeedFilter.values) ...[
            ChoiceChip(
              avatar: f == FeedFilter.saved
                  ? Icon(Icons.bookmark_rounded,
                      size: 15, color: _filter == f ? AppColors.white : AppColors.primary)
                  : null,
              label: Text(_chipLabel(f)),
              selected: _filter == f,
              showCheckmark: false,
              selectedColor: AppColors.primaryFill,
              backgroundColor: AppColors.surface,
              side: BorderSide(color: _filter == f ? AppColors.primary : AppColors.border),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
              labelStyle: TextStyle(
                fontSize: AppType.label,
                fontWeight: FontWeight.w700,
                color: _filter == f ? AppColors.white : AppColors.textPrimary,
              ),
              onSelected: (_) => _setFilter(f),
            ),
            const SizedBox(width: AppSpace.s6),
          ],
        ]),
      );

  Widget _message(IconData icon, String text, {(String, VoidCallback)? action}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s32, horizontal: AppSpace.s16),
        child: Column(children: [
          Icon(icon, size: 44, color: AppColors.iconMuted),
          const SizedBox(height: AppSpace.s8),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary, height: 1.4)),
          if (action != null) ...[
            const SizedBox(height: AppSpace.s12),
            AppButton.secondary(onPressed: action.$2, child: Text(action.$1)),
          ],
        ]),
      );

  Widget _suggestionsCard({bool compact = false}) {
    final list = _suggestions ?? const <FeedPerson>[];
    if (list.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.s12),
      padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s8, AppSpace.s8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Expanded(child: Text('A quién seguir', style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w800))),
          TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PeopleScreen())),
            child: const Text('Ver más'),
          ),
        ]),
        for (final p in list.take(compact ? 3 : 6))
          FeedPersonTile(
            p,
            onChanged: (updated) => setState(() {
              final i = _suggestions!.indexWhere((x) => x.person.userId == updated.person.userId);
              if (i >= 0) _suggestions![i] = updated;
            }),
          ),
      ]),
    );
  }

  Widget _infoCard() => Container(
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(
          '“Para ti” junta lo de quienes sigues, tus equipos, '
          '${_options?.subdivisionName ?? 'tu región'}, ${_options?.countryName ?? 'tu país'} y lo global, '
          'del más reciente al más antiguo. Usa los filtros para ver solo un alcance.',
          style: TextStyle(fontSize: AppType.label, color: AppColors.textPrimary, height: 1.45),
        ),
      );
}
