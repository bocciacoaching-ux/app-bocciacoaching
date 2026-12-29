import 'package:boccia_coaching_app/core/services/plan_payment_service.dart';
import 'package:boccia_coaching_app/modules/shared/views/plan_payment_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Montos', () {
    test('formatea pesos y dólares', () {
      expect(formatMoney(4000000, 'COP'), '40.000 COP');
      expect(formatMoney(999, 'USD'), '9,99 USD');
      expect(formatMoney(12345600, 'COP'), '123.456 COP');
    });

    test('lee lo que escribe el usuario', () {
      expect(parseAmount('40.000', 'COP'), 40000);
      expect(parseAmount('\$ 40000', 'COP'), 40000);
      expect(parseAmount('9,99', 'USD'), 9.99);
      expect(parseAmount('9.99', 'USD'), 9.99);
      expect(parseAmount('', 'COP'), isNull);
    });
  });

  test('precio en pesos si el plan lo tiene; si no, en dólares, y solo planes del rol', () {
    final d = MyPlanPayments.fromJson({
      'plans': [
        {'subscriptionTypeId': 'c', 'name': 'Entrenador Plus', 'audience': 'coach', 'monthlyPriceInCents': 999,
          'annualPriceInCents': 9990, 'monthlyPriceCopInCents': 3990000, 'annualPriceCopInCents': 39900000,
          'features': ['coach.statistics']},
        {'subscriptionTypeId': 'a', 'name': 'Atleta Plus', 'audience': 'athlete', 'monthlyPriceInCents': 499, 'annualPriceInCents': 4990},
      ],
    });
    final coach = d.forRole(isAthlete: false).plans.single;
    expect(coach.priceLabel('monthly', 'COP'), '39.900 COP');
    expect(coach.priceLabel('annual', 'USD'), '99,90 USD');
    expect(coach.features, ['coach.statistics']);
    final athlete = d.forRole(isAthlete: true).plans.single;
    expect(athlete.name, 'Atleta Plus');
    expect(athlete.priceIn('monthly', 'COP'), isNull);
    expect(athlete.priceLabel('monthly', 'COP'), '4,99 USD');
  });

  test('lee el estado de los pagos y sabe si puede pagar', () {
    final d = MyPlanPayments.fromJson({
      'currentPlanName': 'Pro',
      'currentPlanId': 'p1',
      'plans': [
        {'subscriptionTypeId': 'p1', 'name': 'Pro', 'monthlyPriceInCents': 999, 'annualPriceInCents': 9990},
      ],
      'methods': [
        {'key': 'nequi', 'name': 'Nequi', 'details': '300 000 0000', 'link': '', 'currency': 'COP'},
      ],
      'pending': {
        'manualPaymentId': 'm1',
        'planName': 'Pro',
        'period': 'annual',
        'methodName': 'Nequi',
        'amountInCents': 40000000,
        'currency': 'COP',
        'status': 'pending',
        'submittedAt': '2026-12-21T21:00:00Z',
      },
    });
    expect(d.plans.single.annualFreeMonths, 2);
    expect(d.methods.single.link, isNull);
    expect(d.pending!.amountLabel, '400.000 COP');
    expect(d.pending!.periodLabel, 'anual');
    expect(d.canPay, isFalse, reason: 'ya hay un pago en revisión');
  });
}
