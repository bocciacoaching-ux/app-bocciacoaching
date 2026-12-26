import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

import '../../../core/services/biomed_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import 'biomed_widgets.dart';

/// Marco común de los formularios: modal centrado con título, contenido con
/// desplazamiento y acciones abajo. En pantallas anchas usa [wideWidth].
class _BioDialog extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget Function(bool wide) builder;
  final List<Widget> actions;
  final double wideWidth;
  const _BioDialog({
    required this.title,
    this.subtitle,
    required this.builder,
    required this.actions,
    this.wideWidth = 560,
  });

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final wide = screen.width >= 760;
    return Dialog(
      insetPadding: EdgeInsets.symmetric(horizontal: wide ? AppSpace.s24 : AppSpace.s12, vertical: AppSpace.s24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
      backgroundColor: AppColors.surface,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: wide ? wideWidth : 520, maxHeight: screen.height * 0.92),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s16, AppSpace.s8, AppSpace.s8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpace.s2),
                      child: Text(subtitle!, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
                    ),
                ]),
              ),
              IconButton(
                tooltip: 'comun.cerrar'.tr,
                onPressed: () => Navigator.pop(context),
                icon: Icon(Symbols.close_rounded, color: AppColors.iconMuted),
              ),
            ]),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(AppSpace.s20, 0, AppSpace.s20, AppSpace.s8),
              child: builder(wide),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s12, AppSpace.s20, AppSpace.s16),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
            child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              for (final (i, a) in actions.indexed) ...[
                if (i > 0) const SizedBox(width: AppSpace.s8),
                a,
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

Widget _label(String text) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s6),
      child: Text(text, style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
    );

/// Opciones excluyentes como botones segmentados que se reparten el ancho.
Widget _segments(String label, List<String> values, String? selected, String Function(String) text, ValueChanged<String> onChanged) =>
    Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _label(label),
      SegmentedButton<String>(
        segments: [for (final v in values) ButtonSegment(value: v, label: Text(text(v), textAlign: TextAlign.center))],
        selected: selected == null ? const <String>{} : {selected},
        emptySelectionAllowed: selected == null,
        showSelectedIcon: false,
        onSelectionChanged: (s) {
          if (s.isNotEmpty) onChanged(s.first);
        },
      ),
    ]);

Widget _dropdown(String label, List<String> values, String? selected, String Function(String) text, ValueChanged<String?> onChanged) =>
    DropdownButtonFormField<String>(
      initialValue: selected,
      isExpanded: true,
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      items: [for (final v in values) DropdownMenuItem(value: v, child: Text(text(v), overflow: TextOverflow.ellipsis))],
      onChanged: onChanged,
    );

/// Varias celdas por fila en pantallas anchas; una debajo de otra en el celular.
Widget _grid(bool wide, int columns, List<Widget> children) {
  if (!wide) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (i, c) in children.indexed) ...[if (i > 0) const SizedBox(height: AppSpace.s12), c],
    ]);
  }
  final rows = <Widget>[];
  for (var i = 0; i < children.length; i += columns) {
    final row = children.skip(i).take(columns).toList();
    rows.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final (j, c) in row.indexed) ...[if (j > 0) const SizedBox(width: AppSpace.s12), Expanded(child: c)],
      for (var k = row.length; k < columns; k++) ...[const SizedBox(width: AppSpace.s12), const Expanded(child: SizedBox())],
    ]));
  }
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    for (final (i, r) in rows.indexed) ...[if (i > 0) const SizedBox(height: AppSpace.s12), r],
  ]);
}

class _DateField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final DateTime first;
  final DateTime last;
  final ValueChanged<DateTime?> onChanged;
  final bool clearable;
  const _DateField({
    required this.label,
    required this.value,
    required this.first,
    required this.last,
    required this.onChanged,
    this.clearable = false,
  });

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: value ?? (DateTime.now().isAfter(last) ? last : DateTime.now()),
            firstDate: first,
            lastDate: last,
          );
          if (picked != null) onChanged(picked);
        },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            suffixIcon: clearable && value != null
                ? IconButton(tooltip: 'bio.quitarFecha'.tr, icon: const Icon(Symbols.clear_rounded), onPressed: () => onChanged(null))
                : const Icon(Symbols.calendar_today_rounded),
          ),
          child: Text(value == null ? 'bio.sinFecha'.tr : bioDate(value!),
              style: TextStyle(fontSize: AppType.body, color: value == null ? AppColors.textSecondary : AppColors.textPrimary)),
        ),
      );
}

// ── Problema de salud ────────────────────────────────────────────────────

/// Registra o corrige una lesión o enfermedad. Devuelve el problema guardado.
Future<HealthProblem?> showHealthProblemDialog(
  BuildContext context, {
  required String orgId,
  required String athleteId,
  required String athleteName,
  HealthProblem? existing,
}) =>
    showDialog<HealthProblem>(
      context: context,
      builder: (_) => _ProblemDialog(orgId: orgId, athleteId: athleteId, athleteName: athleteName, existing: existing),
    );

class _ProblemDialog extends StatefulWidget {
  final String orgId;
  final String athleteId;
  final String athleteName;
  final HealthProblem? existing;
  const _ProblemDialog({required this.orgId, required this.athleteId, required this.athleteName, this.existing});

  @override
  State<_ProblemDialog> createState() => _ProblemDialogState();
}

class _ProblemDialogState extends State<_ProblemDialog> {
  late final HealthProblemDraft _d = widget.existing == null
      ? HealthProblemDraft(startDate: DateTime.now())
      : HealthProblemDraft.from(widget.existing!);
  late final _diagnosis = TextEditingController(text: _d.diagnosis);
  late final _restriction = TextEditingController(text: _d.restriction);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _diagnosis.dispose();
    _restriction.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    _d.diagnosis = _diagnosis.text;
    _d.restriction = _restriction.text;
    if (_d.diagnosis.trim().length < 3) {
      setState(() => _error = 'bio.form.faltaDiagnostico'.tr);
      return;
    }
    if (_d.kind == 'injury' && (_d.region == null || _d.side == null || _d.tissue == null)) {
      setState(() => _error = 'bio.form.faltaRegion'.tr);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final r = await BiomedService.instance
        .saveProblem(widget.orgId, widget.athleteId, _d, problemId: widget.existing?.id);
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _saving = false;
        _error = r.error;
      });
      return;
    }
    Navigator.pop(context, r.data);
  }

  @override
  Widget build(BuildContext context) {
    final injury = _d.kind == 'injury';
    final now = DateTime.now();
    return _BioDialog(
      title: widget.existing == null ? 'bio.form.registrarTitulo'.tr : 'bio.form.editarTitulo'.tr,
      subtitle: widget.athleteName,
      wideWidth: 760,
      actions: [
        AppButton.secondary(onPressed: _saving ? null : () => Navigator.pop(context), child: Text('comun.cancelar'.tr)),
        AppButton.primary(
          onPressed: _saving ? null : _save,
          loading: _saving,
          child: Text(widget.existing == null ? 'bio.form.registrar'.tr : 'bio.form.guardar'.tr),
        ),
      ],
      builder: (wide) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _segments('bio.form.tipo'.tr, BiomedCatalog.kinds, _d.kind, (v) => 'bio.tipo.$v'.tr,
            (v) => setState(() => _d.kind = v)),
        const SizedBox(height: AppSpace.s16),
        _grid(wide, injury ? 4 : 2, [
          _dropdown(injury ? 'bio.form.region'.tr : 'bio.form.regionOpcional'.tr, BiomedCatalog.regions, _d.region,
              regionLabel, (v) => setState(() => _d.region = v)),
          _dropdown(injury ? 'bio.form.lado'.tr : 'bio.form.ladoOpcional'.tr, BiomedCatalog.sides, _d.side, sideLabel,
              (v) => setState(() => _d.side = v)),
          if (injury)
            _dropdown('bio.form.tejido'.tr, BiomedCatalog.tissues, _d.tissue, tissueLabel,
                (v) => setState(() => _d.tissue = v)),
          if (injury)
            _dropdown('bio.form.mecanismo'.tr, BiomedCatalog.mechanisms, _d.mechanism, mechanismLabel,
                (v) => setState(() => _d.mechanism = v)),
        ]),
        const SizedBox(height: AppSpace.s12),
        TextField(
          controller: _diagnosis,
          maxLength: 200,
          decoration: InputDecoration(labelText: 'bio.form.diagnostico'.tr, border: const OutlineInputBorder()),
        ),
        _grid(wide, 2, [
          _segments('bio.form.aparicion'.tr, BiomedCatalog.onsets, _d.onset, onsetLabel, (v) => setState(() => _d.onset = v)),
          _segments('bio.form.contexto'.tr, BiomedCatalog.contexts, _d.context, contextLabel,
              (v) => setState(() => _d.context = v)),
        ]),
        const SizedBox(height: AppSpace.s16),
        _segments('bio.form.disponibilidad'.tr, BiomedCatalog.availabilities, _d.availability, availabilityLabel,
            (v) => setState(() => _d.availability = v)),
        if (_d.availability != 'available') ...[
          const SizedBox(height: AppSpace.s12),
          TextField(
            controller: _restriction,
            maxLength: 300,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: 'bio.form.restriccion'.tr,
              helperText: 'bio.form.restriccionAyuda'.tr,
              helperMaxLines: 2,
              border: const OutlineInputBorder(),
            ),
          ),
        ],
        const SizedBox(height: AppSpace.s12),
        _grid(wide, 2, [
          _DateField(
            label: 'bio.form.inicio'.tr,
            value: _d.startDate,
            first: DateTime(now.year - 5),
            last: now,
            onChanged: (v) => setState(() => _d.startDate = v ?? _d.startDate),
          ),
          _DateField(
            label: 'bio.form.retorno'.tr,
            value: _d.expectedReturn,
            first: _d.startDate,
            last: DateTime(now.year + 2),
            clearable: true,
            onChanged: (v) => setState(() => _d.expectedReturn = v),
          ),
        ]),
        const SizedBox(height: AppSpace.s8),
        CheckboxListTile(
          value: _d.adaptiveEquipment,
          onChanged: (v) => setState(() => _d.adaptiveEquipment = v ?? false),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text('bio.form.equipoAdaptado'.tr, style: TextStyle(fontSize: AppType.body)),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s8),
            child: Text(_error!, style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm)),
          ),
      ]),
    );
  }
}

// ── Nota clínica ─────────────────────────────────────────────────────────

/// Escribe o corrige una nota clínica (formato SOAP). Devuelve la nota guardada.
Future<ClinicalNote?> showClinicalNoteDialog(
  BuildContext context, {
  required String orgId,
  required String athleteId,
  required String athleteName,
  required String mySpecialty,
  required List<HealthProblem> problems,
  ClinicalNote? existing,
  String? problemId,
  String? type,
}) =>
    showDialog<ClinicalNote>(
      context: context,
      builder: (_) => _NoteDialog(
        orgId: orgId,
        athleteId: athleteId,
        athleteName: athleteName,
        mySpecialty: mySpecialty,
        problems: problems,
        existing: existing,
        problemId: problemId,
        type: type,
      ),
    );

class _NoteDialog extends StatefulWidget {
  final String orgId;
  final String athleteId;
  final String athleteName;
  final String mySpecialty;
  final List<HealthProblem> problems;
  final ClinicalNote? existing;
  final String? problemId;
  final String? type;
  const _NoteDialog({
    required this.orgId,
    required this.athleteId,
    required this.athleteName,
    required this.mySpecialty,
    required this.problems,
    this.existing,
    this.problemId,
    this.type,
  });

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  late String _type = widget.existing?.type ?? widget.type ?? 'general';
  late String? _problemId = widget.existing?.problemId ?? widget.problemId;
  // Psicología: por defecto la nota es privada.
  late String _visibility = widget.existing?.visibility ?? (widget.mySpecialty == 'psych' ? 'private' : 'team');
  late DateTime? _next = widget.existing?.nextControl;
  late final _s = TextEditingController(text: widget.existing?.subjective ?? '');
  late final _o = TextEditingController(text: widget.existing?.objective ?? '');
  late final _p = TextEditingController(text: widget.existing?.plan ?? '');
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _s.dispose();
    _o.dispose();
    _p.dispose();
    super.dispose();
  }

  List<HealthProblem> get _linkable => widget.problems
      .where((p) => p.isActive || p.id == _problemId)
      .toList();

  Future<void> _save() async {
    if ([_s, _o, _p].every((c) => c.text.trim().isEmpty)) {
      setState(() => _error = 'bio.form.notaVacia'.tr);
      return;
    }
    if ((_type == 'followup' || _type == 'discharge') && _problemId == null) {
      setState(() => _error = 'bio.form.notaSinLesion'.tr);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    String? t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    final r = await BiomedService.instance.saveNote(
      widget.orgId,
      widget.athleteId,
      noteId: widget.existing?.id,
      type: _type,
      problemId: _problemId,
      subjective: t(_s),
      objective: t(_o),
      plan: t(_p),
      nextControl: _next,
      visibility: _visibility,
    );
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _saving = false;
        _error = r.error;
      });
      return;
    }
    Navigator.pop(context, r.data);
  }

  Widget _area(TextEditingController c, String label, {String? hint}) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.s12),
        child: TextField(
          controller: c,
          minLines: 2,
          maxLines: 6,
          maxLength: 4000,
          buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
          decoration: InputDecoration(labelText: label, hintText: hint, alignLabelWithHint: true, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final discharge = widget.existing?.type == 'discharge';
    return _BioDialog(
      title: widget.existing == null ? 'bio.nota.nueva'.tr : 'bio.nota.corregir'.tr,
      subtitle: '${widget.athleteName} · ${specialtyLabel(widget.mySpecialty)}',
      wideWidth: 640,
      actions: [
        AppButton.secondary(onPressed: _saving ? null : () => Navigator.pop(context), child: Text('comun.cancelar'.tr)),
        AppButton.primary(onPressed: _saving ? null : _save, loading: _saving, child: Text('bio.nota.guardar'.tr)),
      ],
      builder: (wide) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!discharge)
          _segments('bio.nota.tipo'.tr, BiomedCatalog.noteTypes, _type, noteTypeLabel, (v) => setState(() => _type = v)),
        if (_type == 'discharge' && !discharge)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s8),
            child: Text('bio.nota.altaAyuda'.tr, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ),
        const SizedBox(height: AppSpace.s16),
        DropdownButtonFormField<String?>(
          initialValue: _problemId,
          isExpanded: true,
          decoration: InputDecoration(labelText: 'bio.nota.lesionVinculada'.tr, border: const OutlineInputBorder()),
          items: [
            DropdownMenuItem<String?>(value: null, child: Text('bio.nota.sinLesion'.tr)),
            for (final p in _linkable)
              DropdownMenuItem<String?>(
                value: p.id,
                child: Text('${p.title} · ${p.diagnosis}', overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (v) => setState(() => _problemId = v),
        ),
        const SizedBox(height: AppSpace.s16),
        _area(_s, 'bio.nota.subjetivo'.tr),
        _area(_o, 'bio.nota.objetivo'.tr),
        _area(_p, 'bio.nota.plan'.tr),
        _grid(wide, 2, [
          _DateField(
            label: 'bio.nota.proximoControl'.tr,
            value: _next,
            first: DateTime(now.year - 1),
            last: DateTime(now.year + 2),
            clearable: true,
            onChanged: (v) => setState(() => _next = v),
          ),
          const SizedBox(),
        ]),
        const SizedBox(height: AppSpace.s16),
        _segments('bio.nota.quienVe'.tr, const ['private', 'team'], _visibility, (v) => 'bio.vis.$v'.tr,
            (v) => setState(() => _visibility = v)),
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.s6),
          child: Text(_visibility == 'private' ? 'bio.vis.privateAyuda'.tr : 'bio.vis.teamAyuda'.tr,
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s8),
            child: Text(_error!, style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm)),
          ),
      ]),
    );
  }
}

// ── Antecedentes ─────────────────────────────────────────────────────────

Future<ClinicalBackground?> showBackgroundDialog(
  BuildContext context, {
  required String orgId,
  required String athleteId,
  required String athleteName,
  required ClinicalBackground background,
}) =>
    showDialog<ClinicalBackground>(
      context: context,
      builder: (_) => _BackgroundDialog(orgId: orgId, athleteId: athleteId, athleteName: athleteName, background: background),
    );

class _BackgroundDialog extends StatefulWidget {
  final String orgId;
  final String athleteId;
  final String athleteName;
  final ClinicalBackground background;
  const _BackgroundDialog({required this.orgId, required this.athleteId, required this.athleteName, required this.background});

  @override
  State<_BackgroundDialog> createState() => _BackgroundDialogState();
}

class _BackgroundDialogState extends State<_BackgroundDialog> {
  late final _fields = {
    'conditions': TextEditingController(text: widget.background.conditions ?? ''),
    'surgeries': TextEditingController(text: widget.background.surgeries ?? ''),
    'allergies': TextEditingController(text: widget.background.allergies ?? ''),
    'medications': TextEditingController(text: widget.background.medications ?? ''),
    'notes': TextEditingController(text: widget.background.notes ?? ''),
  };
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final r = await BiomedService.instance.saveBackground(widget.orgId, widget.athleteId, {
      for (final e in _fields.entries) e.key: e.value.text.trim().isEmpty ? null : e.value.text.trim(),
    });
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _saving = false;
        _error = r.error;
      });
      return;
    }
    Navigator.pop(context, r.data);
  }

  @override
  Widget build(BuildContext context) => _BioDialog(
        title: 'bio.ant.titulo'.tr,
        subtitle: widget.athleteName,
        actions: [
          AppButton.secondary(onPressed: _saving ? null : () => Navigator.pop(context), child: Text('comun.cancelar'.tr)),
          AppButton.primary(onPressed: _saving ? null : _save, loading: _saving, child: Text('bio.form.guardar'.tr)),
        ],
        builder: (_) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final e in _fields.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.s12),
              child: TextField(
                controller: e.value,
                minLines: 1,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: 'bio.ant.${e.key}'.tr,
                  alignLabelWithHint: true,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
          if (_error != null) Text(_error!, style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm)),
        ]),
      );
}
