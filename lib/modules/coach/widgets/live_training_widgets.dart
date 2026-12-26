import 'package:get/get.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/services.dart';

import '../../../core/services/live_training_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/athlete_training.dart' show formatElapsed;
import '../../../data/models/live_training.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../../athlete/views/training_player_screen.dart';
import 'intensity_widgets.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

/// Abre el modo entrenamiento para que el entrenador registre la sesión por el
/// atleta (sin dispositivo). Devuelve cuando el entrenador sale.
Future<void> openCoachConducted(BuildContext context, {required String sessionId, String? athleteName}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => TrainingPlayerScreen(sessionId: sessionId, coachMode: true, athleteName: athleteName),
    ));

// ═══════════════════════════════════════════════════════════════════════
// COLORES Y PIEZAS COMUNES
// ═══════════════════════════════════════════════════════════════════════

/// Color de un bloque según su nombre (igual en tablero, panel y comparación).
Color livePartColor(String name, [int index = 0]) {
  final n = name.toLowerCase();
  if (n.contains('propul') || n.contains('físic') || n.contains('fisic')) return AppColors.chart3;
  if (n.contains('sarem')) return AppColors.primary;
  if (n.contains('2x1') || n.contains('2 x 1')) return AppColors.chart2;
  if (n.contains('escen') || n.contains('tác') || n.contains('tac')) return AppColors.chart4;
  if (n.contains('teór') || n.contains('teor') || n.contains('cuestion')) return AppColors.secondary;
  final palette = [AppColors.primary, AppColors.chart3, AppColors.chart2, AppColors.chart4, AppColors.secondary];
  return palette[index % palette.length];
}

Color rpeColor(int? v) {
  if (v == null) return AppColors.iconMuted;
  if (v >= 8) return AppColors.error;
  if (v >= 6) return AppColors.warning;
  return AppColors.success;
}

Color stateColor(LiveState s) => switch (s) {
      LiveState.inProgress => AppColors.inProgress,
      LiveState.scheduled => AppColors.textSecondary,
      LiveState.finished => AppColors.primary,
    };

/// Punto que "late" para indicar que algo está en vivo.
class LivePulse extends StatefulWidget {
  final Color color;
  final double size;
  LivePulse({super.key, Color? color, this.size = 10}) : color = color ?? AppColors.inProgress;

  @override
  State<LivePulse> createState() => _LivePulseState();
}

class _LivePulseState extends State<LivePulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return SizedBox(
      width: s * 2,
      height: s * 2,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Stack(alignment: Alignment.center, children: [
          Container(
            width: s + s * _c.value,
            height: s + s * _c.value,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.color.withValues(alpha: 0.35 * (1 - _c.value)),
            ),
          ),
          Container(width: s, height: s, decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color)),
        ]),
      ),
    );
  }
}

class LiveStateChip extends StatelessWidget {
  final LiveState state;
  final bool idle;
  const LiveStateChip({super.key, required this.state, this.idle = false});

  @override
  Widget build(BuildContext context) {
    final color = idle ? AppColors.warning : stateColor(state);
    final label = idle ? 'ent.sinActividad'.tr : state.label;
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpace.s4, AppSpace.s2, AppSpace.s8, AppSpace.s2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.xl)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (state == LiveState.inProgress && !idle)
          LivePulse(color: color, size: 7)
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
            child: Icon(
                idle
                    ? Symbols.hourglass_bottom_rounded
                    : state == LiveState.finished
                        ? Symbols.check_circle_rounded
                        : Symbols.schedule_rounded,
                size: 13,
                color: color),
          ),
        Text(label, style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: color)),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  final Color? color;
  const _Stat(this.value, this.label, {this.color});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value,
            style: TextStyle(
                fontSize: AppType.bodyLg,
                fontWeight: FontWeight.w900,
                color: color ?? AppColors.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()])),
        Text(label, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
      ]);
}

// ═══════════════════════════════════════════════════════════════════════
// TARJETA DEL TABLERO
// ═══════════════════════════════════════════════════════════════════════

class LiveTrainingCard extends StatelessWidget {
  final LiveTrainingSummary s;
  final DateTime now;
  final bool selected;
  final VoidCallback? onTap;
  final Widget? trailing;

  /// Registrar la sesión desde el dispositivo del entrenador.
  final VoidCallback? onConduct;

  const LiveTrainingCard({
    super.key,
    required this.s,
    required this.now,
    this.selected = false,
    this.onTap,
    this.trailing,
    this.onConduct,
  });

  @override
  Widget build(BuildContext context) {
    final color = s.idle ? AppColors.warning : stateColor(s.state);
    final since = s.minutesSinceActivity(now);
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(AppSpace.s12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: selected ? AppColors.primary : (s.live ? color.withValues(alpha: 0.45) : AppColors.surfaceVariant),
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              UserAvatar(image: s.athleteImage, name: s.athleteName, radius: 20, fontSize: AppType.bodySm),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.athleteName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
                  Text(
                    [
                      if (s.dayCount > 1) 'liveTraining.sesion'.trParams({'a': '${s.dayIndex}', 'b': '${s.dayCount}'}),
                      if (s.scheduledTime != null) s.scheduledTime!,
                      if (s.teamName != null) s.teamName!,
                      '${s.plannedMinutes} min',
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
                  ),
                ]),
              ),
              if (trailing != null) trailing!,
            ]),
            const SizedBox(height: AppSpace.s8),
            Row(children: [
              LiveStateChip(state: s.state, idle: s.idle),
              const Spacer(),
              if (s.state != LiveState.scheduled)
                Text(formatElapsed(s.elapsedNow(now)),
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: AppType.bodyLg,
                        color: s.live ? AppColors.textPrimary : AppColors.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()])),
            ]),
            if (s.state != LiveState.scheduled) ...[
              const SizedBox(height: AppSpace.s8),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: LinearProgressIndicator(
                  value: s.progress,
                  minHeight: 8,
                  backgroundColor: AppColors.surfaceVariant,
                  valueColor: AlwaysStoppedAnimation(s.state == LiveState.finished ? AppColors.primary : color),
                ),
              ),
              const SizedBox(height: AppSpace.s8),
              if (s.live && s.currentPart != null)
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: 'liveTraining.ahora'.tr, style: TextStyle(color: AppColors.textSecondary)),
                    TextSpan(
                        text: s.currentPart,
                        style: TextStyle(fontWeight: FontWeight.w800, color: livePartColor(s.currentPart!))),
                    if (s.currentSection != null) TextSpan(text: ' · ${s.currentSection}'),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: AppType.label),
                )
              else if (s.live)
                Text('liveTraining.registroTodasTandasFalta'.tr,
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              const SizedBox(height: AppSpace.s8),
              Wrap(spacing: AppSpace.s16, runSpacing: AppSpace.s8, children: [
                _Stat('${s.sectionsDone + s.sectionsSkipped}/${s.sectionsTotal}', 'tandas'),
                _Stat('${s.throwsDone}', 'liveTraining.bolas'.trParams({'a': '${s.throwsPlanned}'})),
                if (s.effectiveness != null)
                  _Stat('${s.effectiveness!.round()} %', 'aciertos', color: AppColors.primary),
                if (s.startFatigueRpe != null)
                  _Stat('${s.startFatigueRpe}/10', 'liveTraining.fatigaLlegar'.tr, color: rpeColor(s.startFatigueRpe)),
                if (s.lastPartRpe != null) _Stat('${s.lastPartRpe}/10', 'liveTraining.rpeUltimoBloque'.tr, color: rpeColor(s.lastPartRpe)),
                if (s.plannedRpe != null) _Stat('${s.plannedRpe}/10', 'esperabas', color: zoneColor(s.plannedRpe!)),
                if (s.sessionRpe != null) _Stat('${s.sessionRpe}/10', 'liveTraining.rpeSesion'.tr, color: zoneColor(s.sessionRpe!)),
              ]),
              const SizedBox(height: AppSpace.s8),
              Row(children: [
                Icon(Symbols.rate_review_rounded,
                    size: 15, color: s.partsRated > 0 ? AppColors.primary : AppColors.iconMuted),
                const SizedBox(width: AppSpace.s4),
                Text('liveTraining.calificasteBloques'.trParams({'a': '${s.partsRated}', 'b': '${s.partsTotal}'}),
                    style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                const Spacer(),
                if (s.live && since != null)
                  Text(since <= 0 ? 'liveTraining.activoAhora'.tr : 'liveTraining.ultimaMarcaHaceMin'.trParams({'a': '$since'}),
                      style: TextStyle(
                          fontSize: AppType.caption,
                          color: s.idle ? AppColors.warning : AppColors.textSecondary,
                          fontWeight: s.idle ? FontWeight.w800 : FontWeight.w500)),
              ]),
            ] else
              Padding(
                padding: EdgeInsets.only(top: AppSpace.s8),
                child: Text('liveTraining.sesionHoyTeAvisaremos'.tr,
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              ),
            if (s.startedByCoach && s.state != LiveState.scheduled)
              Padding(
                padding: EdgeInsets.only(top: AppSpace.s6),
                child: Text('liveTraining.registrasTuDesdeTu'.tr,
                    style: TextStyle(fontSize: AppType.caption, color: AppColors.primary, fontWeight: FontWeight.w700)),
              ),
            if (onConduct != null && s.state != LiveState.finished) ...[
              const SizedBox(height: AppSpace.s8),
              SizedBox(
                width: double.infinity,
                child: AppButton.secondary(onPressed: onConduct, icon: Icon(s.state == LiveState.scheduled ? Symbols.play_arrow_rounded : Symbols.edit_note_rounded, size: 18), child: Text(s.state == LiveState.scheduled ? 'liveTraining.iniciarPorAtleta'.tr : 'liveTraining.registrarDesdeAqui'.tr)),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
// CALIFICACIÓN DEL ENTRENADOR
// ═══════════════════════════════════════════════════════════════════════

/// Hoja para calificar un bloque: RPE observado (0-10), calidad (1-5) y nota.
/// Devuelve el bloque guardado, o null si se canceló.
Future<LivePart?> showCoachRatingSheet(
  BuildContext context, {
  required String partId,
  required String partName,
  int? athleteRpe,
  int? athleteScore,
  int? coachRpe,
  int? coachScore,
  String? coachNote,
}) {
  return showAppModal<LivePart>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    constraints: const BoxConstraints(maxWidth: 640),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
    builder: (_) => _RatingSheet(
      partId: partId,
      partName: partName,
      athleteRpe: athleteRpe,
      athleteScore: athleteScore,
      coachRpe: coachRpe,
      coachScore: coachScore,
      coachNote: coachNote,
    ),
  );
}

class _RatingSheet extends StatefulWidget {
  final String partId;
  final String partName;
  final int? athleteRpe;
  final int? athleteScore;
  final int? coachRpe;
  final int? coachScore;
  final String? coachNote;

  const _RatingSheet({
    required this.partId,
    required this.partName,
    this.athleteRpe,
    this.athleteScore,
    this.coachRpe,
    this.coachScore,
    this.coachNote,
  });

  @override
  State<_RatingSheet> createState() => _RatingSheetState();
}

class _RatingSheetState extends State<_RatingSheet> {
  late int? _rpe = widget.coachRpe;
  late int? _score = widget.coachScore;
  late final _note = TextEditingController(text: widget.coachNote ?? '');
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool get _hadRating => widget.coachRpe != null || widget.coachScore != null;

  Future<void> _save({bool clear = false}) async {
    if (!clear && _rpe == null && _score == null) {
      setState(() => _error = 'liveTraining.eligeMenosRpeObservado'.tr);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final r = clear
        ? await LiveTrainingService.instance.rate(widget.partId)
        : await LiveTrainingService.instance.rate(widget.partId, rpe: _rpe, score: _score, note: _note.text);
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _saving = false;
        _error = r.error;
      });
      return;
    }
    HapticFeedback.lightImpact();
    Navigator.of(context).pop(r.data);
  }

  @override
  Widget build(BuildContext context) {
    final color = livePartColor(widget.partName);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s16, AppSpace.s20, AppSpace.s16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.14), shape: BoxShape.circle),
              child: Icon(Symbols.rate_review_rounded, color: color),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('liveTraining.calificar'.trParams({'a': '${widget.partName}'}), style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w900)),
                Text('liveTraining.tuMiradaComoEntrenador'.tr,
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              ]),
            ),
          ]),
          const SizedBox(height: AppSpace.s16),
          _label('liveTraining.rpeObservado'.tr, _rpe == null ? null : '$_rpe/10', athlete: widget.athleteRpe == null ? null : '${widget.athleteRpe}/10'),
          const SizedBox(height: AppSpace.s8),
          Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
            for (var i = 0; i <= 10; i++)
              _pill('$i', selected: _rpe == i, color: rpeColor(i), onTap: () => setState(() => _rpe = _rpe == i ? null : i)),
          ]),
          Padding(
            padding: EdgeInsets.only(top: AppSpace.s4),
            child: Text('liveTraining.n0Nada5Duro'.tr, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
          ),
          const SizedBox(height: AppSpace.s16),
          _label('liveTraining.calidadEjecucion'.tr, _score == null ? null : scoreLabel(_score),
              athlete: widget.athleteScore == null ? null : scoreLabel(widget.athleteScore)),
          const SizedBox(height: AppSpace.s8),
          Row(children: [
            for (var i = 1; i <= 5; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i < AppSpace.s4 ? AppSpace.s6 : 0),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    onTap: () => setState(() => _score = _score == i ? null : i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
                      decoration: BoxDecoration(
                        color: _score == i ? color.withValues(alpha: 0.14) : AppColors.background,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: _score == i ? color : AppColors.border, width: _score == i ? 1.6 : 1),
                      ),
                      child: Column(children: [
                        Text(scoreFaces[i - 1], style: const TextStyle(fontSize: AppType.title)),
                        Text(scoreLabels[i - 1],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: AppType.caption,
                                fontWeight: _score == i ? FontWeight.w800 : FontWeight.w500,
                                color: _score == i ? AppColors.textPrimary : AppColors.textSecondary)),
                      ]),
                    ),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: AppSpace.s16),
          TextField(
            controller: _note,
            maxLength: 500,
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: 'liveTraining.notaParaAtletaOpcional'.tr,
              hintText: 'liveTraining.estuvoBienCorregir'.tr,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.s8),
              child: Text(_error!, style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w600)),
            ),
          Row(children: [
            if (_hadRating)
              TextButton(
                onPressed: _saving ? null : () => _save(clear: true),
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                child: Text('signatureEditor.borrar'.tr),
              ),
            const Spacer(),
            TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(), child: Text('comun.cancelar'.tr)),
            const SizedBox(width: AppSpace.s8),
            AppButton.primary(onPressed: _saving ? null : _save, icon: _saving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Symbols.check_rounded, size: 18), child: Text('comun.guardar'.tr)),
          ]),
        ]),
      ),
    );
  }

  Widget _label(String title, String? value, {String? athlete}) => Row(children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
        if (value != null) Text('  $value', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.primary)),
        const Spacer(),
        if (athlete != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
            decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.xl)),
            child: Text('liveTraining.atleta'.trParams({'a': '$athlete'}), style: const TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700)),
          ),
      ]);

  Widget _pill(String text, {required bool selected, required Color color, required VoidCallback onTap}) => InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? color : AppColors.background,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: selected ? color : AppColors.border),
          ),
          child: Text(text,
              style: TextStyle(fontWeight: FontWeight.w800, color: selected ? Colors.white : AppColors.textPrimary)),
        ),
      );
}

// ═══════════════════════════════════════════════════════════════════════
// ATLETA VS. ENTRENADOR (por bloque)
// ═══════════════════════════════════════════════════════════════════════

/// Dos filas compactas: RPE y calidad, del atleta y del entrenador, con la diferencia.
class RatingCompare extends StatelessWidget {
  final int? athleteRpe;
  final int? coachRpe;
  final int? athleteScore;
  final int? coachScore;

  const RatingCompare({super.key, this.athleteRpe, this.coachRpe, this.athleteScore, this.coachScore});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _row('RPE', athleteRpe, coachRpe, 10, (v) => '$v', rpeColor),
      const SizedBox(height: AppSpace.s6),
      _row('liveTraining.calidad'.tr, athleteScore, coachScore, 5, (v) => scoreLabel(v), (_) => AppColors.primary),
    ]);
  }

  Widget _row(String label, int? a, int? c, int max, String Function(int) text, Color Function(int?) colorOf) {
    Widget bar(int? v, Color color) => Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.xs),
            child: LinearProgressIndicator(
              value: v == null ? 0 : (v / max).clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: AppColors.surfaceVariant,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        );
    final gap = a != null && c != null ? a - c : null;
    return Row(children: [
      SizedBox(width: 58, child: Text(label, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary))),
      SizedBox(
          width: 74,
          child: Text('lw.atletaN'.trParams({'a': a == null ? '—' : text(a)}),
              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700))),
      bar(a, AppColors.chart3),
      const SizedBox(width: AppSpace.s8),
      SizedBox(
          width: 64,
          child: Text('lw.tuN'.trParams({'a': c == null ? '—' : text(c)}),
              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700))),
      bar(c, AppColors.primary),
      SizedBox(
        width: 40,
        child: Text(
          gap == null ? '' : (gap == 0 ? '=' : (gap > 0 ? '+$gap' : '$gap')),
          textAlign: TextAlign.right,
          style: TextStyle(
              fontSize: AppType.label,
              fontWeight: FontWeight.w900,
              color: gap == null || gap.abs() <= (max == 10 ? 1 : 0) ? AppColors.success : AppColors.warning),
        ),
      ),
    ]);
  }
}

// ═══════════════════════════════════════════════════════════════════════
// PANEL EN VIVO DE UNA SESIÓN
// ═══════════════════════════════════════════════════════════════════════

/// Detalle en vivo de una sesión: se actualiza solo mientras está visible.
class LiveTrainingPanel extends StatefulWidget {
  final String sessionId;
  final VoidCallback? onClose;
  final VoidCallback? onOpenDetail;

  /// Sin encabezado de tarjeta (cuando la pantalla ya muestra el título).
  final bool embedded;

  const LiveTrainingPanel({super.key, required this.sessionId, this.onClose, this.onOpenDetail, this.embedded = false});

  @override
  State<LiveTrainingPanel> createState() => _LiveTrainingPanelState();
}

class _LiveTrainingPanelState extends State<LiveTrainingPanel> with WidgetsBindingObserver {
  final _service = LiveTrainingService.instance;
  LiveTraining? _data;
  String? _error;
  bool _loading = false;
  Timer? _poll;
  Timer? _tick;
  DateTime _now = DateTime.now();
  final Set<String> _open = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _schedule(LiveTrainingService.pollEvery);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && (_data?.summary.live ?? false)) setState(() => _now = DateTime.now());
    });
  }

  Duration _interval = LiveTrainingService.pollEvery;

  void _schedule(Duration every) {
    if (_poll != null && _interval == every) return;
    _poll?.cancel();
    _interval = every;
    _poll = Timer.periodic(every, (_) => _load(silent: true));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_data?.summary.state != LiveState.finished) {
        _load(silent: true);
        _schedule(_interval);
      }
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _poll?.cancel();
      _poll = null;
    }
  }

  @override
  void didUpdateWidget(covariant LiveTrainingPanel old) {
    super.didUpdateWidget(old);
    if (old.sessionId != widget.sessionId) {
      _data = null;
      _open.clear();
      _load();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (_loading) return;
    _loading = true;
    if (!silent && mounted) setState(() => _error = null);
    final r = await _service.session(widget.sessionId);
    _loading = false;
    if (!mounted) return;
    setState(() {
      if (r.ok) {
        _data = r.data;
        _error = null;
        // Abre el bloque en curso la primera vez.
        if (_open.isEmpty) {
          for (final p in r.data!.parts) {
            if (p.running) _open.add(p.id);
          }
        }
      } else if (_data == null || !silent) {
        _error = r.error;
      }
      _now = DateTime.now();
    });
    // Una sesión terminada ya no cambia: se deja de consultar. Sin iniciar: ritmo lento.
    if (r.ok) {
      final st = r.data!.summary.state;
      if (st == LiveState.finished) {
        _poll?.cancel();
        _poll = null;
      } else {
        _schedule(st == LiveState.inProgress ? LiveTrainingService.pollEvery : LiveTrainingService.pollIdle);
      }
    }
  }

  Future<void> _rate(LivePart p) async {
    final saved = await showCoachRatingSheet(
      context,
      partId: p.id,
      partName: p.name,
      athleteRpe: p.athleteRpe,
      athleteScore: p.athleteScore,
      coachRpe: p.coachRpe,
      coachScore: p.coachScore,
      coachNote: p.coachNote,
    );
    if (saved != null) await _load(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    if (d == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s32),
          child: _error == null
              ? CircularProgressIndicator(color: AppColors.primary)
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Symbols.cloud_off_rounded, size: 40, color: AppColors.iconMuted),
                  const SizedBox(height: AppSpace.s8),
                  Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
                  const SizedBox(height: AppSpace.s8),
                  AppButton.secondary(onPressed: _load, child: Text('ic.reintentar'.tr)),
                ]),
        ),
      );
    }

    final s = d.summary;
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s12, AppSpace.s24),
      children: [
        _header(d),
        const SizedBox(height: AppSpace.s12),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.s8),
            child: Row(children: [
              Icon(Symbols.sync_problem_rounded, size: 16, color: AppColors.warning),
              const SizedBox(width: AppSpace.s6),
              Expanded(child: Text(_error!, style: TextStyle(fontSize: AppType.label, color: AppColors.warning))),
            ]),
          ),
        if (s.state == LiveState.scheduled) ...[
          _info(Symbols.schedule_rounded, 'liveTraining.aunNoEmpieza'.tr,
              'liveTraining.cuandoAtletaInicieSesion'.tr),
          const SizedBox(height: AppSpace.s8),
          AppButton.primary(onPressed: () async {
              await openCoachConducted(context, sessionId: widget.sessionId, athleteName: s.athleteName);
              if (mounted) _load(silent: true);
            }, icon: const Icon(Symbols.play_arrow_rounded), child: Text('liveTraining.iniciarPorAtletaNo'.tr)),
        ]
        else ...[
          for (var i = 0; i < d.parts.length; i++) ...[
            _part(d.parts[i], i, s),
            const SizedBox(height: AppSpace.s8),
          ],
          if (s.state == LiveState.finished) _finalFeedback(d),
        ],
      ],
    );
  }

  Widget _header(LiveTraining d) {
    final s = d.summary;
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          UserAvatar(image: s.athleteImage, name: s.athleteName, radius: 22, fontSize: AppType.body),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.athleteName,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: AppType.bodyLg)),
              Text(
                [
                  if (s.dayCount > 1) 'liveTraining.sesion'.trParams({'a': '${s.dayIndex}', 'b': '${s.dayCount}'}),
                  if (s.scheduledTime != null) s.scheduledTime!,
                  if (s.teamName != null) s.teamName!,
                  if (d.microcycleNumber > 0) 'lw.micro'.trParams({'a': '${d.microcycleNumber}'}),
                  '${s.plannedMinutes} min',
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
              ),
            ]),
          ),
          if (s.state != LiveState.finished)
            IconButton(
              tooltip: s.state == LiveState.scheduled
                  ? 'liveTraining.iniciarPorAtletaSin'.tr
                  : 'liveTraining.registrarDesdeAquiSin'.tr,
              onPressed: () async {
                await openCoachConducted(context, sessionId: widget.sessionId, athleteName: s.athleteName);
                if (mounted) _load(silent: true);
              },
              icon: Icon(s.state == LiveState.scheduled ? Symbols.play_circle_rounded : Symbols.edit_note_rounded,
                  size: 22, color: AppColors.primary),
            ),
          if (widget.onOpenDetail != null)
            IconButton(
              tooltip: 'liveTraining.abrirDetalleSesion'.tr,
              onPressed: widget.onOpenDetail,
              icon: Icon(Symbols.open_in_new_rounded, size: 20, color: AppColors.iconMuted),
            ),
          if (widget.onClose != null)
            IconButton(
              tooltip: 'liveTraining.dejarSeguir'.tr,
              onPressed: widget.onClose,
              icon: Icon(Symbols.close_rounded, size: 20, color: AppColors.iconMuted),
            ),
        ]),
        const SizedBox(height: AppSpace.s8),
        Row(children: [
          LiveStateChip(state: s.state, idle: s.idle),
          const Spacer(),
          if (s.state != LiveState.scheduled)
            Text(formatElapsed(s.elapsedNow(_now)),
                style: const TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w900, fontFeatures: [FontFeature.tabularFigures()])),
        ]),
        if (s.state != LiveState.scheduled) ...[
          const SizedBox(height: AppSpace.s8),
          // Barra segmentada por bloque.
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: SizedBox(
              height: 10,
              child: Row(children: [
                for (var i = 0; i < d.parts.length; i++) ...[
                  if (i > 0) const SizedBox(width: AppSpace.s2),
                  Expanded(
                    flex: d.parts[i].sections.isEmpty ? 1 : d.parts[i].sections.length,
                    child: _segment(d.parts[i], i),
                  ),
                ],
              ]),
            ),
          ),
          const SizedBox(height: AppSpace.s8),
          Wrap(spacing: AppSpace.s16, runSpacing: AppSpace.s8, children: [
            _Stat('${s.sectionsDone + s.sectionsSkipped}/${s.sectionsTotal}', 'tandas'),
            _Stat('${s.throwsDone}/${s.throwsPlanned}', 'bolas'),
            if (s.effectiveness != null) _Stat('${s.effectiveness!.round()} %', 'aciertos', color: AppColors.primary),
            if (s.startFatigueRpe != null)
              _Stat('${s.startFatigueRpe}/10', 'liveTraining.fatigaLlegar'.tr, color: rpeColor(s.startFatigueRpe)),
            _Stat('${s.partsRated}/${d.parts.where((p) => !p.isTheory).length}', 'lw.bloquesCalif'.tr, color: AppColors.primary),
            if (s.plannedRpe != null) _Stat('${s.plannedRpe}/10', 'lw.intensidadEsperada'.tr, color: zoneColor(s.plannedRpe!)),
          ]),
          if (s.idle) ...[
            const SizedBox(height: AppSpace.s8),
            _banner(Symbols.hourglass_bottom_rounded, AppColors.warning,
                'liveTraining.noRegistraNadaHace'.trParams({'a': '${s.minutesSinceActivity(_now) ?? 15}'})),
          ],
        ],
      ]),
    );
  }

  Widget _segment(LivePart p, int index) {
    final color = livePartColor(p.name, index);
    final total = p.sections.isEmpty ? 1 : p.sections.length;
    final value = p.sections.isEmpty ? (p.finished ? 1.0 : 0.0) : p.registered / total;
    return LinearProgressIndicator(
      value: value,
      minHeight: 10,
      backgroundColor: color.withValues(alpha: 0.15),
      valueColor: AlwaysStoppedAnimation(color),
    );
  }

  Widget _part(LivePart p, int index, LiveTrainingSummary s) {
    final color = livePartColor(p.name, index);
    final open = _open.contains(p.id);
    final canRate = !p.isTheory && s.state != LiveState.scheduled;
    final stateText = p.finished ? 'lw.terminado'.tr : (p.running ? 'ic.enCurso'.tr : 'mi.pendiente'.tr);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: p.running ? color.withValues(alpha: 0.6) : AppColors.border, width: p.running ? 1.5 : 1),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: () => setState(() => open ? _open.remove(p.id) : _open.add(p.id)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s8, AppSpace.s8),
            child: Row(children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(AppRadius.md)),
                child: Icon(
                    p.isTheory
                        ? Symbols.menu_book_rounded
                        : p.finished
                            ? Symbols.check_rounded
                            : Symbols.sports_handball_rounded,
                    color: color,
                    size: 19),
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(
                      child: Text(p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
                    ),
                    if (p.running && s.live) ...[const SizedBox(width: AppSpace.s4), LivePulse(color: color, size: 6)],
                  ]),
                  Text(
                    [
                      stateText,
                      'lw.nTandas'.trParams({'a': '${p.registered}/${p.sections.length}'}),
                      if (p.durationSeconds > 0) formatElapsed(p.durationSeconds),
                      if (p.hitsThrows > 0) 'lw.atletaPct'.trParams({'a': '${(p.hits * 100 / p.hitsThrows).round()}'}),
                      if (p.coachHitsThrows > 0) 'liveTraining.tu'.trParams({'a': '${(p.coachHits * 100 / p.coachHitsThrows).round()}'}),
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
                  ),
                ]),
              ),
              if (p.athleteRpe != null) _badge('RPE ${p.athleteRpe}', rpeColor(p.athleteRpe), tooltip: 'liveTraining.rpeAtleta'.tr),
              if (canRate)
                IconButton(
                  tooltip: p.coachRated ? 'liveTraining.editarTuCalificacion'.tr : 'liveTraining.calificarBloque'.tr,
                  onPressed: () => _rate(p),
                  icon: Icon(p.coachRated ? Symbols.star_rounded : Symbols.star_rounded, fill: p.coachRated ? 1 : 0,
                      color: p.coachRated ? AppColors.rating : AppColors.primary),
                ),
              Icon(open ? Symbols.expand_less_rounded : Symbols.expand_more_rounded, color: AppColors.iconMuted),
            ]),
          ),
        ),
        if (open) ...[
          Divider(height: 1, color: AppColors.border),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s12, AppSpace.s12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final x in p.sections) _section(x, color, canCount: s.state != LiveState.scheduled && x.throws > 0),
              if (s.state != LiveState.scheduled && p.sections.any((x) => x.throws > 0))
                Padding(
                  padding: EdgeInsets.only(top: AppSpace.s2),
                  child: Text('liveTraining.tocaTandaParaRegistrar'.tr,
                      style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                ),
              if (p.athleteReported || p.coachRated) ...[
                const SizedBox(height: AppSpace.s8),
                Row(children: [
                  Text('liveTraining.atletaVsTu'.tr, style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.label)),
                  const Spacer(),
                  if (p.photoUrl != null) _photo(p.photoUrl!),
                ]),
                const SizedBox(height: AppSpace.s6),
                RatingCompare(
                  athleteRpe: p.athleteRpe,
                  coachRpe: p.coachRpe,
                  athleteScore: p.athleteScore,
                  coachScore: p.coachScore,
                ),
                if (p.coachNote != null) ...[
                  const SizedBox(height: AppSpace.s8),
                  Text('liveTraining.tuNota'.trParams({'a': '${p.coachNote}'}),
                      style: TextStyle(fontSize: AppType.label, fontStyle: FontStyle.italic, color: AppColors.textSecondary)),
                ],
              ] else if (p.photoUrl != null) ...[
                const SizedBox(height: AppSpace.s8),
                Align(alignment: Alignment.centerLeft, child: _photo(p.photoUrl!)),
              ],
              if (canRate && !p.coachRated && (p.finished || p.athleteReported))
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.s8),
                  child: AppButton.secondary(onPressed: () => _rate(p), icon: const Icon(Symbols.star_rounded, size: 18), child: Text('liveTraining.calificarEsteBloque'.tr)),
                ),
            ]),
          ),
        ],
      ]),
    );
  }

  /// Aciertos que contó el entrenador en una tanda (0 a sus lanzamientos).
  Future<void> _countHits(LiveSection x) async {
    var value = x.coachHits ?? x.hits ?? 0;
    final result = await showDialog<({bool clear, int value})>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
          title: Text(x.name, maxLines: 2, overflow: TextOverflow.ellipsis),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('liveTraining.cuantosAciertosContasteLanzamien'.trParams({'a': '${x.throws}'}),
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: AppSpace.s12),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton.filledTonal(tooltip: 'teamTrainingSettings.restar'.tr,
                onPressed: value > 0 ? () => set(() => value--) : null,
                icon: const Icon(Symbols.remove_rounded),
              ),
              SizedBox(
                width: 90,
                child: Text('$value',
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900)),
              ),
              IconButton.filledTonal(tooltip: 'teamTrainingSettings.sumar'.tr,
                onPressed: value < x.throws ? () => set(() => value++) : null,
                icon: const Icon(Symbols.add_rounded),
              ),
            ]),
            Slider(
              value: value.toDouble(),
              min: 0,
              max: x.throws.toDouble(),
              divisions: x.throws,
              activeColor: AppColors.primary,
              onChanged: (v) => set(() => value = v.round()),
            ),
            Text('liveTraining.aciertos'.trParams({'a': '${(value * 100 / x.throws).round()}'}),
                style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary)),
            if (x.hits != null) ...[
              const SizedBox(height: AppSpace.s8),
              Text('liveTraining.atletaRegistro'.trParams({'a': '${x.hits}', 'b': '${x.throws}'}),
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            ],
          ]),
          actions: [
            if (x.coachHits != null)
              TextButton(
                onPressed: () => Navigator.pop(ctx, (clear: true, value: 0)),
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                child: Text('signatureEditor.borrar'.tr),
              ),
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text('comun.cancelar'.tr)),
            AppButton.primary(onPressed: () => Navigator.pop(ctx, (clear: false, value: value)), child: Text('comun.guardar'.tr)),
          ],
        );
      }),
    );
    if (result == null || !mounted) return;
    final r = await _service.setCoachHits(x.id, result.clear ? null : result.value);
    if (!mounted) return;
    if (!r.ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(r.error!)));
      return;
    }
    HapticFeedback.selectionClick();
    await _load(silent: true);
  }

  Widget _section(LiveSection x, Color color, {bool canCount = false}) {
    final icon = x.done
        ? Symbols.check_circle_rounded
        : x.skipped
            ? Symbols.cancel_rounded
            : x.current
                ? Symbols.play_circle_rounded
                : Symbols.radio_button_unchecked_rounded;
    final c = x.done
        ? AppColors.success
        : x.skipped
            ? AppColors.error
            : x.current
                ? color
                : AppColors.iconMuted;
    final row = Container(
      margin: const EdgeInsets.only(bottom: AppSpace.s6),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s6),
      decoration: BoxDecoration(
        color: x.current ? color.withValues(alpha: 0.08) : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(children: [
        Icon(icon, size: 18, color: c),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: Text(x.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: AppType.label,
                  fontWeight: x.current ? FontWeight.w800 : FontWeight.w500,
                  color: x.pending && !x.current ? AppColors.textSecondary : AppColors.textPrimary)),
        ),
        Text('liveTraining.bolas2'.trParams({'a': '${x.throws}'}), style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
        if (x.hits != null) ...[
          const SizedBox(width: AppSpace.s6),
          _badge('lw.atletaN'.trParams({'a': '${x.hits}/${x.throws}'}), AppColors.chart3, tooltip: 'liveTraining.aciertosRegistroAtleta'.tr),
        ],
        if (x.coachHits != null) ...[
          const SizedBox(width: AppSpace.s4),
          _badge('liveTraining.tu2'.trParams({'a': '${x.coachHits}', 'b': '${x.throws}'}), AppColors.primary, tooltip: 'liveTraining.aciertosContaste'.tr),
        ] else if (canCount) ...[
          const SizedBox(width: AppSpace.s4),
          Icon(Symbols.add_task_rounded, size: 16, color: AppColors.primary.withValues(alpha: 0.7)),
        ],
        if (x.seconds > 0) ...[
          const SizedBox(width: AppSpace.s8),
          Text(formatElapsed(x.seconds),
              style: const TextStyle(fontSize: AppType.caption, fontFeatures: [FontFeature.tabularFigures()])),
        ],
        if (x.current) ...[
          const SizedBox(width: AppSpace.s8),
          Text('ahora', style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: color)),
        ],
      ]),
    );
    return canCount
        ? InkWell(borderRadius: BorderRadius.circular(AppRadius.md), onTap: () => _countHits(x), child: row)
        : row;
  }

  Widget _photo(String url) => GestureDetector(
        onTap: () => showDialog<void>(
          context: context,
          builder: (ctx) => Dialog(
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
            child: AppImage(
              source: url,
              width: 520,
              height: 520,
              fit: BoxFit.contain,
              fallback: const SizedBox(height: 200, child: Center(child: Icon(Symbols.broken_image_rounded))),
            ),
          ),
        ),
        child: AppImage(
          source: url,
          semanticLabel: 'liveTraining.verFotoEvidencia'.tr,
          width: 44,
          height: 44,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          fallback: const SizedBox(width: 44, height: 44, child: Icon(Symbols.broken_image_rounded, size: 18)),
        ),
      );

  Widget _finalFeedback(LiveTraining d) {
    final feelings = ['tp.mal'.tr, 'tp.regular'.tr, 'tp.normal'.tr, 'tp.bien'.tr, 'tp.excelente'.tr];
    final sat = d.athleteSatisfaction;
    if (d.athleteRpe == null && sat == null && d.athleteFeedback == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('liveTraining.terminarAtletaReporto'.tr, style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.bodySm)),
        const SizedBox(height: AppSpace.s8),
        if (d.athleteRpe != null) ...[
          IntensityVs(planned: d.summary.plannedRpe, athlete: d.athleteRpe, dense: true),
          const SizedBox(height: AppSpace.s8),
        ],
        Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
          if (d.athleteRpe != null) _badge('lw.esfuerzo'.trParams({'a': '${d.athleteRpe}'}), rpeColor(d.athleteRpe)),
          if (sat != null && sat >= 1 && sat <= 5) _badge('${scoreFaces[sat - 1]} ${feelings[sat - 1]}', AppColors.primary),
        ]),
        if (d.athleteFeedback != null) ...[
          const SizedBox(height: AppSpace.s8),
          Text('“${d.athleteFeedback}”', style: const TextStyle(fontStyle: FontStyle.italic)),
        ],
      ]),
    );
  }

  Widget _badge(String text, Color color, {String? tooltip}) {
    final w = Container(
      margin: const EdgeInsets.only(left: AppSpace.s4),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(AppRadius.xl)),
      child: Text(text, style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: color)),
    );
    return tooltip == null ? w : Tooltip(message: tooltip, child: w);
  }

  Widget _info(IconData icon, String title, String text) => Container(
        padding: const EdgeInsets.all(AppSpace.s16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(children: [
          Icon(icon, size: 36, color: AppColors.iconMuted),
          const SizedBox(height: AppSpace.s8),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: AppSpace.s4),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.label)),
        ]),
      );

  Widget _banner(IconData icon, Color color, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s8),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Row(children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: AppSpace.s6),
          Expanded(child: Text(text, style: TextStyle(fontSize: AppType.label, color: color, fontWeight: FontWeight.w700))),
        ]),
      );
}

// ═══════════════════════════════════════════════════════════════════════
// AVISO EN EL INICIO DEL ENTRENADOR
// ═══════════════════════════════════════════════════════════════════════

/// Franja "N atletas entrenando ahora". Solo aparece si hay alguien en vivo.
class LiveNowBanner extends StatefulWidget {
  final VoidCallback onOpen;
  const LiveNowBanner({super.key, required this.onOpen});

  @override
  State<LiveNowBanner> createState() => _LiveNowBannerState();
}

class _LiveNowBannerState extends State<LiveNowBanner> {
  List<LiveTrainingSummary> _live = const [];
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _load();
    // Franja del inicio: cada 45 s basta (al abrir "En vivo" el sondeo es más frecuente).
    _poll = Timer.periodic(const Duration(seconds: 45), (_) => _load());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final r = await LiveTrainingService.instance.board();
    if (!mounted || !r.ok) return;
    setState(() => _live = r.data!.where((x) => x.live).toList());
  }

  @override
  Widget build(BuildContext context) {
    if (_live.isEmpty) return const SizedBox.shrink();
    final names = _live.map((x) => x.athleteName.split(' ').first).take(3).join(', ');
    final more = _live.length > 3 ? 'liveTraining.mas'.trParams({'a': '${_live.length - 3}'}) : '';
    final idle = _live.where((x) => x.idle).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s16),
      child: Material(
        color: AppColors.inProgressBg,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: widget.onOpen,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
            child: Row(children: [
              LivePulse(size: 9),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    _live.length == 1 ? 'liveTraining.n1AtletaEntrenandoAhora'.tr : 'liveTraining.atletasEntrenandoAhora'.trParams({'a': '${_live.length}'}),
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: AppType.body),
                  ),
                  Text(
                    '$names$more${idle > 0 ? ' · $idle sin actividad' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: AppType.label, color: idle > 0 ? AppColors.warning : AppColors.textSecondary),
                  ),
                ]),
              ),
              Text('liveTraining.verVivo'.tr, style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.inProgress)),
              Icon(Symbols.chevron_right_rounded, color: AppColors.inProgress),
            ]),
          ),
        ),
      ),
    );
  }
}
