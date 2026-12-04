import 'dart:async';

import 'package:geolocator/geolocator.dart';

/// Posición del dispositivo para comprobar que el atleta está en el escenario.
class LocationFix {
  final double latitude;
  final double longitude;

  /// Precisión estimada en metros.
  final double accuracy;
  const LocationFix(this.latitude, this.longitude, this.accuracy);
}

class LocationResult {
  final LocationFix? fix;
  final String? error;
  const LocationResult({this.fix, this.error});
  bool get ok => fix != null;
}

/// Ubicación actual del dispositivo (pide permiso si hace falta).
abstract final class LocationService {
  static Future<LocationResult> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocationResult(error: 'Activa la ubicación (GPS) de tu dispositivo para iniciar la sesión.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        return const LocationResult(
            error: 'Tu entrenador pide verificar que estás en el escenario. Permite el acceso a la ubicación.');
      }
      if (permission == LocationPermission.deniedForever) {
        return const LocationResult(
            error: 'El permiso de ubicación está bloqueado. Habilítalo en los ajustes del dispositivo.');
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return LocationResult(fix: LocationFix(pos.latitude, pos.longitude, pos.accuracy));
    } on TimeoutException {
      return const LocationResult(error: 'No se pudo obtener tu ubicación a tiempo. Intenta de nuevo al aire libre o cerca de una ventana.');
    } catch (_) {
      return const LocationResult(error: 'No se pudo obtener tu ubicación.');
    }
  }
}
