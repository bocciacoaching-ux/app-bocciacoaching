import 'package:get/get.dart';

/// Textos fijos que manda la API en español (bienestar…), con su clave de traducción.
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
};

/// Traduce un texto fijo del servidor al idioma de la app.
String textoServidor(String s) {
  final k = _textosServidor[s.trim()];
  return k == null ? s : k.tr;
}

/// Igual que [textoServidor], para listas.
List<String> textosServidor(List<String> l) => [for (final s in l) textoServidor(s)];
