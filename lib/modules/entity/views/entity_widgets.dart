import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

import '../../../core/services/organization_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../core/i18n/i18n_dates.dart';
import '../../../shared/widgets/app_button.dart';

String entityDate(DateTime d) => fechaCorta(d);

/// Rol del miembro en el idioma de la app.
String orgRoleTr(String role) => switch (role) {
      'coach' => 'ent.rolCoachM'.tr,
      'admin' => 'ent.rolAdminM'.tr,
      'biomed' => 'bio.equipoBiomedico'.tr,
      _ => 'ent.rolAtletaM'.tr,
    };

/// Tipo de entidad en el idioma de la app.
String orgKindTr(String kind) => switch (kind) {
      'federacion' => 'ent.kind.federacion'.tr,
      'liga' => 'ent.kind.liga'.tr,
      'club' => 'ent.kind.club'.tr,
      _ => 'ent.entidad'.tr,
    };

/// Página con scroll, ancho de lectura y márgenes de las secciones de la entidad.
class EntityPage extends StatelessWidget {
  final List<Widget> children;
  final double maxWidth;
  const EntityPage({super.key, required this.children, this.maxWidth = 980});

  @override
  Widget build(BuildContext context) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s32),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
            ),
          ),
        ],
      );
}

class EntitySectionTitle extends StatelessWidget {
  final String text;
  const EntitySectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.s16, bottom: AppSpace.s8),
        child: Text(
          text.toUpperCase(),
          style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, letterSpacing: 1.1, color: AppColors.primaryStrong),
        ),
      );
}

class EntityCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const EntityCard({super.key, required this.child, this.padding = const EdgeInsets.all(AppSpace.s12)});

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.border),
        ),
        child: child,
      );
}

enum EntityTone { info, success, warning, danger }

(Color, Color) _toneColors(EntityTone t) => switch (t) {
      EntityTone.success => (AppColors.successContainer, AppColors.success),
      EntityTone.warning => (AppColors.warningContainer, AppColors.warning),
      EntityTone.danger => (AppColors.errorContainer, AppColors.error),
      EntityTone.info => (AppColors.primaryContainer, AppColors.primaryStrong),
    };

class EntityTag extends StatelessWidget {
  final String text;
  final EntityTone tone;
  const EntityTag({super.key, required this.text, this.tone = EntityTone.info});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = _toneColors(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.full)),
      child: Text(text, style: TextStyle(color: fg, fontSize: AppType.caption, fontWeight: FontWeight.w700)),
    );
  }
}

class EntityNotice extends StatelessWidget {
  final String text;
  final EntityTone tone;
  final Widget? action;
  const EntityNotice({super.key, required this.text, this.tone = EntityTone.info, this.action});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = _toneColors(tone);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s8, AppSpace.s8),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Row(children: [
          Icon(tone == EntityTone.warning ? Symbols.info_rounded : Symbols.lightbulb_outline_rounded, color: fg, size: 18),
          const SizedBox(width: AppSpace.s8),
          Expanded(child: Text(text, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary, height: 1.35))),
          if (action != null) action!,
        ]),
      ),
    );
  }
}

class EntityAvatar extends StatelessWidget {
  final String text;
  final double size;

  /// Imagen opcional (data URL), p. ej. el logo de la entidad.
  final String? image;
  const EntityAvatar({super.key, required this.text, this.size = 36, this.image});

  @override
  Widget build(BuildContext context) {
    final data = image;
    if (data != null && data.isNotEmpty) {
      try {
        final comma = data.indexOf(',');
        final bytes = base64Decode(comma >= 0 ? data.substring(comma + 1) : data);
        return ClipRRect(
          borderRadius: BorderRadius.circular(size * 0.28),
          child: Image.memory(bytes, width: size, height: size, fit: BoxFit.cover),
        );
      } catch (_) {}
    }
    final initials = text
        .split(RegExp(r'[\s@.]+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: [AppColors.headerGradientBottom, AppColors.headerGradientTop]),
      ),
      child: Text(initials.isEmpty ? '?' : initials,
          style: TextStyle(color: AppColors.white, fontWeight: FontWeight.w800, fontSize: size * 0.34)),
    );
  }
}

class EntityListTile extends StatelessWidget {
  final Widget leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  const EntityListTile({super.key, required this.leading, required this.title, this.subtitle, this.trailing, this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s8, horizontal: AppSpace.s4),
          child: Row(children: [
            leading,
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodySm)),
                if (subtitle != null)
                  Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.label)),
              ]),
            ),
            if (trailing != null) ...[const SizedBox(width: AppSpace.s8), trailing!],
          ]),
        ),
      );
}

class QuotaCard extends StatelessWidget {
  final String label;
  final int used;
  final int total;
  const QuotaCard({super.key, required this.label, required this.used, required this.total});

  @override
  Widget build(BuildContext context) {
    final ratio = total <= 0 ? (used > 0 ? 1.0 : 0.0) : (used / total).clamp(0.0, 1.0);
    final full = used >= total;
    return EntityCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.label)),
        const SizedBox(height: AppSpace.s2),
        Text('$used / $total', style: const TextStyle(fontSize: AppType.headline, fontWeight: FontWeight.w800)),
        const SizedBox(height: AppSpace.s6),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.xs),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 6,
            backgroundColor: AppColors.surfaceVariant,
            valueColor: AlwaysStoppedAnimation(full ? AppColors.warning : AppColors.primary),
          ),
        ),
      ]),
    );
  }
}

/// Indicadores del periodo con su variación frente al periodo anterior.
class KpiGrid extends StatelessWidget {
  final OrgKpis kpis;
  const KpiGrid({super.key, required this.kpis});

  @override
  Widget build(BuildContext context) {
    final k = kpis;
    final avg = k.averageEffectiveness;
    final prevAvg = k.averageEffectivenessPrevious;
    final items = [
      _Kpi('menu.evaluaciones'.tr, '${k.evaluations}', _delta(k.evaluations - k.evaluationsPrevious, '')),
      _Kpi('rp.sesionesHechas'.tr, '${k.sessionsDone} / ${k.sessionsPlanned}', _delta(k.sessionsDone - k.sessionsDonePrevious, '')),
      _Kpi('ent.efectividadProm'.tr, avg == null ? '—' : '${avg.round()}%',
          avg == null || prevAvg == null ? null : _delta((avg - prevAvg).round(), ' pts')),
      _Kpi('ent.atletasSinActividad'.tr, '${k.inactiveAthletes}', null,
          warn: k.inactiveAthletes > 0 ? 'revisar' : null),
    ];
    return LayoutBuilder(builder: (context, c) {
      final columns = c.maxWidth >= 640 ? 4 : 2;
      const gap = AppSpace.s8;
      final w = (c.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(spacing: gap, runSpacing: gap, children: [
        for (final i in items) SizedBox(width: w, child: _kpiCard(i)),
      ]);
    });
  }

  static (int, String)? _delta(int value, String unit) => value == 0 ? null : (value, unit);

  Widget _kpiCard(_Kpi i) => EntityCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(i.label, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.label)),
          const SizedBox(height: AppSpace.s2),
          Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Text(i.value, style: const TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w800)),
            const SizedBox(width: AppSpace.s6),
            if (i.delta != null)
              Text('${i.delta!.$1 > 0 ? '▲' : '▼'} ${i.delta!.$1.abs()}${i.delta!.$2}',
                  style: TextStyle(
                      fontSize: AppType.caption,
                      fontWeight: FontWeight.w700,
                      color: i.delta!.$1 > 0 ? AppColors.success : AppColors.error)),
            if (i.warn != null)
              Text(i.warn!, style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: AppColors.error)),
          ]),
        ]),
      );
}

class _Kpi {
  final String label;
  final String value;
  final (int, String)? delta;
  final String? warn;
  const _Kpi(this.label, this.value, this.delta, {this.warn});
}

class EntityEmpty extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;
  final bool compact;
  const EntityEmpty({super.key, required this.icon, required this.title, required this.text, this.compact = false});

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.all(compact ? AppSpace.s12 : AppSpace.s32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: compact ? 32 : 48, color: AppColors.iconMuted),
          const SizedBox(height: AppSpace.s8),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
          const SizedBox(height: AppSpace.s4),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm)),
        ]),
      );
}

class EntityError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const EntityError({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(AppSpace.s24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(message, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: AppSpace.s8),
          AppButton.secondary(onPressed: onRetry, child: Text('ent.reintentar'.tr)),
        ]),
      );
}

/// Muestra un mensaje breve.
void entitySnack(BuildContext context, String msg, {bool error = false}) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: error ? AppColors.error : null));
