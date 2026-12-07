import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Nivel del torneo.
enum AchievementLevel {
  local('local', 'Local', Icons.location_city_rounded, Color(0xFF14B8A6)),
  regional('regional', 'Regional', Icons.map_outlined, Color(0xFF0EA5E9)),
  nacional('nacional', 'Nacional', Icons.flag_outlined, AppColors.primary),
  internacional('internacional', 'Internacional', Icons.public_rounded, Color(0xFFA855F7));

  final String key;
  final String label;
  final IconData icon;
  final Color color;
  const AchievementLevel(this.key, this.label, this.icon, this.color);

  static AchievementLevel parse(String? v) =>
      AchievementLevel.values.firstWhere((e) => e.key == (v ?? '').toLowerCase(), orElse: () => AchievementLevel.local);
}

/// Resultado del torneo.
enum Medal {
  oro('oro', 'Oro', Color(0xFFD4A017)),
  plata('plata', 'Plata', Color(0xFF9AA5B1)),
  bronce('bronce', 'Bronce', Color(0xFFCD7F32)),
  participacion('participacion', 'Participación', AppColors.primary);

  final String key;
  final String label;
  final Color color;
  const Medal(this.key, this.label, this.color);

  bool get isMedal => this != Medal.participacion;

  static Medal parse(String? v) =>
      Medal.values.firstWhere((e) => e.key == (v ?? '').toLowerCase(), orElse: () => Medal.participacion);
}

const kAchievementModalities = {'individual': 'Individual', 'parejas': 'Parejas', 'equipos': 'Equipos'};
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
  final String? notes;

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
    this.notes,
  });

  String get resultLabel {
    final parts = <String>[
      if (medal.isMedal) 'Medalla de ${medal.label.toLowerCase()}' else 'Participación',
      if (position != null) '$position.º puesto',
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
        notes: j['notes']?.toString(),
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
        'notes': notes,
      };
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
  final List<Achievement> items;

  const AchievementsSummary({
    required this.athleteId,
    required this.athleteName,
    required this.gold,
    required this.silver,
    required this.bronze,
    required this.tournaments,
    required this.byLevel,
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
        items: ((j['items'] as List?) ?? const [])
            .map((e) => Achievement.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

/// Entrenador que el atleta puede asociar a un logro.
class AchievementCoach {
  final String id;
  final String name;
  final String? image;
  final String? teamName;

  const AchievementCoach({required this.id, required this.name, this.image, this.teamName});

  factory AchievementCoach.fromJson(Map<String, dynamic> j) => AchievementCoach(
        id: (j['coachId'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        image: j['image']?.toString(),
        teamName: j['teamName']?.toString(),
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
