import 'package:get/get.dart';
import 'dart:convert';
import 'dart:io';
import '../network/http_logger.dart';
import '../constants/app_config.dart';
import '../constants/app_constants.dart';
import '../../data/models/athlete_sizes.dart';
import '../../data/models/geo.dart';

class UserService {
  /// Fecha sin hora (yyyy-MM-dd) para que no cambie de día por la zona horaria.
  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  final String _base = AppConfig.baseUrl;

  // GET /api/User
  Future<Map<String, dynamic>?> getInfoUser() async {
    try {
      final response = await HttpLogger.get(Uri.parse('$_base/User'));
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // POST /api/User/AddInfoUser
  Future<Map<String, dynamic>?> addInfoUser({
    String? name,
    // Nombres y apellidos por separado (la API arma la cuenta con ellos).
    String? firstName,
    String? lastName,
    String? email,
    String? region,
    String? password,
    required String rol,
    String? category,
    String? countryCode,
    // Código del enlace de invitación a un equipo: la invitación pasa a sus notificaciones.
    String? inviteToken,
    // Aceptó términos y tratamiento de datos (Ley 1581).
    bool acceptTerms = false,
  }) async {
    // El backend solo acepta Coach o Athlete en el registro (nunca Admin).
    final String roleValue;
    switch (rol.toLowerCase()) {
      case 'entrenador':
      case AppConstants.roleCoachId:
        roleValue = AppConstants.roleCoachId;
      case 'deportista':
      case AppConstants.roleAthleteId:
        roleValue = AppConstants.roleAthleteId;
      // Solo se acepta si una entidad invitó ese correo a su equipo biomédico.
      case 'biomedico':
      case AppConstants.roleBiomedicalId:
        roleValue = AppConstants.roleBiomedicalId;
      default:
        return {
          'success': false,
          'message': 'user.soloPuedesRegistrarteComo'.tr,
        };
    }

    try {
      final response = await HttpLogger.post(
        Uri.parse('$_base/User/AddInfoUser'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': name,
          if (firstName != null) 'firstName': firstName,
          if (lastName != null) 'lastName': lastName,
          'email': email,
          if (region != null && region.isNotEmpty) 'region': region,
          'password': password,
          'rol': roleValue,
          'category': category,
          if (countryCode != null) 'countryCode': countryCode,
          if (inviteToken != null) 'inviteToken': inviteToken,
          'acceptTerms': acceptTerms,
        }),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      if (response.statusCode == 429) {
        return {
          'success': false,
          'message':
              'user.demasiadosIntentosEsperaMomento'.tr,
        };
      }
      if (response.statusCode >= 500) {
        return {
          'success': false,
          'message': 'wellness.errorServidorIntentaloMas'.tr,
        };
      }
      try {
        final body = jsonDecode(response.body);
        if (body is Map && body['message'] is String) {
          return {'success': false, 'message': body['message']};
        }
      } catch (_) {}
      return null;
    } catch (_) {
      return null;
    }
  }

  // POST /api/User/ValidateEmail
  Future<Map<String, dynamic>?> validateEmail(String email) async {
    try {
      final response = await HttpLogger.post(
        Uri.parse('$_base/User/ValidateEmail'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email}),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // Cambio y restablecimiento de contraseña: ver AuthService
  // (`/api/v1/auth/change-password` y `/api/v1/auth/password-reset/*`).

  // PUT /api/User/UpdateUserInfo
  //
  // Actualiza la información de perfil del usuario autenticado.
  //
  // El campo [image] debe enviarse como string Base64 puro (sin el prefijo
  // `data:image/...;base64,`). Si se quiere "limpiar" la foto basta con
  // enviar un string vacío o `null`.
  //
  // Devuelve siempre un Map con la siguiente forma:
  //   {'success': true,  'data': {...}}            → perfil actualizado OK
  //   {'success': false, 'message': 'Texto...'}    → error con mensaje legible
  Future<Map<String, dynamic>> updateUserInfo({
    required String userId,
    String? dni,
    String? firstName,
    String? lastName,
    String? email,
    String? address,
    String? country,
    GeoLocation? location,
    String? image,
    String? category,
    DateTime? seniority,
    bool? status,
    // Datos personales y deportivos: null = no cambia, vacío = se borra.
    DateTime? birthDate,
    String? gender,
    String? documentType,
    String? phone,
    String? emergencyContactName,
    String? emergencyContactPhone,
    String? dominantHand,
    String? sportAssistant,
    String? club,
    // Tallas y medidas: se envían todas juntas (0 / vacío borran).
    AthleteSizes? sizes,
  }) async {
    try {
      final response = await HttpLogger.put(
        Uri.parse('$_base/User/UpdateUserInfo'),
        headers: {'Content-Type': 'application/json'},
        // El 403 tiene un mensaje propio (abajo): sin el aviso genérico.
        showErrorNotices: false,
        body: jsonEncode({
          'userId': userId,
          if (dni != null) 'dni': dni,
          if (firstName != null) 'firstName': firstName,
          if (lastName != null) 'lastName': lastName,
          if (email != null) 'email': email,
          if (address != null) 'address': address,
          if (country != null) 'country': country,
          // Ubicación del catálogo (ISO 3166 + DIVIPOLA): reemplaza los cuatro campos.
          if (location != null) ...location.toApi(),
          if (image != null) 'image': image,
          if (category != null) 'category': category,
          if (seniority != null) 'seniority': _day(seniority),
          if (birthDate != null) 'birthDate': _day(birthDate),
          if (gender != null) 'gender': gender,
          if (documentType != null) 'documentType': documentType,
          if (phone != null) 'phone': phone,
          if (emergencyContactName != null) 'emergencyContactName': emergencyContactName,
          if (emergencyContactPhone != null) 'emergencyContactPhone': emergencyContactPhone,
          if (dominantHand != null) 'dominantHand': dominantHand,
          if (sportAssistant != null) 'sportAssistant': sportAssistant,
          if (club != null) 'club': club,
          if (sizes != null) ...sizes.toUpdateJson(),
          if (status != null) 'status': status,
        }),
      );

      if (response.statusCode == 200) {
        final body = response.body.isNotEmpty
            ? jsonDecode(response.body) as Map<String, dynamic>
            : <String, dynamic>{};

        // Si la API devuelve explícitamente success=false, lo propagamos.
        if (body['success'] == false) {
          return {
            'success': false,
            'message': body['message'] as String? ??
                'editProfile.noPudoActualizarPerfil'.tr,
          };
        }
        return {'success': true, 'data': body};
      }

      final String message = switch (response.statusCode) {
        400 => 'user.datosEnviadosNoSon'.tr,
        401 => 'user.sesionExpiradaIniciaSesion'.tr,
        // Solo se puede editar el propio perfil (salvo Admin).
        403 => 'user.soloPuedesModificarTu'.tr,
        404 => 'user.usuarioNoEncontrado'.tr,
        413 => 'user.imagenEsDemasiadoGrande'.tr,
        429 => 'wellness.esperaMinutoEIntentalo'.tr,
        >= 500 => 'wellness.errorServidorIntentaloMas'.tr,
        _ => 'user.noPudoActualizarPerfil'.trParams({'a': '${response.statusCode}'}),
      };

      return {'success': false, 'message': message};
    } on SocketException {
      return {
        'success': false,
        'message':
            'wellness.sinConexionInternetComprueba'.tr,
      };
    } catch (_) {
      return {
        'success': false,
        'message': 'user.ocurrioErrorInesperadoIntentalo'.tr,
      };
    }
  }
}
