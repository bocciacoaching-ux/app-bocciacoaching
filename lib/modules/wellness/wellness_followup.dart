// Reglas de las ramificaciones del cuestionario diario (preguntas de
// seguimiento) y textos en español. Todo es puro (sin Flutter) para poder
// probarlo con `flutter test` sin widgets.

import 'package:get/get.dart';
import '../../data/models/wellness.dart';

/// Ramas de seguimiento que se activan según las 5 respuestas.
enum FollowUpBranch {
  /// Dolor muscular ≤ 2.
  pain,

  /// Fatiga ≤ 2 con dolor > 2 y sueño > 2.
  fatigue,

  /// Estrés ≤ 2 o ánimo ≤ 2.
  stress,
}

/// Umbral (incluido) a partir del cual una respuesta 1..5 dispara la rama.
const int kFollowUpTriggerMax = 2;

/// Ramas activadas por las respuestas (1 = peor, 5 = mejor). Una respuesta
/// sin contestar (`null` o ≤ 0) nunca dispara una rama. El sueño ≤ 2 no
/// tiene preguntas extra (solo la retroalimentación existente).
Set<FollowUpBranch> followUpBranchesFor({
  int? fatigue,
  int? sleep,
  int? musclePain,
  int? stress,
  int? mood,
}) {
  bool low(int? v) => v != null && v > 0 && v <= kFollowUpTriggerMax;
  bool ok(int? v) => v != null && v > kFollowUpTriggerMax;
  return {
    if (low(musclePain)) FollowUpBranch.pain,
    if (low(fatigue) && ok(musclePain) && ok(sleep)) FollowUpBranch.fatigue,
    if (low(stress) || low(mood)) FollowUpBranch.stress,
  };
}

/// [followUpBranchesFor] a partir del mapa del cuestionario, cuyas claves
/// son los `field` del backend (`musclePain`, `MusclePain`...).
Set<FollowUpBranch> followUpBranchesForScores(Map<String, int> scores) {
  int? pick(String field) {
    for (final e in scores.entries) {
      if (normalizeWellnessField(e.key) == field) return e.value;
    }
    return null;
  }

  return followUpBranchesFor(
    fatigue: pick('fatigue'),
    sleep: pick('sleep'),
    musclePain: pick('musclepain'),
    stress: pick('stress'),
    mood: pick('mood'),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// Banderas del dolor
// ─────────────────────────────────────────────────────────────────────────────

/// Resultado algorítmico del seguimiento de dolor (de más a menos grave).
enum FollowUpFlag {
  /// Ruta roja: evaluación clínica recomendada.
  red,

  /// Precaución: dolor articular unilateral > 4/10, o algún descriptor de
  /// alarma sin completar la ruta roja.
  caution,

  /// Ruta verde: probable fatiga muscular (DOMS).
  green,

  /// Sin datos suficientes o sin patrón.
  none,
}

/// Zonas del mapa corporal que se consideran articulares (hombro, codo,
/// muñeca/mano, rodilla, tobillo, tendón de Aquiles, cuello y lumbar).
bool isJointArea(String id) {
  const joints = [
    'deltoides', // hombro
    'mano', // muñeca / mano
    'rodilla',
    'popliteo', // parte posterior de la rodilla
    'tobillo',
    'aquiles',
    'cuello',
    'nuca',
    'lumbar',
  ];
  return joints.any(id.contains);
}

/// Calcula la bandera del dolor con las reglas del producto. El lado se
/// evalúa por zona (derivado del mapa corporal):
///
/// - **Ruta roja**: al menos una zona unilateral + (punzante o quemazón) +
///   (duele en movimiento o en reposo) + intensidad > 5.
/// - **Precaución**: alguna zona articular unilateral con intensidad > 4,
///   o al menos un descriptor de alarma (punzante, quemazón, en movimiento,
///   en reposo) sin cumplir toda la ruta roja.
/// - **Ruta verde**: todas las zonas en ambos lados (o centrales) +
///   pesantez (sin descriptores de alarma) + mejora al calentar +
///   intensidad < 5.
FollowUpFlag evaluatePainFlag(WellnessFollowUp? f) {
  if (f == null || !f.hasPain) return FollowUpFlag.none;
  final intensity = f.painIntensity ?? 0;
  final unilateralZones = f.painAreas.where((a) => a.side.isUnilateral);
  final anyUnilateral = unilateralZones.isNotEmpty;
  final redNature = f.painNature.any((n) => n.isRedFlag);
  final redBehavior = f.painBehavior?.isRedFlag ?? false;

  if (anyUnilateral && redNature && redBehavior && intensity > 5) {
    return FollowUpFlag.red;
  }
  final jointCaution =
      intensity > 4 && unilateralZones.any((a) => isJointArea(a.id));
  if (jointCaution || redNature || redBehavior) return FollowUpFlag.caution;

  if (f.painAreas.isNotEmpty &&
      !anyUnilateral &&
      f.painNature.contains(PainNature.heaviness) &&
      f.painBehavior == PainBehavior.coldImproves &&
      intensity < 5) {
    return FollowUpFlag.green;
  }
  return FollowUpFlag.none;
}

/// Mensaje que acompaña a cada bandera (vacío para [FollowUpFlag.none]).
String painFlagMessage(FollowUpFlag flag) => switch (flag) {
      FollowUpFlag.red => 'wellnessFollowup.banderaRojaEvaluacionClinica'.tr,
      FollowUpFlag.caution =>
        'wellnessFollowup.precaucionVigilarZonaAjustar'.tr,
      FollowUpFlag.green =>
        'wellnessFollowup.probableFatigaMuscularDoms'.tr,
      FollowUpFlag.none => '',
    };

/// Une textos de forma natural: «A», «A y B», «A, B y C».
String joinNatural(List<String> items) => switch (items.length) {
      0 => '',
      1 => items.first,
      _ =>
        '${items.sublist(0, items.length - 1).join(', ')} ${'tw.y'.tr} ${items.last}',
    };

// ─────────────────────────────────────────────────────────────────────────────
// Textos
// ─────────────────────────────────────────────────────────────────────────────

extension PainAreaSideText on PainAreaSide {
  /// Texto del lado («lado derecho», «ambos lados»); `null` si es central.
  /// Se usa «lado …» para que concuerde con cualquier zona (rodilla,
  /// gemelo, aductores).
  String? get label => switch (this) {
        PainAreaSide.right => 'wf.ladoDerecho'.tr,
        PainAreaSide.left => 'wf.ladoIzquierdo'.tr,
        PainAreaSide.both => 'wf.ambosLados'.tr,
        PainAreaSide.central => null,
      };
}

extension WellnessPainAreaText on WellnessPainArea {
  /// Para chips y filas: «Deltoides anterior · lado derecho», «Recto
  /// abdominal».
  String get chipLabel =>
      side.label == null ? displayName : '$displayName · ${side.label}';

  /// Para frases: «Deltoides anterior (lado derecho)», «Recto abdominal».
  String get inlineLabel =>
      side.label == null ? displayName : '$displayName (${side.label})';

  /// Nombre de la zona en el idioma de la app. El dato [name] queda en
  /// español; si la zona es central, su nombre es el del músculo.
  String get displayName {
    for (final k in ['zona.$id', 'musculo.$id']) {
      final t = k.tr;
      if (t != k) return t;
    }
    return name;
  }
}

/// Zonas con su lado unidas de forma natural: «Deltoides anterior (lado
/// derecho) y Gemelo (ambos lados)».
String painAreasText(List<WellnessPainArea> areas) =>
    joinNatural([for (final a in areas) a.inlineLabel]);

extension PainNatureText on PainNature {
  String get label => switch (this) {
        PainNature.heaviness => 'wf.pesantezLargo'.tr,
        PainNature.stiffness => 'wellnessFollowup.rigidezTensionEstirar'.tr,
        PainNature.sharp => 'wf.punzanteLargo'.tr,
        PainNature.burning => 'wellnessFollowup.quemazonHormigueoCorriente'.tr,
      };

  String get short => switch (this) {
        PainNature.heaviness => 'wf.pesantez'.tr,
        PainNature.stiffness => 'wf.rigidez'.tr,
        PainNature.sharp => 'wf.punzante'.tr,
        PainNature.burning => 'wellnessFollowup.quemazonHormigueo'.tr,
      };
}

extension PainBehaviorText on PainBehavior {
  String get label => switch (this) {
        PainBehavior.onPressure => 'wellnessFollowup.soloPresionarZona'.tr,
        PainBehavior.coldImproves => 'wellnessFollowup.dueleFrioPeroMejora'.tr,
        PainBehavior.duringMovement =>
          'wellnessFollowup.dueleDuranteMovimientoE'.tr,
        PainBehavior.atRest => 'wellnessFollowup.dueleReposoNoMe'.tr,
      };

  String get short => switch (this) {
        PainBehavior.onPressure => 'wellnessFollowup.soloPresionar'.tr,
        PainBehavior.coldImproves => 'wellnessFollowup.mejoraCalentar'.tr,
        PainBehavior.duringMovement => 'wellnessFollowup.interrumpeLanzamiento'.tr,
        PainBehavior.atRest => 'wellnessFollowup.dueleReposo'.tr,
      };
}

extension FatigueTypeText on FatigueType {
  String get label => switch (this) {
        FatigueType.heaviness => 'wellnessFollowup.pesadezTodoCuerpo'.tr,
        FatigueType.mentalFog => 'wellnessFollowup.nieblaMentalDificultadPara'.tr,
        FatigueType.lowEnergy => 'wellnessFollowup.faltaEnergiaDesmotivacion'.tr,
      };

  String get short => switch (this) {
        FatigueType.heaviness => 'wellnessFollowup.pesadezTodoCuerpo'.tr,
        FatigueType.mentalFog => 'wf.nieblaMental'.tr,
        FatigueType.lowEnergy => 'wellnessFollowup.faltaEnergia'.tr,
      };
}

extension StressSourceText on StressSource {
  String get label => switch (this) {
        StressSource.sport => 'wellnessFollowup.presionDeportivaRendimiento'.tr,
        StressSource.personal => 'wf.personalesLargo'.tr,
        StressSource.workStudy => 'wellnessFollowup.cargaLaboralAcademica'.tr,
        StressSource.health => 'wellnessFollowup.problemasSaludGenerales'.tr,
      };

  String get short => switch (this) {
        StressSource.sport => 'wellnessFollowup.presionDeportiva'.tr,
        StressSource.personal => 'wf.personales'.tr,
        StressSource.workStudy => 'wellnessFollowup.cargaLaboralAcademica2'.tr,
        StressSource.health => 'wf.saludGeneral'.tr,
      };
}

/// Descriptor de la intensidad EVA 0..10.
String painIntensityLabel(int v) => switch (v) {
      0 => 'wellnessFollowup.sinDolor'.tr,
      <= 3 => 'tp.fatLeve'.tr,
      <= 6 => 'tp.rpeModerado'.tr,
      <= 9 => 'wf.intenso'.tr,
      _ => 'wellnessFollowup.maximoDolor'.tr,
    };

/// Una línea de alerta para el entrenador. [note] es la nota libre del
/// atleta (se muestra entre comillas debajo del texto).
class FollowUpAlert {
  final FollowUpFlag flag;
  final String text;
  final String? note;
  const FollowUpAlert(this.flag, this.text, {this.note});

  @override
  bool operator ==(Object other) =>
      other is FollowUpAlert &&
      other.flag == flag &&
      other.text == text &&
      other.note == note;

  @override
  int get hashCode => Object.hash(flag, text, note);
}

/// Líneas de alerta detalladas del seguimiento, la más grave primero. Por
/// ejemplo: «Dolor en Deltoides anterior (lado derecho) y Gemelo (ambos
/// lados) · 6/10 · Punzante · Interrumpe el lanzamiento — evaluación
/// clínica recomendada», con la nota del atleta aparte.
List<FollowUpAlert> followUpAlerts(WellnessFollowUp? f) {
  if (f == null || f.isEmpty) return const [];
  final alerts = <FollowUpAlert>[];
  if (f.hasPain) {
    final flag = evaluatePainFlag(f);
    final where =
        f.painAreas.isEmpty ? '' : 'wellnessFollowup.en'.trParams({'a': '${painAreasText(f.painAreas)}'});
    final parts = [
      'wf.dolorDonde'.trParams({'a': where}),
      if (f.painIntensity != null) '${f.painIntensity}/10',
      ...f.painNature.map((n) => n.short),
      if (f.painBehavior != null) f.painBehavior!.short,
    ];
    final suffix = switch (flag) {
      FollowUpFlag.red => 'wellnessFollowup.evaluacionClinicaRecomendada'.tr,
      FollowUpFlag.caution => 'wellnessFollowup.precaucion'.tr,
      FollowUpFlag.green => 'wf.domsSufijo'.tr,
      FollowUpFlag.none => '',
    };
    alerts.add(FollowUpAlert(flag, '${parts.join(' · ')}$suffix',
        note: f.trimmedPainNote));
  }
  if (f.fatigueType != null) {
    alerts.add(
        FollowUpAlert(FollowUpFlag.none, 'wf.fatigaDos'.trParams({'a': f.fatigueType!.short})));
  }
  if (f.stressSources.isNotEmpty) {
    alerts.add(FollowUpAlert(FollowUpFlag.none,
        'wf.fuenteDos'.trParams({'a': f.stressSources.map((s) => s.short).join(', ')})));
  }
  alerts.sort((a, b) => a.flag.index.compareTo(b.flag.index));
  return alerts;
}

/// Categoría del atleta para los filtros del entrenador (combina el
/// semáforo del backend con la bandera del seguimiento).
enum AthleteAttention { redFlag, caution, optimal, other }

/// - Banderas rojas: ruta roja del dolor o semáforo rojo.
/// - En precaución: precaución del dolor o semáforo amarillo.
/// - Óptimos: semáforo verde sin banderas.
AthleteAttention attentionFor(WellnessAssessment a) {
  final flag = evaluatePainFlag(a.followUp);
  if (flag == FollowUpFlag.red ||
      (a.hasReadiness && a.readinessLevel == ReadinessLevel.red)) {
    return AthleteAttention.redFlag;
  }
  if (flag == FollowUpFlag.caution ||
      (a.hasReadiness && a.readinessLevel == ReadinessLevel.yellow)) {
    return AthleteAttention.caution;
  }
  if (a.hasReadiness && a.readinessLevel == ReadinessLevel.green) {
    return AthleteAttention.optimal;
  }
  return AthleteAttention.other;
}
