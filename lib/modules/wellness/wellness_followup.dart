// Reglas de las ramificaciones del cuestionario diario (preguntas de
// seguimiento) y textos en español. Todo es puro (sin Flutter) para poder
// probarlo con `flutter test` sin widgets.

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

/// Calcula la bandera del dolor con las reglas del producto:
///
/// - **Ruta roja**: unilateral + (punzante o quemazón) + (duele en
///   movimiento o en reposo) + intensidad > 5.
/// - **Precaución**: dolor unilateral en una zona articular con intensidad
///   > 4, o al menos un descriptor de alarma (punzante, quemazón, en
///   movimiento, en reposo) sin cumplir toda la ruta roja.
/// - **Ruta verde**: bilateral + pesantez (sin descriptores de alarma) +
///   mejora al calentar + intensidad < 5.
FollowUpFlag evaluatePainFlag(WellnessFollowUp? f) {
  if (f == null || !f.hasPain) return FollowUpFlag.none;
  final intensity = f.painIntensity ?? 0;
  final unilateral = f.painSide == PainSide.unilateral;
  final redNature = f.painNature.any((n) => n.isRedFlag);
  final redBehavior = f.painBehavior?.isRedFlag ?? false;

  if (unilateral && redNature && redBehavior && intensity > 5) {
    return FollowUpFlag.red;
  }
  final jointCaution =
      unilateral && intensity > 4 && f.painAreas.any((a) => isJointArea(a.id));
  if (jointCaution || redNature || redBehavior) return FollowUpFlag.caution;

  if (f.painSide == PainSide.bilateral &&
      f.painNature.contains(PainNature.heaviness) &&
      f.painBehavior == PainBehavior.coldImproves &&
      intensity < 5) {
    return FollowUpFlag.green;
  }
  return FollowUpFlag.none;
}

/// Mensaje que acompaña a cada bandera (vacío para [FollowUpFlag.none]).
String painFlagMessage(FollowUpFlag flag) => switch (flag) {
      FollowUpFlag.red => 'Bandera roja: evaluación clínica recomendada',
      FollowUpFlag.caution =>
        'Precaución: vigilar la zona y ajustar la carga de hoy',
      FollowUpFlag.green =>
        'Probable fatiga muscular (DOMS): recuperación activa y movilidad',
      FollowUpFlag.none => '',
    };

/// Sugiere el lado según las zonas: si alguna zona tiene su par del otro
/// lado (derecho/izquierdo) o es central, bilateral; si todas son de un
/// solo lado, unilateral. `null` si no hay zonas.
PainSide? suggestPainSide(Iterable<WellnessPainArea> areas) {
  if (areas.isEmpty) return null;
  var right = false, left = false, center = false;
  for (final a in areas) {
    final id = a.id;
    if (id.contains('_der')) {
      right = true;
    } else if (id.contains('_izq')) {
      left = true;
    } else {
      center = true;
    }
  }
  if (right && left) return PainSide.bilateral;
  if (center) return PainSide.bilateral;
  return PainSide.unilateral;
}

// ─────────────────────────────────────────────────────────────────────────────
// Textos
// ─────────────────────────────────────────────────────────────────────────────

extension PainSideText on PainSide {
  String get label => switch (this) {
        PainSide.unilateral => 'Unilateral',
        PainSide.bilateral => 'Bilateral',
      };

  String get hint => switch (this) {
        PainSide.unilateral => 'Un solo lado',
        PainSide.bilateral => 'Ambos lados',
      };
}

extension PainNatureText on PainNature {
  String get label => switch (this) {
        PainNature.heaviness => 'Pesantez / Cansancio profundo',
        PainNature.stiffness => 'Rigidez / Tensión al estirar',
        PainNature.sharp => 'Punzante / Pinchazo agudo',
        PainNature.burning => 'Quemazón / Hormigueo / Corriente',
      };

  String get short => switch (this) {
        PainNature.heaviness => 'Pesantez',
        PainNature.stiffness => 'Rigidez',
        PainNature.sharp => 'Punzante',
        PainNature.burning => 'Quemazón / hormigueo',
      };
}

extension PainBehaviorText on PainBehavior {
  String get label => switch (this) {
        PainBehavior.onPressure => 'Solo al presionar la zona',
        PainBehavior.coldImproves => 'Duele en frío, pero mejora al calentar',
        PainBehavior.duringMovement =>
          'Duele durante el movimiento e interrumpe el lanzamiento',
        PainBehavior.atRest => 'Duele en reposo / No me deja dormir',
      };

  String get short => switch (this) {
        PainBehavior.onPressure => 'Solo al presionar',
        PainBehavior.coldImproves => 'Mejora al calentar',
        PainBehavior.duringMovement => 'Interrumpe el lanzamiento',
        PainBehavior.atRest => 'Duele en reposo',
      };
}

extension FatigueTypeText on FatigueType {
  String get label => switch (this) {
        FatigueType.heaviness => 'Pesadez en todo el cuerpo',
        FatigueType.mentalFog => 'Niebla mental / Dificultad para concentrarme',
        FatigueType.lowEnergy => 'Falta de energía / Desmotivación',
      };

  String get short => switch (this) {
        FatigueType.heaviness => 'Pesadez en todo el cuerpo',
        FatigueType.mentalFog => 'Niebla mental',
        FatigueType.lowEnergy => 'Falta de energía',
      };
}

extension StressSourceText on StressSource {
  String get label => switch (this) {
        StressSource.sport => 'Presión deportiva / Rendimiento',
        StressSource.personal => 'Temas personales / Familiares',
        StressSource.workStudy => 'Carga laboral / Académica',
        StressSource.health => 'Problemas de salud generales',
      };

  String get short => switch (this) {
        StressSource.sport => 'Presión deportiva',
        StressSource.personal => 'Temas personales',
        StressSource.workStudy => 'Carga laboral / académica',
        StressSource.health => 'Salud general',
      };
}

/// Descriptor de la intensidad EVA 0..10.
String painIntensityLabel(int v) => switch (v) {
      0 => 'Sin dolor',
      <= 3 => 'Leve',
      <= 6 => 'Moderado',
      <= 9 => 'Intenso',
      _ => 'Máximo dolor',
    };

/// Una línea de alerta para el entrenador.
class FollowUpAlert {
  final FollowUpFlag flag;
  final String text;
  const FollowUpAlert(this.flag, this.text);

  @override
  bool operator ==(Object other) =>
      other is FollowUpAlert && other.flag == flag && other.text == text;

  @override
  int get hashCode => Object.hash(flag, text);
}

/// Líneas de alerta detalladas del seguimiento, la más grave primero. Por
/// ejemplo: «Reporta dolor unilateral en Deltoides anterior derecho (6/10) ·
/// Punzante · Interrumpe el lanzamiento — evaluación clínica recomendada».
List<FollowUpAlert> followUpAlerts(WellnessFollowUp? f) {
  if (f == null || f.isEmpty) return const [];
  final alerts = <FollowUpAlert>[];
  if (f.hasPain) {
    final flag = evaluatePainFlag(f);
    final side = switch (f.painSide) {
      PainSide.unilateral => ' unilateral',
      PainSide.bilateral => ' bilateral',
      null => '',
    };
    final where = f.painAreas.isEmpty
        ? ''
        : ' en ${f.painAreas.map((a) => a.name).join(', ')}';
    final intensity = f.painIntensity == null ? '' : ' (${f.painIntensity}/10)';
    final parts = [
      'Reporta dolor$side$where$intensity',
      ...f.painNature.map((n) => n.short),
      if (f.painBehavior != null) f.painBehavior!.short,
    ];
    final suffix = switch (flag) {
      FollowUpFlag.red => ' — evaluación clínica recomendada',
      FollowUpFlag.caution => ' — en precaución',
      FollowUpFlag.green => ' — probable fatiga muscular (DOMS)',
      FollowUpFlag.none => '',
    };
    alerts.add(FollowUpAlert(flag, '${parts.join(' · ')}$suffix'));
  }
  if (f.fatigueType != null) {
    alerts.add(
        FollowUpAlert(FollowUpFlag.none, 'Fatiga: ${f.fatigueType!.short}'));
  }
  if (f.stressSources.isNotEmpty) {
    alerts.add(FollowUpAlert(FollowUpFlag.none,
        'Fuente de tensión: ${f.stressSources.map((s) => s.short).join(', ')}'));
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
