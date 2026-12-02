import '../../core/constants/app_constants.dart';

class UserSession {
  final String userId;
  final String dni;
  final String firstName;
  final String lastName;
  final String email;
  final String? address;
  final String? country;
  final String? image;
  final String? category;
  final String? seniority;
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
    this.image,
    this.category,
    this.seniority,
    required this.status,
    required this.rolId,
    this.createdAt,
    this.updatedAt,
  });

  /// rolId de entrenador
  bool get isCoach => rolId == AppConstants.roleCoachId;

  /// rolId de deportista
  bool get isAthlete => rolId == AppConstants.roleAthleteId;

  String get fullName => '$firstName $lastName';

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
      throw const FormatException('Sesión de usuario incompleta');
    }

    return UserSession(
      userId: userId,
      dni: str('dni') ?? '',
      firstName: str('firstName') ?? '',
      lastName: str('lastName') ?? '',
      email: str('email') ?? '',
      address: str('address'),
      country: str('country'),
      image: str('image'),
      category: str('category'),
      seniority: str('seniority'),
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
        'image': image,
        'category': category,
        'seniority': seniority,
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
      image: image ?? this.image,
      category: category ?? this.category,
      seniority: seniority ?? this.seniority,
      status: status ?? this.status,
      rolId: rolId ?? this.rolId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
