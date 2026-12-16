import 'package:boccia_coaching_app/core/services/register_draft.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('se guarda, se recupera y vence a los 30 minutos', () async {
    SharedPreferences.setMockInitialValues({});
    final sent = DateTime.utc(2026, 12, 16, 16, 0);
    final d = RegisterDraft(email: 'camilo+1@gmail.com', role: 'Deportista', inviteToken: 'abc', sentAt: sent);
    final back = RegisterDraft.fromJson(d.toJson())!;
    expect(back.email, 'camilo+1@gmail.com');
    expect(back.inviteToken, 'abc');
    expect(back.isFresh(sent.add(const Duration(minutes: 29))), isTrue);
    expect(back.isFresh(sent.add(const Duration(minutes: 31))), isFalse);

    await RegisterDraft.save(RegisterDraft(email: 'a@b.co', sentAt: DateTime.now()));
    expect((await RegisterDraft.load())?.email, 'a@b.co');
    await RegisterDraft.clear();
    expect(await RegisterDraft.load(), isNull);
  });

  test('un borrador sin correo no sirve', () {
    expect(RegisterDraft.fromJson({'email': ' ', 'sentAt': '2026-12-16T10:00:00Z'}), isNull);
  });
}
