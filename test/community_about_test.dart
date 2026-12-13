import 'package:boccia_coaching_app/data/models/community_about.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lee el perfil y la visibilidad solo cuando llega', () {
    final a = CommunityAbout.fromJson({
      'isMe': false,
      'intro': {'headline': 'Entrenador', 'bio': 'Hola', 'yearsExperience': 12, 'languages': 'Español'},
      'achievements': [
        {'itemId': '1', 'kind': 'achievement', 'category': 'silver', 'title': 'Subcampeón', 'organization': 'Nacional', 'place': 'Cali', 'startYear': 2023},
      ],
      'experience': [
        {'itemId': '2', 'kind': 'experience', 'title': 'Entrenador', 'organization': 'Córdoba', 'startYear': 2019, 'visibility': 'team'},
      ],
    });
    expect(a.hasContent, isTrue);
    expect(a.intro!.visibility, isNull);
    expect(a.intro!.facts.map((f) => f.$2), ['12 años de experiencia', 'Español']);
    expect(a.achievements.single.category, AchievementCategory.silver);
    expect(a.achievements.single.subtitle(2026), 'Nacional · Cali · 2023');
    expect(a.experience.single.visibility, ProfileVisibility.team);
    expect(a.experience.single.subtitle(2026), 'Córdoba · 2019 – actual · 7 años');
  });

  test('experiencia terminada y perfil vacío', () {
    const e = CommunityItem(kind: 'experience', title: 'Asistente', organization: 'Liga', startYear: 2016, endYear: 2019);
    expect(e.subtitle(2026), 'Liga · 2016 – 2019');
    expect(CommunityAbout.fromJson({'intro': null}).hasContent, isFalse);
    expect(CommunityAbout.fromJson({'intro': {'visibility': 'private'}}).hasContent, isFalse);
  });

  test('al guardar un logro no se envía año de fin y un valor raro de visibilidad cae en Todos', () {
    const a = CommunityItem(kind: 'achievement', category: AchievementCategory.gold, title: 'Oro', startYear: 2025, endYear: 2026);
    final j = a.toJson();
    expect(j['endYear'], isNull);
    expect(j['category'], 'gold');
    expect(j['visibility'], 'public');
    expect(ProfileVisibility.parse('raro'), ProfileVisibility.public);
    const e = CommunityItem(kind: 'experience', title: 'Cargo', visibility: ProfileVisibility.private);
    expect(e.toJson()['category'], isNull);
    expect(e.toJson()['visibility'], 'private');
  });

  test('logros de sus deportistas: medallero, detalle y ocultos', () {
    final a = CommunityAbout.fromJson({
      'isMe': true,
      'athletes': {
        'visibility': 'followers',
        'gold': 1,
        'tournaments': 1,
        'items': [
          {
            'achievementId': 'x',
            'athleteId': 'c',
            'athleteName': 'Cristian A.',
            'tournament': 'Copa Andina',
            'eventDate': '2026-12-10T00:00:00',
            'level': 'internacional',
            'medal': 'oro',
            'category': 'BC2',
            'modality': 'individual',
            'location': 'Lima',
            'teamName': 'Selección Colombia',
            'otherCoaches': ['Laura M.'],
          },
          {'achievementId': 'y', 'athleteName': 'Kevin', 'tournament': 'Abierto', 'medal': 'bronce', 'hidden': true},
        ],
      },
    });
    final g = a.athletes!;
    expect(g.visibility, ProfileVisibility.followers);
    expect(g.items.first.medalEmoji, '🥇');
    expect(g.items.first.levelLabel, 'Internacional');
    expect(g.items.first.detail, 'BC2 individual · Lima · dic 2026 · con Selección Colombia');
    expect(g.items.first.otherCoaches, ['Laura M.']);
    expect(g.items.last.hidden, isTrue);
    expect(a.hasContent, isTrue);

    final onlyHidden = CommunityAbout.fromJson({
      'athletes': {
        'items': [
          {'achievementId': 'y', 'tournament': 'Abierto', 'hidden': true},
        ],
      },
    });
    expect(onlyHidden.hasContent, isFalse);
  });
}
