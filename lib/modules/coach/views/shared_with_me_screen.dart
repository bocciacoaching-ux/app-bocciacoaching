import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/services/data_share_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/data_share.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../../shared/views/my_shared_info_screen.dart';
import '../../shared/widgets/data_share_sheet.dart';
import '../../../core/theme/app_dimens.dart';

/// Entrenador: atletas de otros equipos que le compartieron información
/// (con su aprobación). Todo en solo lectura.
class SharedWithMeScreen extends StatefulWidget {
  const SharedWithMeScreen({super.key});

  @override
  State<SharedWithMeScreen> createState() => _SharedWithMeScreenState();
}

class _SharedWithMeScreenState extends State<SharedWithMeScreen> {
  List<SharedAthlete>? _items;
  String? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await DataShareService.instance.sharedWithMe();
    if (!mounted) return;
    setState(() {
      _items = r.data ?? _items;
      _error = r.ok ? null : r.error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final items = _items?.where((a) => q.isEmpty || a.athlete.name.toLowerCase().contains(q)).toList();
    return AppScaffold(
      maxContentWidth: AppContentWidth.medium,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        title: Text('menu.compartidoConmigo'.tr, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.titleSm)),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'sharedWithMe.loHasCompartido'.tr,
            icon: const Icon(Symbols.outbox_rounded),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => const MySharedInfoScreen()))
                .then((_) => _load()),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s32),
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpace.s12),
              decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(AppRadius.md)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Symbols.handshake_rounded, color: AppColors.primary),
                SizedBox(width: AppSpace.s8),
                Expanded(
                  child: Text(
                    'sharedWithMe.atletasOtrosEquiposAprobaron'.tr,
                    style: TextStyle(fontSize: AppType.bodySm, height: 1.35),
                  ),
                ),
              ]),
            ),
            if ((_items?.length ?? 0) > 6) ...[
              const SizedBox(height: AppSpace.s12),
              TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Symbols.search_rounded, size: 20),
                  hintText: 'sharedWithMe.buscarAtleta'.tr,
                  isDense: true,
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                ),
              ),
            ],
            const SizedBox(height: AppSpace.s12),
            if (items == null && _error == null)
              const Padding(padding: EdgeInsets.all(AppSpace.s32), child: Center(child: CircularProgressIndicator()))
            else if (items == null)
              Text(_error!, style: TextStyle(color: AppColors.textSecondary))
            else if (items.isEmpty)
              Container(
                padding: const EdgeInsets.all(AppSpace.s16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  'sharedWithMe.todaviaNadieHaCompartido'.tr,
                  style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary),
                ),
              )
            else
              LayoutBuilder(builder: (context, c) {
                final cols = c.maxWidth >= 720 ? 2 : 1;
                final w = (c.maxWidth - (cols - 1) * 12) / cols;
                return Wrap(spacing: AppSpace.s12, runSpacing: AppSpace.s12, children: [
                  for (final a in items) SizedBox(width: w, child: _card(a)),
                ]);
              }),
          ],
        ),
      ),
    );
  }

  Widget _card(SharedAthlete a) => Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: () => Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => SharedAthleteScreen(athleteId: a.athlete.id, name: a.athlete.name)))
              .then((_) => _load()),
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.s12),
            child: Row(children: [
              UserAvatar(image: a.athlete.image, name: a.athlete.name, radius: 24),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(a.athlete.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
                  const SizedBox(height: AppSpace.s2),
                  Text(a.scopesLine, style: TextStyle(fontSize: AppType.label, color: AppColors.primary, fontWeight: FontWeight.w600)),
                  const SizedBox(height: AppSpace.s2),
                  Text(
                    (a.until == null ? 'sw.compartidoSinVence' : 'sw.compartidoHasta')
                        .trParams({'a': a.sharedBy.join(', '), 'b': a.until == null ? '' : shareDate(a.until!)}),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                  ),
                ]),
              ),
              Icon(Symbols.chevron_right_rounded, color: AppColors.iconMuted),
            ]),
          ),
        ),
      );
}

/// Información compartida de un atleta, por pestañas (solo lectura).
class SharedAthleteScreen extends StatefulWidget {
  final String athleteId;
  final String name;
  const SharedAthleteScreen({super.key, required this.athleteId, required this.name});

  @override
  State<SharedAthleteScreen> createState() => _SharedAthleteScreenState();
}

class _SharedAthleteScreenState extends State<SharedAthleteScreen> {
  SharedAthlete? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await DataShareService.instance.sharedAthlete(widget.athleteId);
    if (!mounted) return;
    setState(() {
      _data = r.data ?? _data;
      _error = r.ok ? null : r.error;
    });
  }

  Future<void> _askMore() async {
    final have = _data?.scopes ?? const [];
    final missing = ShareScope.values.where((s) => !have.contains(s)).toList();
    await showDataShareSheet(context,
        athleteId: widget.athleteId,
        athleteName: widget.name,
        mode: DataShareMode.request,
        initialScopes: missing.isEmpty ? null : missing);
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final scopes = d?.scopes ?? const <ShareScope>[];
    final appBarTitle = Text(widget.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.titleSm));
    if (d == null || scopes.isEmpty) {
      return AppScaffold(
        maxContentWidth: AppContentWidth.medium,
        backgroundColor: AppColors.background,
        appBar: AppBar(backgroundColor: AppColors.surface, elevation: AppElevation.none, title: appBarTitle, centerTitle: true),
        body: Center(
          child: _error == null && d == null
              ? const CircularProgressIndicator()
              : Padding(
                  padding: const EdgeInsets.all(AppSpace.s24),
                  child: Text(_error ?? 'sharedWithMe.yaNoTienesAcceso'.tr, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
                ),
        ),
      );
    }
    return DefaultTabController(
      length: scopes.length,
      child: AppScaffold(
        maxContentWidth: AppContentWidth.medium,
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: AppElevation.none,
          title: appBarTitle,
          centerTitle: true,
          actions: [
            TextButton.icon(
              onPressed: _askMore,
              icon: const Icon(Symbols.add_moderator_rounded, size: 18),
              label: Text('sharedWithMe.pedirMas'.tr),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: AppColors.primary,
            indicatorColor: AppColors.primary,
            unselectedLabelColor: AppColors.iconMuted,
            tabs: [for (final s in scopes) Tab(text: s.label)],
          ),
        ),
        body: Column(children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, 0),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
            decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Row(children: [
              Icon(Symbols.visibility_rounded, size: 18, color: AppColors.warning),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text(
                  (d.until == null ? 'sw.soloLectura' : 'sw.soloLecturaHasta')
                      .trParams({'a': d.sharedBy.join(', '), 'b': d.until == null ? '' : shareDate(d.until!)}),
                  style: const TextStyle(fontSize: AppType.label),
                ),
              ),
            ]),
          ),
          Expanded(
            child: TabBarView(children: [
              for (final s in scopes)
                RefreshIndicator(
                  onRefresh: _load,
                  child: switch (s) {
                    ShareScope.evaluations => _evaluations(d),
                    ShareScope.wellness => _wellness(d.wellness ?? const []),
                    ShareScope.training => _training(d.training ?? const []),
                    ShareScope.achievements => _achievements(d),
                  },
                ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _list(List<Widget> children, {String? empty}) => ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s32),
        children: children.isEmpty
            ? [
                Padding(
                  padding: const EdgeInsets.all(AppSpace.s24),
                  child: Text(empty ?? 'sharedWithMe.sinDatosTodavia'.tr,
                      textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
                ),
              ]
            : children,
      );

  Widget _box({required Widget child, VoidCallback? onTap}) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.s8),
        child: Material(
          color: AppColors.surface,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md), side: BorderSide(color: AppColors.border)),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: onTap,
            child: Padding(padding: const EdgeInsets.all(AppSpace.s12), child: child),
          ),
        ),
      );

  static Color _pctColor(double? p) => p == null
      ? AppColors.iconMuted
      : p >= 70
          ? AppColors.success
          : p >= 50
              ? AppColors.warning
              : AppColors.error;

  Widget _evaluations(SharedAthlete d) {
    final list = d.evaluations ?? const <ShareEvaluation>[];
    return _list(
      [
        if (d.onlyItems)
          Padding(
            padding: EdgeInsets.only(bottom: AppSpace.s8),
            child: Text('sharedWithMe.soloEvaluacionesEligieronCompart'.tr,
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ),
        for (final e in list)
          _box(
            onTap: () => _openEvaluation(e),
            child: Row(children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _pctColor(e.percent).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Text(e.percent == null ? '—' : '${e.percent!.toStringAsFixed(0)}%',
                    style: TextStyle(fontWeight: FontWeight.w800, color: _pctColor(e.percent))),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${e.kindLabel} · ${shareDate(e.date)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(
                    [if (e.teamName != null) e.teamName!, 'swm.lanz'.trParams({'a': '${e.throws}'}), 'swm.pts'.trParams({'a': '${e.points}'})].join(' · '),
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                  ),
                ]),
              ),
              Icon(Symbols.chevron_right_rounded, color: AppColors.iconMuted),
            ]),
          ),
      ],
      empty: 'sharedWithMe.noHayEvaluacionesPara'.tr,
    );
  }

  Future<void> _openEvaluation(ShareEvaluation e) async {
    final r = await DataShareService.instance.sharedEvaluation(widget.athleteId, e);
    if (!mounted) return;
    final data = r.data;
    if (data == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(r.error ?? 'hx.noAbierto'.tr)));
      return;
    }
    final (summary, throws) = data;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 620),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.95,
        builder: (_, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(AppSpace.s20, 0, AppSpace.s20, AppSpace.s24),
          children: [
            Text('${summary.kindLabel} · ${shareDate(summary.date)}',
                style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w800)),
            Text(
              [
                if (summary.teamName != null) summary.teamName!,
                'sharedWithMe.ptsLanzamientos'.trParams({'a': '${summary.points}', 'b': '${summary.throws}'}),
                if (summary.percent != null) '${summary.percent!.toStringAsFixed(1)} %',
              ].join(' · '),
              style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm),
            ),
            const SizedBox(height: AppSpace.s12),
            for (final t in throws)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  radius: 15,
                  backgroundColor: AppColors.primary10,
                  child: Text('${t.order}', style: TextStyle(fontSize: AppType.label, color: AppColors.primary)),
                ),
                title: Text([
                  if (t.box != null) 'sharedWithMe.cajon'.trParams({'a': '${t.box}'}),
                  if (t.distance != null) '${t.distance!.toStringAsFixed(1)} m',
                  if (t.component != null) t.component!,
                  if (t.diagonal != null) t.diagonal!,
                ].join(' · ')),
                subtitle: t.observations == null ? null : Text(t.observations!),
                trailing: Text(t.score == null ? '—' : t.score!.toStringAsFixed(t.score! % 1 == 0 ? 0 : 1),
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.bodyLg)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _wellness(List<ShareWellness> list) {
    Color c(String? r) => switch ((r ?? '').toLowerCase()) {
          'green' => AppColors.success,
          'yellow' => AppColors.warning,
          'red' => AppColors.error,
          _ => AppColors.iconMuted,
        };
    final avg = list.isEmpty ? null : list.take(7).map((w) => w.average).reduce((a, b) => a + b) / list.take(7).length;
    return _list(
      [
        if (avg != null)
          _box(
            child: Row(children: [
              Icon(Symbols.favorite_rounded, fill: 1, color: AppColors.primary),
              const SizedBox(width: AppSpace.s8),
              Expanded(child: Text('sharedWithMe.promedioUltimosRegistros'.trParams({'a': '${list.take(7).length}'}), style: const TextStyle(fontSize: AppType.bodySm))),
              Text('${avg.toStringAsFixed(1)} / 5', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.bodyLg)),
            ]),
          ),
        for (final w in list)
          _box(
            child: Row(children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: c(w.readiness), shape: BoxShape.circle)),
              const SizedBox(width: AppSpace.s8),
              SizedBox(width: 96, child: Text(shareDate(w.date), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: AppType.bodySm))),
              Expanded(
                child: Text('sharedWithMe.suenoFatigaDolorEstres'.trParams({'a': '${w.sleep}', 'b': '${w.fatigue}', 'c': '${w.musclePain}', 'd': '${w.stress}', 'e': '${w.mood}'}),
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              ),
              Text(w.average.toStringAsFixed(1), style: const TextStyle(fontWeight: FontWeight.w800)),
            ]),
          ),
      ],
      empty: 'sharedWithMe.noHayRegistrosBienestar'.tr,
    );
  }

  Widget _training(List<ShareTraining> list) {
    final done = list.where((t) => t.done).length;
    return _list(
      [
        if (list.isNotEmpty)
          _box(
            child: Row(children: [
              Icon(Symbols.fitness_center_rounded, color: AppColors.primary),
              const SizedBox(width: AppSpace.s8),
              Expanded(child: Text('sharedWithMe.sesionesTerminadas6Meses'.trParams({'a': '$done', 'b': '${list.length}'}), style: const TextStyle(fontSize: AppType.bodySm))),
            ]),
          ),
        for (final t in list)
          _box(
            child: Row(children: [
              Icon(t.done ? Symbols.check_circle_rounded : Symbols.radio_button_unchecked_rounded, fill: t.done ? 1 : 0,
                  color: t.done ? AppColors.success : AppColors.iconMuted, size: 20),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('sharedWithMe.min'.trParams({'a': '${shareDate(t.date)}', 'b': '${t.duration}'}), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodySm)),
                  if (t.blocks.isNotEmpty)
                    Text(t.blocks.join(' · '),
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('${t.doneThrows}/${t.throws}', style: const TextStyle(fontWeight: FontWeight.w800)),
                if (t.athleteRpe != null)
                  Text('sharedWithMe.rpe'.trParams({'a': '${t.athleteRpe}'}), style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
              ]),
            ]),
          ),
      ],
      empty: 'sharedWithMe.noHaySesionesUltimos'.tr,
    );
  }

  Widget _achievements(SharedAthlete d) {
    final p = d.profile;
    Color medal(String m) => switch (m.toLowerCase()) {
          'oro' || 'gold' => AppColors.medalGold,
          'plata' || 'silver' => AppColors.medalSilver,
          'bronce' || 'bronze' => AppColors.medalBronze,
          _ => AppColors.iconMuted,
        };
    return _list(
      [
        if (p != null)
          _box(
            child: Wrap(spacing: AppSpace.s16, runSpacing: AppSpace.s8, children: [
              for (final (label, value) in [
                ('comp.clasificacion'.tr, p.category),
                ('Club', p.club),
                ('swm.mano'.tr, p.dominantHand),
                ('register.pais'.tr, p.country),
              ])
                if (value != null)
                  Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(label, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                    Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
                  ]),
            ]),
          ),
        for (final a in d.achievements ?? const <ShareAchievement>[])
          _box(
            child: Row(children: [
              Icon(Symbols.emoji_events_rounded, color: medal(a.medal)),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(a.tournament, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(
                    [a.level, shareDate(a.date), if (a.category != null) a.category!, if (a.location != null) a.location!].join(' · '),
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                  ),
                ]),
              ),
              Text(a.position != null ? '${a.position}.º' : a.medal, style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ),
      ],
      empty: 'sharedWithMe.sinLogrosRegistrados'.tr,
    );
  }
}
