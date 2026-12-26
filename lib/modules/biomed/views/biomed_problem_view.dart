import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

import '../../../core/services/biomed_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_dialog.dart';
import '../../entity/views/entity_widgets.dart' show entitySnack;
import '../widgets/biomed_forms.dart';
import '../widgets/biomed_widgets.dart';

/// Detalle de una lesión o enfermedad: disponibilidad, clasificación y evolución.
/// Se usa dentro de la ficha (pantallas anchas) o como pantalla propia.
class BiomedProblemView extends StatefulWidget {
  final BiomedAthleteDetail detail;
  final HealthProblem problem;

  /// Algo cambió: la ficha se vuelve a cargar.
  final VoidCallback onChanged;
  const BiomedProblemView({super.key, required this.detail, required this.problem, required this.onChanged});

  @override
  State<BiomedProblemView> createState() => _BiomedProblemViewState();
}

class _BiomedProblemViewState extends State<BiomedProblemView> {
  bool _busy = false;

  HealthProblem get p => widget.problem;
  BiomedAthleteDetail get d => widget.detail;

  Future<void> _setAvailability(String availability) async {
    if (availability == p.availability || _busy) return;
    setState(() => _busy = true);
    final draft = HealthProblemDraft.from(p)..availability = availability;
    final r = await BiomedService.instance.saveProblem(d.organizationId, d.athleteId, draft, problemId: p.id);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) {
      entitySnack(context, r.error!, error: true);
      return;
    }
    entitySnack(context, 'bio.dispActualizada'.tr);
    widget.onChanged();
  }

  Future<void> _edit() async {
    final saved = await showHealthProblemDialog(context,
        orgId: d.organizationId, athleteId: d.athleteId, athleteName: d.name, existing: p);
    if (saved != null) widget.onChanged();
  }

  Future<void> _note() async {
    final saved = await showClinicalNoteDialog(context,
        orgId: d.organizationId,
        athleteId: d.athleteId,
        athleteName: d.name,
        mySpecialty: d.mySpecialty,
        problems: d.problems,
        problemId: p.id,
        type: 'followup');
    if (saved != null) widget.onChanged();
  }

  Future<void> _discharge() async {
    final ok = await AppDialog.confirm(
      context,
      title: 'bio.altaTitulo'.trParams({'a': p.title}),
      message: 'bio.altaMensaje'.tr,
      confirmLabel: 'bio.darAlta'.tr,
      icon: Symbols.verified_rounded,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final r = await BiomedService.instance.closeProblem(p.id);
    if (!mounted) return;
    setState(() => _busy = false);
    entitySnack(context, r.ok ? (r.message ?? 'bio.altaRegistrada'.tr) : r.error!, error: !r.ok);
    if (r.ok) widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final notes = d.notes.where((n) => n.problemId == p.id).toList();
    final rows = <(String, String)>[
      if (p.isInjury) ('bio.form.regionYLado'.tr, '${regionLabel(p.region)} · ${sideLabel(p.side).toLowerCase()}'),
      if (!p.isInjury && p.region != null) ('bio.form.region'.tr, regionLabel(p.region)),
      ('bio.form.tipo'.tr, 'bio.tipo.${p.kind}'.tr),
      if (p.tissue != null) ('bio.form.tejido'.tr, tissueLabel(p.tissue)),
      ('bio.form.diagnostico'.tr, p.diagnosis),
      ('bio.form.aparicion'.tr, onsetLabel(p.onset)),
      if (p.mechanism != null) ('bio.form.mecanismo'.tr, mechanismLabel(p.mechanism)),
      ('bio.form.contexto'.tr, contextLabel(p.context)),
      ('bio.form.equipoAdaptadoCorto'.tr, p.adaptiveEquipment ? 'bio.relacionada'.tr : 'bio.noRelacionada'.tr),
      ('bio.form.inicio'.tr, bioDate(p.startDate)),
      if (p.expectedReturn != null) ('bio.form.retorno'.tr, bioDate(p.expectedReturn!)),
      if (p.closedAt != null) ('bio.alta'.tr, bioDate(p.closedAt!)),
    ];
    return LayoutBuilder(builder: (context, c) {
      final twoCols = c.maxWidth >= 520;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        BioCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.title, style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
                  const SizedBox(height: AppSpace.s2),
                  Text(
                    'bio.registroDe'.trParams({
                      'a': p.createdByName ?? '—',
                      'b': specialtyLabel(p.specialty),
                      'c': '${p.day}',
                      'd': '${p.timeLossDays}',
                    }),
                    style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary),
                  ),
                ]),
              ),
              if (p.isActive)
                BioPill.availability(p.availability)
              else
                BioPill(text: 'bio.conAlta'.tr, color: AppColors.success, background: AppColors.successBg),
            ]),
            const SizedBox(height: AppSpace.s16),
            if (p.isActive) ...[
              Text('bio.form.disponibilidad'.tr,
                  style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
              const SizedBox(height: AppSpace.s6),
              SegmentedButton<String>(
                segments: [
                  for (final a in BiomedCatalog.availabilities) ButtonSegment(value: a, label: Text(availabilityLabel(a))),
                ],
                selected: {p.availability},
                showSelectedIcon: false,
                onSelectionChanged: _busy ? null : (s) => _setAvailability(s.first),
              ),
              if (p.restriction != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.s8),
                  child: Text('bio.restriccionPara'.trParams({'a': p.restriction!}),
                      style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary)),
                ),
            ] else
              Text(
                'bio.cerradaResumen'.trParams({'a': severityLabel(p.severity), 'b': '${p.timeLossDays}'}),
                style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w600, color: AppColors.textStrong),
              ),
          ]),
        ),
        const SizedBox(height: AppSpace.s12),
        BioCard(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s8),
          child: twoCols
              ? Wrap(children: [
                  for (final r in rows) SizedBox(width: (c.maxWidth - 34) / 2, child: BioKeyValue(r.$1, r.$2)),
                ])
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (final r in rows) BioKeyValue(r.$1, r.$2),
                ]),
        ),
        const SizedBox(height: AppSpace.s12),
        BioCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('bio.evolucion'.tr,
                style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
            const SizedBox(height: AppSpace.s8),
            if (notes.isEmpty)
              Text('bio.sinNotasLesion'.tr, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary))
            else
              for (final n in notes) NoteTile(note: n, detail: d, onChanged: widget.onChanged, showProblem: false),
          ]),
        ),
        const SizedBox(height: AppSpace.s12),
        Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
          AppButton.primary(onPressed: _busy ? null : _note, icon: const Icon(Symbols.note_add_rounded), child: Text('bio.notaEvolucion'.tr)),
          if (p.isActive)
            AppButton.secondary(onPressed: _busy ? null : _edit, icon: const Icon(Symbols.edit_rounded), child: Text('bio.editar'.tr)),
          if (p.isActive)
            AppButton.secondary(
              onPressed: _busy ? null : _discharge,
              icon: const Icon(Symbols.verified_rounded),
              child: Text('bio.darAlta'.tr),
            ),
        ]),
      ]);
    });
  }
}

/// Una nota clínica: quién, cuándo, tipo y el contenido en formato SOAP.
class NoteTile extends StatelessWidget {
  final ClinicalNote note;
  final BiomedAthleteDetail detail;
  final VoidCallback onChanged;
  final bool showProblem;
  const NoteTile({super.key, required this.note, required this.detail, required this.onChanged, this.showProblem = true});

  Future<void> _edit(BuildContext context) async {
    final saved = await showClinicalNoteDialog(context,
        orgId: detail.organizationId,
        athleteId: detail.athleteId,
        athleteName: detail.name,
        mySpecialty: detail.mySpecialty,
        problems: detail.problems,
        existing: note);
    if (saved != null) onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final n = note;
    final color = specialtyColor(n.specialty);
    final problem = detail.problem(n.problemId);
    Widget part(String label, String? text) => text == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: AppSpace.s6),
            child: Text.rich(TextSpan(children: [
              TextSpan(text: '$label: ', style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.textStrong)),
              TextSpan(text: text),
            ]), style: TextStyle(fontSize: AppType.bodySm, height: 1.4, color: AppColors.textPrimary)),
          );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.s4, right: AppSpace.s12),
          child: Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text('${specialtyLabel(n.specialty)} · ${n.authorName ?? '—'}',
                    style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600, color: color)),
              ),
              if (n.createdAt != null)
                Text(bioDate(n.createdAt!), style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            ]),
            const SizedBox(height: AppSpace.s2),
            Text(noteTypeLabel(n.type),
                style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
            if (showProblem && problem != null)
              Text('bio.vinculadaA'.trParams({'a': problem.title}),
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            part('bio.nota.subjetivoCorto'.tr, n.subjective),
            part('bio.nota.objetivoCorto'.tr, n.objective),
            part('bio.nota.planCorto'.tr, n.plan),
            if (n.nextControl != null) part('bio.nota.proximoControl'.tr, bioDate(n.nextControl!)),
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.s6),
              child: Row(children: [
                Icon(n.isPrivate ? Symbols.lock_outline_rounded : Symbols.groups_2_rounded, size: 14, color: AppColors.textSecondary),
                const SizedBox(width: AppSpace.s4),
                Expanded(
                  child: Text('bio.vis.${n.visibility}'.tr,
                      style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                ),
                if (n.mine)
                  TextButton(onPressed: () => _edit(context), child: Text('bio.corregir'.tr)),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Pantalla propia del detalle (celular).
class BiomedProblemScreen extends StatefulWidget {
  final String orgId;
  final String athleteId;
  final String problemId;
  const BiomedProblemScreen({super.key, required this.orgId, required this.athleteId, required this.problemId});

  @override
  State<BiomedProblemScreen> createState() => _BiomedProblemScreenState();
}

class _BiomedProblemScreenState extends State<BiomedProblemScreen> {
  BiomedAthleteDetail? _d;
  String? _error;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await BiomedService.instance.athlete(widget.orgId, widget.athleteId);
    if (!mounted) return;
    setState(() {
      _d = r.data ?? _d;
      _error = r.error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final p = d?.problem(widget.problemId);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          title: Text(p?.title ?? 'bio.lesion'.tr, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.titleSm)),
          bottom: d == null
              ? null
              : PreferredSize(
                  preferredSize: const Size.fromHeight(20),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.s8),
                    child: Text(d.name, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
                  ),
                ),
        ),
        body: d == null || p == null
            ? Center(
                child: _error == null
                    ? CircularProgressIndicator(color: AppColors.primary)
                    : Text(_error!, style: TextStyle(color: AppColors.error)),
              )
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(padding: const EdgeInsets.all(AppSpace.s16), children: [
                  BiomedProblemView(
                    detail: d,
                    problem: p,
                    onChanged: () {
                      _changed = true;
                      _load();
                    },
                  ),
                ]),
              ),
      ),
    );
  }
}
