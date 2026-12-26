import 'package:get/get.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:http/http.dart' as http;

import '../constants/app_config.dart';
import '../network/http_logger.dart';
import '../i18n/i18n_dates.dart';

/// Días de la semana (1 = lunes … 7 = domingo).
/// Días en el idioma de la app (1 = lunes).
List<String> get availabilityDayNames => [for (var d = 1; d <= 7; d++) nombreDia(d)];
const availabilityDayShort = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

/// Franjas del día en que el atleta puede entrenar.
enum DaySlot {
  morning(Symbols.wb_twilight_rounded),
  afternoon(Symbols.wb_sunny_rounded),
  evening(Symbols.nightlight_rounded);

  final IconData icon;
  const DaySlot(this.icon);

  /// Nombre y horario en el idioma de la app.
  String get label => 'slot.$name'.tr;
  String get hours => 'slot.$name.horas'.tr;

  /// Franja de una hora del día.
  static DaySlot of(int hour) => hour < 12 ? morning : (hour < 18 ? afternoon : evening);
}

class AvailabilityDay {
  final int dayOfWeek;
  final bool available;
  final bool morning;
  final bool afternoon;
  final bool evening;
  final int maxSessions;

  const AvailabilityDay({
    required this.dayOfWeek,
    this.available = true,
    this.morning = true,
    this.afternoon = true,
    this.evening = true,
    this.maxSessions = 1,
  });

  String get name => availabilityDayNames[dayOfWeek - 1];

  bool hasSlot(DaySlot s) => switch (s) {
        DaySlot.morning => morning,
        DaySlot.afternoon => afternoon,
        DaySlot.evening => evening,
      };

  List<DaySlot> get slots => DaySlot.values.where(hasSlot).toList();

  /// "Mañana y tarde · hasta 2 sesiones"
  String get summary {
    if (!available) return 'availability.noDisponible'.tr;
    final s = slots.length == 3 ? 'microcycleOverview.todoDia'.tr : slots.map((x) => x.label).join(' y ');
    return '$s · ${maxSessions == 1 ? '1 sesión' : 'hasta $maxSessions sesiones'}';
  }

  AvailabilityDay copyWith({bool? available, bool? morning, bool? afternoon, bool? evening, int? maxSessions}) =>
      AvailabilityDay(
        dayOfWeek: dayOfWeek,
        available: available ?? this.available,
        morning: morning ?? this.morning,
        afternoon: afternoon ?? this.afternoon,
        evening: evening ?? this.evening,
        maxSessions: maxSessions ?? this.maxSessions,
      );

  AvailabilityDay withSlot(DaySlot s, bool v) => switch (s) {
        DaySlot.morning => copyWith(morning: v),
        DaySlot.afternoon => copyWith(afternoon: v),
        DaySlot.evening => copyWith(evening: v),
      };

  factory AvailabilityDay.fromJson(Map<String, dynamic> j) => AvailabilityDay(
        dayOfWeek: (j['dayOfWeek'] as num?)?.toInt() ?? 1,
        available: j['available'] == true,
        morning: j['morning'] == true,
        afternoon: j['afternoon'] == true,
        evening: j['evening'] == true,
        maxSessions: (j['maxSessions'] as num?)?.toInt() ?? 1,
      );

  Map<String, dynamic> toJson() => {
        'dayOfWeek': dayOfWeek,
        'available': available,
        'morning': morning,
        'afternoon': afternoon,
        'evening': evening,
        'maxSessions': maxSessions,
      };
}

class AthleteAvailability {
  final String athleteId;

  /// false si el atleta aún no la definió (todos los días disponibles por defecto).
  final bool isSet;
  final List<AvailabilityDay> days;
  final String? notes;
  final DateTime? updatedAt;

  const AthleteAvailability({
    required this.athleteId,
    required this.isSet,
    required this.days,
    this.notes,
    this.updatedAt,
  });

  static List<AvailabilityDay> get defaultDays =>
      [for (var d = 1; d <= 7; d++) AvailabilityDay(dayOfWeek: d, available: d <= 5)];

  AvailabilityDay day(int dayOfWeek) =>
      days.firstWhere((d) => d.dayOfWeek == dayOfWeek, orElse: () => AvailabilityDay(dayOfWeek: dayOfWeek));

  factory AthleteAvailability.fromJson(Map<String, dynamic> j) {
    final days = (j['days'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(AvailabilityDay.fromJson)
        .toList()
      ..sort((a, b) => a.dayOfWeek.compareTo(b.dayOfWeek));
    return AthleteAvailability(
      athleteId: j['athleteId']?.toString() ?? '',
      isSet: j['isSet'] == true,
      days: days.length == 7 ? days : defaultDays,
      notes: j['notes']?.toString(),
      updatedAt: DateTime.tryParse(j['updatedAt']?.toString() ?? '')?.toLocal(),
    );
  }
}

/// Sesión ya programada en la semana.
class WeekSessionSlot {
  final String trainingSessionId;
  final int dayOfWeek;
  final String? time;
  const WeekSessionSlot({required this.trainingSessionId, required this.dayOfWeek, this.time});

  factory WeekSessionSlot.fromJson(Map<String, dynamic> j) => WeekSessionSlot(
        trainingSessionId: j['trainingSessionId']?.toString() ?? '',
        dayOfWeek: (j['dayOfWeek'] as num?)?.toInt() ?? 0,
        time: j['time']?.toString(),
      );
}

/// Disponibilidad del atleta en una semana y las sesiones que ya tiene.
class MicrocycleAvailability {
  final String athleteName;
  final AthleteAvailability availability;
  final List<WeekSessionSlot> sessions;

  const MicrocycleAvailability({required this.athleteName, required this.availability, required this.sessions});

  int sessionsOn(int dayOfWeek) => sessions.where((s) => s.dayOfWeek == dayOfWeek).length;

  factory MicrocycleAvailability.fromJson(Map<String, dynamic> j) => MicrocycleAvailability(
        athleteName: j['athleteName']?.toString() ?? 'disp.elAtleta'.tr,
        availability: AthleteAvailability.fromJson((j['availability'] as Map?)?.cast<String, dynamic>() ?? const {}),
        sessions: (j['sessions'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(WeekSessionSlot.fromJson)
            .toList(),
      );

  /// Advertencias al programar una sesión ese día (y a esa hora, si se conoce).
  /// Lista vacía = sin problemas. Solo avisa si el atleta definió su disponibilidad.
  List<String> warningsFor(int dayOfWeek, {TimeOfDay? time}) =>
      availabilityWarnings(athleteName, availability, dayOfWeek, sessionsOn(dayOfWeek), time: time);
}

/// Advertencias al programar en un día: no disponible, franja no disponible o día lleno.
/// [existing] = sesiones que ya tiene ese día (sin contar la que se crea).
List<String> availabilityWarnings(
  String athleteName,
  AthleteAvailability? a,
  int dayOfWeek,
  int existing, {
  TimeOfDay? time,
}) {
  if (a == null || !a.isSet || dayOfWeek < 1 || dayOfWeek > 7) return const [];
  final d = a.day(dayOfWeek);
  final first = athleteName.split(' ').first;
  final dayName = diaEnFrase(dayOfWeek);
  if (!d.available) return ['av.noPuedeDia'.trParams({'a': first, 'b': dayName})];
  final out = <String>[];
  if (time != null && !d.hasSlot(DaySlot.of(time.hour))) {
    final slot = DaySlot.of(time.hour);
    out.add('av.noPuedeFranja'.trParams({
      'a': first,
      'b': slot.label.toLowerCase(),
      'c': dayName,
      'd': d.slots.map((s) => s.label.toLowerCase()).join(' ${'tw.y'.tr} '),
    }));
  }
  if (existing + 1 > d.maxSessions) {
    out.add((d.maxSessions == 1 ? 'av.maxUna' : 'av.maxN').trParams({'a': '${existing + 1}', 'b': dayName, 'c': first, 'd': '${d.maxSessions}'}));
  }
  return out;
}

class AvailabilityResult<T> {
  final T? data;
  final String? error;
  final String? message;
  const AvailabilityResult({this.data, this.error, this.message});
  bool get ok => error == null && data != null;
}

/// Disponibilidad del atleta (`/api/v1/me/availability`) y su consulta por el entrenador.
class AvailabilityService {
  AvailabilityService._();
  static final AvailabilityService instance = AvailabilityService._();

  String get _base => AppConfig.baseUrl;
  static const _json = {'Content-Type': 'application/json'};

  Future<AvailabilityResult<AthleteAvailability>> mine() => _call(
        () => HttpLogger.get(Uri.parse('$_base/v1/me/availability'), showErrorNotices: false),
        (d) => AthleteAvailability.fromJson(d as Map<String, dynamic>),
        'availability.noPudoCargarTu'.tr,
      );

  Future<AvailabilityResult<AthleteAvailability>> save(List<AvailabilityDay> days, String? notes) => _call(
        () => HttpLogger.put(Uri.parse('$_base/v1/me/availability'),
            headers: _json,
            showErrorNotices: false,
            body: jsonEncode({'days': days.map((d) => d.toJson()).toList(), 'notes': notes})),
        (d) => AthleteAvailability.fromJson(d as Map<String, dynamic>),
        'availability.noPudoGuardarTu'.tr,
      );

  Future<AvailabilityResult<AthleteAvailability>> forAthlete(String athleteId) => _call(
        () => HttpLogger.get(Uri.parse('$_base/v1/coach/athletes/$athleteId/availability'), showErrorNotices: false),
        (d) => AthleteAvailability.fromJson(d as Map<String, dynamic>),
        'availability.noPudoCargarDisponibilidad'.tr,
      );

  Future<AvailabilityResult<MicrocycleAvailability>> forMicrocycle(String microcycleId, {String? excludeSessionId}) =>
      _call(
        () => HttpLogger.get(
            Uri.parse('$_base/v1/coach/microcycles/$microcycleId/availability'
                '${excludeSessionId == null ? '' : '?excludeSessionId=$excludeSessionId'}'),
            showErrorNotices: false),
        (d) => MicrocycleAvailability.fromJson(d as Map<String, dynamic>),
        'availability.noPudoCargarDisponibilidad'.tr,
      );

  Future<AvailabilityResult<T>> _call<T>(
    Future<http.Response> Function() request,
    T Function(Object? data) parse,
    String fallback,
  ) async {
    try {
      final res = await request();
      final body = res.body.isEmpty ? null : jsonDecode(res.body);
      final message = body is Map ? body['message']?.toString() : null;
      if (res.statusCode >= 200 && res.statusCode < 300 && body is Map && body['success'] != false) {
        return AvailabilityResult(data: parse(body['data']), message: message);
      }
      if ((res.statusCode == 404 && message == null) || res.statusCode == 405) {
        return AvailabilityResult(error: 'availability.servidorAunNoTiene'.tr);
      }
      return AvailabilityResult(error: message ?? fallback);
    } catch (_) {
      return AvailabilityResult(error: 'profileVerification.sinConexionConServidor'.tr);
    }
  }
}
