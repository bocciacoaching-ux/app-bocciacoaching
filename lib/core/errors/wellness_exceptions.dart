/// Errores tipados de los endpoints de bienestar. [message] es siempre el
/// `message` del backend cuando existe, para mostrarlo tal cual.
sealed class WellnessException implements Exception {
  final String message;
  final int? statusCode;
  const WellnessException(this.message, {this.statusCode});

  @override
  String toString() => '$runtimeType($statusCode): $message';
}

/// 409: el atleta ya respondio el cuestionario de hoy.
class WellnessAlreadySubmitted extends WellnessException {
  const WellnessAlreadySubmitted(super.message) : super(statusCode: 409);
}

/// 403: sin permiso (p. ej. no es el entrenador del equipo).
class WellnessForbidden extends WellnessException {
  const WellnessForbidden(super.message) : super(statusCode: 403);
}

/// 404: el registro no existe (p. ej. el atleta aun no respondio hoy).
class WellnessNotFound extends WellnessException {
  const WellnessNotFound(super.message) : super(statusCode: 404);
}

/// 400: datos invalidos. [fieldErrors] viene de `data` (`{campo: [errores]}`)
/// con las claves normalizadas en minusculas y sin separadores.
class WellnessValidation extends WellnessException {
  final Map<String, List<String>> fieldErrors;
  const WellnessValidation(super.message, {this.fieldErrors = const {}})
      : super(statusCode: 400);

  /// Errores del campo [field] (`musclePain`, `MusclePain`...).
  List<String> errorsFor(String field) =>
      fieldErrors[field.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toLowerCase()] ??
      const [];
}

/// Sin conexion, error del servidor (5xx), sesion expirada (401 que el
/// interceptor no pudo renovar) u otra respuesta inesperada.
class WellnessNetworkError extends WellnessException {
  const WellnessNetworkError(super.message, {super.statusCode});
}
