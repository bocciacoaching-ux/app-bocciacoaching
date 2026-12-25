/// Separa un nombre completo en nombres y apellidos (para prellenar el
/// registro con el nombre de Google o de una invitación). Mismas reglas que la
/// API: «Ana González» → Ana | González; «Juan Pérez Gómez» → Juan | Pérez Gómez;
/// «María José Pérez» → María José | Pérez; «Juan Carlos Pérez Gómez» →
/// Juan Carlos | Pérez Gómez. Las partículas (de, del, la…) van con la palabra siguiente.
library;

const _particles = {'de', 'del', 'la', 'las', 'los', 'da', 'das', 'do', 'dos', 'van', 'von', 'y', 'e', 'di', 'le'};

/// Nombres de pila frecuentes como segundo nombre.
const _givenNames = {
  'maria', 'jose', 'juan', 'ana', 'luis', 'carlos', 'andres', 'felipe', 'david', 'daniel', 'alejandro',
  'alejandra', 'camila', 'valentina', 'sofia', 'isabel', 'isabella', 'fernanda', 'paula', 'andrea',
  'carolina', 'catalina', 'lucia', 'elena', 'eduardo', 'antonio', 'manuel', 'miguel', 'angel', 'pablo',
  'pedro', 'jesus', 'alberto', 'enrique', 'fernando', 'francisco', 'javier', 'jorge', 'ricardo',
  'sebastian', 'santiago', 'nicolas', 'mateo', 'esteban', 'julian', 'cristian', 'alexander', 'alexandra',
  'patricia', 'marcela', 'viviana', 'liliana', 'cecilia', 'teresa', 'rosa', 'carmen', 'beatriz',
  'eugenia', 'cristina', 'esperanza', 'milena', 'lorena', 'adriana', 'natalia', 'juliana', 'gabriela',
  'daniela', 'mariana', 'victoria', 'emilia', 'ines', 'mercedes', 'armando', 'augusto',
  'camilo', 'diego', 'emilio', 'gabriel', 'gustavo', 'hernan', 'ignacio', 'ivan', 'joaquin', 'leonardo',
  'marcos', 'mario', 'martin', 'mauricio', 'oscar', 'rafael', 'ramon', 'raul', 'rodrigo', 'samuel',
  'sergio', 'simon', 'tomas', 'vicente', 'fabian', 'ernesto', 'elias', 'dario', 'cesar', 'arturo',
  'jhon', 'john', 'joao', 'luiza', 'luisa', 'helena', 'estefania', 'sara', 'laura', 'monica', 'gloria',
  'pilar', 'consuelo', 'amparo', 'socorro', 'piedad', 'lucero', 'yolanda', 'sandra', 'claudia',
  'angela', 'angelica', 'veronica', 'johana', 'johanna', 'yesenia', 'tatiana', 'katherine', 'marta',
  'martha', 'luz', 'stella', 'estela', 'fe', 'paz', 'sol',
};

String _key(String w) {
  const from = 'áàäâãéèëêíìïîóòöôõúùüûñç';
  const to = 'aaaaaeeeeiiiiooooouuuunc';
  final low = w.toLowerCase();
  final b = StringBuffer();
  for (final ch in low.split('')) {
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch);
  }
  return b.toString();
}

({String first, String last}) splitPersonName(String? full) {
  final words = (full ?? '').trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return (first: '', last: '');
  final units = <String>[];
  final pending = <String>[];
  for (final w in words) {
    pending.add(w);
    if (_particles.contains(_key(w))) continue;
    units.add(pending.join(' '));
    pending.clear();
  }
  if (pending.isNotEmpty) {
    if (units.isEmpty) {
      units.add(pending.join(' '));
    } else {
      units[units.length - 1] = '${units.last} ${pending.join(' ')}';
    }
  }
  final firstCount = switch (units.length) {
    1 || 2 => 1,
    3 => _givenNames.contains(_key(units[1].split(' ').last)) ? 2 : 1,
    _ => 2,
  };
  return (first: units.take(firstCount).join(' '), last: units.skip(firstCount).join(' '));
}
