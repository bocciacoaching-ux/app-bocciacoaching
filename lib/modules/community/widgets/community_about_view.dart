import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/community_about.dart';

/// Colores de cada visibilidad (fondo, texto).
(Color, Color) visibilityColors(ProfileVisibility v) => switch (v) {
      ProfileVisibility.public => (const Color(0xFFDDF2E3), const Color(0xFF16692B)),
      ProfileVisibility.followers => (const Color(0xFFE6EEF4), const Color(0xFF2F5D78)),
      ProfileVisibility.team => (const Color(0xFFEAE6FA), const Color(0xFF4B3FB0)),
      ProfileVisibility.private => (const Color(0xFFFBE0E0), const Color(0xFF9B2222)),
    };

/// Etiqueta con la visibilidad (solo la ve el dueño).
class VisibilityPill extends StatelessWidget {
  final ProfileVisibility visibility;
  const VisibilityPill(this.visibility, {super.key});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = visibilityColors(visibility);
    return Semantics(
      label: 'Visible para: ${visibility.label}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
        child: Text(visibility.label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: fg)),
      ),
    );
  }
}

Color achievementBackground(AchievementCategory c) => switch (c) {
      AchievementCategory.gold => const Color(0xFFFFF4CC),
      AchievementCategory.silver => const Color(0xFFEEF0F3),
      AchievementCategory.bronze => const Color(0xFFF8E2D2),
      AchievementCategory.title => const Color(0xFFFFF0D6),
      AchievementCategory.certification => const Color(0xFFE6EEF4),
      AchievementCategory.award => const Color(0xFFEAE6FA),
    };

/// Pestaña "Perfil": sobre mí, logros y experiencia.
class CommunityAboutView extends StatelessWidget {
  final CommunityAbout about;

  /// Solo para el dueño: abre la edición.
  final VoidCallback? onEdit;
  const CommunityAboutView({required this.about, this.onEdit, super.key});

  @override
  Widget build(BuildContext context) {
    final thisYear = DateTime.now().year;
    final intro = about.intro;
    final showIntro = intro != null && !intro.isEmpty;

    if (!about.hasContent) {
      return ListView(padding: const EdgeInsets.all(24), children: [
        const SizedBox(height: 24),
        const Icon(Icons.badge_outlined, size: 44, color: AppColors.neutral5),
        const SizedBox(height: 12),
        Text(
          about.isMe
              ? 'Cuéntale a la comunidad quién eres: tu biografía, tus logros y tu experiencia. Tú decides quién ve cada cosa.'
              : 'Esta persona aún no comparte su presentación contigo.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary, height: 1.4),
        ),
        if (onEdit != null) ...[
          const SizedBox(height: 16),
          Center(
            child: FilledButton.icon(
              onPressed: onEdit,
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size(48, 48)),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Completar mi perfil'),
            ),
          ),
        ],
      ]);
    }

    final bio = showIntro ? _BioCard(intro: intro, isMe: about.isMe) : null;
    final achievements = about.achievements.isEmpty
        ? null
        : _Card(
            title: 'Logros',
            icon: Icons.emoji_events_outlined,
            trailing: '${about.achievements.length} · más recientes primero',
            child: LayoutBuilder(builder: (context, c) {
              final cols = c.maxWidth >= 520 ? 2 : 1;
              final w = (c.maxWidth - 10 * (cols - 1)) / cols;
              return Wrap(spacing: 10, runSpacing: 10, children: [
                for (final a in about.achievements) SizedBox(width: w, child: _AchievementTile(a, thisYear, about.isMe)),
              ]);
            }),
          );
    final experience = about.experience.isEmpty
        ? null
        : _Card(
            title: 'Experiencia',
            icon: Icons.work_outline_rounded,
            child: Column(children: [
              for (final (i, e) in about.experience.indexed)
                _ExperienceTile(e, thisYear, isMe: about.isMe, last: i == about.experience.length - 1),
            ]),
          );

    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 900;
      final right = [achievements, experience].whereType<Widget>().toList();
      Widget column(List<Widget> items) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, w) in items.indexed) ...[if (i > 0) const SizedBox(height: 12), w],
          ]);
      return ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 96), children: [
        if (wide && bio != null && right.isNotEmpty)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 10, child: bio),
            const SizedBox(width: 12),
            Expanded(flex: 13, child: column(right)),
          ])
        else
          column([if (bio != null) bio, ...right]),
        if (onEdit != null) ...[
          const SizedBox(height: 14),
          Center(
            child: OutlinedButton.icon(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Editar perfil'),
            ),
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
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.neutral8),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            if (icon != null) ...[Icon(icon, size: 18, color: AppColors.primary), const SizedBox(width: 8)],
            Expanded(
              child: Text(title,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            ),
            if (trailing != null)
              Text(trailing!, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            if (badge != null) badge!,
          ]),
          const SizedBox(height: 10),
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
      title: 'Sobre mí',
      icon: Icons.person_outline_rounded,
      badge: isMe && intro.visibility != null ? VisibilityPill(intro.visibility!) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (intro.bio != null)
          SelectableText(intro.bio!, style: const TextStyle(fontSize: 14, height: 1.5, color: AppColors.textPrimary)),
        if (facts.isNotEmpty) ...[
          if (intro.bio != null) const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (emoji, text) in facts)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(10)),
                child: Text('$emoji  $text', style: const TextStyle(fontSize: 12.5, color: AppColors.textPrimary)),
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
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.neutral9),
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
            child: Text(a.category.emoji, style: const TextStyle(fontSize: 18)),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            if (sub.isNotEmpty)
              Text(sub, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            if (a.description != null)
              Text(a.description!, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            if (isMe && a.visibility != null) ...[const SizedBox(height: 6), VisibilityPill(a.visibility!)],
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
            const SizedBox(height: 4),
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: current ? AppColors.primary : AppColors.surface,
                border: Border.all(color: AppColors.primary, width: 2),
              ),
            ),
            if (!last) Expanded(child: Container(width: 2, color: AppColors.neutral8)),
          ]),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: last ? 0 : 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              if (sub.isNotEmpty) Text(sub, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              if (e.description != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(e.description!, style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.textPrimary)),
                ),
              if (isMe && e.visibility != null) ...[const SizedBox(height: 6), VisibilityPill(e.visibility!)],
            ]),
          ),
        ),
      ]),
    );
  }
}
