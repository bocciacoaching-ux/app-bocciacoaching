import 'package:get/get.dart';

/// Textos fijos que manda la API en español (cuestionario y retroalimentación de bienestar), con su clave de traducción.
/// Si llega un texto que no está aquí (o ya traducido), se muestra tal cual.
const _textosServidor = <String, String>{
  'Atención: Reportaste dolor muscular agudo. Evita trabajar esa zona específica hoy para prevenir un desgarro o mayor lesión.': 'srv.wDolor',
  'Tu coordinación y tiempo de reacción están reducidos por falta de sueño. Evita lanzamientos técnicos complejos.': 'srv.wSueno',
  'El estrés mental alto aumenta la percepción de esfuerzo. Sé amable contigo mismo/a si el entrenamiento se siente más pesado de lo normal.': 'srv.wEstres',
  'Reportaste fatiga alta. Prioriza la calidad sobre la cantidad de lanzamientos y toma pausas más largas entre series.': 'srv.wFatiga',
  'Tu estado de ánimo está bajo hoy. Coméntaselo a tu entrenador si lo necesitas; ajustar la sesión también es parte del entrenamiento.': 'srv.wAnimo',
  'Óptimo': 'srv.fOptimo',
  'Listo para entrenar': 'srv.fListo',
  'El sistema nervioso y muscular está recuperado. Alta capacidad de adaptación al estrés físico.': 'srv.fDiagVerde',
  'Puedes entrenar con la intensidad planificada.': 'srv.fVerdeT1',
  'Mantén tus rutinas de sueño e hidratación.': 'srv.fVerdeL1',
  'Precaución': 'srv.fPrecaucion',
  'Modificación Inteligente': 'srv.fModificacion',
  'Tu puntaje general es bueno, pero reportaste un indicador crítico. Ajusta tu sesión de hoy.': 'srv.fDiagVeto',
  'Tu cuerpo muestra señales de fatiga moderada.': 'srv.fDiagAmarillo',
  'Reduce la intensidad de tu sesión de hoy un 20%.': 'srv.fAmarT1',
  'Elimina los ejercicios de fortalecimiento o potencia hoy.': 'srv.fAmarT2',
  'Mantén la técnica, tu efectividad puede estar más baja.': 'srv.fAmarT3',
  'Intenta dormir 30 minutos extra esta noche.': 'srv.fAmarL1',
  'Asegura tu hidratación post-entreno.': 'srv.fAmarL2',
  'Peligro': 'srv.fPeligro',
  'Recuperación Obligatoria': 'srv.fRecuperacion',
  'Tu capacidad de recuperación está comprometida. Entrenar fuerte hoy es contraproducente.': 'srv.fDiagRojo',
  'RECOMENDADO: Cambia tu sesión por Descanso Activo: pocos lanzamientos, entrenamiento teórico táctico o estratégico.': 'srv.fRojoT1',
  'SI DECIDES ENTRENAR: Limita la sesión a 30 minutos y mantén la intensidad del entrenamiento baja.': 'srv.fRojoT2',
  'Prioridad absoluta al sueño hoy (siestas recomendadas).': 'srv.fRojoL1',
  'Realiza actividades de descompresión mental (lectura, meditación).': 'srv.fRojoL2',
  'Cuestionario de Bienestar de McLean (2010)': 'srv.qNombre',
  'Fatiga': 'srv.qFatiga',
  '¿Qué tan fatigado te sientes hoy?': 'srv.qFatigaP',
  'Siempre cansado': 'srv.o1',
  'Muy cansado': 'srv.o2',
  'Normal': 'srv.oNormal',
  'Fresco': 'srv.o4',
  'Muy fresco': 'srv.o5',
  'Calidad de Sueño': 'srv.qSueno',
  '¿Cómo dormiste anoche?': 'srv.qSuenoP',
  'Insomnio / Pésimo': 'srv.o6',
  'Sueño agitado': 'srv.o7',
  'Dificultad media': 'srv.o8',
  'Buen sueño': 'srv.o9',
  'Muy reparador': 'srv.o10',
  'Dolor Muscular': 'srv.qDolor',
  '¿Sientes dolor muscular general?': 'srv.qDolorP',
  'Muy adolorido': 'srv.o11',
  'Adolorido': 'srv.o12',
  'Poco dolor': 'srv.o13',
  'Sin dolor / Genial': 'srv.o14',
  'Niveles de Estrés': 'srv.qEstres',
  '¿Qué tan estresado te sientes?': 'srv.qEstresP',
  'Muy estresado': 'srv.o15',
  'Estresado': 'srv.o16',
  'Relajado': 'srv.o17',
  'Muy relajado': 'srv.o18',
  'Estado de Ánimo': 'srv.qAnimo',
  '¿Cuál es tu estado de ánimo?': 'srv.qAnimoP',
  'Muy molesto/Irritable': 'srv.o19',
  'Molesto': 'srv.o20',
  'Buen humor': 'srv.o21',
  'Muy positivo': 'srv.o22',
  'Tienes una sesión en curso. ¡Termínala para sumar a tu racha!': 'srv.rCurso',
  'Tu sesión de hoy te espera. ¡Empieza tu racha!': 'srv.rHoy',
  'Buen comienzo. Cada sesión cuenta.': 'srv.rComienzo',
  'Retoma tu ritmo: la próxima sesión inicia una nueva racha.': 'srv.rRetoma',
  'Completa tu primera sesión para empezar tu racha.': 'srv.rPrimera',
};

/// Textos del servidor con un valor (el primer grupo de la expresión pasa como @a).
final _plantillasServidor = <(RegExp, String)>[
  (RegExp(r'^¡No pierdas tu racha de (\d+)! Completa la sesión de hoy\.$'), 'srv.rRiesgo'),
  (RegExp(r'^¡Imparable! (\d+) sesiones seguidas\.$'), 'srv.rImparable'),
  (RegExp(r'^¡Vas en racha! (\d+) sesiones seguidas\.$'), 'srv.rRacha'),
];

/// Traduce un texto fijo del servidor al idioma de la app.
String textoServidor(String s) {
  final t = s.trim();
  final k = _textosServidor[t];
  if (k != null) return k.tr;
  for (final (re, key) in _plantillasServidor) {
    final m = re.firstMatch(t);
    if (m != null) return key.trParams({'a': m.group(1) ?? ''});
  }
  return s;
}

/// Igual que [textoServidor], para listas.
List<String> textosServidor(List<String> l) => [for (final s in l) textoServidor(s)];
