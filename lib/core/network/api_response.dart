/// Envoltorio comun de las respuestas de la API:
/// `{ "success": bool, "message": string, "data": T | null }`.
class ApiResponse<T> {
  final bool success;
  final String? message;
  final T? data;

  const ApiResponse({required this.success, this.message, this.data});

  /// [parseData] convierte el `data` crudo (solo se llama si no es `null`).
  factory ApiResponse.fromJson(
    Map<String, dynamic> json,
    T Function(Object data) parseData,
  ) {
    final raw = json['data'];
    final message = json['message']?.toString();
    return ApiResponse<T>(
      success: json['success'] != false,
      message: (message == null || message.trim().isEmpty) ? null : message,
      data: raw == null ? null : parseData(raw),
    );
  }

  Map<String, dynamic> toJson(Object? Function(T data) encodeData) => {
        'success': success,
        'message': message,
        'data': data == null ? null : encodeData(data as T),
      };
}
