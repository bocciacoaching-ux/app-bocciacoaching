import 'package:flutter/material.dart';

import '../../../core/services/feed_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/feed.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/verified_badge.dart';
import '../../coach/widgets/macro_collab_widgets.dart' show TeamLevelChip;
import '../widgets/feed_widgets.dart';

/// Publicación con sus reacciones y comentarios. Devuelve la publicación
/// actualizada, o 'deleted' si se borró.
class PostDetailScreen extends StatefulWidget {
  final String postId;
  final FeedPost? initial;
  const PostDetailScreen({super.key, required this.postId, this.initial});

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  final _svc = FeedService.instance;
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();

  FeedPost? _post;
  List<FeedComment>? _comments;
  String? _error;
  bool _sending = false;
  bool _deleted = false;

  /// Comentario con la fila de reacciones abierta.
  String? _pickingComment;

  /// Comentario al que se está respondiendo.
  FeedComment? _replyTo;

  /// Hilos con todas sus respuestas a la vista.
  final Set<String> _expanded = {};
  final Set<String> _reactingComments = {};

  @override
  void initState() {
    super.initState();
    _post = widget.initial;
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final (p, c) = await (_svc.post(widget.postId), _svc.comments(widget.postId)).wait;
    if (!mounted) return;
    setState(() {
      if (p.ok) {
        _post = p.data;
      } else if (_post == null) {
        _error = p.error;
      }
      if (c.ok) _comments = c.data;
    });
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending || _post == null) return;
    setState(() => _sending = true);
    final r = await _svc.comment(_post!.id, text, parentId: _replyTo?.id);
    if (!mounted) return;
    setState(() => _sending = false);
    if (!r.ok) return feedSnack(context, r.error!, error: true);
    final created = r.data!;
    setState(() {
      _input.clear();
      _comments = [...?_comments, created];
      _post = _post!.copyWith(commentCount: _post!.commentCount + 1);
      if (created.parentId != null) _expanded.add(created.parentId!);
      _replyTo = null;
    });
    // Una respuesta queda en su hilo; un comentario nuevo va al final.
    if (created.isReply) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _deleteComment(FeedComment c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Borrar comentario'),
        content: Text(c.mine ? '¿Borrar tu comentario?' : '¿Borrar el comentario de ${c.author.name} en tu publicación?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final r = await _svc.deleteComment(c.id);
    if (!mounted) return;
    if (!r.ok) return feedSnack(context, r.error!, error: true);
    setState(() {
      // Un comentario principal se lleva sus respuestas.
      final gone = {c.id, if (!c.isReply) ...?_comments?.where((x) => x.parentId == c.id).map((x) => x.id)};
      _comments = _comments?.where((x) => !gone.contains(x.id)).toList();
      final left = (_post?.commentCount ?? 0) - gone.length;
      _post = _post?.copyWith(commentCount: left > 0 ? left : 0);
      if (_replyTo != null && gone.contains(_replyTo!.id)) _replyTo = null;
    });
  }

  void _replaceComment(FeedComment c) {
    final list = _comments;
    if (list == null) return;
    final i = list.indexWhere((x) => x.id == c.id);
    if (i >= 0) setState(() => list[i] = c);
  }

  Future<void> _reactComment(FeedComment c, FeedReaction? next) async {
    setState(() => _pickingComment = null);
    if (_reactingComments.contains(c.id)) return;
    final (counts, total) = applyReaction(c.reactions, c.reactionCount, c.myReaction, next);
    _replaceComment(c.withReactions(counts, total, next));
    _reactingComments.add(c.id);
    final r = await _svc.reactComment(c.id, next);
    _reactingComments.remove(c.id);
    if (!mounted) return;
    if (r.ok) {
      _replaceComment(c.withReactions(r.data!.reactions, r.data!.reactionCount, r.data!.myReaction));
    } else {
      _replaceComment(c);
      feedSnack(context, r.error!, error: true);
    }
  }

  void _reply(FeedComment c) {
    setState(() {
      _replyTo = c;
      _pickingComment = null;
    });
    _focus.requestFocus();
  }

  /// Comentarios principales con sus respuestas debajo (las de más de 2 se pliegan).
  List<Widget> _thread() {
    final all = _comments ?? const <FeedComment>[];
    final ids = all.map((c) => c.id).toSet();
    // Una respuesta cuyo comentario principal ya no está se muestra como principal.
    final top = all.where((c) => c.parentId == null || !ids.contains(c.parentId)).toList();
    final out = <Widget>[];
    for (final c in top) {
      out.add(_commentTile(c));
      final replies = all.where((r) => r.parentId == c.id).toList();
      if (replies.isEmpty) continue;
      final open = replies.length <= 2 || _expanded.contains(c.id);
      if (open) {
        for (final r in replies) {
          out.add(_commentTile(r, reply: true));
        }
        if (replies.length > 2) {
          out.add(_threadToggle(c.id, 'Ocultar respuestas', false));
        }
      } else {
        out.add(_threadToggle(c.id, 'Ver ${replies.length} respuestas', true));
      }
    }
    return out;
  }

  Widget _threadToggle(String id, String label, bool expand) => Padding(
        padding: const EdgeInsets.fromLTRB(60, 0, 14, 4),
        child: Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() => expand ? _expanded.add(id) : _expanded.remove(id)),
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 6)),
            icon: Icon(expand ? Icons.subdirectory_arrow_right_rounded : Icons.expand_less_rounded, size: 16),
            label: Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
          ),
        ),
      );

  void _close() => Navigator.of(context).pop(_deleted ? 'deleted' : _post);

  @override
  Widget build(BuildContext context) {
    final post = _post;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: AppScaffold(
        maxContentWidth: AppContentWidth.compact,
        backgroundColor: AppColors.background,
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          backgroundColor: AppColors.white,
          elevation: 0,
          leading: BackButton(onPressed: _close),
          title: const Text('Publicación', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
          centerTitle: true,
        ),
        body: post == null
            ? Center(
                child: _error != null
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(_error!, textAlign: TextAlign.center),
                      )
                    : const CircularProgressIndicator(),
              )
            : Column(children: [
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(controller: _scroll, padding: const EdgeInsets.only(bottom: 16), children: [
                      FeedPostCard(
                        post: post,
                        expanded: true,
                        card: false,
                        onComment: () => _focus.requestFocus(),
                        onChanged: (p) => setState(() => _post = p),
                        onDeleted: () {
                          _deleted = true;
                          Navigator.of(context).pop('deleted');
                        },
                      ),
                      const SizedBox(height: 8),
                      if (_comments == null)
                        const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
                      else if (_comments!.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(28),
                          child: Text('Sé el primero en comentar.',
                              textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
                        )
                      else
                        ..._thread(),
                    ]),
                  ),
                ),
                if (!post.hidden) _composer(),
              ]),
      ),
    );
  }

  Widget _commentTile(FeedComment c, {bool reply = false}) => Padding(
        padding: EdgeInsets.fromLTRB(reply ? 56 : 14, reply ? 3 : 6, 14, reply ? 3 : 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InkWell(
            onTap: () => openFeedProfile(context, c.author.userId),
            borderRadius: BorderRadius.circular(20),
            child: FeedAvatar(c.author, radius: reply ? 13 : 16),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            GestureDetector(
              onLongPress: c.canDelete ? () => _deleteComment(c) : null,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 9),
                decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Wrap(spacing: 6, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    VerifiedName(c.author.name,
                        verified: c.author.verified,
                        sealSize: 12,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
                    if (c.author.teamLevel != null) TeamLevelChip(c.author.teamLevel),
                    Text(feedTimeAgo(c.createdAt), style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                  ]),
                  const SizedBox(height: 3),
                  SelectableText.rich(
                    TextSpan(children: [
                      if (c.replyToName != null && c.replyToUserId != c.author.userId)
                        TextSpan(
                          text: '@${c.replyToName} ',
                          style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primary),
                        ),
                      TextSpan(text: c.text),
                    ]),
                    style: const TextStyle(fontSize: 13.5, height: 1.4, color: AppColors.textPrimary),
                  ),
                ]),
              ),
            ),
            if (_pickingComment == c.id)
              InlineReactionPicker(
                dense: true,
                current: c.myReaction,
                onPick: (r) => _reactComment(c, r),
                onClose: () => setState(() => _pickingComment = null),
              )
            else
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 2),
                child: Row(children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: (_post?.hidden ?? false) ? null : () => setState(() => _pickingComment = c.id),
                    onLongPress: (_post?.hidden ?? false)
                        ? null
                        : () => _reactComment(c, c.myReaction == null ? FeedReaction.like : null),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      child: Text(
                        c.myReaction != null ? '${c.myReaction!.emoji} ${c.myReaction!.label}' : 'Reaccionar',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: c.myReaction != null ? const Color(0xFFC0392B) : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  if (!(_post?.hidden ?? false))
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _reply(c),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                        child: Text('Responder',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                      ),
                    ),
                  if (c.reactionCount > 0) ...[
                    const SizedBox(width: 6),
                    ReactionStack(c.topReactions, size: 18),
                    const SizedBox(width: 4),
                    Text('${c.reactionCount}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  ],
                ]),
              ),
          ]),
        ),
          if (c.canDelete)
            IconButton(
              tooltip: 'Borrar comentario',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.neutral5),
              onPressed: () => _deleteComment(c),
            ),
        ]),
      );

  Widget _composer() => SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          decoration: const BoxDecoration(
            color: AppColors.white,
            border: Border(top: BorderSide(color: AppColors.neutral8)),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_replyTo != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                const Icon(Icons.reply_rounded, size: 16, color: AppColors.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [
                      const TextSpan(text: 'Respondiendo a '),
                      TextSpan(text: _replyTo!.author.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                    ]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                  ),
                ),
                IconButton(
                  tooltip: 'No responder',
                  visualDensity: VisualDensity.compact,
                  iconSize: 18,
                  onPressed: () => setState(() => _replyTo = null),
                  icon: const Icon(Icons.close_rounded, color: AppColors.neutral5),
                ),
              ]),
            ),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: TextField(
                controller: _input,
                focusNode: _focus,
                minLines: 1,
                maxLines: 5,
                maxLength: 2000,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: _replyTo != null ? 'Escribe tu respuesta…' : 'Escribe un comentario…',
                  isDense: true,
                  filled: true,
                  fillColor: AppColors.neutral9,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
                ),
              ),
            ),
            const SizedBox(width: 6),
            IconButton.filled(
              onPressed: _sending ? null : _send,
              style: IconButton.styleFrom(backgroundColor: AppColors.primary),
              icon: _sending
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.send_rounded, size: 20),
              tooltip: 'Enviar',
            ),
          ]),
          ]),
        ),
      );
}
