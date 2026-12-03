import 'package:flutter_test/flutter_test.dart';

import 'package:boccia_coaching_app/core/features/feature_keys.dart';
import 'package:boccia_coaching_app/data/models/app_feature.dart';
import 'package:boccia_coaching_app/data/providers/feature_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('AppFeature lee /v1/features/me con planes que la incluyen', () {
    final f = AppFeature.fromJson({
      'key': FeatureKeys.coachEvalSaremas,
      'role': 'Coach',
      'group': 'Evaluaciones',
      'name': 'Evaluación SAREMAS+',
      'description': '28 lanzamientos',
      'isCore': false,
      'enabled': false,
      'availableIn': [
        {'subscriptionTypeId': 'p2', 'name': 'Premium', 'monthlyPrice': 9.99},
      ],
    });
    expect(f.enabled, isFalse);
    expect(f.availableIn.single.name, 'Premium');
    expect(f.availableIn.single.priceLabel, 'US\$ 9,99 / mes');
  });

  test('Sin cargar no bloquea nada (el servidor tiene la última palabra)', () {
    final provider = FeatureProvider();
    expect(provider.loaded, isFalse);
    expect(provider.isEnabled(FeatureKeys.coachEvalSaremas), isTrue);
    provider.dispose();
  });

  test('Claves por rol', () {
    expect(FeatureKeys.statistics(isAthlete: true), 'athlete.statistics');
    expect(FeatureKeys.statistics(isAthlete: false), 'coach.statistics');
    expect(FeatureKeys.wellness(isAthlete: false), 'coach.wellness.team');
  });
}
