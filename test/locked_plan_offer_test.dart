import 'package:boccia_coaching_app/core/features/feature_keys.dart';
import 'package:boccia_coaching_app/core/features/plan_sales.dart';
import 'package:boccia_coaching_app/data/models/app_feature.dart';
import 'package:boccia_coaching_app/data/providers/feature_provider.dart';
import 'package:boccia_coaching_app/shared/widgets/locked_plan_offer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Features extends FeatureProvider {
  static const _saremas = AppFeature(
    key: FeatureKeys.coachEvalSaremas,
    role: 'Coach',
    group: 'Evaluaciones',
    name: 'Evaluación SAREMAS+',
    description: 'Califica los 28 lanzamientos',
    isCore: false,
    enabled: false,
    availableIn: [
      FeaturePlan(subscriptionTypeId: 'free', name: 'Gratis', monthlyPrice: 0, isDefault: true),
      FeaturePlan(subscriptionTypeId: 'plus', name: 'Entrenador Plus', monthlyPrice: 9.99, monthlyPriceCop: 39900),
      FeaturePlan(subscriptionTypeId: 'pro', name: 'Entrenador Pro', monthlyPrice: 19.99),
    ],
  );

  @override
  AppFeature? feature(String key) => _saremas;
}

void main() {
  tearDown(() => debugPlanSales = null);

  Future<void> pump(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider<FeatureProvider>(
      create: (_) => _Features(),
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: LockedPlanOffer(
              featureKey: FeatureKeys.coachEvalSaremas,
              dismissLabel: 'Ahora no',
              onDismiss: () {},
            ),
          ),
        ),
      ),
    ));
  }

  for (final size in const [Size(320, 700), Size(834, 1112), Size(1440, 900)]) {
    testWidgets('en la web ofrece los planes de pago con su costo (${size.width.toInt()})', (tester) async {
      debugPlanSales = true;
      await pump(tester, size);
      expect(find.text('Gratis'), findsNothing);
      expect(find.text('39.900 COP'), findsOneWidget);
      expect(find.text('19,99 USD'), findsOneWidget);
      expect(find.text('Comprar Entrenador Plus'), findsOneWidget);

      await tester.tap(find.text('Entrenador Pro'));
      await tester.pump();
      expect(find.text('Comprar Entrenador Pro'), findsOneWidget);
    });
  }

  testWidgets('en la app instalada solo informa: sin precios ni compra', (tester) async {
    debugPlanSales = false;
    await pump(tester, const Size(390, 844));
    expect(find.textContaining('no está incluida'), findsOneWidget);
    expect(find.textContaining('COP'), findsNothing);
    expect(find.textContaining('Comprar'), findsNothing);
    expect(find.text('Ahora no'), findsOneWidget);
  });
}
