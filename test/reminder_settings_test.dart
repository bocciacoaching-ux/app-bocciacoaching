import 'package:boccia_coaching_app/core/services/reminder_settings_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lee y escribe las preferencias de recordatorios', () {
    final r = ReminderSettings.fromJson({'sessionReminders': false, 'wellnessReminders': true, 'wellnessHour': 6});
    expect(r.sessionReminders, isFalse);
    expect(r.wellnessHour, 6);
    expect(r.toJson(), {'sessionReminders': false, 'wellnessReminders': true, 'wellnessHour': 6});

    // Valores por defecto y hora fuera de rango.
    final d = ReminderSettings.fromJson(const {});
    expect(d.sessionReminders, isTrue);
    expect(d.wellnessReminders, isTrue);
    expect(d.wellnessHour, 7);
    expect(ReminderSettings.fromJson({'wellnessHour': 30}).wellnessHour, 23);

    final c = d.copyWith(wellnessHour: 5, wellnessReminders: false);
    expect(c.wellnessHour, 5);
    expect(c.wellnessReminders, isFalse);
    expect(c.sessionReminders, isTrue);
  });
}
