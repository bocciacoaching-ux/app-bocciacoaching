import 'package:get/get.dart';
import '../../data/models/achievement.dart';
import '../../data/models/team_member.dart';

/// Datos del deportista para su hoja de vida deportiva.
class AthleteCareerProfile {
  final String athleteId;
  final String name;
  final String? teamName;
  final String? category;
  final String? club;
  final String? country;
  final String? gender;
  final String? dominantHand;
  final String? document;
  final String? email;
  final DateTime? birthDate;
  final DateTime? sportStart;
  final bool active;

  const AthleteCareerProfile({
    required this.athleteId,
    required this.name,
    this.teamName,
    this.category,
    this.club,
    this.country,
    this.gender,
    this.dominantHand,
    this.document,
    this.email,
    this.birthDate,
    this.sportStart,
    this.active = true,
  });

  factory AthleteCareerProfile.fromMember(TeamMember m, {String? teamName}) => AthleteCareerProfile(
        athleteId: m.userId,
        name: m.fullName.trim(),
        teamName: teamName,
        category: _blank(m.category),
        club: _blank(m.club),
        country: _blank(m.country),
        gender: _blank(m.gender),
        dominantHand: _blank(m.dominantHand),
        document: _blank(m.dni),
        email: _blank(m.email),
        birthDate: _date(m.birthDate),
        sportStart: _date(m.seniority),
        active: m.status,
      );

  int? get age => _yearsSince(birthDate);
  int? get yearsInSport => _yearsSince(sportStart);

  String get genderLabel => switch ((gender ?? '').toLowerCase()) {
        'm' || 'masculino' || 'male' => 'Masculino',
        'f' || 'femenino' || 'female' => 'Femenino',
        'o' || 'otro' || 'other' => 'Otro',
        '' => '-',
        _ => gender!,
      };

  String get handLabel => switch ((dominantHand ?? '').toLowerCase()) {
        'derecha' || 'right' || 'r' => 'Derecha',
        'izquierda' || 'left' || 'l' => 'Izquierda',
        'ambas' || 'both' || 'ambidiestro' => 'Ambas',
        '' => '-',
        _ => dominantHand!,
      };

  static String? _blank(String? v) {
    final s = v?.trim() ?? '';
    return s.isEmpty ? null : s;
  }

  static DateTime? _date(String? v) {
    final d = DateTime.tryParse(v ?? '');
    if (d == null || d.year < 1900) return null;
    return d;
  }

  static int? _yearsSince(DateTime? d) {
    if (d == null) return null;
    final now = DateTime.now();
    var y = now.year - d.year;
    if (now.month < d.month || (now.month == d.month && now.day < d.day)) y--;
    return y < 0 ? null : y;
  }
}

/// Resumen de un año de la trayectoria.
class CareerYear {
  final int year;
  int tournaments = 0;
  int gold = 0;
  int silver = 0;
  int bronze = 0;
  final Map<AchievementLevel, int> byLevel = {};
  Achievement? best;

  CareerYear(this.year);

  int get podiums => gold + silver + bronze;
}

/// Indicadores de la vida deportiva calculados a partir de los logros.
class AthleteCareerStats {
  final List<Achievement> items; // más recientes primero
  final List<CareerYear> years; // más recientes primero
  final Map<AchievementLevel, int> byLevel;
  final Map<String, int> byModality;
  final Map<AchievementLevel, int> medalsByLevel;

  /// Medallas por equipo o club (todos los equipos en los que ha estado).
  final List<AchievementTeamTally> byTeam;
  final int gold;
  final int silver;
  final int bronze;

  const AthleteCareerStats._({
    required this.items,
    required this.years,
    required this.byLevel,
    required this.byModality,
    required this.medalsByLevel,
    required this.byTeam,
    required this.gold,
    required this.silver,
    required this.bronze,
  });

  factory AthleteCareerStats.from(AchievementsSummary s) {
    final items = [...s.items]..sort((a, b) => b.eventDate.compareTo(a.eventDate));
    final years = <int, CareerYear>{};
    final byLevel = <AchievementLevel, int>{};
    final medalsByLevel = <AchievementLevel, int>{};
    final byModality = <String, int>{};
    var gold = 0, silver = 0, bronze = 0;
    for (final a in items) {
      final y = years.putIfAbsent(a.eventDate.year, () => CareerYear(a.eventDate.year));
      y.tournaments++;
      y.byLevel[a.level] = (y.byLevel[a.level] ?? 0) + 1;
      byLevel[a.level] = (byLevel[a.level] ?? 0) + 1;
      final mod = kAchievementModalities[a.modality ?? ''] ?? 'sectionSetup.sinModalidad'.tr;
      byModality[mod] = (byModality[mod] ?? 0) + 1;
      switch (a.medal) {
        case Medal.oro:
          gold++;
          y.gold++;
        case Medal.plata:
          silver++;
          y.silver++;
        case Medal.bronce:
          bronze++;
          y.bronze++;
        case Medal.participacion:
          break;
      }
      if (a.medal.isMedal) medalsByLevel[a.level] = (medalsByLevel[a.level] ?? 0) + 1;
      if (y.best == null || compareResults(a, y.best!) < 0) y.best = a;
    }
    final list = years.values.toList()..sort((a, b) => b.year.compareTo(a.year));
    return AthleteCareerStats._(
      items: items,
      years: list,
      byLevel: byLevel,
      byModality: byModality,
      medalsByLevel: medalsByLevel,
      byTeam: s.byTeam,
      gold: gold,
      silver: silver,
      bronze: bronze,
    );
  }

  int get tournaments => items.length;
  int get podiums => gold + silver + bronze;
  int get seasons => years.length;
  double get podiumRate => tournaments == 0 ? 0 : podiums * 100 / tournaments;
  DateTime? get first => items.isEmpty ? null : items.last.eventDate;
  DateTime? get last => items.isEmpty ? null : items.first.eventDate;

  /// Medallas en torneos nacionales e internacionales (lo más destacado).
  List<Achievement> get highlights => items
      .where((a) =>
          a.medal.isMedal && (a.level == AchievementLevel.nacional || a.level == AchievementLevel.internacional))
      .toList();

  /// Mejor resultado de toda la trayectoria.
  Achievement? get best {
    Achievement? b;
    for (final a in items) {
      if (b == null || compareResults(a, b) < 0) b = a;
    }
    return b;
  }

  /// Orden de resultados: medalla, luego nivel del torneo, luego puesto.
  static int compareResults(Achievement a, Achievement b) {
    int medalRank(Medal m) => switch (m) { Medal.oro => 0, Medal.plata => 1, Medal.bronce => 2, _ => 3 };
    final m = medalRank(a.medal).compareTo(medalRank(b.medal));
    if (m != 0) return m;
    final l = b.level.index.compareTo(a.level.index); // internacional primero
    if (l != 0) return l;
    return (a.position ?? 999).compareTo(b.position ?? 999);
  }
}

/// Lugar del torneo para mostrar.
String careerPlace(Achievement a) => (a.placeName ?? a.location ?? '').trim().isEmpty
    ? '-'
    : (a.placeName ?? a.location)!.trim();

/// Resultado corto: "Oro · 1.º", "Participación · 5.º".
String careerResult(Achievement a) {
  final parts = <String>[
    a.medal.label,
    if (a.position != null) '${a.position}.º',
  ];
  return parts.join(' · ');
}

/// Equipo o club con el que compitió.
String careerTeam(Achievement a) => (a.teamName ?? '').trim().isEmpty ? '-' : a.teamName!.trim();

String careerDate(DateTime? d) => d == null
    ? '-'
    : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Nombre de archivo seguro: "Hoja_de_vida_Juan_Perez_20261207".
String careerFileStem(String name) {
  final who = name.trim().replaceAll(RegExp(r'[^\wÁÉÍÓÚáéíóúÑñÜü\s-]'), '').replaceAll(RegExp(r'\s+'), '_');
  final d = DateTime.now();
  return 'Hoja_de_vida_deportiva_${who}_${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';
}
