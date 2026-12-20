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
    if (v.isEmpty) return 'Introduce tu correo electrónico';
    if (v.contains(' ')) return 'El correo no puede tener espacios';
    if (!isEmail(v)) return 'Revisa el correo: debe ser como nombre@dominio.com';
    return null;
  }

  /// Contraseña para iniciar sesión: solo obligatoria. Las cuentas antiguas
  /// pueden tener contraseñas que no cumplen la política actual.
  static String? loginPassword(String? value) {
    if (value == null || value.isEmpty) return 'Introduce tu contraseña';
    return null;
  }

  static bool passwordHasLength(String v) =>
      v.length >= passwordMinLength && v.length <= passwordMaxLength;
  static bool passwordHasLetter(String v) => _letter.hasMatch(v);
  static bool passwordHasNumber(String v) => _digit.hasMatch(v);

  /// Contraseña nueva (registro, cambio o restablecimiento).
  static String? newPassword(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Crea una contraseña';
    if (v.length < passwordMinLength) {
      return 'Debe tener al menos $passwordMinLength caracteres';
    }
    if (v.length > passwordMaxLength) {
      return 'Debe tener como máximo $passwordMaxLength caracteres';
    }
    if (!passwordHasLetter(v)) return 'Incluye al menos una letra';
    if (!passwordHasNumber(v)) return 'Incluye al menos un número';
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

  static String? required(String? value, [String fieldName = 'Este campo']) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName es obligatorio';
    }
    return null;
  }

  /// Nombre completo: al menos 2 letras, sin números.
  static String? fullName(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Escribe tu nombre';
    if (v.length < 2) return 'El nombre es muy corto';
    if (v.length > 100) return 'El nombre es muy largo';
    if (_digit.hasMatch(v)) return 'El nombre no debe tener números';
    return null;
  }

  static String? confirmPassword(String? value, String password) {
    if (value == null || value.isEmpty) {
      return 'Confirma tu contraseña';
    }
    if (value != password) {
      return 'Las contraseñas no coinciden';
    }
    return null;
  }
}
