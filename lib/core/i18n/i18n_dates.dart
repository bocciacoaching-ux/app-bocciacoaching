import 'package:get/get.dart';

/// Fechas cortas en el idioma de la app: "28 dic 2026", "Dec 28, 2026",
/// "28 dez 2026". Para las pantallas migradas a los tres idiomas.

const _mesesEs = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
const _mesesEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _mesesPt = ['jan', 'fev', 'mar', 'abr', 'mai', 'jun', 'jul', 'ago', 'set', 'out', 'nov', 'dez'];

String _lang() => Get.locale?.languageCode ?? 'es';

String _mes(int month) => switch (_lang()) {
      'en' => _mesesEn[month - 1],
      'pt' => _mesesPt[month - 1],
      _ => _mesesEs[month - 1],
    };

/// "28 dic 2026" (es/pt) o "Dec 28, 2026" (en). Con [year] en false, sin el año.
String fechaCorta(DateTime d, {bool year = true}) {
  if (_lang() == 'en') return year ? '${_mes(d.month)} ${d.day}, ${d.year}' : '${_mes(d.month)} ${d.day}';
  return year ? '${d.day} ${_mes(d.month)} ${d.year}' : '${d.day} ${_mes(d.month)}';
}

const _diasEs = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];
const _diasEn = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _diasPt = ['segunda-feira', 'terça-feira', 'quarta-feira', 'quinta-feira', 'sexta-feira', 'sábado', 'domingo'];
const _largosEs = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];
const _largosEn = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const _largosPt = ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];

/// "lunes 22 de diciembre" (es), "Monday, December 22" (en), "segunda-feira, 22 de dezembro" (pt).
String fechaLarga(DateTime d) => switch (_lang()) {
      'en' => '${_diasEn[d.weekday - 1]}, ${_largosEn[d.month - 1]} ${d.day}',
      'pt' => '${_diasPt[d.weekday - 1]}, ${d.day} de ${_largosPt[d.month - 1]}',
      _ => '${_diasEs[d.weekday - 1]} ${d.day} de ${_largosEs[d.month - 1]}',
    };

const _cortosEs = ['LUN', 'MAR', 'MIÉ', 'JUE', 'VIE', 'SÁB', 'DOM'];
const _cortosEn = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
const _cortosPt = ['SEG', 'TER', 'QUA', 'QUI', 'SEX', 'SÁB', 'DOM'];

/// Abreviatura del día de la semana (1 = lunes), en mayúsculas.
String diaCorto(int weekday) => switch (_lang()) {
      'en' => _cortosEn[weekday - 1],
      'pt' => _cortosPt[weekday - 1],
      _ => _cortosEs[weekday - 1],
    };

/// Nombre automático de una evaluación: "Fuerza · 23 dic 2026 12:32".
/// Así el entrenador no tiene que escribirlo y queda único por fecha y hora.
String nombreEvaluacion(String prueba, DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '$prueba · ${fechaCorta(d)} ${two(d.hour)}:${two(d.minute)}';
}

/// Abreviatura del mes (1 = enero): "dic" / "Dec" / "dez".
String mesCorto(int month) => _mes(month);

const _diasCapEs = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];
const _diasCapPt = ['Segunda-feira', 'Terça-feira', 'Quarta-feira', 'Quinta-feira', 'Sexta-feira', 'Sábado', 'Domingo'];

/// "Martes 22 de dic" (es), "Tuesday, Dec 22" (en), "Terça-feira, 22 de dez" (pt).
String diaYFecha(DateTime d) => switch (_lang()) {
      'en' => '${_diasEn[d.weekday - 1]}, ${_mesesEn[d.month - 1]} ${d.day}',
      'pt' => '${_diasCapPt[d.weekday - 1]}, ${d.day} de ${_mesesPt[d.month - 1]}',
      _ => '${_diasCapEs[d.weekday - 1]} ${d.day} de ${_mesesEs[d.month - 1]}',
    };

/// "Martes 22 de diciembre" (es), "Tuesday, December 22" (en), "Terça-feira, 22 de dezembro" (pt).
String diaYFechaLarga(DateTime d) => switch (_lang()) {
      'en' => '${_diasEn[d.weekday - 1]}, ${_largosEn[d.month - 1]} ${d.day}',
      'pt' => '${_diasCapPt[d.weekday - 1]}, ${d.day} de ${_largosPt[d.month - 1]}',
      _ => '${_diasCapEs[d.weekday - 1]} ${d.day} de ${_largosEs[d.month - 1]}',
    };

const _tresEs = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
const _tresEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _tresPt = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];

/// "Lun" / "Mon" / "Seg" (1 = lunes).
String diaTres(int weekday) => switch (_lang()) {
      'en' => _tresEn[weekday - 1],
      'pt' => _tresPt[weekday - 1],
      _ => _tresEs[weekday - 1],
    };
