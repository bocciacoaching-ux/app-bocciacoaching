import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/community_about.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

/// Colores de cada visibilidad (fondo, texto).
(Color, Color) visibilityColors(ProfileVisibility v) => switch (v) {
      ProfileVisibility.public => (AppColors.successContainer, AppColors.success),
      ProfileVisibility.followers => (AppColors.primaryContainer, AppColors.onPrimaryContainer),
      ProfileVisibility.team => (AppColors.chart3Bg, AppColors.chart3Text),
      ProfileVisibility.private => (AppColors.errorContainer, AppColors.error),
    };

/// Etiqueta con la visibilidad (solo la ve el dueño).
class VisibilityPill extends StatelessWidget {
  final ProfileVisibility visibility;
  const VisibilityPill(this.visibility, {super.key});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = visibilityColors(visibility);
    return Semantics(
      label: 'communityAbout.visiblePara'.trParams({'a': '${visibility.label}'}),
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Text(visibility.label, style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w600, color: fg)),
      ),
    );
  }
}

Color achievementBackground(AchievementCategory c) => switch (c) {
      AchievementCategory.gold => AppColors.tint(AppColors.medalGold),
      AchievementCategory.silver => AppColors.tint(AppColors.medalSilver),
      AchievementCategory.bronze => AppColors.tint(AppColors.medalBronze),
      AchievementCategory.title => AppColors.warningContainer,
      AchievementCategory.certification => AppColors.primaryContainer,
      AchievementCategory.award => AppColors.chart3Bg,
    };

/// Pestaña "Perfil": sobre mí, logros y experiencia.
class CommunityAboutView extends StatelessWidget {
  final CommunityAbout about;

  /// Solo para el dueño: abre la edición.
  final VoidCallback? onEdit;

  /// Solo para el dueño: muestra u oculta en su perfil un logro de sus deportistas.
  final Future<void> Function(CommunityAthleteAchievement item, bool show)? onToggleAthlete;

  /// Abre el perfil de un deportista.
  final void Function(String athleteId)? onAthlete;

  const CommunityAboutView({required this.about, this.onEdit, this.onToggleAthlete, this.onAthlete, super.key});

  @override
  Widget build(BuildContext context) {
    final thisYear = DateTime.now().year;
    final intro = about.intro;
    final showIntro = intro != null && !intro.isEmpty;

    if (!about.hasContent && (about.athletes?.items.isEmpty ?? true)) {
      return ListView(padding: const EdgeInsets.all(AppSpace.s24), children: [
        const SizedBox(height: AppSpace.s24),
        Icon(Symbols.badge_rounded, size: 44, color: AppColors.iconMuted),
        const SizedBox(height: AppSpace.s12),
        Text(
          about.isMe
              ? 'communityAbout.cuentaleComunidadQuienEres'.tr
              : 'communityAbout.estaPersonaAunNo'.tr,
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, height: 1.4),
        ),
        if (onEdit != null) ...[
          const SizedBox(height: AppSpace.s16),
          Center(
            child: AppButton.primary(onPressed: onEdit, icon: const Icon(Symbols.edit_rounded, size: 18), child: Text('onboardingIntro.completarMiPerfil'.tr)),
          ),
        ],
      ]);
    }

    final bio = showIntro ? _BioCard(intro: intro, isMe: about.isMe) : null;
    final achievements = about.achievements.isEmpty
        ? null
        : _Card(
            title: 'athleteProfile.logros'.tr,
            icon: Symbols.emoji_events_rounded,
            trailing: 'communityAbout.masRecientesPrimero'.trParams({'a': '${about.achievements.length}'}),
            child: LayoutBuilder(builder: (context, c) {
              final cols = c.maxWidth >= 520 ? 2 : 1;
              final w = (c.maxWidth - 10 * (cols - 1)) / cols;
              return Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
                for (final a in about.achievements) SizedBox(width: w, child: _AchievementTile(a, thisYear, about.isMe)),
              ]);
            }),
          );
    final experience = about.experience.isEmpty
        ? null
        : _Card(
            title: 'communityProfileEdit.experiencia'.tr,
            icon: Symbols.work_outline_rounded,
            child: Column(children: [
              for (final (i, e) in about.experience.indexed)
                _ExperienceTile(e, thisYear, isMe: about.isMe, last: i == about.experience.length - 1),
            ]),
          );

    final athletes = about.athletes == null || about.athletes!.items.isEmpty
        ? null
        : _AthletesCard(
            data: about.athletes!,
            isMe: about.isMe,
            onToggle: onToggleAthlete,
            onAthlete: onAthlete,
          );

    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 900;
      final right = [achievements, experience].whereType<Widget>().toList();
      Widget column(List<Widget> items) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, w) in items.indexed) ...[if (i > 0) const SizedBox(height: AppSpace.s12), w],
          ]);
      return ListView(padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, 96), children: [
        if (athletes != null) ...[athletes, const SizedBox(height: AppSpace.s12)],
        if (wide && bio != null && right.isNotEmpty)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 10, child: bio),
            const SizedBox(width: AppSpace.s12),
            Expanded(flex: 13, child: column(right)),
          ])
        else if (bio != null || right.isNotEmpty)
          column([if (bio != null) bio, ...right]),
        if (onEdit != null) ...[
          const SizedBox(height: AppSpace.s12),
          Center(
            child: AppButton.secondary(onPressed: onEdit, icon: const Icon(Symbols.edit_rounded, size: 18), child: Text('perfil.editar'.tr)),
          ),
        ],
      ]);
    });
  }
}

class _Card extends StatelessWidget {
  final String title;
  final IconData? icon;
  final String? trailing;
  final Widget? badge;
  final Widget child;
  const _Card({required this.title, this.icon, this.trailing, this.badge, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            if (icon != null) ...[Icon(icon, size: 18, color: AppColors.primary), const SizedBox(width: AppSpace.s8)],
            Expanded(
              child: Text(title,
                  style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            ),
            if (trailing != null)
              Text(trailing!, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            if (badge != null) badge!,
          ]),
          const SizedBox(height: AppSpace.s8),
          child,
        ]),
      );
}

class _BioCard extends StatelessWidget {
  final CommunityIntro intro;
  final bool isMe;
  const _BioCard({required this.intro, required this.isMe});

  @override
  Widget build(BuildContext context) {
    final facts = intro.facts;
    return _Card(
      title: 'communityProfileEdit.sobreMi'.tr,
      icon: Symbols.person_outline_rounded,
      badge: isMe && intro.visibility != null ? VisibilityPill(intro.visibility!) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (intro.bio != null)
          SelectableText(intro.bio!, style: TextStyle(fontSize: AppType.body, height: 1.5, color: AppColors.textPrimary)),
        if (facts.isNotEmpty) ...[
          if (intro.bio != null) const SizedBox(height: AppSpace.s8),
          Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
            for (final (emoji, text) in facts)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s6),
                decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.md)),
                child: Text('$emoji  $text', style: TextStyle(fontSize: AppType.label, color: AppColors.textPrimary)),
              ),
          ]),
        ],
      ]),
    );
  }
}

class _AchievementTile extends StatelessWidget {
  final CommunityItem a;
  final int thisYear;
  final bool isMe;
  const _AchievementTile(this.a, this.thisYear, this.isMe);

  @override
  Widget build(BuildContext context) {
    final sub = a.subtitle(thisYear);
    return Container(
      padding: const EdgeInsets.all(AppSpace.s8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.background),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(
          label: a.category.label,
          excludeSemantics: true,
          child: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: achievementBackground(a.category), shape: BoxShape.circle),
            child: Text(a.category.emoji, style: const TextStyle(fontSize: AppType.titleSm)),
          ),
        ),
        const SizedBox(width: AppSpace.s12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a.title, style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            if (sub.isNotEmpty)
              Text(sub, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            if (a.description != null)
              Text(a.description!, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            if (isMe && a.visibility != null) ...[const SizedBox(height: AppSpace.s6), VisibilityPill(a.visibility!)],
          ]),
        ),
      ]),
    );
  }
}

class _ExperienceTile extends StatelessWidget {
  final CommunityItem e;
  final int thisYear;
  final bool isMe;
  final bool last;
  const _ExperienceTile(this.e, this.thisYear, {required this.isMe, required this.last});

  @override
  Widget build(BuildContext context) {
    final current = e.endYear == null && e.startYear != null;
    final sub = e.subtitle(thisYear);
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 22,
          child: Column(children: [
            const SizedBox(height: AppSpace.s4),
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: current ? AppColors.primary : AppColors.surface,
                border: Border.all(color: AppColors.primary, width: 2),
              ),
            ),
            if (!last) Expanded(child: Container(width: 2, color: AppColors.surfaceVariant)),
          ]),
        ),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: last ? 0 : AppSpace.s12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.title, style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              if (sub.isNotEmpty) Text(sub, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              if (e.description != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.s4),
                  child: Text(e.description!, style: TextStyle(fontSize: AppType.bodySm, height: 1.4, color: AppColors.textPrimary)),
                ),
              if (isMe && e.visibility != null) ...[const SizedBox(height: AppSpace.s6), VisibilityPill(e.visibility!)],
            ]),
          ),
        ),
      ]),
    );
  }
}


/// "Logros de mis deportistas": medallero y lista de logros en los que lo marcaron.
class _AthletesCard extends StatefulWidget {
  final CommunityAthleteAchievements data;
  final bool isMe;
  final Future<void> Function(CommunityAthleteAchievement item, bool show)? onToggle;
  final void Function(String athleteId)? onAthlete;
  const _AthletesCard({required this.data, required this.isMe, this.onToggle, this.onAthlete});

  @override
  State<_AthletesCard> createState() => _AthletesCardState();
}

class _AthletesCardState extends State<_AthletesCard> {
  static const _preview = 5;
  bool _all = false;
  final Set<String> _busy = {};

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final items = _all ? d.items : d.items.take(_preview).toList();

    Widget tally(String emoji, int n, String label) => Expanded(
          child: Semantics(
            label: '$n $label',
            excludeSemantics: true,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
              decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.md)),
              child: Column(children: [
                Text(emoji.isEmpty ? '$n' : '$emoji $n',
                    style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                Text(label, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              ]),
            ),
          ),
        );

    return _Card(
      title: 'communityProfileEdit.logrosMisDeportistas'.tr,
      icon: Symbols.military_tech_rounded,
      badge: widget.isMe && d.visibility != null ? VisibilityPill(d.visibility!) : null,
      trailing: widget.isMe ? null : 'communityAbout.registradosPorSusDeportistas'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
          widget.isMe
              ? 'communityAbout.logrosTusDeportistasTe'.tr
              : 'communityAbout.medallasTorneosSusDeportistas'.tr,
          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpace.s8),
        Row(children: [
          tally('🥇', d.gold, 'ih.oro'.tr),
          const SizedBox(width: AppSpace.s8),
          tally('🥈', d.silver, 'ih.plata'.tr),
          const SizedBox(width: AppSpace.s8),
          tally('🥉', d.bronze, 'ih.bronce'.tr),
          const SizedBox(width: AppSpace.s8),
          tally('', d.tournaments, 'ca.torneos'.tr),
        ]),
        const SizedBox(height: AppSpace.s8),
        for (final (i, a) in items.indexed) ...[
          if (i > 0) Divider(height: 1, color: AppColors.background),
          _row(a),
        ],
        if (d.items.length > _preview)
          Center(
            child: TextButton(
              onPressed: () => setState(() => _all = !_all),
              child: Text(_all ? 'athleteReadiness.verMenos'.tr : 'communityAbout.verLogros'.trParams({'a': '${d.items.length}'})),
            ),
          ),
      ]),
    );
  }

  Widget _row(CommunityAthleteAchievement a) {
    final busy = _busy.contains(a.id);
    final detail = a.detail;
    final also = widget.isMe && a.otherCoaches.isNotEmpty ? 'ca.tambien'.trParams({'a': a.otherCoaches.join(', ')}) : null;
    return Opacity(
      opacity: a.hidden ? 0.55 : 1,
      child: InkWell(
        onTap: widget.onAthlete == null || a.athleteId.isEmpty ? null : () => widget.onAthlete!(a.athleteId),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
          child: Row(children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: switch (a.medal) {
                  'oro' => AppColors.tint(AppColors.medalGold),
                  'plata' => AppColors.tint(AppColors.medalSilver),
                  'bronce' => AppColors.tint(AppColors.medalBronze),
                  _ => AppColors.primaryContainer,
                },
              ),
              child: Text(a.medalEmoji, style: const TextStyle(fontSize: AppType.bodyLg)),
            ),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${a.athleteName} · ${a.tournament}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                if (detail.isNotEmpty)
                  Text(detail, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                if (also != null) Text(also, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              ]),
            ),
            const SizedBox(width: AppSpace.s8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
              decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(AppRadius.md)),
              child: Text(a.levelLabel, style: TextStyle(fontSize: AppType.caption, color: AppColors.primaryStrong)),
            ),
            if (widget.isMe && widget.onToggle != null)
              busy
                  ? const Padding(
                      padding: EdgeInsets.all(AppSpace.s12),
                      child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                    )
                  : IconButton(
                      tooltip: a.hidden ? 'communityAbout.mostrarMiPerfil'.tr : 'communityAbout.ocultarMiPerfil'.tr,
                      icon: Icon(a.hidden ? Symbols.visibility_off_rounded : Symbols.visibility_rounded,
                          color: a.hidden ? AppColors.error : AppColors.primary),
                      onPressed: () async {
                        setState(() => _busy.add(a.id));
                        await widget.onToggle!(a, a.hidden);
                        if (mounted) setState(() => _busy.remove(a.id));
                      },
                    ),
          ]),
        ),
      ),
    );
  }
}
