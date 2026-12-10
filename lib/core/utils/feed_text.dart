/// Reglas de texto de la comunidad: etiquetas (#) y menciones (@).
///
/// Son las mismas que aplica la API (`FeedText` en FeedService.Social.cs):
/// una etiqueta es "#" seguido de 2 a 50 letras, números o "_" (no solo
/// números); una mención es "@" seguido del nombre completo de la persona.
library;

final RegExp _tagPattern = RegExp(
  r'(?<![\p{L}\p{N}_&/#])#([\p{L}\p{N}_]{2,50})(?![\p{L}\p{N}_])',
  unicode: true,
);
final RegExp _wordChar = RegExp(r'[\p{L}\p{N}]', unicode: true);
final RegExp _onlyDigits = RegExp(r'^[0-9]+$');

enum FeedSegmentKind { text, mention, tag }

/// Trozo de un texto: normal, mención (con [userId]) o etiqueta (con [tag], sin "#").
class FeedSegment {
  final FeedSegmentKind kind;
  final String text;
  final String? userId;
  final String? tag;

  const FeedSegment.text(this.text)
      : kind = FeedSegmentKind.text,
        userId = null,
        tag = null;
  const FeedSegment.mention(this.text, String this.userId)
      : kind = FeedSegmentKind.mention,
        tag = null;
  const FeedSegment.tag(this.text, String this.tag)
      : kind = FeedSegmentKind.tag,
        userId = null;

  @override
  String toString() => '${kind.name}($text)';
}

/// Posiciones de "@[name]" en [text] como mención completa (no como inicio
/// de otro nombre: "@Ana" no coincide con "@Anabel").
List<int> feedMentionStarts(String text, String name) {
  final clean = name.trim();
  if (text.isEmpty || clean.isEmpty) return const [];
  final haystack = text.toLowerCase();
  final needle = '@${clean.toLowerCase()}';
  // Si pasar a minúsculas cambia el largo (caso raro), no se puede ubicar con seguridad.
  if (haystack.length != text.length) return const [];
  final out = <int>[];
  var from = 0;
  while (from < haystack.length) {
    final i = haystack.indexOf(needle, from);
    if (i < 0) break;
    final end = i + needle.length;
    if (end >= text.length || !_wordChar.hasMatch(text[end])) out.add(i);
    from = i + 1;
  }
  return out;
}

bool feedHasMention(String text, String name) => feedMentionStarts(text, name).isNotEmpty;

/// Etiquetas del texto (como se escribieron, sin "#"), sin repetir.
List<String> feedTagsIn(String text) {
  final seen = <String>{};
  final out = <String>[];
  for (final m in _tagPattern.allMatches(text)) {
    final tag = m.group(1)!;
    if (_onlyDigits.hasMatch(tag)) continue;
    if (seen.add(tag.toLowerCase())) out.add(tag);
  }
  return out;
}

class _Hit {
  final int start;
  final int end;
  final FeedSegment segment;
  const _Hit(this.start, this.end, this.segment);
}

/// Divide [text] en trozos normales, menciones y etiquetas.
/// [mentions] relaciona el nombre escrito ("Laura Gómez") con su usuario.
List<FeedSegment> parseFeedText(String text, {Map<String, String> mentions = const {}}) {
  if (text.isEmpty) return const [];
  final hits = <_Hit>[];
  if (text.contains('@')) {
    // Primero los nombres largos: "@Ana María" antes que "@Ana".
    final names = mentions.keys.where((n) => n.trim().isNotEmpty).toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final name in names) {
      final length = name.trim().length + 1;
      for (final start in feedMentionStarts(text, name)) {
        hits.add(_Hit(start, start + length,
            FeedSegment.mention(text.substring(start, start + length), mentions[name]!)));
      }
    }
  }
  if (text.contains('#')) {
    for (final m in _tagPattern.allMatches(text)) {
      final tag = m.group(1)!;
      if (_onlyDigits.hasMatch(tag)) continue;
      hits.add(_Hit(m.start, m.end, FeedSegment.tag(text.substring(m.start, m.end), tag)));
    }
  }
  if (hits.isEmpty) return [FeedSegment.text(text)];
  hits.sort((a, b) => a.start != b.start ? a.start.compareTo(b.start) : b.end.compareTo(a.end));
  final out = <FeedSegment>[];
  var cursor = 0;
  for (final h in hits) {
    if (h.start < cursor) continue; // se solapa con uno anterior
    if (h.start > cursor) out.add(FeedSegment.text(text.substring(cursor, h.start)));
    out.add(h.segment);
    cursor = h.end;
  }
  if (cursor < text.length) out.add(FeedSegment.text(text.substring(cursor)));
  return out;
}

/// Lo que se está escribiendo después de un "@" justo antes del cursor, o
/// null si el cursor no está en una mención. Admite un espacio ("@Laura Gó").
({int start, String query})? feedMentionQueryAt(String text, int cursor) {
  if (cursor < 0 || cursor > text.length) return null;
  var spaces = 0;
  for (var i = cursor - 1; i >= 0 && cursor - i <= 40; i--) {
    final ch = text[i];
    if (ch == '\n') return null;
    if (ch == '@') {
      // Debe empezar una palabra: no es un correo ("ana@correo.com").
      if (i > 0 && _wordChar.hasMatch(text[i - 1])) return null;
      final query = text.substring(i + 1, cursor);
      if (query.startsWith(' ') || query.endsWith('  ')) return null;
      return (start: i, query: query);
    }
    if (ch == ' ') {
      spaces++;
      if (spaces > 1) return null;
    }
  }
  return null;
}
