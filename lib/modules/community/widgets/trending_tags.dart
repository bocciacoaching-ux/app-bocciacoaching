import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/feed.dart';
import '../views/tag_screen.dart';
import 'feed_rich_text.dart' show feedLinkColor;
import '../../../core/theme/app_dimens.dart';

/// Fila de una etiqueta con sus conteos.
class FeedTagTile extends StatelessWidget {
  final FeedTag tag;
  final bool dense;
  final VoidCallback? onTap;
  const FeedTagTile(this.tag, {super.key, this.dense = false, this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap ?? () => openFeedTag(context, tag.tag),
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: dense ? AppSpace.s6 : AppSpace.s8, horizontal: AppSpace.s4),
          child: Row(children: [
            if (!dense) ...[
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.teamBlueBg, borderRadius: BorderRadius.circular(AppRadius.md)),
                child: Text('#', style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w900, color: feedLinkColor)),
              ),
              const SizedBox(width: AppSpace.s12),
            ],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('#${tag.tag}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppType.bodySm,
                      fontWeight: FontWeight.w800,
                      color: dense ? feedLinkColor : AppColors.textPrimary,
                    )),
                Text(dense ? '${tag.posts} ${tag.posts == 1 ? 'publicación' : 'publicaciones'}' : tag.summary,
                    style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
              ]),
            ),
            if (dense && tag.week > 0)
              Text('+${tag.week}',
                  style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: AppColors.planRecovery))
            else if (!dense)
              Icon(Symbols.chevron_right_rounded, color: AppColors.iconMuted),
          ]),
        ),
      );
}

/// Tarjeta "Etiquetas de la semana". No ocupa espacio si no hay ninguna.
class TrendingTagsCard extends StatelessWidget {
  final List<FeedTag> tags;
  final bool dense;
  const TrendingTagsCard(this.tags, {super.key, this.dense = true});

  @override
  Widget build(BuildContext context) {
    if (tags.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.s12),
      padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s12, AppSpace.s8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: EdgeInsets.only(bottom: AppSpace.s2),
          child: Text('trendingTags.etiquetasSemana'.tr, style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w800)),
        ),
        for (final t in tags.take(dense ? 6 : 8)) FeedTagTile(t, dense: dense),
      ]),
    );
  }
}
