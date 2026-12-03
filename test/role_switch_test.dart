import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boccia_coaching_app/core/auth/token_store.dart';
import 'package:boccia_coaching_app/core/constants/app_constants.dart';
import 'package:boccia_coaching_app/core/services/auth_service.dart';
import 'package:boccia_coaching_app/data/providers/session_provider.dart';

String _jwt(Object role) {
  String enc(Map<String, dynamic> m) =>
      base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  final exp = DateTime.now()
          .add(const Duration(minutes: 15))
          .millisecondsSinceEpoch ~/
      1000;
  return '${enc({'alg': 'HS256'})}.'
      '${enc({'sub': 'user-1', 'role': role, 'exp': exp})}.firma';
}

Future<void> _startWithRoles(Object role) async {
  final store = MemoryTokenStore();
  final now = DateTime.now().toUtc();
  store.values.addAll({
    TokenKeys.accessToken: _jwt(role),
    TokenKeys.refreshToken: 'r1',
    TokenKeys.accessTokenExpiresAt:
        now.add(const Duration(minutes: 15)).toIso8601String(),
    TokenKeys.refreshTokenExpiresAt:
        now.add(const Duration(days: 14)).toIso8601String(),
  });
  await AuthService.resetForTesting(store: store);
  await AuthService.instance.init(store: store);
  await AuthService.ready;
}

Map<String, dynamic> _user(String rolId) => {
      'userId': 'user-1',
      'firstName': 'Ana',
      'lastName': 'Gómez',
      'email': 'ana@b.com',
      'rolId': rolId,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() async => AuthService.resetForTesting());

  test('con un solo rol no se puede cambiar', () async {
    await _startWithRoles('Coach');
    final session = SessionProvider();
    await session.saveSession(_user(AppConstants.roleCoachId));
    expect(session.availableRoleIds, [AppConstants.roleCoachId]);
    expect(session.canSwitchRole, isFalse);
    expect(await session.switchRole(AppConstants.roleAthleteId), isFalse);
  });

  test('con entrenador y deportista cambia y recuerda el rol', () async {
    await _startWithRoles(['Coach', 'Athlete']);
    final session = SessionProvider();
    await session.saveSession(_user(AppConstants.roleCoachId));
    expect(session.availableRoleIds,
        [AppConstants.roleCoachId, AppConstants.roleAthleteId]);

    expect(await session.switchRole(AppConstants.roleAthleteId), isTrue);
    expect(session.session!.isAthlete, isTrue);

    // Nuevo inicio de sesion: el backend devuelve Coach, se abre como
    // deportista porque fue el ultimo rol elegido.
    final other = SessionProvider();
    await other.saveSession(_user(AppConstants.roleCoachId));
    expect(other.session!.isAthlete, isTrue);
  });
}
