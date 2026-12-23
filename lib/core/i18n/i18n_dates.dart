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

String _two(int n) => n.toString().padLeft(2, '0');

const _pruebaEs = {'fuerza': 'Control de fuerza', 'direccion': 'Control de dirección', 'saremas': 'SAREMAS+'};

/// Nombre automático de una evaluación, que se guarda siempre en español
/// ("Control de fuerza · 23 dic 2026 12:32") para que sea el mismo dato sea
/// cual sea el idioma de quien la crea. Para mostrarlo: [nombreEvaluacionVisible].
/// [tipo]: 'fuerza', 'direccion' o 'saremas'.
String nombreEvaluacion(String tipo, DateTime d) =>
    '${_pruebaEs[tipo] ?? tipo} · ${d.day} ${_mesesEs[d.month - 1]} ${d.year} ${_two(d.hour)}:${_two(d.minute)}';

/// Nombres de la prueba que pudo tener un nombre automático (en cualquier idioma).
const _pruebaPorNombre = {
  'control de fuerza': 'fuerza', 'strength control': 'fuerza', 'controle de força': 'fuerza',
  'fuerza': 'fuerza', 'strength': 'fuerza', 'força': 'fuerza',
  'control de dirección': 'direccion', 'direction control': 'direccion', 'controle de direção': 'direccion',
  'dirección': 'direccion', 'direction': 'direccion', 'direção': 'direccion',
  'saremas+': 'saremas',
};

int? _mesPorAbrev(String m) {
  final x = m.toLowerCase().replaceAll('.', '');
  for (final lista in [_mesesEs, _mesesEn, _mesesPt]) {
    final i = lista.indexWhere((e) => e.toLowerCase() == x);
    if (i >= 0) return i + 1;
  }
  return null;
}

final _reNombre = RegExp(r'^(.+?) · (.+)$');
final _reFechaDiaMes = RegExp(r'^(\d{1,2}) ([A-Za-zçÇ.]{3,4}) (\d{4}) (\d{1,2}):(\d{2})$');
final _reFechaMesDia = RegExp(r'^([A-Za-z.]{3,4}) (\d{1,2}), (\d{4}) (\d{1,2}):(\d{2})$');

/// Nombre de una evaluación para mostrar. Si es un nombre automático
/// ("Control de fuerza · 23 dic 2026 13:24", también los que quedaron en
/// inglés o portugués), se muestra en el idioma de la app; un nombre escrito
/// por el entrenador se deja como está.
String nombreEvaluacionVisible(String? nombre) {
  final n = (nombre ?? '').trim();
  final m = _reNombre.firstMatch(n);
  if (m == null) return n;
  final tipo = _pruebaPorNombre[m.group(1)!.toLowerCase()];
  if (tipo == null) return n;
  final f = m.group(2)!;
  int? dia, mes, anio, hora, min;
  final a = _reFechaDiaMes.firstMatch(f);
  final b = _reFechaMesDia.firstMatch(f);
  if (a != null) {
    dia = int.parse(a.group(1)!);
    mes = _mesPorAbrev(a.group(2)!);
    anio = int.parse(a.group(3)!);
    hora = int.parse(a.group(4)!);
    min = int.parse(a.group(5)!);
  } else if (b != null) {
    mes = _mesPorAbrev(b.group(1)!);
    dia = int.parse(b.group(2)!);
    anio = int.parse(b.group(3)!);
    hora = int.parse(b.group(4)!);
    min = int.parse(b.group(5)!);
  }
  if (mes == null || dia == null || anio == null || hora == null || min == null) return n;
  final d = DateTime(anio, mes, dia, hora, min);
  final prueba = switch (tipo) {
    'fuerza' => 'ev.tituloFuerza'.tr,
    'direccion' => 'ev.tituloDireccion'.tr,
    _ => 'SAREMAS+',
  };
  return '$prueba · ${fechaCorta(d)} ${_two(d.hour)}:${_two(d.minute)}';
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

/// "Diciembre 2026" / "December 2026" / "Dezembro 2026".
String mesYAnio(DateTime d) {
  final m = switch (_lang()) {
    'en' => _largosEn[d.month - 1],
    'pt' => _largosPt[d.month - 1],
    _ => _largosEs[d.month - 1],
  };
  return '${m[0].toUpperCase()}${m.substring(1)} ${d.year}';
}

/// "Martes 22 de diciembre de 2026" / "Tuesday, December 22, 2026" / "Terça-feira, 22 de dezembro de 2026".
String diaYFechaConAnio(DateTime d) => _lang() == 'en' ? '${diaYFechaLarga(d)}, ${d.year}' : '${diaYFechaLarga(d)} de ${d.year}';

/// Nombre del día (1 = lunes), con mayúscula: "Lunes" / "Monday" / "Segunda-feira".
String nombreDia(int weekday) => switch (_lang()) {
      'en' => _diasEn[weekday - 1],
      'pt' => _diasCapPt[weekday - 1],
      _ => _diasCapEs[weekday - 1],
    };

/// El servidor manda el día de la semana en español ("Lunes", "miércoles"):
/// lo muestra en el idioma de la app. Si no lo reconoce, lo deja igual.
String diaDelServidor(String nombre) {
  String plano(String x) => x.toLowerCase().replaceAll('é', 'e').replaceAll('á', 'a').trim();
  final i = _diasEs.indexWhere((d) => plano(d) == plano(nombre));
  return i < 0 ? nombre : nombreDia(i + 1);
}

/// Nombre del día dentro de una frase (1 = lunes): "lunes" / "Monday" / "segunda-feira".
String diaEnFrase(int weekday) => switch (_lang()) {
      'en' => _diasEn[weekday - 1],
      'pt' => _diasPt[weekday - 1],
      _ => _diasEs[weekday - 1],
    };

int _indiceDia(String nombre) {
  String plano(String x) => x.toLowerCase().replaceAll('é', 'e').replaceAll('á', 'a').trim();
  return _diasEs.indexWhere((d) => plano(d) == plano(nombre));
}

/// Día que manda el servidor en español, dentro de una frase: "lunes" / "Monday" / "segunda-feira".
String diaDelServidorEnFrase(String nombre) {
  final i = _indiceDia(nombre);
  return i < 0 ? nombre.toLowerCase() : diaEnFrase(i + 1);
}

/// Día que manda el servidor en español, abreviado: "Lun" / "Mon" / "Seg".
String diaDelServidorCorto(String nombre) {
  final i = _indiceDia(nombre);
  if (i >= 0) return diaTres(i + 1);
  return nombre.length <= 3 ? nombre : nombre.substring(0, 3);
}

/// "3 de febrero de 2026" / "February 3, 2026" / "3 de fevereiro de 2026".
String fechaLargaConAnio(DateTime d) => switch (_lang()) {
      'en' => '${_largosEn[d.month - 1]} ${d.day}, ${d.year}',
      'pt' => '${d.day} de ${_largosPt[d.month - 1]} de ${d.year}',
      _ => '${d.day} de ${_largosEs[d.month - 1]} de ${d.year}',
    };

/// "3 de febrero" / "February 3" / "3 de fevereiro".
String diaYMes(DateTime d) => switch (_lang()) {
      'en' => '${_largosEn[d.month - 1]} ${d.day}',
      'pt' => '${d.day} de ${_largosPt[d.month - 1]}',
      _ => '${d.day} de ${_largosEs[d.month - 1]}',
    };
