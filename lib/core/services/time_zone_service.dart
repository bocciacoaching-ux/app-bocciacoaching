import 'package:flutter/foundation.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

/// Zona horaria IANA del dispositivo (p. ej. `America/Bogota`), para la
/// cabecera `X-Time-Zone`: el backend decide que es "hoy" con ella.
///
/// Se obtiene una vez al arrancar ([init]) y queda en cache.
class TimeZoneService {
  TimeZoneService._();

  static final TimeZoneService instance = TimeZoneService._();

  String? _timeZone;

  /// Zona IANA en cache. Si aun no se pudo leer, usa una zona `Etc/GMT±N`
  /// equivalente al desfase actual del dispositivo (mejor que UTC: a las
  /// 8 p. m. en Colombia, UTC ya es "manana").
  String get timeZone => _timeZone ?? fallbackFor(DateTime.now().timeZoneOffset);

  Future<void> init() async {
    try {
      // Segun la version del paquete devuelve un String o un objeto con
      // `identifier`; se aceptan ambos.
      final Object result = await FlutterTimezone.getLocalTimezone();
      final id = result is String ? result : (result as dynamic).identifier;
      if (id is String && id.trim().isNotEmpty) _timeZone = id.trim();
    } catch (e) {
      debugPrint('[TimeZoneService] No se pudo leer la zona horaria: $e');
    }
  }

  /// Zona IANA `Etc/GMT±N` para un desfase entero (el signo de las zonas
  /// `Etc/` es inverso: UTC-5 → `Etc/GMT+5`). Desfases no enteros → UTC.
  static String fallbackFor(Duration offset) {
    if (offset.inMinutes % 60 != 0) return 'UTC';
    final hours = offset.inHours;
    if (hours == 0) return 'UTC';
    return hours < 0 ? 'Etc/GMT+${-hours}' : 'Etc/GMT-$hours';
  }

  @visibleForTesting
  set debugTimeZone(String? value) => _timeZone = value;
}
