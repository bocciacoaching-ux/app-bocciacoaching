/// Banco de ejercicios (`/api/v1/exercise-bank`): los del Modelo COA más los
/// que crean los entrenadores (privados, del equipo o para todos).
library;

import 'package:get/get.dart';

import 'section_setup.dart';

String _s(dynamic v) => v?.toString() ?? '';
int? _iN(dynamic v) => (v as num?)?.toInt();
List<String> _ls(dynamic v) => v is List ? v.map((e) => '$e').toList() : const [];

class BankExercise {
  /// Guid de un ejercicio propio, o "coa:{componente}:{código}".
  final String id;
  final String componentKey;
  final String componentName;
  final String code;
  final String name;
  final String? objective;
  final String? description;

  /// coa | brasil | espana | propio | otro.
  final String method;
  final List<String> modalities;
  final List<String> categories;

  /// basico | intermedio | avanzado.
  final String level;
  final int? defaultThrows;
  final int? throwsPerSet;
  final String? goalMode;
  final int? minHitsPerSet;
  final int? targetHits;
  final SectionSetup setup;

  /// privado | equipo | publico.
  final String visibility;
  final String? teamId;
  final String? teamName;
  final String author;
  final bool isBase;
  final bool isMine;

  /// Jugada para animar (JSON de PlayScript); null = animación genérica.
  final String? playJson;

  const BankExercise({
    required this.id,
    required this.componentKey,
    required this.componentName,
    required this.code,
    required this.name,
    this.objective,
    this.description,
    this.method = 'propio',
    this.modalities = const [],
    this.categories = const [],
    this.level = 'intermedio',
    this.defaultThrows,
    this.throwsPerSet,
    this.goalMode,
    this.minHitsPerSet,
    this.targetHits,
    this.setup = SectionSetup.empty,
    this.visibility = 'privado',
    this.teamId,
    this.teamName,
    this.author = '',
    this.isBase = false,
    this.isMine = false,
    this.playJson,
  });

  bool get isOpenGoal => goalMode == 'aciertos' && (targetHits ?? 0) > 0;

  /// El mismo ejercicio en otro bloque.
  BankExercise withBlock(String key, String name) => BankExercise(
        id: id,
        componentKey: key,
        componentName: name,
        code: code,
        name: this.name,
        objective: objective,
        description: description,
        method: method,
        modalities: modalities,
        categories: categories,
        level: level,
        defaultThrows: defaultThrows,
        throwsPerSet: throwsPerSet,
        goalMode: goalMode,
        minHitsPerSet: minHitsPerSet,
        targetHits: targetHits,
        setup: setup,
        visibility: visibility,
        teamId: teamId,
        teamName: teamName,
        author: author,
        isBase: isBase,
        isMine: isMine,
        playJson: playJson,
      );

  /// Lanzamientos con que se agrega a un día.
  int get suggestedThrows => defaultThrows ?? (componentKey == '2x1' ? 20 : 10);

  static Map<String, String> get methodLabels => {
        'coa': 'be.coa'.tr,
        'brasil': 'be.brasil'.tr,
        'espana': 'be.espana'.tr,
        'propio': 'be.propio'.tr,
        'otro': 'editProfile.docOtro'.tr,
      };
  static Map<String, String> get levelLabels => {'basico': 'be.basico'.tr, 'intermedio': 'be.intermedio'.tr, 'avanzado': 'be.avanzado'.tr};
  static Map<String, String> get visibilityLabels => {'privado': 'eb.soloYo'.tr, 'equipo': 'be.miEquipo'.tr, 'publico': 'tk.filTodos'.tr};

  String get methodLabel => methodLabels[method] ?? method;
  String get levelLabel => levelLabels[level] ?? level;
  String get visibilityLabel => visibilityLabels[visibility] ?? visibility;

  /// Texto de búsqueda (sin tildes).
  String get searchText => _fold('$code $name ${objective ?? ''} ${description ?? ''} $componentName $author');

  static String _fold(String v) {
    const from = 'áéíóúüñÁÉÍÓÚÜÑ';
    const to = 'aeiouunAEIOUUN';
    final b = StringBuffer();
    for (final ch in v.split('')) {
      final i = from.indexOf(ch);
      b.write(i >= 0 ? to[i] : ch);
    }
    return b.toString().toLowerCase();
  }

  static String fold(String v) => _fold(v);

  factory BankExercise.fromJson(Map<String, dynamic> j) => BankExercise(
        id: _s(j['id']),
        componentKey: _s(j['componentKey']),
        componentName: _s(j['componentName']),
        code: _s(j['code']),
        name: _s(j['name']),
        objective: j['objective']?.toString(),
        description: j['description']?.toString(),
        method: _s(j['method']).isEmpty ? 'propio' : _s(j['method']),
        modalities: _ls(j['modalities']),
        categories: _ls(j['categories']),
        level: _s(j['level']).isEmpty ? 'intermedio' : _s(j['level']),
        defaultThrows: _iN(j['defaultThrows']),
        throwsPerSet: _iN(j['throwsPerSet']),
        goalMode: j['goalMode']?.toString(),
        minHitsPerSet: _iN(j['minHitsPerSet']),
        targetHits: _iN(j['targetHits']),
        setup: SectionSetup(
          modality: j['modality']?.toString(),
          box: _iN(j['box']),
          distance: j['distance']?.toString(),
          meters: (j['meters'] as num?)?.toDouble(),
          jackX: _iN(j['jackX']),
          jackY: _iN(j['jackY']),
        ),
        visibility: _s(j['visibility']).isEmpty ? 'privado' : _s(j['visibility']),
        teamId: j['teamId']?.toString(),
        teamName: j['teamName']?.toString(),
        author: _s(j['author']),
        isBase: j['isBase'] == true,
        isMine: j['isMine'] == true,
        playJson: j['playJson']?.toString(),
      );

  Map<String, dynamic> toSaveJson() => {
        'componentKey': componentKey,
        'code': code.isEmpty ? null : code,
        'name': name,
        'objective': objective,
        'description': description,
        'method': method,
        'modalities': modalities,
        'categories': categories,
        'level': level,
        'defaultThrows': defaultThrows,
        'throwsPerSet': throwsPerSet,
        'goalMode': goalMode,
        'minHitsPerSet': minHitsPerSet,
        'targetHits': targetHits,
        'modality': setup.modality,
        'box': setup.box,
        'distance': setup.distance,
        'meters': setup.meters,
        'jackX': setup.jackX,
        'jackY': setup.jackY,
        'visibility': visibility,
        'teamId': teamId,
        'playJson': playJson,
      };
}

/// Bloque del banco: uno del Modelo COA (Propulsión, SAREMAS+, 2x1, Escenarios) o uno propio.
class BankBlock {
  /// Null en los del Modelo COA.
  final String? id;
  final String key;
  final String name;
  final bool isCustom;

  /// Ejercicios propios en el bloque (solo en los propios).
  final int exercises;

  const BankBlock({this.id, required this.key, required this.name, this.isCustom = false, this.exercises = 0});

  factory BankBlock.fromJson(Map<String, dynamic> j) => BankBlock(
        id: j['id']?.toString(),
        key: (j['key'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        isCustom: j['isCustom'] == true,
        exercises: (j['exercises'] as num?)?.toInt() ?? 0,
      );

  /// Los cuatro del Modelo COA, para cuando aún no llega la lista del servidor.
  static List<BankBlock> get standard => [
        BankBlock(key: 'propulsion', name: 'bankExerciseForm.propulsion'.tr),
        const BankBlock(key: 'saremas', name: 'SAREMAS+'),
        const BankBlock(key: '2x1', name: '2x1'),
        BankBlock(key: 'escenarios', name: 'trainingSessionDetail.escenariosJuego'.tr),
      ];
}
