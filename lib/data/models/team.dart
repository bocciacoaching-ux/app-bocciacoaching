import 'geo.dart';

class Team {
  final String teamId;
  final String nameTeam;
  final String? description;
  final String coachId;
  final bool status;
  final String? image;
  final bool bc1;
  final bool bc2;
  final bool bc3;
  final bool bc4;
  final bool pairs;
  final bool teams;
  final String? country;
  final String? region;

  /// División política: ISO 3166-1, ISO 3166-2 y municipio DIVIPOLA.
  final String? countryCode;
  final String? subdivisionCode;
  final String? municipalityCode;
  final String? city;
  final String? createdAt;
  final String? updatedAt;
  final int memberCount;

  /// Nivel: club | liga | regional | federacion.
  final String level;

  /// Entidad dueña del equipo (null: equipo propio del entrenador). En esos equipos solo la
  /// entidad agrega integrantes: el entrenador no invita atletas ni entrenadores.
  final String? organizationId;
  final String? organizationName;

  bool get isOrganizationTeam => (organizationId ?? '').isNotEmpty;

  const Team({
    required this.teamId,
    required this.nameTeam,
    this.description,
    required this.coachId,
    required this.status,
    this.image,
    required this.bc1,
    required this.bc2,
    required this.bc3,
    required this.bc4,
    required this.pairs,
    required this.teams,
    this.country,
    this.region,
    this.countryCode,
    this.subdivisionCode,
    this.municipalityCode,
    this.city,
    this.createdAt,
    this.updatedAt,
    required this.memberCount,
    this.level = 'club',
    this.organizationId,
    this.organizationName,
  });

  factory Team.fromJson(Map<String, dynamic> json) {
    return Team(
      teamId: json['teamId'] as String? ?? '',
      nameTeam: json['nameTeam'] as String? ?? '',
      description: json['description'] as String?,
      coachId: json['coachId'] as String? ?? '',
      status: json['status'] as bool? ?? true,
      image: json['image'] as String?,
      bc1: json['bc1'] as bool? ?? false,
      bc2: json['bc2'] as bool? ?? false,
      bc3: json['bc3'] as bool? ?? false,
      bc4: json['bc4'] as bool? ?? false,
      pairs: json['pairs'] as bool? ?? false,
      teams: json['teams'] as bool? ?? false,
      country: json['country'] as String?,
      region: json['region'] as String?,
      countryCode: json['countryCode'] as String?,
      subdivisionCode: json['subdivisionCode'] as String?,
      municipalityCode: json['municipalityCode'] as String?,
      city: json['city'] as String?,
      createdAt: json['createdAt'] as String?,
      updatedAt: json['updatedAt'] as String?,
      memberCount: (json['memberCount'] as num?)?.toInt() ?? 0,
      level: (json['level'] as String?)?.trim().isNotEmpty == true ? json['level'] as String : 'club',
      organizationId: json['organizationId'] as String?,
      organizationName: json['organizationName'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'teamId': teamId,
        'nameTeam': nameTeam,
        'description': description,
        'coachId': coachId,
        'status': status,
        'image': image,
        'bc1': bc1,
        'bc2': bc2,
        'bc3': bc3,
        'bc4': bc4,
        'pairs': pairs,
        'teams': teams,
        'country': country,
        'region': region,
        'countryCode': countryCode,
        'subdivisionCode': subdivisionCode,
        'municipalityCode': municipalityCode,
        'city': city,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'memberCount': memberCount,
        'level': level,
        'organizationId': organizationId,
        'organizationName': organizationName,
      };

  /// Bandera del país del equipo (vacía si no tiene país con código).
  String get flag => flagFromCountryCode(countryCode);

  /// Ubicación con códigos (Country = país, Region = departamento/estado).
  GeoLocation get location => GeoLocation(
        countryCode: countryCode,
        countryName: country,
        subdivisionCode: subdivisionCode,
        subdivisionName: subdivisionCode == null ? null : region,
        municipalityCode: municipalityCode,
        city: city,
      );

  /// Categorías habilitadas como lista de etiquetas.
  List<String> get enabledCategories {
    return [
      if (bc1) 'BC1',
      if (bc2) 'BC2',
      if (bc3) 'BC3',
      if (bc4) 'BC4',
      if (pairs) 'Parejas',
      if (teams) 'Equipos',
    ];
  }
}
