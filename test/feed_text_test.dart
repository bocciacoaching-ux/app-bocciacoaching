import 'package:flutter_test/flutter_test.dart';
import 'package:boccia_coaching_app/core/utils/feed_text.dart';

void main() {
  group('feedTagsIn', () {
    test('extrae las etiquetas sin repetir', () {
      expect(
        feedTagsIn('Gran día #BC3 con la #SelecciónAntioquia. #bc3 otra vez, (#Entrenamiento)'),
        ['BC3', 'SelecciónAntioquia', 'Entrenamiento'],
      );
    });

    test('ignora lo que no es etiqueta', () {
      expect(feedTagsIn('Quedamos #1 del torneo'), isEmpty);
      expect(feedTagsIn('Puesto #2027'), isEmpty);
      expect(feedTagsIn('https://ejemplo.com/pagina#seccion'), isEmpty);
      expect(feedTagsIn('correo#etiqueta'), isEmpty);
    });
  });

  group('feedHasMention', () {
    test('exige la mención completa', () {
      expect(feedHasMention('Felicitaciones a @Laura Gómez por su oro', 'Laura Gómez'), isTrue);
      expect(feedHasMention('gracias @laura gómez!', 'Laura Gómez'), isTrue);
      expect(feedHasMention('Hola @Anabel', 'Ana'), isFalse);
      expect(feedHasMention('Hola @Anabel y @Ana.', 'Ana'), isTrue);
      expect(feedHasMention('Laura Gómez sin arroba', 'Laura Gómez'), isFalse);
    });
  });

  group('parseFeedText', () {
    test('separa texto, menciones y etiquetas', () {
      final parts = parseFeedText(
        'Felicitaciones a @Laura Gómez por su oro #BC2',
        mentions: {'Laura Gómez': 'u1'},
      );
      expect(parts.map((p) => p.kind), [
        FeedSegmentKind.text,
        FeedSegmentKind.mention,
        FeedSegmentKind.text,
        FeedSegmentKind.tag,
      ]);
      expect(parts[1].text, '@Laura Gómez');
      expect(parts[1].userId, 'u1');
      expect(parts[3].text, '#BC2');
      expect(parts[3].tag, 'BC2');
      // Los trozos reconstruyen el texto original.
      expect(parts.map((p) => p.text).join(), 'Felicitaciones a @Laura Gómez por su oro #BC2');
    });

    test('prefiere el nombre más largo', () {
      final parts = parseFeedText('Hola @Ana María y @Ana', mentions: {'Ana': 'a', 'Ana María': 'am'});
      final mentions = parts.where((p) => p.kind == FeedSegmentKind.mention).toList();
      expect(mentions.map((m) => m.userId), ['am', 'a']);
    });

    test('sin menciones conocidas deja el @ como texto', () {
      final parts = parseFeedText('Hola @Alguien');
      expect(parts, hasLength(1));
      expect(parts.single.kind, FeedSegmentKind.text);
    });
  });

  group('feedMentionQueryAt', () {
    test('detecta lo escrito después del @', () {
      const text = 'Gracias @lau';
      final q = feedMentionQueryAt(text, text.length);
      expect(q?.query, 'lau');
      expect(q?.start, 8);
    });

    test('admite un espacio en el nombre, no dos', () {
      expect(feedMentionQueryAt('@Laura Gó', 9)?.query, 'Laura Gó');
      expect(feedMentionQueryAt('@Laura Gómez por', 16), isNull);
    });

    test('no confunde un correo ni otra línea', () {
      expect(feedMentionQueryAt('ana@correo', 10), isNull);
      expect(feedMentionQueryAt('@ana\nhola', 9), isNull);
      expect(feedMentionQueryAt('sin arroba', 10), isNull);
    });
  });
}
