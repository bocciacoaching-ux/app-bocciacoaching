import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

import '../../../core/services/ranking_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';

/// "Sube 3", "Baja 1", "Igual" o "Nuevo". Siempre con texto, no solo color.
class RankingMovement extends StatelessWidget {
  final int? movement;
  final bool isNew;
  const RankingMovement({super.key, this.movement, this.isNew = false});

  @override
  Widget build(BuildContext context) {
    final m = movement;
    if (m == null && !isNew) return const SizedBox.shrink();
    final (text, color) = isNew
        ? ('rk.nuevo'.tr, AppColors.trendUp)
        : m! > 0
            ? ('rk.sube'.trParams({'n': '$m'}), AppColors.trendUp)
            : m < 0
                ? ('rk.baja'.trParams({'n': '${-m}'}), AppColors.trendDown)
                : ('rk.igual'.tr, AppColors.textSecondary);
    return Text(text, style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w500, color: color));
  }
}

/// Mi puesto en una lista, sobre el azul de la marca.
class RankingSpotTile extends StatelessWidget {
  final String label;
  final RankingSpot? spot;
  const RankingSpotTile({super.key, required this.label, required this.spot});

  @override
  Widget build(BuildContext context) {
    final s = spot;
    final m = s?.movement;
    final change = s == null
        ? 'rk.noApareces'.tr
        : s.isNew
            ? 'rk.entraste'.tr
            : m == null
                ? null
                : m == 0
                    ? 'rk.mismoPuesto'.tr
                    : (m > 0 ? (m == 1 ? 'rk.subiste1' : 'rk.subisteN') : (m == -1 ? 'rk.bajaste1' : 'rk.bajasteN'))
                        .trParams({'n': '${m.abs()}'});
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
      decoration: BoxDecoration(color: AppColors.headerGradientTop, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: AppType.bodySm, color: AppColors.onColorMuted)),
        Text.rich(
          TextSpan(children: [
            TextSpan(
                text: s == null ? '—' : '${s.position}',
                style: const TextStyle(fontSize: AppType.display, fontWeight: FontWeight.w700, color: AppColors.onColor)),
            if (s != null)
              TextSpan(
                  text: ' ${'rk.deTotal'.trParams({'n': '${s.total}'})}',
                  style: const TextStyle(fontSize: AppType.body, color: AppColors.onColorMuted)),
          ]),
        ),
        if (change != null)
          Text(change,
              style: const TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w500, color: AppColors.onColor)),
      ]),
    );
  }
}

/// Fila del ranking: puesto, nombre, lugar, puntos y cambio.
class RankingRowTile extends StatelessWidget {
  final int position;
  final String name;
  final String? subtitle;
  final String? points;
  final int? movement;
  final bool isNew;

  /// Etiqueta de la fila resaltada ("Tú", "Tu atleta", "Tu país").
  final String? tag;
  final VoidCallback? onTap;
  final bool last;

  const RankingRowTile({
    super.key,
    required this.position,
    required this.name,
    this.subtitle,
    this.points,
    this.movement,
    this.isNew = false,
    this.tag,
    this.onTap,
    this.last = false,
  });

  @override
  Widget build(BuildContext context) {
    final medal = switch (position) {
      1 => AppColors.medalGold,
      2 => AppColors.medalSilver,
      3 => AppColors.medalBronze,
      _ => null,
    };
    final row = Container(
      constraints: const BoxConstraints(minHeight: 58),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s8),
      decoration: BoxDecoration(
        color: tag == null ? null : AppColors.primaryContainer,
        border: last ? null : Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 36, maxWidth: 64),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text('$position',
              style: TextStyle(
                fontSize: AppType.titleSm,
                fontWeight: FontWeight.w700,
                color: medal == null ? AppColors.textPrimary : AppColors.onTint(medal, 0.2),
                fontFeatures: const [FontFeature.tabularFigures()],
              )),
          ),
        ),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s2, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(name,
                  style: TextStyle(
                      fontSize: AppType.body,
                      fontWeight: tag == null ? FontWeight.w500 : FontWeight.w700,
                      color: AppColors.textStrong)),
              if (tag != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: 1),
                  decoration: BoxDecoration(color: AppColors.primaryFill, borderRadius: BorderRadius.circular(AppRadius.full)),
                  child: Text(tag!,
                      style: const TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w600, color: AppColors.onColor)),
                ),
            ]),
            if ((subtitle ?? '').isNotEmpty)
              Text(subtitle!, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ]),
        ),
        const SizedBox(width: AppSpace.s8),
        // Con letra muy grande, las cifras se ajustan para no quitarle el espacio al nombre.
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 110),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
          if (points != null)
            Text(points!,
                style: TextStyle(
                  fontSize: AppType.body,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                )),
          RankingMovement(movement: movement, isNew: isNew),
            ]),
          ),
        ),
      ]),
    );
    return onTap == null ? row : InkWell(onTap: onTap, child: row);
  }
}

/// Tarjeta que contiene las filas.
class RankingCard extends StatelessWidget {
  final List<Widget> children;
  const RankingCard({super.key, required this.children});

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: AppColors.border),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );
}

/// "21–40 de 78" con los botones para cambiar de página.
class RankingPager extends StatelessWidget {
  final int from;
  final int to;
  final int total;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  const RankingPager({super.key, required this.from, required this.to, required this.total, this.onPrevious, this.onNext});

  @override
  Widget build(BuildContext context) {
    Widget button(IconData icon, String tooltip, VoidCallback? onPressed) => IconButton.outlined(
          onPressed: onPressed,
          tooltip: tooltip,
          icon: Icon(icon),
          style: IconButton.styleFrom(
            minimumSize: const Size(48, 48),
            backgroundColor: AppColors.surface,
            foregroundColor: AppColors.textPrimary,
            side: BorderSide(color: AppColors.border),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
          ),
        );
    return Row(children: [
      button(Symbols.chevron_left_rounded, 'ag.anterior'.tr, onPrevious),
      Expanded(
        child: Text('$from–$to ${'rk.deTotal'.trParams({'n': '$total'})}',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w500, color: AppColors.textPrimary)),
      ),
      button(Symbols.chevron_right_rounded, 'ag.siguiente'.tr, onNext),
    ]);
  }
}
