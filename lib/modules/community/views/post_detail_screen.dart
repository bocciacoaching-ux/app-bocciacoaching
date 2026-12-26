import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/services.dart';

import '../../../core/services/feed_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/feed.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/verified_badge.dart';
import '../../coach/widgets/macro_collab_widgets.dart' show TeamLevelChip;
import '../widgets/feed_rich_text.dart';
import '../widgets/feed_widgets.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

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
  final _input = FeedTextController();
  final _focus = FocusNode();
  late final MentionAutocomplete _mentions = MentionAutocomplete(_input, focusNode: _focus);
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
    _mentions.dispose();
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
    final r = await _svc.comment(_post!.id, text, parentId: _replyTo?.id, mentions: _input.mentionIds());
    if (!mounted) return;
    setState(() => _sending = false);
    if (!r.ok) return feedSnack(context, r.error!, error: true);
    final created = r.data!;
    setState(() {
      _input.clear();
      _input.mentions.clear();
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
        title: Text('postDetail.borrarComentario'.tr),
        content: Text(c.mine ? 'postDetail.borrarTuComentario'.tr : 'postDetail.borrarComentarioTuPublicacion'.trParams({'a': '${c.author.name}'})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('comun.cancelar'.tr)),
          AppButton.danger(onPressed: () => Navigator.pop(ctx, true), child: Text('signatureEditor.borrar'.tr)),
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

  /// Quita de la lista todo lo de una persona bloqueada (y las respuestas a sus comentarios).
  void _removeAuthor(String userId) {
    setState(() {
      final all = _comments ?? const <FeedComment>[];
      final gone = all.where((x) => x.author.userId == userId).map((x) => x.id).toSet();
      final left = all.where((x) => !gone.contains(x.id) && !gone.contains(x.parentId)).toList();
      final removed = all.length - left.length;
      _comments = left;
      final count = (_post?.commentCount ?? 0) - removed;
      _post = _post?.copyWith(commentCount: count > 0 ? count : 0);
      if (_replyTo != null && !left.any((x) => x.id == _replyTo!.id)) _replyTo = null;
    });
  }

  Future<void> _commentAction(String action, FeedComment c) async {
    switch (action) {
      case 'reply':
        _reply(c);
      case 'copy':
        await Clipboard.setData(ClipboardData(text: c.text));
        if (mounted) feedSnack(context, 'fw.copiado'.tr);
      case 'report':
        final alsoBlocked = await reportFeedComment(context, c);
        if (alsoBlocked && mounted) _removeAuthor(c.author.userId);
      case 'block':
        final blocked = await blockFeedUser(context, c.author);
        if (blocked && mounted) _removeAuthor(c.author.userId);
      case 'delete':
        await _deleteComment(c);
    }
  }

  /// Opciones de un comentario: (acción, ícono, texto, en rojo).
  List<(String, IconData, String, bool)> _commentOptions(FeedComment c) {
    final hidden = _post?.hidden ?? false;
    return [
      if (!hidden) ('reply', Symbols.reply_rounded, 'wt.responder'.tr, false),
      ('copy', Symbols.content_copy_rounded, 'fw.copiarTexto'.tr, false),
      if (!c.mine) ('report', Symbols.flag_rounded, 'feed.reportarComentario'.tr, false),
      if (!c.mine) ('block', Symbols.block_rounded, 'fw.bloquearA'.trParams({'a': c.author.name}), true),
      if (c.canDelete) ('delete', Symbols.delete_outline_rounded, 'postDetail.borrarComentario'.tr, true),
    ];
  }

  /// Al mantener pulsado un comentario: las mismas opciones del menú ⋯.
  Future<void> _commentSheet(FeedComment c) async {
    HapticFeedback.selectionClick();
    final action = await showAppModal<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final o in _commentOptions(c))
            ListTile(
              leading: Icon(o.$2, color: o.$4 ? AppColors.error : AppColors.textPrimary),
              title: Text(o.$3,
                  style: TextStyle(fontWeight: FontWeight.w600, color: o.$4 ? AppColors.error : null)),
              onTap: () => Navigator.pop(ctx, o.$1),
            ),
          const SizedBox(height: AppSpace.s8),
        ]),
      ),
    );
    if (action != null && mounted) await _commentAction(action, c);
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
          out.add(_threadToggle(c.id, 'pd.ocultar'.tr, false));
        }
      } else {
        out.add(_threadToggle(c.id, 'pd.verRespuestas'.trParams({'a': '${replies.length}'}), true));
      }
    }
    return out;
  }

  Widget _threadToggle(String id, String label, bool expand) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.s64, 0, AppSpace.s12, AppSpace.s4),
        child: Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() => expand ? _expanded.add(id) : _expanded.remove(id)),
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6)),
            icon: Icon(expand ? Symbols.subdirectory_arrow_right_rounded : Symbols.expand_less_rounded, size: 16),
            label: Text(label, style: const TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700)),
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
          backgroundColor: AppColors.surface,
          elevation: AppElevation.none,
          leading: BackButton(onPressed: _close),
          title: Text('postDetail.publicacion'.tr, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodyLg)),
          centerTitle: true,
        ),
        body: post == null
            ? Center(
                child: _error != null
                    ? Padding(
                        padding: const EdgeInsets.all(AppSpace.s24),
                        child: Text(_error!, textAlign: TextAlign.center),
                      )
                    : const CircularProgressIndicator(),
              )
            : Column(children: [
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(controller: _scroll, padding: const EdgeInsets.only(bottom: AppSpace.s16), children: [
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
                        onBlocked: (_) {
                          _deleted = true;
                          Navigator.of(context).pop('blocked');
                        },
                      ),
                      const SizedBox(height: AppSpace.s8),
                      if (_comments == null)
                        const Padding(padding: EdgeInsets.all(AppSpace.s24), child: Center(child: CircularProgressIndicator()))
                      else if (_comments!.isEmpty)
                        Padding(
                          padding: EdgeInsets.all(AppSpace.s24),
                          child: Text('postDetail.primeroComentar'.tr,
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
        padding: EdgeInsets.fromLTRB(reply ? AppSpace.s48 : AppSpace.s12, reply ? AppSpace.s2 : AppSpace.s6, AppSpace.s12, reply ? AppSpace.s2 : AppSpace.s6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(
            button: true,
            label: 'feed.verPerfil'.trParams({'a': '${c.author.name}'}),
            excludeSemantics: true,
            child: InkWell(
              onTap: () => openFeedProfile(context, c.author.userId),
              borderRadius: BorderRadius.circular(AppRadius.xl),
              child: FeedAvatar(c.author, radius: reply ? 13 : 16),
            ),
          ),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            GestureDetector(
              onLongPress: () => _commentSheet(c),
              child: Container(
                padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s12, AppSpace.s8),
                decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.md)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    VerifiedName(c.author.name,
                        verified: c.author.verified,
                        sealSize: 12,
                        style: const TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w800)),
                    if (c.author.teamLevel != null) TeamLevelChip(c.author.teamLevel),
                    Text(feedTimeAgo(c.createdAt), style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                  ]),
                  const SizedBox(height: AppSpace.s2),
                  FeedRichText(
                    c.text,
                    mentions: c.mentions,
                    leading: c.replyToName != null && c.replyToUserId != c.author.userId
                        ? TextSpan(
                            text: '@${c.replyToName} ',
                            style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.primary),
                          )
                        : null,
                    style: TextStyle(fontSize: AppType.bodySm, height: 1.4, color: AppColors.textPrimary),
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
                padding: const EdgeInsets.only(left: AppSpace.s4, top: AppSpace.s2),
                child: Row(children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    onTap: (_post?.hidden ?? false) ? null : () => setState(() => _pickingComment = c.id),
                    onLongPress: (_post?.hidden ?? false)
                        ? null
                        : () => _reactComment(c, c.myReaction == null ? FeedReaction.like : null),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s4),
                      child: Text(
                        c.myReaction != null ? '${c.myReaction!.emoji} ${c.myReaction!.label}' : 'feed.reaccionar'.tr,
                        style: TextStyle(
                          fontSize: AppType.label,
                          fontWeight: FontWeight.w700,
                          color: c.myReaction != null ? AppColors.error : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  if (!(_post?.hidden ?? false))
                    InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      onTap: () => _reply(c),
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s4),
                        child: Text('wt.responder'.tr,
                            style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                      ),
                    ),
                  if (c.reactionCount > 0) ...[
                    const SizedBox(width: AppSpace.s6),
                    ReactionStack(c.topReactions, size: 18),
                    const SizedBox(width: AppSpace.s4),
                    Text('${c.reactionCount}', style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                  ],
                ]),
              ),
          ]),
        ),
          PopupMenuButton<String>(
            tooltip: 'postDetail.opcionesComentario'.tr,
            padding: EdgeInsets.zero,
            iconSize: 18,
            icon: Icon(Symbols.more_horiz_rounded, color: AppColors.iconMuted),
            onSelected: (action) => _commentAction(action, c),
            itemBuilder: (_) => [
              for (final o in _commentOptions(c))
                PopupMenuItem(
                  value: o.$1,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(o.$2, size: 19, color: o.$4 ? AppColors.error : AppColors.textPrimary),
                    const SizedBox(width: AppSpace.s12),
                    Flexible(
                      child: Text(o.$3,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: o.$4 ? AppColors.error : null)),
                    ),
                  ]),
                ),
            ],
          ),
        ]),
      );

  Widget _composer() => SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s8, AppSpace.s8),
          decoration: BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // Personas para mencionar mientras se escribe "@".
          MentionSuggestions(_mentions, margin: const EdgeInsets.only(right: AppSpace.s4, bottom: AppSpace.s8)),
          if (_replyTo != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.s6),
              child: Row(children: [
                Icon(Symbols.reply_rounded, size: 16, color: AppColors.primary),
                const SizedBox(width: AppSpace.s6),
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: 'postDetail.respondiendo'.tr),
                      TextSpan(text: _replyTo!.author.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                    ]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                  ),
                ),
                IconButton(
                  tooltip: 'postDetail.noResponder'.tr,
                  visualDensity: VisualDensity.compact,
                  iconSize: 18,
                  onPressed: () => setState(() => _replyTo = null),
                  icon: Icon(Symbols.close_rounded, color: AppColors.iconMuted),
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
                  hintText: _replyTo != null ? 'postDetail.escribeTuRespuesta'.tr : 'postDetail.escribeComentario'.tr,
                  isDense: true,
                  filled: true,
                  fillColor: AppColors.background,
                  contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.xl), borderSide: BorderSide.none),
                ),
              ),
            ),
            const SizedBox(width: AppSpace.s6),
            IconButton.filled(
              onPressed: _sending ? null : _send,
              style: IconButton.styleFrom(backgroundColor: AppColors.primaryFill),
              icon: _sending
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Symbols.send_rounded, size: 20),
              tooltip: 'ticketDetail.enviar'.tr,
            ),
          ]),
          ]),
        ),
      );
}
