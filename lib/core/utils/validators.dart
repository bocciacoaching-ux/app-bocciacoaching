import 'package:get/get.dart';

/// Validadores reutilizables para formularios.
///
/// Las reglas de contraseña replican la `PasswordPolicy` de la API
/// (8–128 caracteres, al menos una letra y un número; se permiten símbolos).
abstract final class Validators {
  static const int passwordMinLength = 8;
  static const int passwordMaxLength = 128;

  static final RegExp _emailRegex =
      RegExp(r"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}$");
  static final RegExp _letter = RegExp(r'[A-Za-zÀ-ÖØ-öø-ÿ]');
  static final RegExp _digit = RegExp(r'[0-9]');

  /// true si [value] (sin espacios a los lados) tiene forma de correo.
  static bool isEmail(String? value) {
    final v = value?.trim() ?? '';
    return v.length <= 254 && _emailRegex.hasMatch(v);
  }

  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'validators.introduceTuCorreoElectronico'.tr;
    if (v.contains(' ')) return 'validators.correoNoPuedeTener'.tr;
    if (!isEmail(v)) return 'validators.formato'.tr;
    return null;
  }

  /// Contraseña para iniciar sesión: solo obligatoria. Las cuentas antiguas
  /// pueden tener contraseñas que no cumplen la política actual.
  static String? loginPassword(String? value) {
    if (value == null || value.isEmpty) return 'validators.introduceTuContrasena'.tr;
    return null;
  }

  static bool passwordHasLength(String v) =>
      v.length >= passwordMinLength && v.length <= passwordMaxLength;
  static bool passwordHasLetter(String v) => _letter.hasMatch(v);
  static bool passwordHasNumber(String v) => _digit.hasMatch(v);

  /// Contraseña nueva (registro, cambio o restablecimiento).
  static String? newPassword(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'validators.creaContrasena'.tr;
    if (v.length < passwordMinLength) {
      return 'validators.debeTenerMenosCaracteres'.trParams({'a': '$passwordMinLength'});
    }
    if (v.length > passwordMaxLength) {
      return 'validators.debeTenerComoMaximo'.trParams({'a': '$passwordMaxLength'});
    }
    if (!passwordHasLetter(v)) return 'validators.incluyeMenosLetra'.tr;
    if (!passwordHasNumber(v)) return 'validators.incluyeMenosNumero'.tr;
    return null;
  }

  /// Fuerza orientativa de 0 a 4 (solo para el medidor visual).
  static int passwordStrength(String v) {
    if (v.isEmpty) return 0;
    var score = 0;
    if (v.length >= passwordMinLength) score++;
    if (v.length >= 12) score++;
    if (passwordHasLetter(v) && passwordHasNumber(v)) score++;
    final mixedCase =
        RegExp(r'[A-Z]').hasMatch(v) && RegExp(r'[a-z]').hasMatch(v);
    if (mixedCase || RegExp(r'[^A-Za-z0-9]').hasMatch(v)) {
      score++;
    }
    return newPassword(v) == null ? score.clamp(1, 4) : score.clamp(0, 1);
  }

  /// Compatibilidad: validador antiguo de contraseña nueva.
  static String? password(String? value) => newPassword(value);

  static String? required(String? value, [String? fieldName]) {
    if (value == null || value.trim().isEmpty) {
      return 'validators.esObligatorio'.trParams({'a': fieldName ?? 'va.esteCampo'.tr});
    }
    return null;
  }

  /// Nombre completo: al menos 2 letras, sin números.
  static String? fullName(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'validators.escribeTuNombre'.tr;
    if (v.length < 2) return 'validators.nombreEsMuyCorto'.tr;
    if (v.length > 100) return 'validators.nombreEsMuyLargo'.tr;
    if (_digit.hasMatch(v)) return 'validators.nombreNoDebeTener'.tr;
    return null;
  }

  static String? lastName(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'validators.escribeTuApellido'.tr;
    if (v.length < 2) return 'validators.apellidoMuyCorto'.tr;
    if (v.length > 100) return 'validators.apellidoMuyLargo'.tr;
    if (_digit.hasMatch(v)) return 'validators.apellidoSinNumeros'.tr;
    return null;
  }

  static String? confirmPassword(String? value, String password) {
    if (value == null || value.isEmpty) {
      return 'register.confirmaTuContrasena'.tr;
    }
    if (value != password) {
      return 'register.contrasenasNoCoinciden'.tr;
    }
    return null;
  }
}
