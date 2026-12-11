import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/wellness.dart';
import '../../../shared/widgets/body_muscle_shapes.dart';
import '../../shared/views/body_map_screen.dart';
import '../wellness_followup.dart';
import 'readiness_style.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';

/// Muestra las preguntas de seguimiento solo si alguna rama aplica.
///
/// - Sin ramas: devuelve [WellnessFollowUp.empty] sin mostrar nada.
/// - Con ramas: abre la hoja inferior. Devuelve las respuestas (podado a
///   las ramas activas; puede ser vacío si se omitieron) o `null` si el
///   atleta cerró la hoja para volver al cuestionario.
Future<WellnessFollowUp?> askWellnessFollowUp(
  BuildContext context, {
  required Set<FollowUpBranch> branches,
  WellnessFollowUp? initial,
}) async {
  if (branches.isEmpty) return WellnessFollowUp.empty;
  final result = await showAppModal<WellnessFollowUp>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.background,
    constraints: const BoxConstraints(maxWidth: 640),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (_) => WellnessFollowUpSheet(
      branches: branches,
      initial: initial ?? WellnessFollowUp.empty,
    ),
  );
  return result == null ? null : pruneFollowUp(result, branches);
}

/// Deja solo las respuestas de las ramas activas (si el atleta cambió una
/// respuesta después de contestar una rama, esa rama ya no se envía).
WellnessFollowUp pruneFollowUp(
    WellnessFollowUp f, Set<FollowUpBranch> branches) {
  final pain = branches.contains(FollowUpBranch.pain);
  return WellnessFollowUp(
    painAreas: pain ? f.painAreas : const [],
    painIntensity: pain ? f.painIntensity : null,
    painNote: pain ? f.trimmedPainNote : null,
    painNature: pain ? f.painNature : const [],
    painBehavior: pain ? f.painBehavior : null,
    fatigueType:
        branches.contains(FollowUpBranch.fatigue) ? f.fatigueType : null,
    stressSources:
        branches.contains(FollowUpBranch.stress) ? f.stressSources : const [],
  );
}

/// Hoja con una sección por rama activa. El dolor exige al menos una zona y
/// la intensidad; fatiga y estrés son opcionales (botón «Omitir»). El lado de
/// cada zona sale del mapa corporal (no hay selector de lado).
class WellnessFollowUpSheet extends StatefulWidget {
  final Set<FollowUpBranch> branches;
  final WellnessFollowUp initial;

  const WellnessFollowUpSheet({
    super.key,
    required this.branches,
    this.initial = WellnessFollowUp.empty,
  });

  @override
  State<WellnessFollowUpSheet> createState() => _WellnessFollowUpSheetState();
}

class _WellnessFollowUpSheetState extends State<WellnessFollowUpSheet> {
  /// Músculos marcados en el mapa (id → etiqueta). Es la fuente de verdad
  /// de las zonas y de su lado.
  late final Map<String, String> _muscles = {
    for (final a in widget.initial.painAreas)
      for (final id in a.muscleIds)
        id: findMuscleDef(id)?.label ?? a.name,
  };
  late final TextEditingController _note =
      TextEditingController(text: widget.initial.trimmedPainNote ?? '');
  late int? _intensity = widget.initial.painIntensity;
  late final Set<PainNature> _nature = {...widget.initial.painNature};
  late PainBehavior? _behavior = widget.initial.painBehavior;
  late FatigueType? _fatigue = widget.initial.fatigueType;
  late final Set<StressSource> _stress = {...widget.initial.stressSources};

  bool get _askPain => widget.branches.contains(FollowUpBranch.pain);
  bool get _askFatigue => widget.branches.contains(FollowUpBranch.fatigue);
  bool get _askStress => widget.branches.contains(FollowUpBranch.stress);

  List<WellnessPainArea> get _zones => WellnessPainArea.fromMuscles(_muscles);

  bool get _painComplete =>
      !_askPain || (_muscles.isNotEmpty && _intensity != null);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  WellnessFollowUp _collect() => WellnessFollowUp(
        painAreas: _zones,
        painIntensity: _intensity,
        painNote: _note.text.trim().isEmpty ? null : _note.text.trim(),
        painNature: PainNature.values.where(_nature.contains).toList(),
        painBehavior: _behavior,
        fatigueType: _fatigue,
        stressSources: StressSource.values.where(_stress.contains).toList(),
      );

  Future<void> _pickAreas() async {
    final picked =
        await BodyMapScreen.pick(context, initialSelection: Map.of(_muscles));
    if (picked == null || !mounted) return;
    setState(() {
      _muscles
        ..clear()
        ..addAll(picked);
    });
  }

  /// Quitar una zona quita todos sus músculos (ambos lados si los hay).
  void _removeZone(WellnessPainArea zone) => setState(() {
        zone.muscleIds.forEach(_muscles.remove);
      });

  /// Completa la nota con una frase rápida (la añade si ya hay texto).
  void _fillNote(String phrase) {
    final current = _note.text.trim();
    if (current.toLowerCase().contains(phrase.toLowerCase())) return;
    var next = current.isEmpty ? phrase : '$current; ${phrase.toLowerCase()}';
    if (next.length > kPainNoteMaxLength) {
      next = next.substring(0, kPainNoteMaxLength);
    }
    _note.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.92;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s4, AppSpace.s16, AppSpace.s16),
              children: [
                if (_askPain) ...[
                  _buildPainSection(),
                  const SizedBox(height: AppSpace.s8),
                ],
                if (_askFatigue) ...[
                  _buildFatigueSection(),
                  const SizedBox(height: AppSpace.s8),
                ],
                if (_askStress) _buildStressSection(),
              ],
            ),
          ),
          _buildActions(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s4, AppSpace.s8),
      child: Column(
        children: [
          const SizedBox(height: AppSpace.s4),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        'Cuéntanos un poco más',
                        style: TextStyle(
                          fontSize: AppType.title,
                          height: 24 / 20,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textStrong,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpace.s2),
                    Text(
                      'Según tus respuestas, unas preguntas rápidas más.',
                      style: TextStyle(
                          fontSize: AppType.body,
                          height: 20 / 14,
                          color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Volver al cuestionario',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Dolor ────────────────────────────────────────────────────────────

  /// Nota opcional bajo la intensidad: dónde se siente más o si es general.
  Widget _buildNoteField(List<WellnessPainArea> zones) {
    final quick = <(String, String)>[
      ('Es general', 'Es un dolor general'),
      if (zones.length > 1)
        for (final z in zones.take(3))
          ('Más en ${z.name}', 'Más fuerte en ${z.inlineLabel}'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Question('¿Dónde se siente más?', hint: 'Opcional'),
        Semantics(
          label: '¿Dónde se siente más? Opcional',
          child: TextField(
            controller: _note,
            minLines: 1,
            maxLines: 3,
            maxLength: kPainNoteMaxLength,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            style: TextStyle(fontSize: AppType.body, color: AppColors.textPrimary),
            decoration: InputDecoration(
              hintText:
                  'Ej.: más fuerte en el hombro derecho, o es un dolor general',
              hintMaxLines: 2,
              hintStyle:
                  TextStyle(fontSize: AppType.body, color: AppColors.textSecondary),
              isDense: true,
              filled: true,
              fillColor: AppColors.surface,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide:
                    BorderSide(color: AppColors.primary, width: 1.5),
              ),
            ),
          ),
        ),
        Wrap(
          spacing: AppSpace.s8,
          runSpacing: 0,
          children: [
            for (final (label, phrase) in quick)
              Semantics(
                button: true,
                label: 'Añadir a la nota: $phrase',
                excludeSemantics: true,
                onTap: () => _fillNote(phrase),
                child: ActionChip(
                  avatar: Icon(Icons.add_rounded,
                      size: 16, color: AppColors.primary),
                  label: Text(label),
                  labelStyle:
                      TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary),
                  backgroundColor: AppColors.surface,
                  side: BorderSide(color: AppColors.border),
                  onPressed: () => _fillNote(phrase),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildPainSection() {
    final zones = _zones;
    return _SectionCard(
      title: 'Dolor muscular',
      badge: 'Obligatorio',
      children: [
        const _Question('¿Dónde te duele?'),
        if (_muscles.isEmpty)
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              onPressed: _pickAreas,
              icon: const Icon(Icons.accessibility_new_rounded),
              label: const Text('Marcar en el mapa corporal'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: BorderSide(color: AppColors.primary),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          )
        else ...[
          Wrap(
            spacing: AppSpace.s8,
            runSpacing: AppSpace.s4,
            children: [
              for (final zone in zones)
                InputChip(
                  label: Text.rich(TextSpan(children: [
                    TextSpan(
                      text: zone.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    if (zone.side.label != null)
                      TextSpan(text: ' · ${zone.side.label}'),
                  ])),
                  labelStyle:
                      TextStyle(fontSize: AppType.body, color: AppColors.textPrimary),
                  backgroundColor: AppColors.primary10,
                  side: BorderSide(color: AppColors.primary30),
                  deleteIcon: const Icon(Icons.close_rounded, size: 18),
                  deleteButtonTooltipMessage: 'Quitar ${zone.chipLabel}',
                  onDeleted: () => _removeZone(zone),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                ),
            ],
          ),
          Padding(
            padding: EdgeInsets.only(top: AppSpace.s2),
            child: Text(
              'El lado sale de lo que marcaste en el mapa.',
              style: TextStyle(
                  fontSize: AppType.label, height: 16 / 12, color: AppColors.textSecondary),
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: _pickAreas,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Editar zonas en el mapa'),
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            ),
          ),
        ],
        const SizedBox(height: AppSpace.s4),
        const _Question('Intensidad del dolor (EVA 0–10)'),
        _EvaSlider(
          value: _intensity,
          onChanged: (v) => setState(() => _intensity = v),
        ),
        const SizedBox(height: AppSpace.s12),
        _buildNoteField(zones),
        const SizedBox(height: AppSpace.s12),
        const _Question('¿Cómo describirías la sensación en esta zona?',
            hint: 'Puedes marcar varias'),
        for (final n in PainNature.values)
          _ChoiceTile(
            label: n.label,
            selected: _nature.contains(n),
            single: false,
            onTap: () => setState(
                () => _nature.contains(n) ? _nature.remove(n) : _nature.add(n)),
          ),
        const SizedBox(height: AppSpace.s8),
        const _Question('¿Cuándo sientes más molestia?'),
        for (final b in PainBehavior.values)
          _ChoiceTile(
            label: b.label,
            selected: _behavior == b,
            single: true,
            onTap: () => setState(() => _behavior = _behavior == b ? null : b),
          ),
      ],
    );
  }

  // ── Fatiga ───────────────────────────────────────────────────────────

  Widget _buildFatigueSection() {
    return _SectionCard(
      title: 'Fatiga',
      badge: 'Opcional',
      children: [
        const _Question('¿Cómo describirías esta fatiga?'),
        for (final t in FatigueType.values)
          _ChoiceTile(
            label: t.label,
            selected: _fatigue == t,
            single: true,
            onTap: () => setState(() => _fatigue = _fatigue == t ? null : t),
          ),
      ],
    );
  }

  // ── Estrés / ánimo ───────────────────────────────────────────────────

  Widget _buildStressSection() {
    return _SectionCard(
      title: 'Estrés y ánimo',
      badge: 'Opcional',
      children: [
        const _Question('¿Cuál es la fuente principal de esta tensión hoy?',
            hint: 'Puedes marcar varias'),
        Wrap(
          spacing: AppSpace.s8,
          runSpacing: AppSpace.s4,
          children: [
            for (final s in StressSource.values)
              FilterChip(
                label: Text(s.label),
                selected: _stress.contains(s),
                onSelected: (on) =>
                    setState(() => on ? _stress.add(s) : _stress.remove(s)),
                labelStyle: TextStyle(
                  fontSize: AppType.body,
                  color: AppColors.textPrimary,
                  fontWeight:
                      _stress.contains(s) ? FontWeight.w600 : FontWeight.w400,
                ),
                selectedColor: AppColors.primary20,
                checkmarkColor: AppColors.textPrimary,
                backgroundColor: AppColors.surface,
                side: BorderSide(
                  color: _stress.contains(s)
                      ? AppColors.primary
                      : AppColors.border,
                ),
                materialTapTargetSize: MaterialTapTargetSize.padded,
              ),
          ],
        ),
      ],
    );
  }

  // ── Acciones ─────────────────────────────────────────────────────────

  Widget _buildActions() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s12),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!_painComplete)
              Semantics(
                liveRegion: true,
                child: Padding(
                  padding: EdgeInsets.only(bottom: AppSpace.s8),
                  child: Text(
                    'Marca al menos una zona y la intensidad del dolor '
                    'para enviar.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary),
                  ),
                ),
              ),
            Row(
              children: [
                // Sin dolor todo es opcional: se puede omitir.
                if (!_askPain) ...[
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context)
                            .pop<WellnessFollowUp>(WellnessFollowUp.empty),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.textPrimary,
                          side: BorderSide(color: AppColors.border),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Omitir',
                            style: TextStyle(
                                fontSize: AppType.body, fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.s8),
                ],
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 48,
                    child: FilledButton(
                      onPressed: _painComplete
                          ? () => Navigator.of(context)
                              .pop<WellnessFollowUp>(_collect())
                          : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primaryFill,
                        disabledBackgroundColor:
                            AppColors.actionPrimaryDisabled,
                        disabledForegroundColor: AppColors.iconMuted,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Enviar',
                          style: TextStyle(
                              fontSize: AppType.body, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Piezas
// ─────────────────────────────────────────────────────────────────────────────

class _SectionCard extends StatelessWidget {
  final String title;
  final String badge;
  final List<Widget> children;

  const _SectionCard({
    required this.title,
    required this.badge,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: AppType.titleSm,
                      height: 20 / 18,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textStrong,
                    ),
                  ),
                ),
              ),
              Text(
                badge,
                style: TextStyle(
                  fontSize: AppType.caption,
                  height: 16 / 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s8),
          ...children,
        ],
      ),
    );
  }
}

class _Question extends StatelessWidget {
  final String text;
  final String? hint;
  const _Question(this.text, {this.hint});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s6),
      child: Text.rich(
        TextSpan(children: [
          TextSpan(text: text),
          if (hint != null)
            TextSpan(
              text: ' · $hint',
              style: TextStyle(
                  fontWeight: FontWeight.w400, color: AppColors.textSecondary),
            ),
        ]),
        style: TextStyle(
          fontSize: AppType.body,
          height: 20 / 14,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }
}

/// Opción tocable de 48 px como mínimo. [single] = opción única (radio);
/// si no, casilla. El estado se ve con icono y borde, no solo con color.
class _ChoiceTile extends StatelessWidget {
  final String label;
  final bool selected;
  final bool single;
  final VoidCallback onTap;

  const _ChoiceTile({
    required this.label,
    required this.selected,
    required this.single,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final icon = single
        ? (selected
            ? Icons.radio_button_checked_rounded
            : Icons.radio_button_unchecked_rounded)
        : (selected
            ? Icons.check_box_rounded
            : Icons.check_box_outline_blank_rounded);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s6),
      child: Semantics(
        button: true,
        checked: selected,
        selected: selected,
        inMutuallyExclusiveGroup: single,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          color: selected ? AppColors.primary10 : AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(
              color: selected ? AppColors.primary : AppColors.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s8),
                child: Row(
                  children: [
                    Icon(icon,
                        size: 22,
                        color:
                            selected ? AppColors.primary : AppColors.iconMuted),
                    const SizedBox(width: AppSpace.s8),
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: AppType.body,
                          height: 18 / 14,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w400,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Escala visual análoga 0..10 con graduación numérica. Barra de verde (0)
/// a rojo (10), selector que se ajusta a enteros, área táctil de 48 px,
/// flechas del teclado y control deslizante para lectores de pantalla.
class _EvaSlider extends StatelessWidget {
  final int? value;
  final ValueChanged<int> onChanged;

  const _EvaSlider({required this.value, required this.onChanged});

  static const int _max = 10;
  static const double _thumb = 24;
  static const double _barHeight = 9;
  static const double _touchHeight = 48;

  int _valueAt(double dx, double width) {
    final usable = (width - _thumb).clamp(1.0, double.infinity);
    final t = ((dx - _thumb / 2) / usable).clamp(0.0, 1.0);
    return (t * _max).round();
  }

  void _set(int v) {
    final c = v.clamp(0, _max);
    if (c != value) {
      HapticFeedback.selectionClick();
      onChanged(c);
    }
  }

  /// 0 = verde ... 10 = rojo.
  static Color colorFor(int v) =>
      ReadinessStyle.forScore(_max - v, min: 0, max: _max);

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final current = value;
    final valueText = current == null
        ? 'Sin marcar'
        : '$current de $_max, ${painIntensityLabel(current)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Focus(
          onKeyEvent: (node, event) {
            if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
              return KeyEventResult.ignored;
            }
            if (event.logicalKey == LogicalKeyboardKey.arrowRight ||
                event.logicalKey == LogicalKeyboardKey.arrowUp) {
              _set(current == null ? 0 : current + 1);
              return KeyEventResult.handled;
            }
            if (event.logicalKey == LogicalKeyboardKey.arrowLeft ||
                event.logicalKey == LogicalKeyboardKey.arrowDown) {
              _set(current == null ? 0 : current - 1);
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: Semantics(
            slider: true,
            label: 'Intensidad del dolor',
            value: valueText,
            increasedValue: current == null
                ? '0 de $_max'
                : (current < _max ? '${current + 1} de $_max' : null),
            decreasedValue: current != null && current > 0
                ? '${current - 1} de $_max'
                : null,
            onIncrease: current == null || current < _max
                ? () => _set(current == null ? 0 : current + 1)
                : null,
            onDecrease:
                current != null && current > 0 ? () => _set(current - 1) : null,
            child: LayoutBuilder(builder: (context, c) {
              final width = c.maxWidth;
              final t = current == null ? 0.0 : current / _max;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => _set(_valueAt(d.localPosition.dx, width)),
                onHorizontalDragStart: (d) =>
                    _set(_valueAt(d.localPosition.dx, width)),
                onHorizontalDragUpdate: (d) =>
                    _set(_valueAt(d.localPosition.dx, width)),
                child: SizedBox(
                  height: _touchHeight,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: _thumb / AppSpace.s2 - AppSpace.s4),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(90),
                          child: SizedBox(
                            width: double.infinity,
                            height: _barHeight,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(colors: [
                                  ReadinessStyle.green,
                                  ReadinessStyle.amber,
                                  ReadinessStyle.red,
                                ]),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (current != null)
                        AnimatedPositioned(
                          duration: reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 120),
                          curve: Curves.easeOut,
                          left: t * (width - _thumb),
                          child: Container(
                            width: _thumb,
                            height: _thumb,
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              shape: BoxShape.circle,
                              border: Border.all(
                                  color: colorFor(current), width: 2),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      AppColors.shadow.withValues(alpha: 0.18),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
        // Graduación numérica centrada bajo cada posición del selector.
        ExcludeSemantics(
          child: LayoutBuilder(builder: (context, c) {
            final width = c.maxWidth;
            const cell = 28.0;
            return SizedBox(
              height: 18 * MediaQuery.textScalerOf(context).scale(1),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (var i = 0; i <= _max; i++)
                    Positioned(
                      left: _thumb / 2 + i * (width - _thumb) / _max - cell / 2,
                      width: cell,
                      child: Text(
                        '$i',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: AppType.caption,
                          height: 16 / 11,
                          fontWeight:
                              i == current ? FontWeight.w700 : FontWeight.w400,
                          color: i == current
                              ? AppColors.textStrong
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            );
          }),
        ),
        const SizedBox(height: AppSpace.s4),
        ExcludeSemantics(
          child: Text.rich(
            current == null
                ? const TextSpan(text: 'Toca o desliza la barra para marcar')
                : TextSpan(children: [
                    TextSpan(
                      text: '$current/10',
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary),
                    ),
                    TextSpan(text: ' · ${painIntensityLabel(current)}'),
                  ]),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }
}
