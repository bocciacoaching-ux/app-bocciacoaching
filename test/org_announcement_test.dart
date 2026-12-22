import 'package:boccia_coaching_app/core/services/organization_service.dart';
import 'package:boccia_coaching_app/modules/entity/views/entity_announcements.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('OrgAnnouncement parsea la respuesta del servidor', () {
    final a = OrgAnnouncement.fromJson({
      'announcementId': 'abc',
      'title': 'Entrenamiento cancelado',
      'message': 'El del jueves se cancela por el clima.',
      'audience': 'athletes',
      'sentByName': 'Oscar B',
      'recipients': 7,
      'createdAt': '2026-12-22T10:00:00Z',
    });
    expect(a.id, 'abc');
    expect(a.title, 'Entrenamiento cancelado');
    expect(a.audience, 'athletes');
    expect(a.recipients, 7);
    expect(a.createdAt, isNotNull);
  });

  test('La audiencia se muestra en español', () {
    expect(announcementAudienceLabel('all'), 'Todos');
    expect(announcementAudienceLabel('coaches'), 'Entrenadores');
    expect(announcementAudienceLabel('athletes'), 'Atletas');
    expect(announcementAudienceLabel('otra-cosa'), 'Todos');
  });
}
