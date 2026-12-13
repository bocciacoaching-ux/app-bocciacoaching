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

/// Un logro de un deportista en el que marcó al entrenador.
class CommunityAthleteAchievement {
  final String id;
  final String athleteId;
  final String athleteName;
  final String? athleteImage;
  final String tournament;
  final DateTime? date;

  /// local | regional | nacional | internacional.
  final String level;

  /// oro | plata | bronce | participacion.
  final String medal;
  final int? position;
  final String? category, modality, location, teamName;
  final List<String> otherCoaches;

  /// Solo para el dueño: lo ocultó de su perfil.
  final bool hidden;

  const CommunityAthleteAchievement({
    required this.id,
    required this.athleteId,
    required this.athleteName,
    this.athleteImage,
    required this.tournament,
    this.date,
    this.level = 'local',
    this.medal = 'participacion',
    this.position,
    this.category,
    this.modality,
    this.location,
    this.teamName,
    this.otherCoaches = const [],
    this.hidden = false,
  });

  factory CommunityAthleteAchievement.fromJson(Map<String, dynamic> j) => CommunityAthleteAchievement(
        id: '${j['achievementId'] ?? ''}',
        athleteId: '${j['athleteId'] ?? ''}',
        athleteName: _sn(j['athleteName']) ?? 'Deportista',
        athleteImage: _sn(j['athleteImage']),
        tournament: _sn(j['tournament']) ?? '',
        date: DateTime.tryParse('${j['eventDate'] ?? ''}'),
        level: _sn(j['level']) ?? 'local',
        medal: _sn(j['medal']) ?? 'participacion',
        position: _in(j['position']),
        category: _sn(j['category']),
        modality: _sn(j['modality']),
        location: _sn(j['location']),
        teamName: _sn(j['teamName']),
        otherCoaches: j['otherCoaches'] is List ? [for (final n in j['otherCoaches'] as List) '$n'] : const [],
        hidden: j['hidden'] == true,
      );

  String get medalEmoji => switch (medal) {
        'oro' => '🥇',
        'plata' => '🥈',
        'bronce' => '🥉',
        _ => '🏅',
      };

  String get levelLabel => switch (level) {
        'internacional' => 'Internacional',
        'nacional' => 'Nacional',
        'regional' => 'Regional',
        _ => 'Local',
      };

  static const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

  /// "BC2 individual · Lima · dic 2026 · con Selección Colombia".
  String get detail => [
        [category, modality].whereType<String>().join(' '),
        if (position != null) '$position.º puesto',
        location,
        if (date != null) '${_months[date!.month - 1]} ${date!.year}',
        if (teamName != null) 'con $teamName',
      ].whereType<String>().where((t) => t.trim().isNotEmpty).join(' · ');
}

class CommunityAthleteAchievements {
  /// Solo llega para el dueño.
  final ProfileVisibility? visibility;
  final int gold, silver, bronze, tournaments;
  final List<CommunityAthleteAchievement> items;

  const CommunityAthleteAchievements({
    this.visibility,
    this.gold = 0,
    this.silver = 0,
    this.bronze = 0,
    this.tournaments = 0,
    this.items = const [],
  });

  factory CommunityAthleteAchievements.fromJson(Map<String, dynamic> j) => CommunityAthleteAchievements(
        visibility: j['visibility'] == null ? null : ProfileVisibility.parse(j['visibility']),
        gold: _in(j['gold']) ?? 0,
        silver: _in(j['silver']) ?? 0,
        bronze: _in(j['bronze']) ?? 0,
        tournaments: _in(j['tournaments']) ?? 0,
        items: j['items'] is List
            ? (j['items'] as List)
                .whereType<Map>()
                .map((e) => CommunityAthleteAchievement.fromJson(Map<String, dynamic>.from(e)))
                .toList()
            : const [],
      );
}

class CommunityAbout {
  final bool isMe;

  /// Null si el lector no puede ver la presentación.
  final CommunityIntro? intro;
  final List<CommunityItem> achievements;
  final List<CommunityItem> experience;

  /// Logros de sus deportistas; null si no hay o el lector no puede verlos.
  final CommunityAthleteAchievements? athletes;

  const CommunityAbout({
    this.isMe = false,
    this.intro,
    this.achievements = const [],
    this.experience = const [],
    this.athletes,
  });

  CommunityAbout copyWith({CommunityAthleteAchievements? athletes}) => CommunityAbout(
        isMe: isMe,
        intro: intro,
        achievements: achievements,
        experience: experience,
        athletes: athletes ?? this.athletes,
      );

  factory CommunityAbout.fromJson(Map<String, dynamic> j) {
    List<CommunityItem> items(Object? v) => v is List
        ? v.whereType<Map>().map((e) => CommunityItem.fromJson(Map<String, dynamic>.from(e))).toList()
        : const [];
    return CommunityAbout(
      isMe: j['isMe'] == true,
      intro: j['intro'] is Map ? CommunityIntro.fromJson(Map<String, dynamic>.from(j['intro'] as Map)) : null,
      achievements: items(j['achievements']),
      experience: items(j['experience']),
      athletes: j['athletes'] is Map
          ? CommunityAthleteAchievements.fromJson(Map<String, dynamic>.from(j['athletes'] as Map))
          : null,
    );
  }

  /// Hay algo que mostrar en la pestaña Perfil.
  bool get hasContent =>
      !(intro?.isEmpty ?? true) ||
      achievements.isNotEmpty ||
      experience.isNotEmpty ||
      (athletes?.items.any((a) => !a.hidden) ?? false);
}
