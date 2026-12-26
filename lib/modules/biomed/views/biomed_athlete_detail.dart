import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

import '../../../core/services/biomed_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../entity/views/entity_widgets.dart' show EntityAvatar, EntityEmpty, EntityError;
import '../../wellness/wellness_followup.dart';
import '../widgets/biomed_forms.dart';
import '../widgets/biomed_widgets.dart';
import 'biomed_problem_view.dart';

/// Ficha del atleta para el profesional: pestañas Bienestar e Historia clínica.
/// En pantallas anchas la historia muestra las lesiones y el detalle de la
/// elegida lado a lado; en el celular el detalle se abre en otra pantalla.
class BiomedAthleteDetailView extends StatefulWidget {
  final String orgId;
  final String athleteId;
  final String athleteName;

  /// Cambió algo que se ve en la lista (disponibilidad, lesiones...).
  final VoidCallback? onChanged;
  const BiomedAthleteDetailView({
    super.key,
    required this.orgId,
    required this.athleteId,
    required this.athleteName,
    this.onChanged,
  });

  @override
  State<BiomedAthleteDetailView> createState() => _BiomedAthleteDetailViewState();
}

class _BiomedAthleteDetailViewState extends State<BiomedAthleteDetailView> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  BiomedAthleteDetail? _d;
  String? _error;
  String? _selectedProblem;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final r = await BiomedService.instance.athlete(widget.orgId, widget.athleteId);
    if (!mounted) return;
    setState(() {
      _d = r.data ?? _d;
      _error = r.error;
      final d = _d;
      if (d != null && (_selectedProblem == null || d.problem(_selectedProblem) == null)) {
        _selectedProblem = d.activeProblems.isNotEmpty ? d.activeProblems.first.id : null;
      }
    });
  }

  void _changed() {
    _load();
    widget.onChanged?.call();
  }

  Future<void> _newProblem() async {
    final d = _d;
    if (d == null) return;
    final saved = await showHealthProblemDialog(context, orgId: d.organizationId, athleteId: d.athleteId, athleteName: d.name);
    if (saved == null || !mounted) return;
    _selectedProblem = saved.id;
    _tabs.animateTo(1);
    _changed();
  }

  Future<void> _newNote() async {
    final d = _d;
    if (d == null) return;
    final saved = await showClinicalNoteDialog(context,
        orgId: d.organizationId,
        athleteId: d.athleteId,
        athleteName: d.name,
        mySpecialty: d.mySpecialty,
        problems: d.problems,
        problemId: _selectedProblem,
        type: _selectedProblem == null ? 'general' : 'followup');
    if (saved != null) _changed();
  }

  Future<void> _editBackground() async {
    final d = _d;
    if (d == null) return;
    final saved = await showBackgroundDialog(context,
        orgId: d.organizationId, athleteId: d.athleteId, athleteName: d.name, background: d.background);
    if (saved != null) _changed();
  }

  Future<void> _openProblem(HealthProblem p, bool wide) async {
    if (wide) {
      setState(() => _selectedProblem = p.id);
      return;
    }
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => BiomedProblemScreen(orgId: widget.orgId, athleteId: widget.athleteId, problemId: p.id),
    ));
    if (changed == true) _changed();
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    if (d == null) {
      return Center(
        child: _error == null ? CircularProgressIndicator(color: AppColors.primary) : EntityError(message: _error!, onRetry: _load),
      );
    }
    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 760;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _header(d, wide),
        if (!d.granted)
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpace.s24),
              child: EntityEmpty(
                icon: Symbols.lock_outline_rounded,
                title: d.consent == 'pending' ? 'bio.sinAutorizacionTitulo'.tr : 'bio.autorizacionRetiradaTitulo'.tr,
                text: d.consent == 'pending' ? 'bio.sinAutorizacionTexto'.tr : 'bio.autorizacionRetiradaTexto'.tr,
              ),
            ),
          )
        else
          Expanded(
            child: TabBarView(controller: _tabs, children: [
              RefreshIndicator(onRefresh: _load, child: _wellness(d, wide)),
              RefreshIndicator(onRefresh: _load, child: _history(d, wide)),
            ]),
          ),
      ]);
    });
  }

  /// Mano con la que lanza («lanza con la derecha»).
  static String? _hand(String? hand) => switch (hand) {
        'derecha' => 'bio.lanzaCon'.trParams({'a': 'eh.derecha'.tr.toLowerCase()}),
        'izquierda' => 'bio.lanzaCon'.trParams({'a': 'eh.izquierda'.tr.toLowerCase()}),
        'ambas' => 'bio.lanzaAmbas'.tr,
        _ => null,
      };

  Widget _header(BiomedAthleteDetail d, bool wide) {
    final meta = [
      if (d.category != null) d.category!,
      if (d.age != null) 'bio.anios'.trParams({'n': '${d.age}'}),
      if (_hand(d.dominantHand) case final h?) h,
      if (d.teams.isNotEmpty) d.teams.join(', '),
    ].join(' · ');
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          EntityAvatar(text: d.name, size: 44),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.name, style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
              if (meta.isNotEmpty)
                Text(meta, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
            ]),
          ),
          if (wide && d.granted) ...[
            AppButton.secondary(onPressed: _newProblem, icon: const Icon(Symbols.add_rounded), child: Text('bio.registrarLesion'.tr)),
            const SizedBox(width: AppSpace.s8),
            AppButton.primary(onPressed: _newNote, icon: const Icon(Symbols.note_add_rounded), child: Text('bio.nuevaNota'.tr)),
          ],
        ]),
        if (d.granted)
          TabBar(
            controller: _tabs,
            isScrollable: wide,
            tabAlignment: wide ? TabAlignment.start : TabAlignment.fill,
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.primary,
            tabs: [Tab(text: 'bio.tab.bienestar'.tr), Tab(text: 'bio.tab.historia'.tr)],
          )
        else
          const SizedBox(height: AppSpace.s12),
      ]),
    );
  }

  // ── Bienestar ──────────────────────────────────────────────────────────

  Widget _wellness(BiomedAthleteDetail d, bool wide) {
    final last = d.latestWellness;
    final today = DateUtils.dateOnly(DateTime.now());
    final todayCard = BioCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(
              last == null
                  ? 'bio.sinCuestionarios'.tr
                  : DateUtils.isSameDay(last.date, today)
                      ? 'bio.cuestionarioHoy'.tr
                      : 'bio.ultimoCuestionario'.trParams({'a': bioDate(last.date)}),
              style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w700, color: AppColors.textStrong),
            ),
          ),
          if (last != null)
            Text('${last.totalScore}/25 · ${readinessLabel(last.readinessLevel)}',
                style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700, color: readinessColor(last.readinessLevel))),
        ]),
        if (last != null) ...[
          const SizedBox(height: AppSpace.s8),
          WellnessItemsBars(
            fatigue: last.fatigue,
            sleep: last.sleep,
            musclePain: last.musclePain,
            stress: last.stress,
            mood: last.mood,
          ),
          if (last.observations != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.s8),
              child: Text('“${last.observations}”', style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
            ),
        ],
      ]),
    );
    final painCard = BioCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('bio.loQueReporto'.tr, style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
        if (last != null)
          Text(DateUtils.isSameDay(last.date, today) ? 'bio.enElCuestionarioHoy'.tr : 'bio.enElCuestionarioDel'.trParams({'a': bioDate(last.date)}),
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        const SizedBox(height: AppSpace.s8),
        PainAreasView(followUp: last?.followUp),
      ]),
    );
    final trendCard = BioCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text('bio.ultimos14'.tr,
                style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
          ),
          Text('bio.puntaje'.tr, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ]),
        const SizedBox(height: AppSpace.s8),
        WellnessTrend(days: d.wellness),
      ]),
    );
    // Días anteriores en que reportó algo (dolor, fatiga, estrés), del más reciente al más antiguo.
    final previous = [
      for (final w in d.wellness.reversed.skip(1))
        if (w.followUp != null) w,
    ];
    final previousCard = previous.isEmpty
        ? null
        : BioCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4, vertical: AppSpace.s4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s12, 0),
                child: Text('bio.reportesAnteriores'.tr,
                    style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
              ),
              for (final w in previous)
                Theme(
                  data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(horizontal: AppSpace.s12),
                    childrenPadding: const EdgeInsets.fromLTRB(AppSpace.s12, 0, AppSpace.s12, AppSpace.s12),
                    leading: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: readinessColor(w.readinessLevel), shape: BoxShape.circle),
                    ),
                    title: Text(bioDate(w.date), style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      [
                        '${w.totalScore}/25 · ${readinessLabel(w.readinessLevel)}',
                        if (w.followUp!.painAreas.isNotEmpty) painAreasText(w.followUp!.painAreas),
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                    ),
                    children: [PainAreasView(followUp: w.followUp, compact: true)],
                  ),
                ),
            ]),
          );
    final active = d.activeProblems;
    final problemsCard = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      BioSectionTitle('bio.lesionesActivas'.tr,
          trailing: TextButton.icon(onPressed: _newProblem, icon: const Icon(Symbols.add_rounded, size: 18), label: Text('bio.registrar'.tr))),
      if (active.isEmpty)
        Text('bio.sinLesionesActivas'.tr, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary))
      else
        for (final p in active)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.s8),
            child: ProblemCard(problem: p, onTap: () {
              _tabs.animateTo(1);
              _openProblem(p, wide);
            }),
          ),
    ]);
    const gap = SizedBox(height: AppSpace.s12);
    return ListView(padding: const EdgeInsets.all(AppSpace.s16), children: [
      if (wide)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              todayCard,
              gap,
              trendCard,
              if (previousCard != null) ...[gap, previousCard],
            ]),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [painCard, gap, problemsCard])),
        ])
      else ...[
        todayCard,
        gap,
        painCard,
        gap,
        trendCard,
        if (previousCard != null) ...[gap, previousCard],
        gap,
        problemsCard,
        gap,
        AppButton.primary(onPressed: _newNote, icon: const Icon(Symbols.note_add_rounded), expand: true, child: Text('bio.nuevaNota'.tr)),
      ],
    ]);
  }

  // ── Historia clínica ───────────────────────────────────────────────────

  Widget _history(BiomedAthleteDetail d, bool wide) {
    final bg = d.background;
    final background = BioCard(
      onTap: _editBackground,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
      child: Row(children: [
        Icon(Symbols.assignment_rounded, color: AppColors.primary),
        const SizedBox(width: AppSpace.s12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('bio.ant.titulo'.tr, style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
            Text(
              bg.isEmpty
                  ? 'bio.ant.vacio'.tr
                  : [
                      if (bg.conditions != null) bg.conditions!,
                      if (bg.allergies != null) '${'bio.ant.allergies'.tr}: ${bg.allergies}',
                      if (bg.medications != null) '${'bio.ant.medications'.tr}: ${bg.medications}',
                    ].join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary),
            ),
          ]),
        ),
        Icon(Symbols.chevron_right_rounded, color: AppColors.iconMuted),
      ]),
    );
    final active = d.activeProblems;
    final closed = d.closedProblems;
    final loose = d.notes.where((n) => n.problemId == null).toList();
    final list = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      background,
      BioSectionTitle('bio.lesionesActivas'.tr,
          trailing: TextButton.icon(onPressed: _newProblem, icon: const Icon(Symbols.add_rounded, size: 18), label: Text('bio.registrar'.tr))),
      if (active.isEmpty)
        Text('bio.sinLesionesActivas'.tr, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary))
      else
        for (final p in active)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.s8),
            child: ProblemCard(problem: p, selected: wide && p.id == _selectedProblem, onTap: () => _openProblem(p, wide)),
          ),
      if (closed.isNotEmpty) ...[
        BioSectionTitle('bio.lesionesAnteriores'.tr),
        BioCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (final (i, p) in closed.indexed)
              _ClosedRow(problem: p, divider: i > 0, selected: wide && p.id == _selectedProblem, onTap: () => _openProblem(p, wide)),
          ]),
        ),
      ],
      BioSectionTitle(wide ? 'bio.otrasNotas'.tr : 'bio.notas'.tr,
          trailing: TextButton.icon(onPressed: _newNote, icon: const Icon(Symbols.add_rounded, size: 18), label: Text('bio.nueva'.tr))),
      if ((wide ? loose : d.notes).isEmpty)
        Text('bio.sinNotas'.tr, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary))
      else
        BioCard(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s4),
          child: Column(children: [
            for (final n in (wide ? loose : d.notes)) NoteTile(note: n, detail: d, onChanged: _changed),
          ]),
        ),
    ]);
    if (!wide) {
      return ListView(padding: const EdgeInsets.all(AppSpace.s16), children: [list]);
    }
    final selected = d.problem(_selectedProblem);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        width: 340,
        child: ListView(padding: const EdgeInsets.all(AppSpace.s16), children: [list]),
      ),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(0, AppSpace.s16, AppSpace.s16, AppSpace.s16), children: [
          if (selected == null)
            EntityEmpty(icon: Symbols.healing_rounded, title: 'bio.eligeLesion'.tr, text: 'bio.eligeLesionTexto'.tr, compact: true)
          else
            BiomedProblemView(key: ValueKey(selected.id), detail: d, problem: selected, onChanged: _changed),
        ]),
      ),
    ]);
  }
}

/// Tarjeta de una lesión activa: zona, diagnóstico, etiquetas y días.
class ProblemCard extends StatelessWidget {
  final HealthProblem problem;
  final bool selected;
  final VoidCallback onTap;
  const ProblemCard({super.key, required this.problem, required this.onTap, this.selected = false});

  @override
  Widget build(BuildContext context) {
    final p = problem;
    final (color, _) = availabilityColors(p.availability);
    return BioCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      borderColor: selected ? AppColors.primary : null,
      borderWidth: selected ? 2 : 1,
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(width: 6, color: color),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.s12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(p.title,
                        style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
                  ),
                  BioPill.availability(p.availability),
                ]),
                const SizedBox(height: AppSpace.s2),
                Text(p.diagnosis, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary)),
                const SizedBox(height: AppSpace.s6),
                Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
                  if (p.tissue != null) BioTag(tissueLabel(p.tissue)),
                  BioTag(onsetLabel(p.onset)),
                  BioTag(contextLabel(p.context)),
                ]),
                const SizedBox(height: AppSpace.s6),
                Text(
                  'bio.desdeResumen'.trParams({'a': bioDate(p.startDate), 'b': '${p.day}', 'c': '${p.timeLossDays}', 'd': '${p.notes}'}),
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

class _ClosedRow extends StatelessWidget {
  final HealthProblem problem;
  final bool divider;
  final bool selected;
  final VoidCallback onTap;
  const _ClosedRow({required this.problem, required this.divider, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = problem;
    final sevColor = switch (p.severity) {
      'severe' => AppColors.error,
      'moderate' => AppColors.warning,
      _ => AppColors.success,
    };
    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: selected ? AppColors.primary10 : null,
          border: divider ? Border(top: BorderSide(color: AppColors.surfaceVariant)) : null,
        ),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.title, style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
              Text('${p.diagnosis} · ${onsetLabel(p.onset).toLowerCase()}',
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
            ]),
          ),
          const SizedBox(width: AppSpace.s8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${severityLabel(p.severity)} · ${'bio.nDias'.trParams({'n': '${p.timeLossDays}'})}',
                style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600, color: sevColor)),
            if (p.closedAt != null)
              Text('bio.altaEl'.trParams({'a': bioDate(p.closedAt!)}),
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ]),
        ]),
      ),
    );
  }
}

/// Ficha como pantalla propia (celular y tablet en vertical).
class BiomedAthleteScreen extends StatelessWidget {
  final String orgId;
  final String athleteId;
  final String athleteName;
  final VoidCallback? onChanged;
  const BiomedAthleteScreen({super.key, required this.orgId, required this.athleteId, required this.athleteName, this.onChanged});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          title: Text(athleteName, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.titleSm)),
        ),
        body: SafeArea(
          top: false,
          child: BiomedAthleteDetailView(orgId: orgId, athleteId: athleteId, athleteName: athleteName, onChanged: onChanged),
        ),
      );
}
