import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';

/// Nivel del torneo.
enum AchievementLevel {
  local('local', Symbols.location_city_rounded),
  regional('regional', Symbols.map_rounded),
  nacional('nacional', Symbols.flag_rounded),
  internacional('internacional', Symbols.public_rounded);

  final String key;
  final IconData icon;
  const AchievementLevel(this.key, this.icon);

  /// Nombre en el idioma de la app.
  String get label => 'evLevel.$key'.tr;

  Color get color => switch (this) {
        AchievementLevel.local => AppColors.chart2,
        AchievementLevel.regional => AppColors.chart2,
        AchievementLevel.nacional => AppColors.primary,
        AchievementLevel.internacional => AppColors.chart4,
      };

  static AchievementLevel parse(String? v) =>
      AchievementLevel.values.firstWhere((e) => e.key == (v ?? '').toLowerCase(), orElse: () => AchievementLevel.local);
}

/// Resultado del torneo.
enum Medal {
  oro('oro'),
  plata('plata'),
  bronce('bronce'),
  participacion('participacion');

  final String key;
  const Medal(this.key);

  /// Nombre en el idioma de la app.
  String get label => switch (this) {
        Medal.oro => 'ih.oro'.tr,
        Medal.plata => 'ih.plata'.tr,
        Medal.bronce => 'ih.bronce'.tr,
        Medal.participacion => 'comp.participacion'.tr,
      };

  Color get color => switch (this) {
        Medal.oro => AppColors.medalGold,
        Medal.plata => AppColors.medalSilver,
        Medal.bronce => AppColors.medalBronze,
        Medal.participacion => AppColors.primary,
      };

  bool get isMedal => this != Medal.participacion;

  static Medal parse(String? v) =>
      Medal.values.firstWhere((e) => e.key == (v ?? '').toLowerCase(), orElse: () => Medal.participacion);
}

Map<String, String> get kAchievementModalities =>
    {'individual': 'comp.individual'.tr, 'parejas': 'sectionSetup.pares'.tr, 'equipos': 'menu.equipos'.tr};
const kBocciaCategories = ['BC1', 'BC2', 'BC3', 'BC4'];

/// Un logro del atleta.
class Achievement {
  final String? id;
  final String tournament;
  final DateTime eventDate;
  final AchievementLevel level;
  final String? location;

  /// Ciudad del catálogo geográfico (municipio DIVIPOLA, ISO 3166-2 o país).
  final String? placeCode;
  final String? placeName;
  final String? category;
  final String? modality;
  final Medal medal;
  final int? position;
  final String? coachId;
  final String? coachName;
  final String? coachImage;

  /// Equipo, club o selección con el que compitió. El logro es del atleta:
  /// se ve aunque haya cambiado de equipo.
  final String? teamId;
  final String? teamName;
  final String? notes;

  /// Entrenadores que comparten el logro (selección, región y club). El primero
  /// también va en [coachId]/[coachName] por compatibilidad.
  final List<AchievementCoachRef> coaches;

  const Achievement({
    this.id,
    required this.tournament,
    required this.eventDate,
    required this.level,
    this.location,
    this.placeCode,
    this.placeName,
    this.category,
    this.modality,
    this.medal = Medal.participacion,
    this.position,
    this.coachId,
    this.coachName,
    this.coachImage,
    this.teamId,
    this.teamName,
    this.notes,
    this.coaches = const [],
  });

  /// Nombres de los entrenadores (o el único de logros antiguos).
  List<String> get coachNames => coaches.isNotEmpty
      ? coaches.map((c) => c.name).toList()
      : [if ((coachName ?? '').isNotEmpty) coachName!];

  String get resultLabel {
    final parts = <String>[
      if (medal.isMedal) 'achievement.medalla'.trParams({'a': '${medal.label.toLowerCase()}'}) else 'comp.participacion'.tr,
      if (position != null) 'ac.puesto'.trParams({'a': '$position'}),
    ];
    return parts.join(' · ');
  }

  factory Achievement.fromJson(Map<String, dynamic> j) => Achievement(
        id: j['achievementId']?.toString(),
        tournament: (j['tournament'] ?? '').toString(),
        eventDate: DateTime.tryParse(j['eventDate']?.toString() ?? '') ?? DateTime.now(),
        level: AchievementLevel.parse(j['level']?.toString()),
        location: j['location']?.toString(),
        placeCode: j['placeCode']?.toString(),
        placeName: j['placeName']?.toString(),
        category: j['category']?.toString(),
        modality: j['modality']?.toString(),
        medal: Medal.parse(j['medal']?.toString()),
        position: (j['position'] as num?)?.toInt(),
        coachId: j['coachId']?.toString(),
        coachName: j['coachName']?.toString(),
        coachImage: j['coachImage']?.toString(),
        teamId: j['teamId']?.toString(),
        teamName: j['teamName']?.toString(),
        notes: j['notes']?.toString(),
        coaches: j['coaches'] is List
            ? (j['coaches'] as List)
                .whereType<Map>()
                .map((e) => AchievementCoachRef.fromJson(Map<String, dynamic>.from(e)))
                .toList()
            : const [],
      );

  Map<String, dynamic> toJson() => {
        'tournament': tournament,
        'eventDate':
            '${eventDate.year.toString().padLeft(4, '0')}-${eventDate.month.toString().padLeft(2, '0')}-${eventDate.day.toString().padLeft(2, '0')}',
        'level': level.key,
        'location': location,
        'placeCode': placeCode,
        'category': category,
        'modality': modality,
        'medal': medal.key,
        'position': position,
        'coachId': coachId,
        'coachName': coachName,
        'teamId': teamId,
        'teamName': teamName,
        'notes': notes,
        'coaches': [for (final c in coaches) c.toJson()],
      };
}

/// Entrenador marcado en un logro: de la app ([id]) o solo su nombre.
class AchievementCoachRef {
  final String? id;
  final String name;
  final String? image;

  /// Equipo por el que se le reconoce (club, región o selección).
  final String? teamName;

  const AchievementCoachRef({this.id, required this.name, this.image, this.teamName});

  factory AchievementCoachRef.fromJson(Map<String, dynamic> j) {
    final id = j['coachId']?.toString();
    return AchievementCoachRef(
      id: id == null || id.isEmpty ? null : id,
      name: (j['name'] ?? '').toString(),
      image: j['image']?.toString(),
      teamName: j['teamName']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {'coachId': id, 'name': name, 'teamName': teamName};
}

/// Logros de un atleta con su medallero.
class AchievementsSummary {
  final String athleteId;
  final String athleteName;
  final int gold;
  final int silver;
  final int bronze;
  final int tournaments;
  final Map<String, int> byLevel;

  /// Medallas por equipo o club (de todos los equipos en los que ha estado).
  final List<AchievementTeamTally> byTeam;
  final List<Achievement> items;

  const AchievementsSummary({
    required this.athleteId,
    required this.athleteName,
    required this.gold,
    required this.silver,
    required this.bronze,
    required this.tournaments,
    required this.byLevel,
    this.byTeam = const [],
    required this.items,
  });

  factory AchievementsSummary.fromJson(Map<String, dynamic> j) => AchievementsSummary(
        athleteId: (j['athleteId'] ?? '').toString(),
        athleteName: (j['athleteName'] ?? '').toString(),
        gold: (j['gold'] as num?)?.toInt() ?? 0,
        silver: (j['silver'] as num?)?.toInt() ?? 0,
        bronze: (j['bronze'] as num?)?.toInt() ?? 0,
        tournaments: (j['tournaments'] as num?)?.toInt() ?? 0,
        byLevel: {
          for (final e in ((j['byLevel'] as Map?) ?? const {}).entries) e.key.toString(): (e.value as num).toInt(),
        },
        byTeam: ((j['byTeam'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(AchievementTeamTally.fromJson)
            .toList(),
        items: ((j['items'] as List?) ?? const [])
            .map((e) => Achievement.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

/// Medallas del atleta con un equipo o club.
class AchievementTeamTally {
  final String? teamId;
  final String name;

  /// El atleta sigue en ese equipo.
  final bool current;
  final int gold;
  final int silver;
  final int bronze;
  final int tournaments;

  const AchievementTeamTally({
    this.teamId,
    required this.name,
    this.current = false,
    this.gold = 0,
    this.silver = 0,
    this.bronze = 0,
    this.tournaments = 0,
  });

  bool get isUnassigned => teamId == null && name == 'Sin equipo registrado';

  factory AchievementTeamTally.fromJson(Map<String, dynamic> j) => AchievementTeamTally(
        teamId: j['teamId']?.toString(),
        name: (j['name'] ?? '').toString(),
        current: j['current'] == true,
        gold: (j['gold'] as num?)?.toInt() ?? 0,
        silver: (j['silver'] as num?)?.toInt() ?? 0,
        bronze: (j['bronze'] as num?)?.toInt() ?? 0,
        tournaments: (j['tournaments'] as num?)?.toInt() ?? 0,
      );
}

/// Equipo o club que el atleta puede asociar a un logro.
class AchievementTeam {
  final String? teamId;
  final String name;

  /// true = equipo actual en la app; false = usado en logros anteriores.
  final bool current;

  const AchievementTeam({this.teamId, required this.name, this.current = false});

  factory AchievementTeam.fromJson(Map<String, dynamic> j) => AchievementTeam(
        teamId: j['teamId']?.toString(),
        name: (j['name'] ?? '').toString(),
        current: j['current'] == true,
      );
}

/// Entrenador que el atleta puede asociar a un logro.
class AchievementCoach {
  final String id;
  final String name;
  final String? image;
  final String? teamName;

  /// false = entrenador de un equipo anterior (ya marcado en otros logros).
  final bool current;

  const AchievementCoach({required this.id, required this.name, this.image, this.teamName, this.current = true});

  factory AchievementCoach.fromJson(Map<String, dynamic> j) => AchievementCoach(
        id: (j['coachId'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        image: j['image']?.toString(),
        teamName: j['teamName']?.toString(),
        current: j['current'] != false,
      );
}

/// Medallero resumido de un atleta (miniaturas de perfil).
class MedalTally {
  final String athleteId;
  final int gold;
  final int silver;
  final int bronze;
  final int tournaments;

  const MedalTally({required this.athleteId, this.gold = 0, this.silver = 0, this.bronze = 0, this.tournaments = 0});

  bool get hasMedals => gold + silver + bronze > 0;

  factory MedalTally.fromJson(Map<String, dynamic> j) => MedalTally(
        athleteId: (j['athleteId'] ?? '').toString(),
        gold: (j['gold'] as num?)?.toInt() ?? 0,
        silver: (j['silver'] as num?)?.toInt() ?? 0,
        bronze: (j['bronze'] as num?)?.toInt() ?? 0,
        tournaments: (j['tournaments'] as num?)?.toInt() ?? 0,
      );

  factory MedalTally.fromSummary(AchievementsSummary s) => MedalTally(
      athleteId: s.athleteId, gold: s.gold, silver: s.silver, bronze: s.bronze, tournaments: s.tournaments);
}
