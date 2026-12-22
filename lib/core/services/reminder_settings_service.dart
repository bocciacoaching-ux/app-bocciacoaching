import 'dart:convert';

import '../constants/app_config.dart';
import '../network/http_logger.dart';

/// Recordatorios automáticos del usuario, guardados en el servidor
/// (`/api/v1/me/reminders`): el aviso una hora antes de la sesión programada
/// y el del bienestar diario a la hora elegida.
class ReminderSettings {
  final bool sessionReminders;
  final bool wellnessReminders;

  /// Hora local (0-23) del recordatorio de bienestar.
  final int wellnessHour;

  const ReminderSettings({
    this.sessionReminders = true,
    this.wellnessReminders = true,
    this.wellnessHour = 7,
  });

  factory ReminderSettings.fromJson(Map<String, dynamic> j) => ReminderSettings(
        sessionReminders: j['sessionReminders'] as bool? ?? true,
        wellnessReminders: j['wellnessReminders'] as bool? ?? true,
        wellnessHour: (j['wellnessHour'] as num?)?.toInt().clamp(0, 23) ?? 7,
      );

  Map<String, dynamic> toJson() => {
        'sessionReminders': sessionReminders,
        'wellnessReminders': wellnessReminders,
        'wellnessHour': wellnessHour,
      };

  ReminderSettings copyWith({bool? sessionReminders, bool? wellnessReminders, int? wellnessHour}) => ReminderSettings(
        sessionReminders: sessionReminders ?? this.sessionReminders,
        wellnessReminders: wellnessReminders ?? this.wellnessReminders,
        wellnessHour: wellnessHour ?? this.wellnessHour,
      );
}

class ReminderSettingsService {
  ReminderSettingsService._();
  static final ReminderSettingsService instance = ReminderSettingsService._();

  static String get _base => '${AppConfig.baseUrl}/v1/me/reminders';

  Future<ReminderSettings?> get() async {
    try {
      final response = await HttpLogger.get(Uri.parse(_base));
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final data = decoded['data'];
      return data is Map<String, dynamic> ? ReminderSettings.fromJson(data) : null;
    } catch (_) {
      return null;
    }
  }

  Future<bool> save(ReminderSettings settings) async {
    try {
      final response = await HttpLogger.put(
        Uri.parse(_base),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(settings.toJson()),
      );
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}
