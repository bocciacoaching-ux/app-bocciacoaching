import 'package:get/get.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

/// Guías de uso por flujo (crear cuenta, agregar atletas, crear un macrociclo…).
///
/// El contenido vive en `assets/help/guias.json`: de ese mismo archivo salen estas
/// guías interactivas, el manual en PDF y el documento editable, para que los tres
/// digan lo mismo. Las ilustraciones (`assets/help/img/<id>.webp`) y la posición de
/// cada elemento que señala un paso (`assets/help/marcas.json`) las genera
/// `tool/help/ilustraciones.py`.

/// Rol al que va dirigida una guía.
enum HelpRole {
  todos,
  entrenador,
  deportista;

  /// Nombre en el idioma de la app.
  String get label => switch (this) {
        HelpRole.todos => 'help.paraTodos'.tr,
        HelpRole.entrenador => 'nav.entrenador'.tr,
        HelpRole.deportista => 'nav.deportista'.tr,
      };

  static HelpRole parse(String? v) =>
      HelpRole.values.firstWhere((r) => r.name == v, orElse: () => HelpRole.todos);
}

/// Un rectángulo en fracciones (0–1) del ancho y el alto de la ilustración.
class HelpMark {
  const HelpMark(this.x, this.y, this.w, this.h);
  final double x, y, w, h;
}

class HelpStep {
  const HelpStep({required this.number, required this.title, required this.text, this.marks = const []});
  final int number;
  final String title;

  /// Texto con **negritas** para los nombres de botones y pantallas.
  final String text;

  /// Elementos de la ilustración que señala este paso (puede no tener).
  final List<HelpMark> marks;
}

class HelpGuide {
  HelpGuide({
    required this.id,
    required this.role,
    required this.icon,
    required this.title,
    required this.summary,
    required this.minutes,
    required this.steps,
    this.before,
    this.tips = const [],
    this.route,
    this.imageAspect = 360 / 640,
  });

  final String id;
  final HelpRole role;
  final IconData icon;
  final String title;
  final String summary;
  final int minutes;
  final String? before;
  final List<HelpStep> steps;
  final List<String> tips;

  /// Ruta de la app a la que lleva el botón "Ir a la pantalla" (opcional).
  final String? route;

  /// Ancho / alto de la ilustración.
  final double imageAspect;

  String get image => 'assets/help/img/$id.webp';

  /// Texto plano para el buscador (sin asteriscos y en minúsculas, sin tildes).
  late final String searchText = normalizeForSearch(
      [title, summary, before ?? '', ...steps.map((s) => '${s.title} ${s.text}'), ...tips].join(' '));
}

class HelpFaq {
  const HelpFaq(this.question, this.answer);
  final String question;
  final String answer;
}

class HelpContent {
  const HelpContent({required this.guides, required this.faqs});
  final List<HelpGuide> guides;
  final List<HelpFaq> faqs;

  /// Guías de un rol, con las de "Para todos" primero.
  List<HelpGuide> forRole(HelpRole role) => [
        ...guides.where((g) => g.role == HelpRole.todos),
        if (role != HelpRole.todos) ...guides.where((g) => g.role == role),
      ];

  HelpGuide? byId(String id) {
    for (final g in guides) {
      if (g.id == id) return g;
    }
    return null;
  }
}

/// Carga y guarda en memoria el contenido de las guías.
class HelpGuidesRepository {
  HelpGuidesRepository._();
  static final instance = HelpGuidesRepository._();

  Future<HelpContent>? _content;

  Future<HelpContent> load() => _content ??= _load().catchError((Object e) {
        _content = null; // Permite reintentar si falló.
        throw e;
      });

  Future<HelpContent> _load() async {
    final guias = jsonDecode(await rootBundle.loadString('assets/help/guias.json')) as Map<String, dynamic>;
    final marcas = jsonDecode(await rootBundle.loadString('assets/help/marcas.json')) as Map<String, dynamic>;
    final ancho = (marcas['ancho'] as num?)?.toDouble() ?? 360;
    final porFlujo = (marcas['flujos'] as Map<String, dynamic>?) ?? const {};

    final guides = <HelpGuide>[];
    for (final raw in (guias['flujos'] as List).cast<Map<String, dynamic>>()) {
      final id = raw['id'] as String;
      final m = porFlujo[id] as Map<String, dynamic>?;
      final alto = (m?['alto'] as num?)?.toDouble() ?? 640;
      final pasosMarcas = (m?['pasos'] as Map<String, dynamic>?) ?? const {};
      final pasos = (raw['pasos'] as List).cast<Map<String, dynamic>>();
      guides.add(HelpGuide(
        id: id,
        role: HelpRole.parse(raw['rol'] as String?),
        icon: helpIcon(raw['icono'] as String?),
        title: raw['titulo'] as String,
        summary: raw['resumen'] as String,
        minutes: (raw['minutos'] as num?)?.toInt() ?? 2,
        before: raw['antes'] as String?,
        route: raw['ruta'] as String?,
        tips: ((raw['consejos'] as List?) ?? const []).cast<String>(),
        imageAspect: ancho / alto,
        steps: [
          for (var i = 0; i < pasos.length; i++)
            HelpStep(
              number: i + 1,
              title: pasos[i]['titulo'] as String,
              text: pasos[i]['texto'] as String,
              marks: [
                for (final r in ((pasosMarcas['${i + 1}'] as List?) ?? const []).cast<List>())
                  HelpMark((r[0] as num).toDouble(), (r[1] as num).toDouble(), (r[2] as num).toDouble(),
                      (r[3] as num).toDouble()),
              ],
            ),
        ],
      ));
    }
    final faqs = [
      for (final q in ((guias['preguntas'] as List?) ?? const []).cast<Map<String, dynamic>>())
        HelpFaq(q['pregunta'] as String, q['respuesta'] as String),
    ];
    return HelpContent(guides: guides, faqs: faqs);
  }
}

/// Quita tildes y pasa a minúsculas para buscar sin importar cómo se escriba.
String normalizeForSearch(String s) {
  const from = 'áéíóúüñÁÉÍÓÚÜÑ*';
  const to = 'aeiouunaeiouun ';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch);
  }
  return b.toString().toLowerCase();
}

/// Convierte `**texto**` en negritas.
List<TextSpan> helpRichText(String text, {TextStyle? bold}) {
  final spans = <TextSpan>[];
  final parts = text.split('**');
  for (var i = 0; i < parts.length; i++) {
    if (parts[i].isEmpty) continue;
    spans.add(TextSpan(
        text: parts[i], style: i.isOdd ? (bold ?? const TextStyle(fontWeight: FontWeight.w700)) : null));
  }
  return spans;
}

/// Íconos de las guías (nombres de Material Icons usados en guias.json).
IconData helpIcon(String? name) => switch (name) {
      'person_add' => Icons.person_add_alt_1_rounded,
      'login' => Icons.login_rounded,
      'badge' => Icons.badge_outlined,
      'verified_user' => Icons.verified_user_outlined,
      'support_agent' => Icons.support_agent_rounded,
      'groups' => Icons.groups_rounded,
      'person_add_alt' => Icons.group_add_outlined,
      'date_range' => Icons.date_range_rounded,
      'event_note' => Icons.event_note_rounded,
      'assignment' => Icons.assignment_outlined,
      'sensors' => Icons.sensors_rounded,
      'insights' => Icons.insights_rounded,
      'favorite' => Icons.favorite_outline_rounded,
      'group_add' => Icons.group_add_rounded,
      'event_available' => Icons.event_available_rounded,
      'mood' => Icons.mood_rounded,
      'sports' => Icons.sports_rounded,
      'assessment' => Icons.assessment_outlined,
      'sports_baseball' => Icons.sports_baseball_rounded,
      'emoji_events' => Icons.emoji_events_outlined,
      _ => Icons.menu_book_rounded,
    };
