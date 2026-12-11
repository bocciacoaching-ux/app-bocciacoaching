import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../data/providers/session_provider.dart';
import '../../shared/widgets/data_share_sheet.dart';

import '../../../core/services/feed_service.dart';
import '../../../data/models/community_about.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/feed.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/verified_badge.dart';
import '../../coach/widgets/macro_collab_widgets.dart' show TeamLevelChip;
import '../widgets/community_about_view.dart';
import '../widgets/feed_widgets.dart';
import 'community_profile_edit_screen.dart';
import 'post_compose_screen.dart';
import '../../../core/theme/app_dimens.dart';

/// Perfil público en la comunidad: seguir, contadores y sus publicaciones visibles.
class PublicProfileScreen extends StatefulWidget {
  final String userId;

  /// 0 = Publicaciones, 1 = Seguidores, 2 = Siguiendo. Con 0 se abre la pestaña Perfil si hay algo que mostrar.
  final int initialTab;
  const PublicProfileScreen({super.key, required this.userId, this.initialTab = 0});

  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> with TickerProviderStateMixin {
  final _svc = FeedService.instance;

  /// Pestañas: [Perfil] (si hay algo que mostrar o es el propio perfil), Publicaciones, Seguidores y Siguiendo.
  TabController? _tabController;
  bool _withAbout = false;
  CommunityAbout? _about;

  TabController get _tabs => _tabController!;

  /// Índice de Publicaciones (0), Seguidores (1) o Siguiendo (2), según haya pestaña Perfil.
  int _tab(int i) => i + (_withAbout ? 1 : 0);

  void _setupTabs(bool withAbout) {
    if (_tabController != null && withAbout == _withAbout) return;
    final previous = _tabController;
    // Pestaña abierta antes (sin contar Perfil): -1 = estaba en Perfil.
    final current = previous == null ? null : previous.index - (_withAbout ? 1 : 0);
    _withAbout = withAbout;
    final int index;
    if (previous == null) {
      index = withAbout && widget.initialTab == 0 ? 0 : _tab(widget.initialTab.clamp(0, 2));
    } else {
      index = current! < 0 ? 0 : _tab(current.clamp(0, 2));
    }
    _tabController = TabController(length: withAbout ? 4 : 3, vsync: this, initialIndex: index)
      ..addListener(() {
        final t = _tabController!;
        if (t.indexIsChanging) return;
        if (t.index == _tab(1) && _followers == null) _loadList(true);
        if (t.index == _tab(2) && _followingList == null) _loadList(false);
      });
    previous?.dispose();
  }

  FeedProfile? _profile;
  String? _error;
  bool _following = false;
  bool _busy = false;

  final List<FeedPost> _posts = [];
  DateTime? _next;
  bool _loadingPosts = true;
  bool _loadingMore = false;

  List<FeedPerson>? _followers;
  List<FeedPerson>? _followingList;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final (p, f, a) = await (_svc.profile(widget.userId), _svc.feed(authorId: widget.userId), _svc.about(widget.userId)).wait;
    if (!mounted) return;
    setState(() {
      _about = a.ok ? a.data : null;
      if (p.ok) {
        _setupTabs(_about != null && (_about!.hasContent || p.data!.isMe));
        _profile = p.data;
        _following = p.data!.isFollowing;
        _error = null;
      } else {
        _error = p.error;
      }
      _loadingPosts = false;
      if (f.ok) {
        _posts
          ..clear()
          ..addAll(f.data!.items);
        _next = f.data!.nextBefore;
      }
    });
    if (_tabController == null) return;
    if (_tabs.index == _tab(1)) _loadList(true);
    if (_tabs.index == _tab(2)) _loadList(false);
  }

  Future<void> _toggleAthleteAchievement(CommunityAthleteAchievement item, bool show) async {
    final r = await _svc.showAthleteAchievement(item.id, show);
    if (!mounted) return;
    if (!r.ok) return feedSnack(context, r.error!, error: true);
    setState(() => _about = r.data);
    feedSnack(context, show ? 'Ahora se muestra en tu perfil.' : 'Ya no se muestra en tu perfil.');
  }

  Future<void> _editAbout() async {
    final about = _about;
    if (about == null) return;
    final updated = await Navigator.of(context).push<CommunityAbout?>(
      MaterialPageRoute(builder: (_) => CommunityProfileEditScreen(about: about)),
    );
    if (updated != null && mounted) setState(() => _about = updated);
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _next == null) return;
    setState(() => _loadingMore = true);
    final r = await _svc.feed(authorId: widget.userId, before: _next);
    if (!mounted) return;
    setState(() {
      _loadingMore = false;
      if (r.ok) {
        final known = _posts.map((p) => p.id).toSet();
        _posts.addAll(r.data!.items.where((p) => !known.contains(p.id)));
        _next = r.data!.nextBefore;
      }
    });
  }

  Future<void> _loadList(bool followers) async {
    final r = await _svc.followList(widget.userId, followers: followers);
    if (!mounted || !r.ok) return;
    setState(() => followers ? _followers = r.data : _followingList = r.data);
  }

  Future<void> _toggleFollow() async {
    final want = !_following;
    setState(() => _busy = true);
    final r = await _svc.follow(widget.userId, want);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) return feedSnack(context, r.error!, error: true);
    setState(() {
      _profile = r.data;
      _following = r.data!.isFollowing;
      _followers = null;
    });
    if (want) _reloadPosts();
  }

  Future<void> _block() async {
    final p = _profile;
    if (p == null) return;
    final blocked = await blockFeedUser(context, p.author);
    if (blocked && mounted) {
      setState(() {
        _posts.clear();
        _next = null;
        _followers = null;
        _followingList = null;
      });
      await _load();
    }
  }

  Future<void> _unblock() async {
    setState(() => _busy = true);
    final r = await _svc.block(widget.userId, false);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) return feedSnack(context, r.error!, error: true);
    feedSnack(context, r.message ?? 'Usuario desbloqueado.');
    await _load();
  }

  /// Al seguir aparecen publicaciones que antes no se veían.
  Future<void> _reloadPosts() async {
    final r = await _svc.feed(authorId: widget.userId);
    if (!mounted || !r.ok) return;
    setState(() {
      _posts
        ..clear()
        ..addAll(r.data!.items);
      _next = r.data!.nextBefore;
    });
  }

  Future<void> _compose() async {
    final created = await Navigator.of(context).push<FeedPost?>(MaterialPageRoute(builder: (_) => const PostComposeScreen()));
    if (created != null && mounted) setState(() => _posts.insert(0, created));
  }

  @override
  Widget build(BuildContext context) {
    final p = _profile;
    return AppScaffold(
      maxContentWidth: AppContentWidth.medium,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: Text(p?.isMe == true ? 'Mis publicaciones' : 'Perfil',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodyLg)),
        centerTitle: true,
        actions: [
          // Un entrenador puede pedirle a un atleta que comparta su información.
          if (p != null && !p.isMe && !p.blocked && p.author.role == 'athlete' &&
              context.watch<SessionProvider>().session?.isCoach == true)
            IconButton(
              tooltip: 'Pedir información',
              icon: const Icon(Icons.add_moderator_outlined, color: AppColors.neutral3),
              onPressed: () => showDataShareSheet(context,
                  athleteId: p.author.userId, athleteName: p.author.name, mode: DataShareMode.request),
            ),
          if (p != null && !p.isMe && (p.blocked || p.canBlock))
            PopupMenuButton<String>(
              tooltip: 'Opciones',
              icon: Icon(Icons.more_horiz_rounded, color: AppColors.textSecondary),
              onSelected: (v) => v == 'unblock' ? _unblock() : _block(),
              itemBuilder: (_) => [
                if (p.blocked)
                  const PopupMenuItem(value: 'unblock', child: Text('Desbloquear'))
                else
                  PopupMenuItem(
                    value: 'block',
                    child: Text('Bloquear a ${p.author.name}', style: TextStyle(color: AppColors.error)),
                  ),
              ],
            ),
        ],
      ),
      floatingActionButton: p?.isMe == true
          ? FloatingActionButton.extended(
              onPressed: _compose,
              backgroundColor: AppColors.primaryFill,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Publicar'),
            )
          : null,
      body: _error != null && p == null
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)))
          : p == null || _tabController == null
              ? const Center(child: CircularProgressIndicator())
              : NestedScrollView(
                  headerSliverBuilder: (_, __) => [
                    SliverToBoxAdapter(child: _header(p)),
                    SliverPersistentHeader(pinned: true, delegate: _TabsHeader(_tabBar(p))),
                  ],
                  body: TabBarView(controller: _tabs, children: [
                    if (_withAbout)
                      CommunityAboutView(
                        about: _about ?? const CommunityAbout(),
                        onEdit: p.isMe ? _editAbout : null,
                        onToggleAthlete: p.isMe ? _toggleAthleteAchievement : null,
                        onAthlete: (id) => Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => PublicProfileScreen(userId: id))),
                      ),
                    _postsTab(),
                    _peopleTab(_followers, 'Aún no tiene seguidores.'),
                    _peopleTab(_followingList, 'Aún no sigue a nadie.'),
                  ]),
                ),
    );
  }

  TabBar _tabBar(FeedProfile p) => TabBar(
        controller: _tabs,
        labelColor: AppColors.textPrimary,
        unselectedLabelColor: AppColors.textSecondary,
        indicatorColor: AppColors.primary,
        labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        tabs: [
          if (_withAbout) const Tab(text: 'Perfil'),
          const Tab(text: 'Publicaciones'),
          const Tab(text: 'Seguidores'),
          const Tab(text: 'Siguiendo'),
        ],
      );

  Widget _stat(int n, String label, int tab) => InkWell(
        onTap: () => _tabs.animateTo(_tab(tab)),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
          child: Column(children: [
            Text('$n', style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w800)),
            Text(label, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ]),
        ),
      );

  Widget _header(FeedProfile p) {
    final a = p.author;
    final follow = p.isMe
        ? (_about == null
            ? null
            : OutlinedButton.icon(
                onPressed: _editAbout,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Editar perfil'),
              ))
        : p.blocked
            ? OutlinedButton.icon(
                onPressed: _busy ? null : _unblock,
                icon: const Icon(Icons.block_rounded, size: 18),
                label: const Text('Desbloquear'),
              )
            : _busy
            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
            : _following
                ? OutlinedButton.icon(
                    onPressed: _toggleFollow,
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Siguiendo'),
                  )
                : FilledButton.icon(
                    onPressed: _toggleFollow,
                    style: FilledButton.styleFrom(backgroundColor: AppColors.primaryFill),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Seguir'),
                  );
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s16, AppSpace.s20, AppSpace.s12),
      child: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 560;
        final info = Column(crossAxisAlignment: wide ? CrossAxisAlignment.start : CrossAxisAlignment.center, children: [
          VerifiedName(a.name,
              verified: a.verified,
              sealSize: 18,
              textAlign: wide ? TextAlign.start : TextAlign.center,
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
          if (_about?.intro?.headline != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(_about!.intro!.headline!,
                  textAlign: wide ? TextAlign.start : TextAlign.center,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textPrimary)),
            ),
          const SizedBox(height: 4),
          Wrap(
            alignment: wide ? WrapAlignment.start : WrapAlignment.center,
            spacing: AppSpace.s6,
            runSpacing: AppSpace.s4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(a.subtitle, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
              if (a.teamLevel != null) TeamLevelChip(a.teamLevel),
            ],
          ),
          if (p.location != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.s4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.place_outlined, size: 14, color: AppColors.textSecondary),
                const SizedBox(width: AppSpace.s2),
                Flexible(child: Text(p.location!, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary))),
              ]),
            ),
          const SizedBox(height: AppSpace.s8),
          Row(mainAxisSize: MainAxisSize.min, children: [
            _stat(p.posts, 'Publicaciones', 0),
            const SizedBox(width: AppSpace.s12),
            _stat(p.followers, 'Seguidores', 1),
            const SizedBox(width: AppSpace.s12),
            _stat(p.following, 'Siguiendo', 2),
          ]),
        ]);
        if (wide) {
          return Row(children: [
            FeedAvatar(a, radius: 42),
            const SizedBox(width: AppSpace.s16),
            Expanded(child: info),
            if (follow != null) follow,
          ]);
        }
        return Column(children: [
          FeedAvatar(a, radius: 40),
          const SizedBox(height: AppSpace.s8),
          info,
          if (follow != null) ...[const SizedBox(height: AppSpace.s12), follow],
        ]);
      }),
    );
  }

  Widget _postsTab() {
    if (_loadingPosts) return const Center(child: CircularProgressIndicator());
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.extentAfter < 500) _loadMore();
        return false;
      },
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s12, 96),
          children: [
            if (_posts.isEmpty)
              Padding(
                padding: const EdgeInsets.all(AppSpace.s32),
                child: Text(
                  _profile?.isMe == true
                      ? 'Aún no has publicado. Comparte un logro, un ejercicio o una convocatoria.'
                      : _profile?.blocked == true
                          ? 'Bloqueaste a esta persona: no ves sus publicaciones ni ella las tuyas. Puedes desbloquearla cuando quieras.'
                          : _following
                          ? 'No hay publicaciones que puedas ver.'
                          : 'No hay publicaciones que puedas ver. Síguele para ver lo que comparte con sus seguidores.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary, height: 1.4),
                ),
              ),
            for (final post in _posts)
              FeedPostCard(
                key: ValueKey(post.id),
                post: post,
                onChanged: (u) => setState(() {
                  final i = _posts.indexWhere((x) => x.id == u.id);
                  if (i >= 0) _posts[i] = u;
                }),
                onDeleted: () => setState(() => _posts.removeWhere((x) => x.id == post.id)),
                onBlocked: (_) => _load(),
              ),
            if (_loadingMore) const Padding(padding: EdgeInsets.all(AppSpace.s16), child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
          ],
        ),
      ),
    );
  }

  Widget _peopleTab(List<FeedPerson>? list, String empty) {
    if (list == null) return const Center(child: CircularProgressIndicator());
    if (list.isEmpty) {
      return Center(child: Text(empty, style: TextStyle(color: AppColors.textSecondary)));
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s24),
      itemCount: list.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) => FeedPersonTile(
        list[i],
        onChanged: (u) => setState(() => list[i] = u),
      ),
    );
  }
}

class _TabsHeader extends SliverPersistentHeaderDelegate {
  final TabBar bar;
  _TabsHeader(this.bar);

  @override
  double get minExtent => bar.preferredSize.height;
  @override
  double get maxExtent => bar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border(bottom: BorderSide(color: AppColors.border)),
        ),
        child: bar,
      );

  @override
  bool shouldRebuild(covariant _TabsHeader oldDelegate) => oldDelegate.bar != bar;
}
