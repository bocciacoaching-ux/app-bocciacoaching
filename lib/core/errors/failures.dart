import 'package:get/get.dart';

/// Clase base para representar fallos en la capa de dominio.
class Failure {
  final String message;
  final int? statusCode;

  const Failure(this.message, {this.statusCode});

  @override
  String toString() => 'Failure: $message';
}

class ServerFailure extends Failure {
  const ServerFailure(super.message, {super.statusCode});
}

class NetworkFailure extends Failure {
  NetworkFailure([super.message = 'failures.sinConexionInternet'.tr]);
}

class CacheFailure extends Failure {
  CacheFailure([super.message = 'failures.errorAlmacenamientoLocal'.tr]);
}

class AuthFailure extends Failure {
  AuthFailure([super.message = 'failures.errorAutenticacion'.tr]);
}
