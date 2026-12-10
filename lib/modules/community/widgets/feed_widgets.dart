import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/services/feed_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/feed.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../../../shared/widgets/verified_badge.dart';
import '../../coach/widgets/macro_collab_widgets.dart' show TeamLevelChip;
import '../views/post_compose_screen.dart';
import '../views/post_detail_screen.dart';
import '../views/public_profile_screen.dart';
import 'youtube_embed.dart';

void feedSnack(BuildContext context, String msg, {bool error = false}) => ScaffoldMessenger.of(context)
    .showSnackBar(SnackBar(content: Text(msg), backgroundColor: error ? AppColors.error : null));

/// Etiqueta del alcance de una publicación.
class AudienceChip extends StatelessWidget {
  final FeedAudience audience;
  final String label;
  const AudienceChip(this.audience, this.label, {super.key});

  static (IconData, Color, Color) style(FeedAudience a) => switch (a) {
        FeedAudience.global => (Icons.public, const Color(0xFFE6F1FC), const Color(0xFF1D6FC2)),
        FeedAudience.national => (Icons.flag_outlined, const Color(0xFFEDE9F6), const Color(0xFF4B3C77)),
        FeedAudience.regional => (Icons.place_outlined, const Color(0xFFFDF1E7), const Color(0xFF9A4E12)),
        FeedAudience.team => (Icons.groups_outlined, const Color(0xFFE6F4F1), const Color(0xFF1D5B53)),
        FeedAudience.followers => (Icons.person_outline, const Color(0xFFF0F3F6), const Color(0xFF44525E)),
      };

  @override
  Widget build(BuildContext context) {
    final (icon, bg, fg) = style(audience);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 11.5, color: fg),
        const SizedBox(width: 3),
        Flexible(
          child: Text(label.isEmpty ? audience.label : label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: fg)),
        ),
      ]),
    );
  }
}

/// Avatar con el sello de verificado.
class FeedAvatar extends StatelessWidget {
  final FeedAuthor author;
  final double radius;
  const FeedAvatar(this.author, {super.key, this.radius = 20});

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, children: [
        UserAvatar(image: author.image, name: author.name, radius: radius),
        if (author.verified)
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              padding: const EdgeInsets.all(1),
              child: VerifiedSeal(size: radius * 0.6),
            ),
          ),
      ]);
}

Future<void> openFeedProfile(BuildContext context, String userId) => Navigator.of(context)
    .push(MaterialPageRoute(builder: (_) => PublicProfileScreen(userId: userId)));

/// Visor de imágenes a pantalla completa (deslizar y hacer zoom).
Future<void> openFeedImages(BuildContext context, List<FeedImage> images, int index) => Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        barrierColor: Colors.black,
        pageBuilder: (_, __, ___) => _ImageViewer(images: images, initial: index),
      ),
    );

class _ImageViewer extends StatefulWidget {
  final List<FeedImage> images;
  final int initial;
  const _ImageViewer({required this.images, required this.initial});

  @override
  State<_ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<_ImageViewer> {
  late final PageController _page = PageController(initialPage: widget.initial);
  late int _index = widget.initial;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: widget.images.length > 1
              ? Text('${_index + 1} de ${widget.images.length}', style: const TextStyle(fontSize: 15))
              : null,
        ),
        body: PageView.builder(
          controller: _page,
          itemCount: widget.images.length,
          onPageChanged: (i) => setState(() => _index = i),
          itemBuilder: (_, i) => InteractiveViewer(
            minScale: 1,
            maxScale: 4,
            child: Center(
              child: Image.network(
                widget.images[i].fullUrl,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
              ),
            ),
          ),
        ),
      );
}

/// Galería de 1 a 4 imágenes.
class FeedGallery extends StatelessWidget {
  final List<FeedImage> images;
  final double maxHeight;
  const FeedGallery(this.images, {super.key, this.maxHeight = 420});

  Widget _tile(BuildContext context, int i) => GestureDetector(
        onTap: () => openFeedImages(context, images, i),
        child: Image.network(
          images[i].fullUrl,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          loadingBuilder: (_, child, progress) =>
              progress == null ? child : Container(color: AppColors.neutral8),
          errorBuilder: (_, __, ___) => Container(
            color: AppColors.neutral8,
            alignment: Alignment.center,
            child: const Icon(Icons.broken_image_outlined, color: AppColors.neutral5),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (images.isEmpty) return const SizedBox.shrink();
    const gap = 3.0;
    Widget body;
    switch (images.length) {
      case 1:
        body = AspectRatio(aspectRatio: 4 / 3, child: _tile(context, 0));
      case 2:
        body = AspectRatio(
          aspectRatio: 2,
          child: Row(children: [
            Expanded(child: _tile(context, 0)),
            const SizedBox(width: gap),
            Expanded(child: _tile(context, 1)),
          ]),
        );
      case 3:
        body = AspectRatio(
          aspectRatio: 3 / 2,
          child: Row(children: [
            Expanded(flex: 2, child: _tile(context, 0)),
            const SizedBox(width: gap),
            Expanded(
              child: Column(children: [
                Expanded(child: _tile(context, 1)),
                const SizedBox(height: gap),
                Expanded(child: _tile(context, 2)),
              ]),
            ),
          ]),
        );
      default:
        body = AspectRatio(
          aspectRatio: 1,
          child: Column(children: [
            Expanded(
              child: Row(children: [
                Expanded(child: _tile(context, 0)),
                const SizedBox(width: gap),
                Expanded(child: _tile(context, 1)),
              ]),
            ),
            const SizedBox(height: gap),
            Expanded(
              child: Row(children: [
                Expanded(child: _tile(context, 2)),
                const SizedBox(width: gap),
                Expanded(child: _tile(context, 3)),
              ]),
            ),
          ]),
        );
    }
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: ClipRRect(borderRadius: BorderRadius.circular(12), child: body),
    );
  }
}

/// Fila con las 5 reacciones, dentro de la misma tarjeta (sin ventanas
/// flotantes: así también funciona encima o al lado de un video de YouTube).
/// Tocar la reacción actual la quita.
class InlineReactionPicker extends StatelessWidget {
  final FeedReaction? current;
  final ValueChanged<FeedReaction?> onPick;
  final VoidCallback onClose;
  final bool dense;

  const InlineReactionPicker({
    super.key,
    required this.current,
    required this.onPick,
    required this.onClose,
    this.dense = false,
  });

  @override
  Widget build(BuildContext context) => Container(
        margin: EdgeInsets.symmetric(vertical: dense ? 2 : 6),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: AppColors.neutral8),
          boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 8, offset: Offset(0, 2))],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (final r in FeedReaction.values)
                  Tooltip(
                    message: r == current ? 'Quitar ${r.label}' : r.label,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => onPick(r == current ? null : r),
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: dense ? 5 : 7, vertical: dense ? 2 : 4),
                        decoration: r == current
                            ? BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(20))
                            : null,
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(r.emoji, style: TextStyle(fontSize: dense ? 19 : 24)),
                          if (!dense)
                            Text(r.label,
                                style: const TextStyle(
                                    fontSize: 9.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
          IconButton(
            tooltip: 'Cerrar',
            visualDensity: VisualDensity.compact,
            iconSize: dense ? 16 : 18,
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded, color: AppColors.neutral5),
          ),
        ]),
      );
}

/// Íconos superpuestos de las reacciones más usadas.
class ReactionStack extends StatelessWidget {
  final List<FeedReaction> top;
  final double size;
  const ReactionStack(this.top, {super.key, this.size = 22});

  @override
  Widget build(BuildContext context) {
    if (top.isEmpty) return const SizedBox.shrink();
    final step = size * 0.73;
    return SizedBox(
      width: step * (top.length - 1) + size,
      height: size,
      child: Stack(children: [
        for (var i = 0; i < top.length; i++)
          Positioned(
            left: i * step,
            child: Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.neutral8),
              ),
              child: Text(top[i].emoji, style: TextStyle(fontSize: size * 0.55)),
            ),
          ),
      ]),
    );
  }
}

const _reportReasons = [
  ('spam', 'Spam o publicidad'),
  ('offensive', 'Ofensivo o acoso'),
  ('false', 'Información falsa'),
  ('privacy', 'Expone datos o imágenes de alguien sin permiso'),
  ('other', 'Otro motivo'),
];

Future<void> reportFeedPost(BuildContext context, FeedPost post) async {
  var reason = 'spam';
  final details = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: const Text('Reportar publicación'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('El equipo de Boccia Coaching la revisará. Quien publicó no sabrá que fuiste tú.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
              const SizedBox(height: 8),
              RadioGroup<String>(
                groupValue: reason,
                onChanged: (v) => set(() => reason = v ?? reason),
                child: Column(children: [
                  for (final r in _reportReasons)
                    RadioListTile<String>(
                      value: r.$1,
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(r.$2),
                    ),
                ]),
              ),
              TextField(
                controller: details,
                maxLines: 2,
                maxLength: 500,
                decoration: const InputDecoration(labelText: 'Detalles (opcional)'),
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Reportar'),
          ),
        ],
      ),
    ),
  );
  if (ok != true || !context.mounted) return;
  final r = await FeedService.instance.report(post.id, reason, details.text.trim().isEmpty ? null : details.text.trim());
  if (!context.mounted) return;
  feedSnack(context, r.ok ? (r.message ?? 'Gracias por avisarnos.') : r.error!, error: !r.ok);
}

/// Tarjeta de una publicación con reacciones, comentarios y menú.
class FeedPostCard extends StatefulWidget {
  final FeedPost post;
  final ValueChanged<FeedPost> onChanged;
  final VoidCallback onDeleted;

  /// En el detalle: sin "ver más" ni ir al detalle al tocar.
  final bool expanded;
  final bool card;
  final VoidCallback? onComment;

  const FeedPostCard({
    super.key,
    required this.post,
    required this.onChanged,
    required this.onDeleted,
    this.expanded = false,
    this.card = true,
    this.onComment,
  });

  @override
  State<FeedPostCard> createState() => _FeedPostCardState();
}

class _FeedPostCardState extends State<FeedPostCard> {
  bool _showAll = false;
  bool _reacting = false;

  /// Fila de reacciones abierta (en lugar de los botones).
  bool _picking = false;

  FeedPost get p => widget.post;

  Future<void> _openDetail() async {
    if (widget.expanded) return;
    final result = await Navigator.of(context).push<Object?>(
      MaterialPageRoute(builder: (_) => PostDetailScreen(postId: p.id, initial: p)),
    );
    if (result == 'deleted') {
      widget.onDeleted();
    } else if (result is FeedPost) {
      widget.onChanged(result);
    }
  }

  /// Elige desde la fila de reacciones.
  Future<void> _pick(FeedReaction? next) async {
    setState(() => _picking = false);
    if (_reacting) return;
    await _apply(next);
  }

  /// Toque largo: "Me gusta" directo (o la quita si ya había reaccionado).
  Future<void> _quickToggle() async {
    if (_reacting) return;
    await _apply(p.myReaction == null ? FeedReaction.like : null);
  }

  Future<void> _apply(FeedReaction? next) async {
    final prev = p;
    // Optimista.
    final (counts, total) = applyReaction(p.reactions, p.reactionCount, p.myReaction, next);
    widget.onChanged(p.copyWith(
      reactions: counts,
      reactionCount: total,
      myReaction: next,
      clearMyReaction: next == null,
    ));
    setState(() => _reacting = true);
    HapticFeedback.selectionClick();
    final r = await FeedService.instance.react(prev.id, next);
    if (!mounted) return;
    setState(() => _reacting = false);
    if (r.ok) {
      widget.onChanged(widget.post.copyWith(
        reactions: r.data!.reactions,
        reactionCount: r.data!.reactionCount,
        myReaction: r.data!.myReaction,
        clearMyReaction: r.data!.myReaction == null,
      ));
    } else {
      widget.onChanged(prev);
      feedSnack(context, r.error!, error: true);
    }
  }

  Future<void> _share() async {
    final text = '${p.author.name} en Boccia Coaching:\n\n${p.text}'.trim();
    try {
      await SharePlus.instance.share(ShareParams(text: text, subject: 'Publicación de ${p.author.name}'));
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) feedSnack(context, 'Texto copiado.');
    }
  }

  Future<void> _menu(String v) async {
    switch (v) {
      case 'edit':
        final updated = await Navigator.of(context).push<FeedPost?>(
          MaterialPageRoute(builder: (_) => PostComposeScreen(editing: p)),
        );
        if (updated != null) widget.onChanged(updated);
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Borrar publicación'),
            content: const Text('Se borra con sus imágenes, reacciones y comentarios. No se puede deshacer.'),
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
        final r = await FeedService.instance.delete(p.id);
        if (!mounted) return;
        if (r.ok) {
          widget.onDeleted();
        } else {
          feedSnack(context, r.error!, error: true);
        }
      case 'report':
        await reportFeedPost(context, p);
      case 'copy':
        await Clipboard.setData(ClipboardData(text: p.text));
        if (mounted) feedSnack(context, 'Texto copiado.');
    }
  }

  @override
  Widget build(BuildContext context) {
    // Los enlaces de YouTube se muestran como video (se reproduce aquí mismo).
    final videos = youTubeIdsIn(p.text).take(3).toList();
    final shown = videos.isEmpty ? p.text : withoutYouTubeLinks(p.text);
    final long = shown.length > 320 && !_showAll && !widget.expanded;
    final top = p.topReactions;
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Encabezado
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InkWell(
            onTap: () => openFeedProfile(context, p.author.userId),
            borderRadius: BorderRadius.circular(24),
            child: FeedAvatar(p.author),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              onTap: () => openFeedProfile(context, p.author.userId),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                VerifiedName(p.author.name,
                    verified: p.author.verified,
                    maxLines: 1,
                    sealSize: 14,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                const SizedBox(height: 2),
                Wrap(spacing: 5, runSpacing: 3, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text('${p.author.subtitle} · ${feedTimeAgo(p.createdAt)}${p.updatedAt != null ? ' · editada' : ''}',
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                  AudienceChip(p.audience, p.audienceLabel),
                ]),
              ]),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Opciones',
            icon: const Icon(Icons.more_horiz_rounded, color: AppColors.neutral5),
            onSelected: _menu,
            itemBuilder: (_) => [
              if (p.mine) ...[
                const PopupMenuItem(value: 'edit', child: Text('Editar')),
                const PopupMenuItem(value: 'delete', child: Text('Borrar', style: TextStyle(color: AppColors.error))),
              ],
              if (p.text.isNotEmpty) const PopupMenuItem(value: 'copy', child: Text('Copiar texto')),
              if (!p.mine) const PopupMenuItem(value: 'report', child: Text('Reportar')),
            ],
          ),
        ]),
        if (p.hidden)
          Container(
            margin: const EdgeInsets.only(top: 10, right: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(10)),
            child: Text(
              'Oculta por moderación: solo tú la ves.${p.hiddenReason != null ? ' Motivo: ${p.hiddenReason}' : ''}',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ),
        if (shown.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 10, 8, 0),
            child: GestureDetector(
              onTap: widget.expanded ? null : _openDetail,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                widget.expanded
                    ? SelectableText(shown, style: const TextStyle(fontSize: 14.5, height: 1.45))
                    : Text(long ? '${shown.substring(0, 300).trimRight()}…' : shown,
                        style: const TextStyle(fontSize: 14.5, height: 1.45)),
                if (long)
                  TextButton(
                    onPressed: () => setState(() => _showAll = true),
                    style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 30)),
                    child: const Text('Ver más'),
                  ),
              ]),
            ),
          ),
        for (final id in videos)
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 10, 8, 0),
            child: YouTubeEmbed(id, key: ValueKey('yt-${p.id}-$id')),
          ),
        if (p.images.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 10, 8, 0),
            child: FeedGallery(p.images, maxHeight: widget.expanded ? 640 : 460),
          ),
        // Contadores
        if (p.reactionCount > 0 || p.commentCount > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 10, 8, 0),
            child: Row(children: [
              if (top.isNotEmpty) ReactionStack(top),
              if (p.reactionCount > 0)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(
                    p.myReaction != null && p.reactionCount > 1
                        ? 'Tú y ${p.reactionCount - 1} más'
                        : '${p.reactionCount}',
                    style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                  ),
                ),
              const Spacer(),
              if (p.commentCount > 0)
                InkWell(
                  onTap: widget.onComment ?? _openDetail,
                  child: Text('${p.commentCount} ${p.commentCount == 1 ? 'comentario' : 'comentarios'}',
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                ),
            ]),
          ),
        const Padding(padding: EdgeInsets.only(top: 8, right: 8), child: Divider(height: 1)),
        // Acciones (o la fila de reacciones)
        if (_picking)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: InlineReactionPicker(
                current: p.myReaction,
                onPick: _pick,
                onClose: () => setState(() => _picking = false),
              ),
            ),
          )
        else
          Row(children: [
            Expanded(
              child: TextButton.icon(
                onPressed: p.hidden ? null : () => setState(() => _picking = true),
                onLongPress: p.hidden ? null : _quickToggle,
                style: TextButton.styleFrom(
                  foregroundColor: p.myReaction != null ? const Color(0xFFC0392B) : AppColors.textSecondary,
                ),
                icon: p.myReaction != null
                    ? Text(p.myReaction!.emoji, style: const TextStyle(fontSize: 16))
                    : const Icon(Icons.favorite_border_rounded, size: 18),
                label: Text(p.myReaction?.label ?? 'Reaccionar',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              ),
            ),
            Expanded(
              child: TextButton.icon(
                onPressed: p.hidden ? null : (widget.onComment ?? _openDetail),
                style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 17),
                label: const Text('Comentar', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              ),
            ),
            Expanded(
              child: TextButton.icon(
                onPressed: _share,
                style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
                icon: const Icon(Icons.ios_share_rounded, size: 17),
                label: const Text('Compartir', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              ),
            ),
          ]),
      ]),
    );
    if (!widget.card) return Container(color: AppColors.white, child: content);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.neutral8),
      ),
      child: content,
    );
  }
}

/// Fila de una persona con botón Seguir.
class FeedPersonTile extends StatefulWidget {
  final FeedPerson person;
  final ValueChanged<FeedPerson>? onChanged;
  final bool showFollow;
  const FeedPersonTile(this.person, {super.key, this.onChanged, this.showFollow = true});

  @override
  State<FeedPersonTile> createState() => _FeedPersonTileState();
}

class _FeedPersonTileState extends State<FeedPersonTile> {
  bool _busy = false;

  Future<void> _toggle() async {
    final want = !widget.person.isFollowing;
    setState(() => _busy = true);
    final r = await FeedService.instance.follow(widget.person.person.userId, want);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) return feedSnack(context, r.error!, error: true);
    widget.onChanged?.call(widget.person.withFollowing(want));
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.person.person;
    return InkWell(
      onTap: () => openFeedProfile(context, a.userId),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(children: [
          FeedAvatar(a, radius: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              VerifiedName(a.name,
                  verified: a.verified,
                  maxLines: 1,
                  sealSize: 13,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Wrap(spacing: 5, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(
                  [a.roleLabel, if (a.teamName != null) a.teamName!].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                ),
                if (a.teamLevel != null) TeamLevelChip(a.teamLevel),
                if (widget.person.followsMe)
                  const Text('· Te sigue', style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
              ]),
            ]),
          ),
          if (widget.showFollow)
            _busy
                ? const Padding(
                    padding: EdgeInsets.all(8),
                    child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : widget.person.isFollowing
                    ? OutlinedButton(
                        onPressed: _toggle,
                        style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                        child: const Text('Siguiendo'),
                      )
                    : FilledButton(
                        onPressed: _toggle,
                        style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary, visualDensity: VisualDensity.compact),
                        child: const Text('Seguir'),
                      ),
        ]),
      ),
    );
  }
}
