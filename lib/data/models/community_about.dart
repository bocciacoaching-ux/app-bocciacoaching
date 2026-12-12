/// Perfil de la comunidad: presentación, logros y experiencia (`/api/v1/feed/.../about`).
library;

String? _sn(Object? v) {
  final t = v?.toString().trim() ?? '';
  return t.isEmpty ? null : t;
}

int? _in(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');

/// Quién puede ver una parte del perfil.
enum ProfileVisibility {
  public('public', 'Todos', 'Cualquier persona de la comunidad'),
  followers('followers', 'Seguidores', 'Solo quienes te siguen'),
  team('team', 'Mi equipo', 'Deportistas y entrenadores de tus equipos'),
  private('private', 'Solo yo', 'Queda guardado, nadie más lo ve');

  final String key;
  final String label;
  final String description;
  const ProfileVisibility(this.key, this.label, this.description);

  static ProfileVisibility parse(Object? v) =>
      values.firstWhere((x) => x.key == '${v ?? ''}'.trim().toLowerCase(), orElse: () => ProfileVisibility.public);
}

/// Tipo de logro.
enum AchievementCategory {
  gold('gold', 'Oro', '🥇'),
  silver('silver', 'Plata', '🥈'),
  bronze('bronze', 'Bronce', '🥉'),
  title('title', 'Título', '🏆'),
  certification('certification', 'Certificación', '🎓'),
  award('award', 'Reconocimiento', '⭐');

  final String key;
  final String label;
  final String emoji;
  const AchievementCategory(this.key, this.label, this.emoji);

  static AchievementCategory parse(Object? v) =>
      values.firstWhere((x) => x.key == '${v ?? ''}'.trim().toLowerCase(), orElse: () => AchievementCategory.title);
}

class CommunityIntro {
  final String? headline, bio, education, languages, otherRoles;
  final int? yearsExperience;

  /// Solo llega para el dueño.
  final ProfileVisibility? visibility;

  const CommunityIntro({
    this.headline,
    this.bio,
    this.yearsExperience,
    this.education,
    this.languages,
    this.otherRoles,
    this.visibility,
  });

  factory CommunityIntro.fromJson(Map<String, dynamic> j) => CommunityIntro(
        headline: _sn(j['headline']),
        bio: _sn(j['bio']),
        yearsExperience: _in(j['yearsExperience']),
        education: _sn(j['education']),
        languages: _sn(j['languages']),
        otherRoles: _sn(j['otherRoles']),
        visibility: j['visibility'] == null ? null : ProfileVisibility.parse(j['visibility']),
      );

  bool get isEmpty =>
      headline == null &&
      bio == null &&
      yearsExperience == null &&
      education == null &&
      languages == null &&
      otherRoles == null;

  /// Datos rápidos que se muestran bajo la biografía.
  List<(String, String)> get facts => [
        if (yearsExperience != null)
          ('🏅', yearsExperience == 1 ? '1 año de experiencia' : '$yearsExperience años de experiencia'),
        if (education != null) ('🎓', education!),
        if (languages != null) ('🌎', languages!),
        if (otherRoles != null) ('📋', otherRoles!),
      ];

  Map<String, dynamic> toJson(ProfileVisibility v) => {
        'headline': headline,
        'bio': bio,
        'yearsExperience': yearsExperience,
        'education': education,
        'languages': languages,
        'otherRoles': otherRoles,
        'visibility': v.key,
      };
}

class CommunityItem {
  final String id;

  /// achievement | experience.
  final String kind;
  final AchievementCategory category;
  final String title;
  final String? organization, place, description;
  final int? startYear, endYear;

  /// Solo llega para el dueño.
  final ProfileVisibility? visibility;

  const CommunityItem({
    this.id = '',
    required this.kind,
    this.category = AchievementCategory.title,
    required this.title,
    this.organization,
    this.place,
    this.description,
    this.startYear,
    this.endYear,
    this.visibility,
  });

  bool get isAchievement => kind == 'achievement';

  factory CommunityItem.fromJson(Map<String, dynamic> j) => CommunityItem(
        id: '${j['itemId'] ?? ''}',
        kind: '${j['kind'] ?? 'achievement'}',
        category: AchievementCategory.parse(j['category']),
        title: _sn(j['title']) ?? '',
        organization: _sn(j['organization']),
        place: _sn(j['place']),
        description: _sn(j['description']),
        startYear: _in(j['startYear']),
        endYear: _in(j['endYear']),
        visibility: j['visibility'] == null ? null : ProfileVisibility.parse(j['visibility']),
      );

  Map<String, dynamic> toJson() => {
        'kind': kind,
        'category': isAchievement ? category.key : null,
        'title': title,
        'organization': organization,
        'place': place,
        'description': description,
        'startYear': startYear,
        'endYear': isAchievement ? null : endYear,
        'visibility': (visibility ?? ProfileVisibility.public).key,
      };

  /// "Campeonato Nacional · Bogotá · 2025" o "Selección de Córdoba · 2019 – actual · 7 años".
  String subtitle(int thisYear) {
    if (isAchievement) {
      return [organization, place, if (startYear != null) '$startYear'].whereType<String>().join(' · ');
    }
    String? span;
    if (startYear != null) {
      span = '$startYear – ${endYear?.toString() ?? 'actual'}';
      final years = (endYear ?? thisYear) - startYear!;
      if (endYear == null && years > 0) span = '$span · ${years == 1 ? '1 año' : '$years años'}';
    }
    return [organization, place, span].whereType<String>().join(' · ');
  }
}

class CommunityAbout {
  final bool isMe;

  /// Null si el lector no puede ver la presentación.
  final CommunityIntro? intro;
  final List<CommunityItem> achievements;
  final List<CommunityItem> experience;

  const CommunityAbout({this.isMe = false, this.intro, this.achievements = const [], this.experience = const []});

  factory CommunityAbout.fromJson(Map<String, dynamic> j) {
    List<CommunityItem> items(Object? v) => v is List
        ? v.whereType<Map>().map((e) => CommunityItem.fromJson(Map<String, dynamic>.from(e))).toList()
        : const [];
    return CommunityAbout(
      isMe: j['isMe'] == true,
      intro: j['intro'] is Map ? CommunityIntro.fromJson(Map<String, dynamic>.from(j['intro'] as Map)) : null,
      achievements: items(j['achievements']),
      experience: items(j['experience']),
    );
  }

  /// Hay algo que mostrar en la pestaña Perfil.
  bool get hasContent => !(intro?.isEmpty ?? true) || achievements.isNotEmpty || experience.isNotEmpty;
}
