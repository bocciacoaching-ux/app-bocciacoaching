import 'athlete_sizes.dart';

class TeamMember {
  final String userId;
  final String dni;
  final String firstName;
  final String lastName;
  final String? email;
  final String? address;
  final String? country;
  final String? image;
  final String? category;
  final String? seniority;
  final String? birthDate;
  final String? gender;
  final String? dominantHand;
  final String? club;

  /// Perfil verificado (fecha ISO; null si no lo está) y qué se comprobó.
  final String? verifiedAt;
  final String? verifiedSummary;

  /// Tallas y medidas para la implementación deportiva.
  final AthleteSizes sizes;
  final bool status;
  final String? createdAt;
  final String? updatedAt;

  const TeamMember({
    required this.userId,
    required this.dni,
    required this.firstName,
    required this.lastName,
    this.email,
    this.address,
    this.country,
    this.image,
    this.category,
    this.seniority,
    this.birthDate,
    this.gender,
    this.dominantHand,
    this.club,
    this.verifiedAt,
    this.verifiedSummary,
    this.sizes = AthleteSizes.empty,
    required this.status,
    this.createdAt,
    this.updatedAt,
  });

  String get fullName => '$firstName $lastName';

  bool get isVerified => (verifiedAt ?? '').isNotEmpty;
  DateTime? get verifiedDate => DateTime.tryParse(verifiedAt ?? '')?.toLocal();

  static int? _yearsSince(String? iso) {
    final d = iso == null ? null : DateTime.tryParse(iso);
    if (d == null) return null;
    final now = DateTime.now();
    var y = now.year - d.year;
    if (now.month < d.month || (now.month == d.month && now.day < d.day)) y--;
    return y < 0 ? 0 : y;
  }

  /// Edad en años cumplidos (null si no tiene fecha de nacimiento).
  int? get age => _yearsSince(birthDate);

  /// Años practicando boccia.
  int? get yearsInSport => _yearsSince(seniority);

  /// Estado legible: true → 'Activo', false → 'Inactivo'.
  String get statusLabel => status ? 'Activo' : 'Inactivo';

  factory TeamMember.fromJson(Map<String, dynamic> json) {
    return TeamMember(
      userId: json['userId'] as String? ?? '',
      dni: json['dni'] as String? ?? '',
      firstName: json['firstName'] as String? ?? '',
      lastName: json['lastName'] as String? ?? '',
      email: json['email'] as String?,
      address: json['address'] as String?,
      country: json['country'] as String?,
      image: json['image'] as String?,
      category: json['category'] as String?,
      seniority: json['seniority'] as String?,
      birthDate: json['birthDate'] as String?,
      gender: json['gender'] as String?,
      dominantHand: json['dominantHand'] as String?,
      club: json['club'] as String?,
      verifiedAt: json['verifiedAt'] as String?,
      verifiedSummary: json['verifiedSummary'] as String?,
      sizes: AthleteSizes.fromJson(json),
      status: json['status'] as bool? ?? true,
      createdAt: json['createdAt'] as String?,
      updatedAt: json['updatedAt'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'dni': dni,
        'firstName': firstName,
        'lastName': lastName,
        'email': email,
        'address': address,
        'country': country,
        'image': image,
        'category': category,
        'seniority': seniority,
        'birthDate': birthDate,
        'gender': gender,
        'dominantHand': dominantHand,
        'club': club,
        'verifiedAt': verifiedAt,
        'verifiedSummary': verifiedSummary,
        ...sizes.toJson(),
        'status': status,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };
}
