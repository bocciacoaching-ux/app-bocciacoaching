import 'package:flutter_test/flutter_test.dart';
import 'package:boccia_coaching_app/core/services/geo_service.dart';

void main() {
  final pattern = GeoService.municipalityCodePattern;

  test('reconoce los códigos de municipio de todos los países', () {
    for (final code in [
      '23001', // Colombia, DIVIPOLA
      '3550308', // Brasil, IBGE
      '82084270', // Argentina, INDEC
      'CL13101', // Chile
      'PE150122', // Perú
      'VE0101', // Venezuela
      'MX19039', // México
      'EC170', // Prefijo + 3 dígitos (países nuevos)
      'CA2466023', // Canadá, CSDUID de 7 dígitos
      'GB108012', // Reino Unido, GSS en 6 dígitos
      'CH6621', // Suiza, número BFS
    ]) {
      expect(pattern.hasMatch(code), isTrue, reason: code);
    }
  });

  test('no confunde países ni subdivisiones con municipios', () {
    for (final code in ['CO', 'COL', 'CO-COR', 'MX-CMX', '1234', 'CL12', 'PE15012201', '123456']) {
      expect(pattern.hasMatch(code), isFalse, reason: code);
    }
  });
}
