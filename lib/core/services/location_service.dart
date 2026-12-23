import 'package:get/get.dart';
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
        return LocationResult(error: 'location.activaUbicacionGpsTu'.tr);
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        return LocationResult(
            error: 'location.tuEntrenadorPideVerificar'.tr);
      }
      if (permission == LocationPermission.deniedForever) {
        return LocationResult(
            error: 'location.permisoUbicacionEstaBloqueado'.tr);
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return LocationResult(fix: LocationFix(pos.latitude, pos.longitude, pos.accuracy));
    } on TimeoutException {
      return LocationResult(error: 'location.noPudoObtenerTu'.tr);
    } catch (_) {
      return LocationResult(error: 'location.noPudoObtenerTu2'.tr);
    }
  }
}
