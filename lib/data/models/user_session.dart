import 'package:get/get.dart';
import '../../core/constants/app_constants.dart';
import 'athlete_sizes.dart';
import 'geo.dart';

class UserSession {
  final String userId;
  final String dni;
  final String firstName;
  final String lastName;
  final String email;
  final String? address;
  final String? country;

  /// División política: ISO 3166-1, ISO 3166-2 y municipio DIVIPOLA.
  final String? countryCode;
  final String? subdivisionCode;
  final String? subdivisionName;
  final String? municipalityCode;
  final String? municipalityName;
  final String? city;
  final String? image;
  final String? category;
  /// Fecha en la que empezó en la boccia (ISO).
  final String? seniority;

  /// Datos personales y deportivos.
  final String? birthDate; // ISO
  final String? gender; // femenino | masculino
  final String? documentType; // CC | TI | CE | PA | RC | PPT | OTRO
  final String? phone;
  final String? emergencyContactName;
  final String? emergencyContactPhone;
  final String? dominantHand; // derecha | izquierda | ambas
  final String? sportAssistant;
  final String? club;

  /// Tallas y medidas para la implementación deportiva.
  final AthleteSizes sizes;
  final bool status;
  final String rolId;
  final String? createdAt;
  final String? updatedAt;

  const UserSession({
    required this.userId,
    required this.dni,
    required this.firstName,
    required this.lastName,
    required this.email,
    this.address,
    this.country,
    this.countryCode,
    this.subdivisionCode,
    this.subdivisionName,
    this.municipalityCode,
    this.municipalityName,
    this.city,
    this.image,
    this.category,
    this.seniority,
    this.birthDate,
    this.gender,
    this.documentType,
    this.phone,
    this.emergencyContactName,
    this.emergencyContactPhone,
    this.dominantHand,
    this.sportAssistant,
    this.club,
    this.sizes = AthleteSizes.empty,
    required this.status,
    required this.rolId,
    this.createdAt,
    this.updatedAt,
  });

  /// rolId de entrenador
  bool get isCoach => rolId == AppConstants.roleCoachId;

  /// rolId de deportista
  bool get isAthlete => rolId == AppConstants.roleAthleteId;

  /// rolId de administrador de entidad (federación, liga, club)
  bool get isEntity => rolId == AppConstants.roleEntityId;

  /// rolId del equipo biomédico (fisioterapeuta, médico, preparador físico, psicólogo)
  bool get isBiomedical => rolId == AppConstants.roleBiomedicalId;

  String get fullName => '$firstName $lastName';

  static DateTime? _date(String? iso) => iso == null ? null : DateTime.tryParse(iso);

  static int? _yearsSince(DateTime? d) {
    if (d == null) return null;
    final now = DateTime.now();
    var y = now.year - d.year;
    if (now.month < d.month || (now.month == d.month && now.day < d.day)) y--;
    return y < 0 ? 0 : y;
  }

  DateTime? get birthDateValue => _date(birthDate);
  DateTime? get sportStartValue => _date(seniority);

  /// Edad en años cumplidos.
  int? get age => _yearsSince(birthDateValue);

  /// Años practicando boccia.
  int? get yearsInSport => _yearsSince(sportStartValue);

  /// Categorías: la del atleta, o las que entrena el entrenador ("BC1,BC3").
  List<String> get categories => (category ?? '')
      .split(RegExp(r'[,;/·\s]+'))
      .map((c) => c.trim().toUpperCase())
      .where((c) => c.isNotEmpty)
      .toList();

  /// Copia con los datos personales y deportivos reemplazados (permite borrarlos).
  UserSession withPersonal({
    required String? category,
    String? seniority,
    String? birthDate,
    String? gender,
    String? documentType,
    String? phone,
    String? emergencyContactName,
    String? emergencyContactPhone,
    String? dominantHand,
    String? sportAssistant,
    String? club,
    AthleteSizes? sizes,
  }) =>
      UserSession(
        userId: userId,
        dni: dni,
        firstName: firstName,
        lastName: lastName,
        email: email,
        address: address,
        country: country,
        countryCode: countryCode,
        subdivisionCode: subdivisionCode,
        subdivisionName: subdivisionName,
        municipalityCode: municipalityCode,
        municipalityName: municipalityName,
        city: city,
        image: image,
        category: category,
        seniority: seniority,
        birthDate: birthDate,
        gender: gender,
        documentType: documentType,
        phone: phone,
        emergencyContactName: emergencyContactName,
        emergencyContactPhone: emergencyContactPhone,
        dominantHand: dominantHand,
        sportAssistant: sportAssistant,
        club: club,
        sizes: sizes ?? this.sizes,
        status: status,
        rolId: rolId,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

  /// Ubicación con códigos del catálogo geográfico.
  GeoLocation get location => GeoLocation(
        countryCode: countryCode,
        countryName: country,
        subdivisionCode: subdivisionCode,
        subdivisionName: subdivisionName,
        municipalityCode: municipalityCode,
        municipalityName: municipalityName,
        city: city,
      );

  /// "Montería, Córdoba, Colombia" (o el país en texto si no hay códigos).
  String get locationText {
    final d = location.display;
    return d.isNotEmpty ? d : (country ?? '');
  }

  /// Copia con la ubicación reemplazada (permite quitar departamento o municipio).
  UserSession withLocation(GeoLocation l) => UserSession(
        userId: userId,
        dni: dni,
        firstName: firstName,
        lastName: lastName,
        email: email,
        address: address,
        country: l.countryName ?? (l.isEmpty ? null : country),
        countryCode: l.countryCode,
        subdivisionCode: l.subdivisionCode,
        subdivisionName: l.subdivisionName,
        municipalityCode: l.municipalityCode,
        municipalityName: l.municipalityName,
        city: l.city,
        image: image,
        category: category,
        seniority: seniority,
        birthDate: birthDate,
        gender: gender,
        documentType: documentType,
        phone: phone,
        emergencyContactName: emergencyContactName,
        emergencyContactPhone: emergencyContactPhone,
        dominantHand: dominantHand,
        sportAssistant: sportAssistant,
        club: club,
        sizes: sizes,
        status: status,
        rolId: rolId,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

  /// Acepta los nulos que puede devolver la API (`dni`, `lastName`,
  /// `status` son opcionales en el backend). Solo `userId` y `rolId` son
  /// obligatorios: sin ellos la sesion no sirve y se lanza [FormatException].
  factory UserSession.fromJson(Map<String, dynamic> json) {
    String? str(String key) {
      final value = json[key];
      if (value == null) return null;
      final text = value.toString();
      return text.isEmpty ? null : text;
    }

    final userId = str('userId');
    final rolId = str('rolId');
    if (userId == null || rolId == null) {
      throw FormatException('userSession.sesionUsuarioIncompleta'.tr);
    }

    return UserSession(
      userId: userId,
      dni: str('dni') ?? '',
      firstName: str('firstName') ?? '',
      lastName: str('lastName') ?? '',
      email: str('email') ?? '',
      address: str('address'),
      country: str('country'),
      countryCode: str('countryCode'),
      subdivisionCode: str('subdivisionCode'),
      subdivisionName: str('subdivisionName'),
      municipalityCode: str('municipalityCode'),
      municipalityName: str('municipalityName'),
      city: str('city'),
      image: str('image'),
      category: str('category'),
      seniority: str('seniority'),
      birthDate: str('birthDate'),
      gender: str('gender'),
      documentType: str('documentType'),
      phone: str('phone'),
      emergencyContactName: str('emergencyContactName'),
      emergencyContactPhone: str('emergencyContactPhone'),
      dominantHand: str('dominantHand'),
      sportAssistant: str('sportAssistant'),
      club: str('club'),
      sizes: AthleteSizes.fromJson(json),
      status: json['status'] is bool ? json['status'] as bool : true,
      rolId: rolId,
      createdAt: str('createdAt'),
      updatedAt: str('updatedAt'),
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
        'countryCode': countryCode,
        'subdivisionCode': subdivisionCode,
        'subdivisionName': subdivisionName,
        'municipalityCode': municipalityCode,
        'municipalityName': municipalityName,
        'city': city,
        'image': image,
        'category': category,
        'seniority': seniority,
        'birthDate': birthDate,
        'gender': gender,
        'documentType': documentType,
        'phone': phone,
        'emergencyContactName': emergencyContactName,
        'emergencyContactPhone': emergencyContactPhone,
        'dominantHand': dominantHand,
        'sportAssistant': sportAssistant,
        'club': club,
        ...sizes.toJson(),
        'status': status,
        'rolId': rolId,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };

  /// Devuelve una copia de la sesión con los campos indicados sobreescritos.
  ///
  /// Útil para refrescar la sesión localmente tras actualizar el perfil del
  /// usuario sin necesidad de volver a hacer login.
  UserSession copyWith({
    String? userId,
    String? dni,
    String? firstName,
    String? lastName,
    String? email,
    String? address,
    String? country,
    String? image,
    String? category,
    String? seniority,
    bool? status,
    String? rolId,
    String? createdAt,
    String? updatedAt,
  }) {
    return UserSession(
      userId: userId ?? this.userId,
      dni: dni ?? this.dni,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      email: email ?? this.email,
      address: address ?? this.address,
      country: country ?? this.country,
      countryCode: countryCode,
      subdivisionCode: subdivisionCode,
      subdivisionName: subdivisionName,
      municipalityCode: municipalityCode,
      municipalityName: municipalityName,
      city: city,
      image: image ?? this.image,
      category: category ?? this.category,
      seniority: seniority ?? this.seniority,
      birthDate: this.birthDate,
      gender: this.gender,
      documentType: this.documentType,
      phone: this.phone,
      emergencyContactName: this.emergencyContactName,
      emergencyContactPhone: this.emergencyContactPhone,
      dominantHand: this.dominantHand,
      sportAssistant: this.sportAssistant,
      club: this.club,
      sizes: this.sizes,
      status: status ?? this.status,
      rolId: rolId ?? this.rolId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
