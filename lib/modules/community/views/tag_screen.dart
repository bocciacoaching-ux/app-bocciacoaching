import 'package:flutter/material.dart';

import '../../../core/services/feed_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/feed.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../widgets/feed_rich_text.dart' show feedLinkColor;
import '../widgets/feed_widgets.dart';
import '../widgets/trending_tags.dart';
import 'post_compose_screen.dart';

/// Abre las publicaciones de una etiqueta ([tag] sin "#").
Future<void> openFeedTag(BuildContext context, String tag) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => TagScreen(tag: tag)));

/// Publicaciones con una etiqueta (solo las que el usuario puede ver).
class TagScreen extends StatefulWidget {
  /// Sin "#".
  final String tag;
  const TagScreen({super.key, required this.tag});

  @override
  State<TagScreen> createState() => _TagScreenState();
}

class _TagScreenState extends State<TagScreen> {
  final _svc = FeedService.instance;
  final _scroll = ScrollController();

  final List<FeedPost> _posts = [];
  DateTime? _next;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  FeedTag? _info;
  List<FeedTag> _trending = const [];

  String get _clean => widget.tag.replaceFirst(RegExp(r'^#+'), '').trim();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 600) _loadMore();
    });
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final (f, t, top) = await (
      _svc.feed(tag: _clean),
      _svc.tags(query: _clean, exact: true),
      _svc.tags(),
    ).wait;
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = f.ok ? null : f.error;
      if (f.ok) {
        _posts
          ..clear()
          ..addAll(f.data!.items);
        _next = f.data!.nextBefore;
      }
      if (t.ok) _info = t.data!.isEmpty ? null : t.data!.first;
      if (top.ok) _trending = top.data!;
    });
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _loading || _next == null) return;
    setState(() => _loadingMore = true);
    final r = await _svc.feed(tag: _clean, before: _next);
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

  Future<void> _compose() async {
    final created = await Navigator.of(context).push<FeedPost?>(
      MaterialPageRoute(builder: (_) => PostComposeScreen(initialText: '#${_info?.tag ?? _clean} ')),
    );
    if (created != null && mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final name = _info?.tag ?? _clean;
    return AppScaffold(
      maxContentWidth: AppContentWidth.medium,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        elevation: 0,
        title: Text('#$name', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
        centerTitle: true,
      ),
      body: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 860 && _trending.isNotEmpty;
        final list = _list(name);
        if (!wide) return list;
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: list),
          SizedBox(
            width: 280,
            child: ListView(padding: const EdgeInsets.fromLTRB(0, 12, 12, 24), children: [TrendingTagsCard(_trending)]),
          ),
        ]);
      }),
    );
  }

  Widget _list(String name) => RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 48),
          children: [
            _header(name),
            if (_loading)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Column(children: [
                  Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary)),
                  const SizedBox(height: 12),
                  OutlinedButton(onPressed: _load, child: const Text('Reintentar')),
                ]),
              )
            else if (_posts.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Todavía no hay publicaciones con esta etiqueta que puedas ver. ¡Publica la primera!',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary, height: 1.4),
                ),
              )
            else ...[
              for (final post in _posts)
                FeedPostCard(
                  key: ValueKey(post.id),
                  post: post,
                  onChanged: (u) => setState(() {
                    final i = _posts.indexWhere((x) => x.id == u.id);
                    if (i >= 0) _posts[i] = u;
                  }),
                  onDeleted: () => setState(() => _posts.removeWhere((x) => x.id == post.id)),
                  onBlocked: (userId) => setState(() => _posts.removeWhere((x) => x.author.userId == userId)),
                ),
              if (_loadingMore)
                const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
            ],
          ],
        ),
      );

  Widget _header(String name) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.neutral8),
        ),
        child: Wrap(
          spacing: 12,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: const Color(0xFFE6F1FC), borderRadius: BorderRadius.circular(12)),
                child: const Text('#', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: feedLinkColor)),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text('#$name',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  Text(_info?.summary ?? (_loading ? 'Cargando…' : 'Sin publicaciones todavía'),
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                ]),
              ),
            ]),
            FilledButton.icon(
              onPressed: _compose,
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary, visualDensity: VisualDensity.compact),
              icon: const Icon(Icons.edit_outlined, size: 17),
              label: Text('Publicar con #$name', maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      );
}
