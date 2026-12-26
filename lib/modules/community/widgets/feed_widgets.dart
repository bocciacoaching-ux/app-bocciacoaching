import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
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
import 'feed_rich_text.dart';
import 'youtube_embed.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

void feedSnack(BuildContext context, String msg, {bool error = false}) => ScaffoldMessenger.of(context)
    .showSnackBar(SnackBar(content: Text(msg), backgroundColor: error ? AppColors.error : null));

/// Etiqueta del alcance de una publicación.
class AudienceChip extends StatelessWidget {
  final FeedAudience audience;
  final String label;
  const AudienceChip(this.audience, this.label, {super.key});

  static (IconData, Color, Color) style(FeedAudience a) => switch (a) {
        FeedAudience.global => (Symbols.public_rounded, AppColors.teamBlueBg, AppColors.teamBlue),
        FeedAudience.national => (Symbols.flag_rounded, AppColors.chart3Bg, AppColors.chart3Text),
        FeedAudience.regional => (Symbols.place_rounded, AppColors.warningContainer, AppColors.warning),
        FeedAudience.team => (Symbols.groups_rounded, AppColors.chart2Bg, AppColors.chart2Text),
        FeedAudience.followers => (Symbols.person_outline_rounded, AppColors.surfaceVariant, AppColors.textSecondary),
      };

  @override
  Widget build(BuildContext context) {
    final (icon, bg, fg) = style(audience);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 11.5, color: fg),
        const SizedBox(width: AppSpace.s2),
        Flexible(
          child: Text(label.isEmpty ? audience.label : label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: fg)),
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
              decoration: BoxDecoration(color: AppColors.surface, shape: BoxShape.circle),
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
              ? Text('feed.de'.trParams({'a': '${_index + 1}', 'b': '${widget.images.length}'}), style: const TextStyle(fontSize: AppType.body))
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
                semanticLabel: 'feed.imagen'.trParams({'a': '${i + 1}', 'b': '${widget.images.length}'}),
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(Symbols.broken_image_rounded, color: Colors.white54, size: 48),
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
          semanticLabel: 'feed.verImagen'.trParams({'a': '${i + 1}', 'b': '${images.length}'}),
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          loadingBuilder: (_, child, progress) =>
              progress == null ? child : Container(color: AppColors.surfaceVariant),
          errorBuilder: (_, __, ___) => Container(
            color: AppColors.surfaceVariant,
            alignment: Alignment.center,
            child: Icon(Symbols.broken_image_rounded, color: AppColors.iconMuted),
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
      child: ClipRRect(borderRadius: BorderRadius.circular(AppRadius.md), child: body),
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
        margin: EdgeInsets.symmetric(vertical: dense ? AppSpace.s2 : AppSpace.s6),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4, vertical: AppSpace.s2),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(color: AppColors.border),
          boxShadow: AppShadow.md,
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (final r in FeedReaction.values)
                  Tooltip(
                    message: r == current ? 'feed.quitar'.trParams({'a': '${r.label}'}) : r.label,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.xl),
                      onTap: () => onPick(r == current ? null : r),
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: dense ? AppSpace.s4 : AppSpace.s6, vertical: dense ? AppSpace.s2 : AppSpace.s4),
                        decoration: r == current
                            ? BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(AppRadius.xl))
                            : null,
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(r.emoji, style: TextStyle(fontSize: dense ? 19 : 24)),
                          if (!dense)
                            Text(r.label,
                                style: TextStyle(
                                    fontSize: AppType.caption, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
          IconButton(
            tooltip: 'comun.cerrar'.tr,
            visualDensity: VisualDensity.compact,
            iconSize: dense ? 16 : 18,
            onPressed: onClose,
            icon: Icon(Symbols.close_rounded, color: AppColors.iconMuted),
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
                color: AppColors.surface,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.border),
              ),
              child: Text(top[i].emoji, style: TextStyle(fontSize: size * 0.55)),
            ),
          ),
      ]),
    );
  }
}

List<(String, String)> get _postReportReasons => [
      ('offensive', 'fw.rOfensivo'.tr),
      ('offtopic', 'fw.rOfftopic'.tr),
      ('spam', 'fw.rSpam'.tr),
      ('false', 'fw.rFalsa'.tr),
      ('privacy', 'fw.rPrivacidad'.tr),
      ('other', 'fw.rOtro'.tr),
    ];

List<(String, String)> get _commentReportReasons => [
      ('offensive', 'fw.rIrrespetuoso'.tr),
      ('offtopic', 'fw.rOfftopic'.tr),
      ('spam', 'fw.rPublicidad'.tr),
      ('other', 'fw.rOtro'.tr),
    ];

/// Lo que eligió la persona al reportar.
class _ReportChoice {
  final String reason;
  final String? details;
  final bool alsoBlock;
  const _ReportChoice(this.reason, this.details, this.alsoBlock);
}

/// Formulario de reporte: motivo, detalles y, si aplica, bloquear al autor.
class _ReportForm extends StatefulWidget {
  final String title;
  final String intro;
  final List<(String, String)> reasons;

  /// Texto reportado (para confirmar que es ese).
  final String? quote;

  /// Nombre del autor: muestra la casilla "Bloquear también a…".
  final String? blockName;

  const _ReportForm({
    required this.title,
    required this.intro,
    required this.reasons,
    this.quote,
    this.blockName,
  });

  @override
  State<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<_ReportForm> {
  late String _reason = widget.reasons.first.$1;
  final _details = TextEditingController();
  bool _block = false;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  void _send() {
    final details = _details.text.trim();
    Navigator.of(context).pop(_ReportChoice(_reason, details.isEmpty ? null : details, _block));
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s16, AppSpace.s20, AppSpace.s16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.title, style: const TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w800)),
          const SizedBox(height: AppSpace.s4),
          Text(widget.intro, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, height: 1.35)),
          if (widget.quote != null && widget.quote!.trim().isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: AppSpace.s12),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
              decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.md)),
              child: Text(widget.quote!.trim(),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textPrimary)),
            ),
          const SizedBox(height: AppSpace.s4),
          for (final r in widget.reasons)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.s8),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: () => setState(() => _reason = r.$1),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
                  decoration: BoxDecoration(
                    color: _reason == r.$1 ? AppColors.primaryContainer : AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: _reason == r.$1 ? AppColors.primary : AppColors.surfaceVariant,
                      width: _reason == r.$1 ? 2 : 1.5,
                    ),
                  ),
                  child: Row(children: [
                    Expanded(child: Text(r.$2, style: const TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600))),
                    Icon(_reason == r.$1 ? Symbols.radio_button_checked_rounded : Symbols.radio_button_unchecked_rounded,
                        size: 20, color: _reason == r.$1 ? AppColors.primary : AppColors.iconMuted),
                  ]),
                ),
              ),
            ),
          const SizedBox(height: AppSpace.s8),
          TextField(
            controller: _details,
            maxLines: 2,
            maxLength: 500,
            decoration: InputDecoration(
              hintText: 'feed.detallesOpcional'.tr,
              counterText: '',
              isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
            ),
          ),
          if (widget.blockName != null)
            CheckboxListTile(
              value: _block,
              onChanged: (v) => setState(() => _block = v ?? false),
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: AppColors.primary,
              title: Text('feed.bloquearTambien'.trParams({'a': '${widget.blockName}'}), style: const TextStyle(fontSize: AppType.bodySm)),
            ),
          const SizedBox(height: AppSpace.s8),
          Row(children: [
            Expanded(
              child: AppButton.secondary(onPressed: () => Navigator.of(context).pop(), child: Text('comun.cancelar'.tr)),
            ),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: AppButton.primary(onPressed: _send, child: Text('feed.enviarReporte'.tr)),
            ),
          ]),
        ]),
      );
}

/// En el teléfono sube desde abajo; en pantallas anchas es una ventana centrada.
Future<_ReportChoice?> _askReport(BuildContext context, _ReportForm form) {
  if (MediaQuery.sizeOf(context).width < 600) {
    return showAppModal<_ReportChoice>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
      builder: (ctx) => SafeArea(
        child: Padding(padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom), child: form),
      ),
    );
  }
  return showDialog<_ReportChoice>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: form),
    ),
  );
}

Future<void> reportFeedPost(BuildContext context, FeedPost post) async {
  final choice = await _askReport(
    context,
    _ReportForm(
      title: 'feed.reportarPublicacion'.tr,
      intro: 'feed.cuentanosPasaModeradorRevisara'.tr,
      reasons: _postReportReasons,
    ),
  );
  if (choice == null || !context.mounted) return;
  final r = await FeedService.instance.report(post.id, choice.reason, choice.details);
  if (!context.mounted) return;
  feedSnack(context, r.ok ? (r.message ?? 'feed.graciasPorAvisarnos'.tr) : r.error!, error: !r.ok);
}

/// Reporta un comentario. Devuelve true si además se bloqueó a su autor.
Future<bool> reportFeedComment(BuildContext context, FeedComment comment) async {
  final choice = await _askReport(
    context,
    _ReportForm(
      title: 'feed.reportarComentario'.tr,
      intro: 'feed.cuentanosPasaModeradorLo'.tr,
      reasons: _commentReportReasons,
      quote: '${comment.author.name}: ${comment.text}',
      blockName: comment.author.name,
    ),
  );
  if (choice == null || !context.mounted) return false;
  final r = await FeedService.instance.reportComment(comment.id, choice.reason, choice.details);
  if (!context.mounted) return false;
  feedSnack(context, r.ok ? (r.message ?? 'feed.graciasPorAvisarnos'.tr) : r.error!, error: !r.ok);
  if (!r.ok || !choice.alsoBlock) return false;
  final b = await FeedService.instance.block(comment.author.userId, true);
  if (!context.mounted) return b.ok;
  if (!b.ok) feedSnack(context, b.error!, error: true);
  return b.ok;
}

/// Confirma y bloquea a [who]. Devuelve true si quedó bloqueado.
/// Con [reportLabel] ofrece reportar también ([onReport] se llama después de bloquear).
Future<bool> blockFeedUser(
  BuildContext context,
  FeedAuthor who, {
  String? reportLabel,
  Future<void> Function()? onReport,
}) async {
  var alsoReport = false;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: Row(children: [
          FeedAvatar(who, radius: 20),
          const SizedBox(width: AppSpace.s12),
          Expanded(child: Text('feed.bloquear'.trParams({'a': '${who.name}'}), style: const TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w800))),
        ]),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final line in [
                'feed.noVerasSusPublicaciones'.tr,
                'feed.noPodraSeguirteMencionarte'.tr,
                'feed.dejanSeguirseMutuamente'.tr,
                'feed.noLeAvisaPuedes'.tr,
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.s6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(
                      padding: EdgeInsets.only(top: AppSpace.s6, right: AppSpace.s8),
                      child: Icon(Symbols.circle_rounded, fill: 1, size: 5, color: AppColors.iconMuted),
                    ),
                    Expanded(child: Text(line, style: const TextStyle(fontSize: AppType.bodySm, height: 1.4))),
                  ]),
                ),
              if (reportLabel != null && onReport != null)
                CheckboxListTile(
                  value: alsoReport,
                  onChanged: (v) => set(() => alsoReport = v ?? false),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: AppColors.primary,
                  title: Text(reportLabel, style: const TextStyle(fontSize: AppType.bodySm)),
                ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('comun.cancelar'.tr)),
          AppButton.danger(onPressed: () => Navigator.pop(ctx, true), child: Text('feed.bloquear2'.tr)),
        ],
      ),
    ),
  );
  if (ok != true || !context.mounted) return false;
  final r = await FeedService.instance.block(who.userId, true);
  if (!context.mounted) return r.ok;
  feedSnack(context, r.ok ? (r.message ?? 'fw.bloqueado'.tr) : r.error!, error: !r.ok);
  if (r.ok && alsoReport && onReport != null) await onReport();
  return r.ok;
}

/// Tarjeta de una publicación con reacciones, comentarios y menú.
class FeedPostCard extends StatefulWidget {
  final FeedPost post;
  final ValueChanged<FeedPost> onChanged;
  final VoidCallback onDeleted;

  /// Se bloqueó al autor (recibe su id): la lista quita todo lo suyo.
  /// Si no se indica, solo se quita esta publicación.
  final ValueChanged<String>? onBlocked;

  /// En el detalle: sin "ver más" ni ir al detalle al tocar.
  final bool expanded;
  final bool card;
  final VoidCallback? onComment;

  const FeedPostCard({
    super.key,
    required this.post,
    required this.onChanged,
    required this.onDeleted,
    this.onBlocked,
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
  bool _saving = false;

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
    } else if (result == 'blocked') {
      _authorBlocked();
    } else if (result is FeedPost) {
      widget.onChanged(result);
    }
  }

  void _authorBlocked() {
    final onBlocked = widget.onBlocked;
    if (onBlocked != null) {
      onBlocked(p.author.userId);
    } else {
      widget.onDeleted();
    }
  }

  Future<void> _toggleSave() async {
    if (_saving) return;
    final prev = p;
    final want = !prev.saved;
    widget.onChanged(prev.copyWith(saved: want));
    setState(() => _saving = true);
    final r = await FeedService.instance.save(prev.id, want);
    if (!mounted) return;
    setState(() => _saving = false);
    if (!r.ok) {
      widget.onChanged(widget.post.copyWith(saved: prev.saved));
      feedSnack(context, r.error!, error: true);
    } else if (want) {
      feedSnack(context, 'feed.guardadaEncuentrasComunidadGuard'.tr);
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
    final text = 'feed.bocciaCoachingNN'.trParams({'a': '${p.author.name}', 'b': '${p.text}'}).trim();
    try {
      await SharePlus.instance.share(ShareParams(text: text, subject: 'feed.publicacion'.trParams({'a': '${p.author.name}'})));
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) feedSnack(context, 'fw.copiado'.tr);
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
            title: Text('feed.borrarPublicacion'.tr),
            content: Text('feed.borraConSusImagenes'.tr),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('comun.cancelar'.tr)),
              AppButton.danger(onPressed: () => Navigator.pop(ctx, true), child: Text('signatureEditor.borrar'.tr)),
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
      case 'save':
        await _toggleSave();
      case 'share':
        await _share();
      case 'block':
        final post = p;
        final blocked = await blockFeedUser(
          context,
          post.author,
          reportLabel: 'feed.reportarTambienEstaPublicacion'.tr,
          onReport: () async {
            if (mounted) await reportFeedPost(context, post);
          },
        );
        if (blocked && mounted) _authorBlocked();
      case 'copy':
        await Clipboard.setData(ClipboardData(text: p.text));
        if (mounted) feedSnack(context, 'fw.copiado'.tr);
    }
  }

  /// Botones de la barra de acciones: poco relleno para que «Comentar» y
  /// «Compartir» quepan en una línea en móvil.
  ButtonStyle _actionStyle(Color fg) => TextButton.styleFrom(
        foregroundColor: fg,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
        minimumSize: const Size(0, 44),
      );

  @override
  Widget build(BuildContext context) {
    // Los enlaces de YouTube se muestran como video (se reproduce aquí mismo).
    final videos = youTubeIdsIn(p.text).take(3).toList();
    final shown = videos.isEmpty ? p.text : withoutYouTubeLinks(p.text);
    final long = shown.length > 320 && !_showAll && !widget.expanded;
    final top = p.topReactions;
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s6, AppSpace.s4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Encabezado
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(
            button: true,
            label: 'feed.verPerfil'.trParams({'a': '${p.author.name}'}),
            excludeSemantics: true,
            child: InkWell(
              onTap: () => openFeedProfile(context, p.author.userId),
              borderRadius: BorderRadius.circular(AppRadius.xl),
              child: FeedAvatar(p.author),
            ),
          ),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: InkWell(
              onTap: () => openFeedProfile(context, p.author.userId),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                VerifiedName(p.author.name,
                    verified: p.author.verified,
                    maxLines: 1,
                    sealSize: 14,
                    style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                const SizedBox(height: AppSpace.s2),
                Wrap(spacing: AppSpace.s4, runSpacing: AppSpace.s2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text('${p.author.subtitle} · ${feedTimeAgo(p.createdAt)}${p.updatedAt != null ? ' · editada' : ''}',
                      style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                  AudienceChip(p.audience, p.audienceLabel),
                ]),
              ]),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'mi.opciones'.tr,
            icon: Icon(Symbols.more_horiz_rounded, color: AppColors.iconMuted),
            onSelected: _menu,
            itemBuilder: (_) => [
              if (p.mine) ...[
                PopupMenuItem(value: 'edit', child: _MenuRow(Symbols.edit_rounded, 'comp.editar'.tr)),
                PopupMenuItem(
                  value: 'delete',
                  child: _MenuRow(Symbols.delete_outline_rounded, 'signatureEditor.borrar'.tr, color: AppColors.error),
                ),
              ],
              if (!p.hidden)
                PopupMenuItem(
                  value: 'save',
                  child: _MenuRow(
                    p.saved ? Symbols.bookmark_rounded : Symbols.bookmark_rounded,
                    p.saved ? 'feed.quitarGuardados'.tr : 'feed.guardarPublicacion'.tr,
                  ),
                ),
              if (p.text.isNotEmpty)
                PopupMenuItem(value: 'copy', child: _MenuRow(Symbols.content_copy_rounded, 'fw.copiarTexto'.tr)),
              PopupMenuItem(value: 'share', child: _MenuRow(Symbols.ios_share_rounded, 'hx.compartir'.tr)),
              if (!p.mine) ...[
                const PopupMenuDivider(),
                PopupMenuItem(value: 'report', child: _MenuRow(Symbols.flag_rounded, 'feed.reportarPublicacion'.tr)),
                PopupMenuItem(
                  value: 'block',
                  child: _MenuRow(Symbols.block_rounded, 'fw.bloquearA'.trParams({'a': p.author.name}), color: AppColors.error),
                ),
              ],
            ],
          ),
        ]),
        if (p.hidden)
          Container(
            margin: const EdgeInsets.only(top: AppSpace.s8, right: AppSpace.s8),
            padding: const EdgeInsets.all(AppSpace.s8),
            decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Text(
              'fw.oculta'.tr + (p.hiddenReason != null ? ' ${'mp.motivo'.trParams({'a': p.hiddenReason!})}' : ''),
              style: const TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700),
            ),
          ),
        if (shown.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(0, AppSpace.s8, AppSpace.s8, 0),
            child: GestureDetector(
              onTap: widget.expanded ? null : _openDetail,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // Las menciones (@) abren el perfil y las etiquetas (#), sus publicaciones.
                FeedRichText(
                  long ? '${shown.substring(0, 300).trimRight()}…' : shown,
                  mentions: p.mentions,
                  selectable: widget.expanded,
                  style: TextStyle(fontSize: AppType.body, height: 1.45, color: AppColors.textPrimary),
                ),
                if (long)
                  TextButton(
                    onPressed: () => setState(() => _showAll = true),
                    style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 30)),
                    child: Text('feed.verMas'.tr),
                  ),
              ]),
            ),
          ),
        for (final id in videos)
          Padding(
            padding: const EdgeInsets.fromLTRB(0, AppSpace.s8, AppSpace.s8, 0),
            child: YouTubeEmbed(id, key: ValueKey('yt-${p.id}-$id')),
          ),
        if (p.images.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(0, AppSpace.s8, AppSpace.s8, 0),
            child: FeedGallery(p.images, maxHeight: widget.expanded ? 640 : 460),
          ),
        // Contadores
        if (p.reactionCount > 0 || p.commentCount > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(0, AppSpace.s2, AppSpace.s2, 0),
            child: Row(children: [
              if (top.isNotEmpty) ReactionStack(top),
              if (p.reactionCount > 0)
                Padding(
                  padding: const EdgeInsets.only(left: AppSpace.s4),
                  child: Text(
                    p.myReaction != null && p.reactionCount > 1
                        ? 'feed.tuMas'.trParams({'a': '${p.reactionCount - 1}'})
                        : '${p.reactionCount}',
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                  ),
                ),
              const Spacer(),
              if (p.commentCount > 0)
                InkWell(
                  onTap: widget.onComment ?? _openDetail,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8),
                      child: Center(
                        widthFactor: 1,
                        child: Text('${p.commentCount} ${p.commentCount == 1 ? 'comentario' : 'comentarios'}',
                            style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        const Padding(padding: EdgeInsets.only(top: AppSpace.s8, right: AppSpace.s8), child: Divider(height: 1)),
        // Acciones (o la fila de reacciones)
        if (_picking)
          Padding(
            padding: const EdgeInsets.only(right: AppSpace.s8),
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
          LayoutBuilder(builder: (context, box) {
            // En pantallas angostas «Compartir» queda solo con el ícono para
            // que «Reaccionar» y «Comentar» no se partan en dos líneas.
            final compact = box.maxWidth < 360;
            return Row(children: [
            Expanded(
              child: TextButton.icon(
                onPressed: p.hidden ? null : () => setState(() => _picking = true),
                onLongPress: p.hidden ? null : _quickToggle,
                style: _actionStyle(p.myReaction != null ? AppColors.error : AppColors.textSecondary),
                icon: p.myReaction != null
                    ? Text(p.myReaction!.emoji, style: const TextStyle(fontSize: AppType.bodyLg))
                    : const Icon(Symbols.favorite_rounded, size: 18),
                label: Text(p.myReaction?.label ?? 'feed.reaccionar'.tr,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodySm)),
              ),
            ),
            Expanded(
              child: TextButton.icon(
                onPressed: p.hidden ? null : (widget.onComment ?? _openDetail),
                style: _actionStyle(AppColors.textSecondary),
                icon: const Icon(Symbols.chat_bubble_outline_rounded, size: 17),
                label: Text('macroCollab.comentar2'.tr, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodySm)),
              ),
            ),
            if (compact)
              IconButton(
                tooltip: 'hx.compartir'.tr,
                onPressed: _share,
                icon: Icon(Symbols.ios_share_rounded, size: 19, color: AppColors.textSecondary),
              )
            else
              Expanded(
                child: TextButton.icon(
                  onPressed: _share,
                  style: _actionStyle(AppColors.textSecondary),
                  icon: const Icon(Symbols.ios_share_rounded, size: 17),
                  label: Text('hx.compartir'.tr, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodySm)),
                ),
              ),
            if (!p.hidden)
              IconButton(
                tooltip: p.saved ? 'feed.quitarGuardados'.tr : 'comun.guardar'.tr,
                onPressed: _toggleSave,
                icon: Icon(
                  p.saved ? Symbols.bookmark_rounded : Symbols.bookmark_rounded, fill: p.saved ? 1 : 0,
                  size: 21,
                  color: p.saved ? AppColors.primary : AppColors.textSecondary,
                ),
              ),
          ]);
          }),
      ]),
    );
    if (!widget.card) return Container(color: AppColors.surface, child: content);
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: content,
    );
  }
}

/// Opción de menú con ícono.
class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;
  const _MenuRow(this.icon, this.label, {this.color});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 19, color: color ?? AppColors.textPrimary),
        const SizedBox(width: AppSpace.s12),
        Flexible(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color)),
        ),
      ]);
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
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s8, horizontal: AppSpace.s4),
        child: Row(children: [
          FeedAvatar(a, radius: 19),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              VerifiedName(a.name,
                  verified: a.verified,
                  maxLines: 1,
                  sealSize: 13,
                  style: const TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w800)),
              const SizedBox(height: AppSpace.s2),
              Wrap(spacing: AppSpace.s4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(
                  [a.roleLabel, if (a.teamName != null) a.teamName!].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
                ),
                if (a.teamLevel != null) TeamLevelChip(a.teamLevel),
                if (widget.person.followsMe)
                  Text('feed.teSigue'.tr, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
              ]),
            ]),
          ),
          if (widget.showFollow)
            _busy
                ? const Padding(
                    padding: EdgeInsets.all(AppSpace.s8),
                    child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : widget.person.isFollowing
                    ? AppButton.secondary(onPressed: _toggle, size: AppButtonSize.sm, child: Text('publicProfile.siguiendo'.tr))
                    : AppButton.primary(onPressed: _toggle, size: AppButtonSize.sm, child: Text('publicProfile.seguir'.tr)),
        ]),
      ),
    );
  }
}
