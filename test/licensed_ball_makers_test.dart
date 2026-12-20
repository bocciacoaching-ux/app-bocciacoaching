import 'package:flutter_test/flutter_test.dart';
import 'package:boccia_coaching_app/data/models/boccia_ball.dart';

void main() {
  test('reconoce las marcas con licencia aunque se escriban distinto', () {
    expect(licensedMakerFor('Handi Life Sport')?.name, 'Handi Life Sport');
    expect(licensedMakerFor('handilifesport')?.name, 'Handi Life Sport');
    expect(licensedMakerFor('Poly Sports')?.name, 'PolySports');
    expect(licensedMakerFor('Bom de Bocha Esportes')?.name, 'Bom de Bocha');
    expect(licensedMakerFor('Prodigy Frontier')?.name, 'Tutti per Tutti / Prodigy Frontier');
  });

  test('las marcas sin licencia no se reconocen', () {
    expect(licensedMakerFor('Gravity'), isNull);
    expect(licensedMakerFor('Genérica'), isNull);
    expect(licensedMakerFor(''), isNull);
    expect(licensedMakerFor(null), isNull);
  });

  test('las sugerencias son las 9 marcas con licencia', () {
    expect(ballBrandSuggestions, hasLength(9));
    for (final b in ballBrandSuggestions) {
      expect(licensedMakerFor(b)?.name, b);
    }
  });
}
