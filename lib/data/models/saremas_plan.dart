import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Familias de componente técnico SAREMAS+: definen la animación de cada nivel
/// (0-5) y la descripción estándar de la rúbrica.
enum SaremasFamily {
  salida,
  arrimar,
  penal,
  romper,
  empujarAdentro,
  empujarAfuera,
  empujarBlanca,
  sapito,
  montar,
  apoyar,
  libre,
}

/// Descripción estándar de los 6 niveles (0 a 5) de cada familia.
const Map<SaremasFamily, List<String>> kSaremasDefaultRubrics = {
  SaremasFamily.salida: [
    'Fuera del cono de tiro del rival, o queda a más de 50 cm de la blanca.',
    'Dentro del cono de tiro del rival, a 40–50 cm de la blanca.',
    'Dentro del cono de tiro del rival, a 30–40 cm de la blanca.',
    'Dentro del cono de tiro del rival, a 20–30 cm de la blanca.',
    'Dentro del cono de tiro del rival, a 10–20 cm de la blanca.',
    'Dentro del cono de tiro del rival, a 10 cm o menos de la blanca.',
  ],
  SaremasFamily.arrimar: [
    'Sale de la cancha o queda a más de 1 m de la blanca.',
    'Queda a 70–100 cm de la blanca.',
    'Queda a 40–70 cm de la blanca.',
    'Queda a 20–40 cm de la blanca.',
    'Queda pegada o a menos de 20 cm, pero el rival tiene ángulo libre a la blanca.',
    'Queda pegada a la blanca y bloquea el ángulo desde el box del rival.',
  ],
  SaremasFamily.penal: [
    'Sale de la cancha o queda a más de 1 m del cuadro de penal.',
    'Queda a 50 cm–1 m del cuadro.',
    'Queda a menos de 50 cm del cuadro, sin tocarlo.',
    'Toca la línea del cuadro desde afuera.',
    'Queda dentro del cuadro pero pisando la línea (no válido).',
    'Queda dentro del cuadro de 35 × 35 cm sin tocar los bordes (válido).',
  ],
  SaremasFamily.romper: [
    'Pasa por un lado sin tocar las bolas que debía romper.',
    'Roza una bola, pero el juego no cambia.',
    'Saca una bola, pero el rival sigue con el punto.',
    'Rompe las dos, pero no queda ninguna propia con el punto.',
    'Rompe las dos y la bola queda cerca, sin ganar el punto.',
    'Rompe y puntea al tiempo con la misma bola.',
  ],
  SaremasFamily.empujarAdentro: [
    'No toca la bola que debía empujar.',
    'La toca, pero casi no la mueve.',
    'La mueve, pero hacia un lado, sin acercarla.',
    'La acerca, pero el rival conserva el punto.',
    'La bola empujada gana el punto.',
    'La empujada gana el punto y la lanzada también queda cerca: dos puntos.',
  ],
  SaremasFamily.empujarAfuera: [
    'No toca la bola rival.',
    'La toca, pero casi no la mueve.',
    'La mueve, pero el rival sigue con el punto.',
    'Saca la bola rival, pero no queda ninguna propia con el punto.',
    'Saca la bola rival y recupera el punto.',
    'Saca la bola rival y la lanzada queda pegada a la blanca.',
  ],
  SaremasFamily.empujarBlanca: [
    'No toca la blanca.',
    'La toca, pero casi no la mueve.',
    'Mueve la blanca hacia el lado equivocado.',
    'Acerca la blanca a las propias, pero el rival conserva el punto.',
    'Lleva la blanca hacia las propias y gana el punto.',
    'Lleva la blanca y la lanzada también queda cerca: dos puntos o más.',
  ],
  SaremasFamily.sapito: [
    'Choca con la bola que tapa y no pasa.',
    'Pasa por encima, pero queda a más de 1 m de la blanca.',
    'Pasa y queda a 50–100 cm de la blanca.',
    'Pasa y queda a 25–50 cm de la blanca.',
    'Pasa y queda a menos de 25 cm.',
    'Pasa y queda pegada a la blanca.',
  ],
  SaremasFamily.montar: [
    'No llega o no toca la bola objetivo.',
    'La toca, pero rueda y queda lejos.',
    'Queda al lado de la bola, sin tocarla.',
    'Queda apoyada contra la bola, sin montarse.',
    'Se monta, pero queda corrida o inestable.',
    'Queda montada sobre la bola objetivo y gana el punto.',
  ],
  SaremasFamily.apoyar: [
    'Se pasa sin tocar la bola objetivo.',
    'Queda a más de 50 cm de la bola objetivo.',
    'Queda a 25–50 cm de la bola objetivo.',
    'Queda a menos de 25 cm, sin tocarla.',
    'Queda apoyada, pero mueve la bola objetivo.',
    'Queda apoyada contra la bola sin moverla.',
  ],
  SaremasFamily.libre: [
    'La jugada no tiene efecto o empeora la situación.',
    'Efecto mínimo: el rival mantiene una ventaja clara.',
    'Mejora un poco, pero el rival conserva el punto.',
    'Equilibra la jugada: el punto queda en disputa.',
    'Gana el punto.',
    'Gana el punto y deja la jugada cerrada.',
  ],
};

/// Componente técnico que puede tener una prueba SAREMAS+.
class SaremasComponentInfo {
  final String name;
  final SaremasFamily family;
  final IconData icon;
  final String hint;

  /// Altura del vuelo de la bola lanzada en la animación (0 = rastrera).
  final double lift;

  const SaremasComponentInfo(this.name, this.family, this.icon, this.hint, {this.lift = 0});

  bool get isCustom => !kSaremasComponents.any((c) => c.name == name);
  List<String> get defaultRubric => kSaremasDefaultRubrics[family]!;
}

/// Catálogo de componentes. Los nombres coinciden con los de las evaluaciones
/// anteriores para no romper las estadísticas por componente.
const List<SaremasComponentInfo> kSaremasComponents = [
  SaremasComponentInfo('Salida', SaremasFamily.salida, Symbols.flag_rounded, 'Lanza la blanca y la primera bola de color.'),
  SaremasComponentInfo('Arrimar', SaremasFamily.arrimar, Symbols.adjust_rounded, 'Acercar la bola a la blanca.'),
  SaremasComponentInfo('Arrima R Zona', SaremasFamily.arrimar, Symbols.crop_free_rounded, 'Arrimar a una zona concreta.'),
  SaremasComponentInfo('Romper', SaremasFamily.romper, Symbols.call_split_rounded, 'Golpe por abajo para abrir el juego.'),
  SaremasComponentInfo('Romper AE', SaremasFamily.romper, Symbols.flight_takeoff_rounded, 'Golpe aéreo para abrir el juego.', lift: 0.45),
  SaremasComponentInfo('Empujar A', SaremasFamily.empujarAdentro, Symbols.keyboard_double_arrow_right_rounded, 'Empujar hacia adentro una bola propia.'),
  SaremasComponentInfo('Empujar F', SaremasFamily.empujarAfuera, Symbols.logout_rounded, 'Empujar hacia afuera la bola rival.'),
  SaremasComponentInfo('Empujar LA', SaremasFamily.empujarBlanca, Symbols.open_with_rounded, 'Empujar la blanca hacia las bolas propias.'),
  SaremasComponentInfo('Sapito Ras', SaremasFamily.sapito, Symbols.waves_rounded, 'Pique bajo por encima de una bola que tapa.', lift: 0.22),
  SaremasComponentInfo('Sapito AE', SaremasFamily.sapito, Symbols.north_east_rounded, 'Pique aéreo por encima de una bola que tapa.', lift: 0.6),
  SaremasComponentInfo('Montar', SaremasFamily.montar, Symbols.layers_rounded, 'Dejar la bola montada sobre otra.'),
  SaremasComponentInfo('Apoyar', SaremasFamily.apoyar, Symbols.join_inner_rounded, 'Dejar la bola apoyada contra otra.'),
  SaremasComponentInfo('Penal', SaremasFamily.penal, Symbols.sports_score_rounded, 'Bola de color al cuadro de 35 × 35 cm del centro; válida dentro sin tocar los bordes.'),
  SaremasComponentInfo('Libre Entrega', SaremasFamily.libre, Symbols.auto_awesome_rounded, 'El atleta decide la mejor jugada.'),
];

/// Información del componente; un nombre que no está en el catálogo se trata como libre.
SaremasComponentInfo saremasComponent(String name) {
  final n = name.trim().toLowerCase();
  for (final c in kSaremasComponents) {
    if (c.name.toLowerCase() == n) return c;
  }
  return SaremasComponentInfo(name.trim(), SaremasFamily.libre, Symbols.edit_note_rounded, 'saremasPlan.componentePropioEntrenador'.tr);
}

/// Un lanzamiento de la prueba.
class SaremasPlanItem {
  final int number;
  final String component;

  /// Roja | Azul
  final String diagonal;

  const SaremasPlanItem({required this.number, required this.component, required this.diagonal});

  bool get isRed => diagonal != 'Azul';

  SaremasPlanItem copyWith({int? number, String? component, String? diagonal}) => SaremasPlanItem(
        number: number ?? this.number,
        component: component ?? this.component,
        diagonal: diagonal ?? this.diagonal,
      );

  factory SaremasPlanItem.fromJson(Map<String, dynamic> j) => SaremasPlanItem(
        number: (j['number'] as num?)?.toInt() ?? 0,
        component: (j['component'] ?? '').toString(),
        diagonal: (j['diagonal'] ?? '').toString().toLowerCase() == 'azul' ? 'Azul' : 'Roja',
      );

  Map<String, dynamic> toJson() => {'number': number, 'component': component, 'diagonal': diagonal};
}

/// Lanzamientos seguidos de un mismo componente en la misma diagonal.
class SaremasGroup {
  final String component;
  final String diagonal;
  final int count;

  const SaremasGroup({required this.component, this.diagonal = 'Roja', this.count = 1});

  bool get isRed => diagonal != 'Azul';
  String get key => '${component.toLowerCase()}|$diagonal';

  SaremasGroup copyWith({String? component, String? diagonal, int? count}) => SaremasGroup(
        component: component ?? this.component,
        diagonal: diagonal ?? this.diagonal,
        count: count ?? this.count,
      );
}

/// Diseño de una prueba SAREMAS+: lanzamientos en orden + descripción propia de los niveles.
class SaremasPlan {
  final List<SaremasPlanItem> items;

  /// Componente → 6 textos (nivel 0..5). Un texto vacío usa el estándar.
  final Map<String, List<String>> rubrics;

  const SaremasPlan({required this.items, this.rubrics = const {}});

  static const List<String> _standard = [
    'Salida', 'Romper', 'Arrimar', 'Empujar A', 'Sapito Ras', 'Montar', 'Penal',
    'Romper', 'Arrimar', 'Empujar F', 'Romper AE', 'Apoyar', 'Empujar A', 'Penal',
    'Romper', 'Arrimar', 'Empujar A', 'Empujar LA', 'Sapito AE', 'Arrimar', 'Penal',
    'Salida', 'Romper', 'Arrimar', 'Empujar A', 'Arrima R Zona', 'Libre Entrega', 'Penal',
  ];

  /// La prueba de siempre: 28 lanzamientos en 4 bloques de 7 (Roja, Azul, Roja, Azul).
  factory SaremasPlan.standard() => SaremasPlan(items: [
        for (var i = 0; i < _standard.length; i++)
          SaremasPlanItem(number: i + 1, component: _standard[i], diagonal: (i ~/ 7).isEven ? 'Roja' : 'Azul'),
      ]);

  /// Máximo de lanzamientos de una prueba (el mismo de la API).
  static const int maxThrows = 150;

  /// Prueba por componente: cada grupo se lanza completo antes del siguiente.
  factory SaremasPlan.fromGroups(List<SaremasGroup> groups, {Map<String, List<String>> rubrics = const {}}) {
    final items = <SaremasPlanItem>[];
    for (final g in groups) {
      for (var i = 0; i < g.count; i++) {
        items.add(SaremasPlanItem(number: items.length + 1, component: g.component, diagonal: g.diagonal));
      }
    }
    return SaremasPlan(items: items, rubrics: rubrics);
  }

  /// Tramos seguidos con el mismo componente y diagonal, en orden.
  List<SaremasGroup> get runs {
    final out = <SaremasGroup>[];
    for (final it in items) {
      if (out.isNotEmpty && out.last.component == it.component && out.last.diagonal == it.diagonal) {
        out.last = out.last.copyWith(count: out.last.count + 1);
      } else {
        out.add(SaremasGroup(component: it.component, diagonal: it.diagonal));
      }
    }
    return out;
  }

  /// true si ningún componente vuelve a aparecer más adelante en la misma
  /// diagonal: la prueba se puede editar por componente sin cambiar su orden.
  bool get isGrouped {
    final r = runs;
    return r.map((g) => g.key).toSet().length == r.length;
  }

  /// Junta los lanzamientos de cada componente y diagonal (cambia el orden).
  List<SaremasGroup> get merged {
    final out = <String, SaremasGroup>{};
    for (final g in runs) {
      final old = out[g.key];
      out[g.key] = old == null ? g : old.copyWith(count: old.count + g.count);
    }
    return out.values.toList();
  }

  /// Tramo (desde 1) en el que está el lanzamiento [number].
  int runOf(int number) {
    var end = 0;
    final r = runs;
    for (var i = 0; i < r.length; i++) {
      end += r[i].count;
      if (number <= end) return i + 1;
    }
    return r.length;
  }

  /// Qué lanzamiento de su componente es [number] y cuántos tiene la prueba. En
  /// una prueba por componente se cuenta dentro de su grupo.
  (int, int) componentProgress(int number) {
    final it = item(number);
    if (it == null) return (0, 0);
    final grouped = isGrouped;
    bool same(SaremasPlanItem o) => o.component == it.component && (!grouped || o.diagonal == it.diagonal);
    return (items.take(number).where(same).length, items.where(same).length);
  }

  int get length => items.length;

  SaremasPlanItem? item(int number) =>
      number >= 1 && number <= items.length ? items[number - 1] : null;

  /// Lanzamientos que comparten una misma posición de la cancha.
  static const int throwsPerPosition = 6;

  static bool _isPenalty(SaremasPlanItem it) => saremasComponent(it.component).family == SaremasFamily.penal;

  bool get hasPenalties => items.any(_isPenalty);

  /// Grupo de posición (0, 1, …) del lanzamiento [number]: cada 6 lanzamientos se
  /// marca una posición. El penal va al cuadro del centro: no la usa (null) ni cuenta.
  int? positionGroup(int number) {
    final it = item(number);
    if (it == null || _isPenalty(it)) return null;
    return items.take(number - 1).where((i) => !_isPenalty(i)).length ~/ throwsPerPosition;
  }

  /// Números de los lanzamientos de un grupo de posición.
  List<int> positionThrows(int group) => [
        for (var n = 1; n <= length; n++)
          if (positionGroup(n) == group) n,
      ];

  /// «1–6», o «1–3, 5–7» si hay un penal en medio.
  String positionThrowsLabel(int group) {
    final runs = <List<int>>[];
    for (final n in positionThrows(group)) {
      if (runs.isNotEmpty && runs.last.last == n - 1) {
        runs.last.add(n);
      } else {
        runs.add([n]);
      }
    }
    return runs.map((r) => r.length == 1 ? '${r.first}' : '${r.first}–${r.last}').join(', ');
  }

  /// Descripción de los 6 niveles de un componente, con las propias del entrenador.
  List<String> rubricFor(String component) {
    final base = saremasComponent(component).defaultRubric;
    final own = rubrics[component];
    if (own == null || own.length != 6) return base;
    return [for (var i = 0; i < 6; i++) own[i].trim().isEmpty ? base[i] : own[i]];
  }

  bool hasOwnRubric(String component) => rubrics[component]?.any((t) => t.trim().isNotEmpty) ?? false;

  /// Componentes distintos en el orden en que aparecen.
  List<String> get components {
    final seen = <String>[];
    for (final it in items) {
      if (!seen.contains(it.component)) seen.add(it.component);
    }
    return seen;
  }

  factory SaremasPlan.fromJson(Map<String, dynamic>? j) {
    if (j == null) return SaremasPlan.standard();
    final items = (j['items'] as List<dynamic>? ?? const [])
        .map((e) => SaremasPlanItem.fromJson(e as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => a.number.compareTo(b.number));
    if (items.isEmpty) return SaremasPlan.standard();
    final rubrics = <String, List<String>>{};
    final raw = j['rubrics'];
    if (raw is Map) {
      raw.forEach((k, v) {
        if (v is List) rubrics[k.toString()] = v.map((e) => (e ?? '').toString()).toList();
      });
    }
    return SaremasPlan(
      items: [for (var i = 0; i < items.length; i++) items[i].copyWith(number: i + 1)],
      rubrics: rubrics,
    );
  }

  Map<String, dynamic> toJson() => {
        'items': [for (var i = 0; i < items.length; i++) items[i].copyWith(number: i + 1).toJson()],
        'rubrics': {
          for (final e in rubrics.entries)
            if (items.any((it) => it.component == e.key) && e.value.any((t) => t.trim().isNotEmpty)) e.key: e.value,
        },
      };
}

/// Prueba SAREMAS+ guardada por el entrenador (o la estándar).
class SaremasTemplate {
  final String? id;
  final String name;
  final String? description;
  final SaremasPlan plan;
  final bool isBuiltIn;
  final DateTime? updatedAt;

  const SaremasTemplate({
    this.id,
    required this.name,
    this.description,
    required this.plan,
    this.isBuiltIn = false,
    this.updatedAt,
  });

  factory SaremasTemplate.standard() => SaremasTemplate(
        name: 'saremasPlan.saremasEstandar'.tr,
        description: 'saremasPlan.n28Lanzamientos4Bloques'.tr,
        plan: SaremasPlan.standard(),
        isBuiltIn: true,
      );

  factory SaremasTemplate.fromJson(Map<String, dynamic> j) => SaremasTemplate(
        id: j['templateId']?.toString(),
        name: (j['name'] ?? '').toString(),
        description: j['description']?.toString(),
        plan: SaremasPlan.fromJson(j['plan'] as Map<String, dynamic>?),
        isBuiltIn: j['isBuiltIn'] == true,
        updatedAt: DateTime.tryParse(j['updatedAt']?.toString() ?? ''),
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        if (description != null) 'description': description,
        'plan': plan.toJson(),
      };
}
