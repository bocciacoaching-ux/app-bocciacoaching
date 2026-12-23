import 'dart:math' as math;

import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:boccia_coaching_app/core/theme/app_dimens.dart';

/// Selector de rango de fechas (fecha inicial y fecha final en un solo calendario).
/// Devuelve solo fechas (sin hora) o null si se canceló.
/// En teléfonos ocupa la pantalla; en tablet y escritorio se muestra como diálogo centrado.
Future<DateTimeRange?> pickDateRange(
  BuildContext context, {
  DateTime? start,
  DateTime? end,
  required DateTime firstDate,
  required DateTime lastDate,
  String? helpText,
}) async {
  final first = DateUtils.dateOnly(firstDate);
  final last = DateUtils.dateOnly(lastDate);
  DateTime clamp(DateTime d) {
    final x = DateUtils.dateOnly(d);
    if (x.isBefore(first)) return first;
    if (x.isAfter(last)) return last;
    return x;
  }

  DateTimeRange? initial;
  if (start != null) {
    final s = clamp(start);
    var e = clamp(end ?? start);
    if (e.isBefore(s)) e = s;
    initial = DateTimeRange(start: s, end: e);
  }

  final picked = await showDateRangePicker(
    context: context,
    firstDate: first,
    lastDate: last,
    initialDateRange: initial,
    currentDate: DateTime.now(),
    helpText: helpText ?? 'dateRangePick.fechaInicialFechaFinal'.tr,
    saveText: 'athleteAddDialogs.listo'.tr,
    cancelText: 'comun.cancelar'.tr,
    confirmText: 'athleteAddDialogs.listo'.tr,
    fieldStartLabelText: 'dateRangePick.fechaInicial'.tr,
    fieldEndLabelText: 'dateRangePick.fechaFinal'.tr,
    fieldStartHintText: 'editProfile.ddMmAaaa'.tr,
    fieldEndHintText: 'editProfile.ddMmAaaa'.tr,
    errorInvalidRangeText: 'dateRangePick.fechaFinalNoPuede'.tr,
    builder: (ctx, child) {
      final size = MediaQuery.sizeOf(ctx);
      if (size.width < 600 || child == null) return child ?? const SizedBox.shrink();
      return Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 440, maxHeight: math.min(size.height - 48, 700)),
          child: ClipRRect(borderRadius: BorderRadius.circular(AppRadius.lg), child: child),
        ),
      );
    },
  );
  if (picked == null) return null;
  return DateTimeRange(start: DateUtils.dateOnly(picked.start), end: DateUtils.dateOnly(picked.end));
}
