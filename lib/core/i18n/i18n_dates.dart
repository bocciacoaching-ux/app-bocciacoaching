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
