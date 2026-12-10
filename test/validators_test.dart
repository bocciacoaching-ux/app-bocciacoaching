import 'package:flutter_test/flutter_test.dart';
import 'package:boccia_coaching_app/core/utils/validators.dart';

void main() {
  group('Validators.email', () {
    test('acepta correos válidos e ignora espacios a los lados', () {
      expect(Validators.email('ana@correo.com'), isNull);
      expect(Validators.email('  ana.gonzalez+boccia@liga.org.co '), isNull);
    });

    test('rechaza correos incompletos', () {
      expect(Validators.email(''), isNotNull);
      expect(Validators.email('ana@'), isNotNull);
      expect(Validators.email('ana@correo'), isNotNull);
      expect(Validators.email('ana correo@x.com'), isNotNull);
    });
  });

  group('Validators.loginPassword', () {
    test('solo exige que no esté vacía (cuentas antiguas)', () {
      expect(Validators.loginPassword(''), isNotNull);
      expect(Validators.loginPassword('abc'), isNull);
    });
  });

  group('Validators.newPassword (igual que PasswordPolicy de la API)', () {
    test('acepta 8+ caracteres con letra y número, con o sin símbolos', () {
      expect(Validators.newPassword('boccia2026'), isNull);
      expect(Validators.newPassword('Boccia#2026!'), isNull);
    });

    test('rechaza cortas, sin letra o sin número', () {
      expect(Validators.newPassword('abc123'), isNotNull);
      expect(Validators.newPassword('12345678'), isNotNull);
      expect(Validators.newPassword('solamenteletras'), isNotNull);
      expect(Validators.newPassword('a1' * 65), isNotNull);
    });

    test('la fuerza es 0–1 si no cumple y 1–4 si cumple', () {
      expect(Validators.passwordStrength(''), 0);
      expect(Validators.passwordStrength('abc'), lessThanOrEqualTo(1));
      expect(Validators.passwordStrength('Boccia#2026!'), 4);
    });
  });

  group('Validators.fullName', () {
    test('exige al menos 2 caracteres y sin números', () {
      expect(Validators.fullName('Ana González'), isNull);
      expect(Validators.fullName('A'), isNotNull);
      expect(Validators.fullName('Ana 2'), isNotNull);
    });
  });
}
