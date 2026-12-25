import 'package:boccia_coaching_app/core/utils/person_name.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('separa nombres y apellidos como la API', () {
    final cases = {
      'Ana': ('Ana', ''),
      'Ana González': ('Ana', 'González'),
      '  ana   gonzález ': ('ana', 'gonzález'),
      'Juan Pérez Gómez': ('Juan', 'Pérez Gómez'),
      'María José Pérez': ('María José', 'Pérez'),
      'Juan Carlos Pérez Gómez': ('Juan Carlos', 'Pérez Gómez'),
      'Juan de la Cruz Pérez': ('Juan', 'de la Cruz Pérez'),
      'María del Carmen Rojas': ('María del Carmen', 'Rojas'),
      'Ana María de los Ríos Mejía': ('Ana María', 'de los Ríos Mejía'),
    };
    cases.forEach((full, want) {
      final r = splitPersonName(full);
      expect((r.first, r.last), want, reason: full);
    });
  });
}
