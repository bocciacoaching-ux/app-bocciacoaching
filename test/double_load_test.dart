import 'package:flutter_test/flutter_test.dart';
import 'package:boccia_coaching_app/data/models/double_load.dart';

void main() {
  test('día con la Selección: bloqueado hasta que se aprueba', () {
    final d = DoubleLoadDay.fromJson({
      'day': 'martes',
      'date': '2026-12-15T00:00:00',
      'nationalTeamId': 'n1',
      'nationalTeamName': 'Selección Colombia',
      'detail': 'Sesión de la Selección',
      'status': 'sin_pedir',
    });
    expect(d.blocked, isTrue);
    expect(d.date!.day, 15);

    final pending = DoubleLoadDay.fromJson({'day': 'martes', 'status': 'pendiente', 'requestId': 'r1'});
    expect(pending.pending, isTrue);
    expect(pending.blocked, isTrue);

    final ok = DoubleLoadDay.fromJson({'day': 'martes', 'status': 'aprobada'});
    expect(ok.blocked, isFalse);
  });

  test('bandeja: recibidas, enviadas y pendientes', () {
    final inbox = DoubleLoadInbox.fromJson({
      'incoming': [
        {'requestId': 'a', 'status': 'pendiente', 'requesterTeamLevel': 'regional', 'canDecide': true},
      ],
      'outgoing': [],
      'pendingIncoming': 1,
    });
    expect(inbox.incoming.single.canDecide, isTrue);
    expect(inbox.incoming.single.levelLabel, 'Regional');
    expect(inbox.pendingIncoming, 1);
    expect(inbox.outgoing, isEmpty);
  });
}
