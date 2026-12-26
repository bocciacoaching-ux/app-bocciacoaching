import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/services/micro_plan_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/double_load.dart';
import '../widgets/macrocycle_style.dart';
import 'micro_planner_screen.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../core/i18n/i18n_dates.dart';

/// "Doble carga": la Selección (equipo de nivel federación) autoriza o rechaza
/// que otros equipos del atleta (regional, liga, club) le programen sesión en
/// sus días. También muestra las solicitudes que yo envié.
class DoubleLoadScreen extends StatefulWidget {
  /// Pestaña inicial: 0 recibidas, 1 enviadas.
  final int initialTab;

  const DoubleLoadScreen({super.key, this.initialTab = 0});

  @override
  State<DoubleLoadScreen> createState() => _DoubleLoadScreenState();
}

class _DoubleLoadScreenState extends State<DoubleLoadScreen> {
  final _service = MicroPlanService.instance;
  DoubleLoadInbox? _inbox;
  String? _error;
  bool _loading = true;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final r = await _service.doubleLoadInbox();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _inbox = r.data;
      _error = r.error;
    });
  }


  static String _date(DateTime? d) =>
      d == null ? '' : '${diaEnFrase(d.weekday)} ${fechaCorta(d, year: false)}';

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2);
    return parts.map((p) => p[0].toUpperCase()).join();
  }

  // ── Acciones ──────────────────────────────────────────────────────

  Future<void> _approve(DoubleLoadRequest r) async {
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        title: Text('doubleLoad.autorizarDobleCarga'.tr),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('doubleLoad.podraProgramar'.trParams({'a': '${r.requesterName}', 'b': '${r.requesterTeamName}', 'c': '${r.athleteName}', 'd': '${_date(r.date)}'})),
          const SizedBox(height: AppSpace.s12),
          TextField(
            controller: note,
            maxLength: 500,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: 'doubleLoad.indicacionesOpcional'.tr,
              hintText: 'doubleLoad.ejSoloTecnicaSuave'.tr,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
            ),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('bn.volver'.tr)),
          AppButton.primary(onPressed: () => Navigator.pop(ctx, true), child: Text('doubleLoad.autorizar'.tr)),
        ],
      ),
    );
    final text = note.text.trim();
    note.dispose();
    if (ok != true) return;
    await _decide(r, approve: true, note: text.isEmpty ? null : text);
  }

  Future<void> _reject(DoubleLoadRequest r) async {
    final note = TextEditingController();
    final ok = await showAppModal<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(AppSpace.s20, 0, AppSpace.s20, AppSpace.s20 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('doubleLoad.rechazarDobleCarga'.tr, style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.bodyLg)),
            const SizedBox(height: AppSpace.s4),
            Text('${r.requesterName} · ${r.requesterTeamName} · ${_date(r.date)}',
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            const SizedBox(height: AppSpace.s12),
            TextField(
              controller: note,
              autofocus: true,
              maxLength: 500,
              maxLines: 3,
              minLines: 2,
              onChanged: (_) => setSheet(() {}),
              decoration: InputDecoration(
                labelText: 'dls.motivo'.trParams({'a': r.requesterName.split(' ').first}),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
              ),
            ),
            Row(children: [
              Expanded(
                child: AppButton.secondary(onPressed: () => Navigator.pop(ctx, false), child: Text('bn.volver'.tr)),
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: AppButton.danger(onPressed: note.text.trim().isEmpty ? null : () => Navigator.pop(ctx, true), child: Text('myOrganizations.rechazar'.tr)),
              ),
            ]),
          ]),
        ),
      ),
    );
    final text = note.text.trim();
    note.dispose();
    if (ok != true || text.isEmpty) return;
    await _decide(r, approve: false, note: text);
  }

  Future<void> _decide(DoubleLoadRequest r, {required bool approve, String? note}) async {
    setState(() => _busy.add(r.requestId));
    final res = await _service.decideDoubleLoad(r.requestId, approve: approve, note: note);
    if (!mounted) return;
    setState(() => _busy.remove(r.requestId));
    if (!res.ok) {
      showMacroSnack(context, res.error!, error: true);
      return;
    }
    showMacroSnack(context, (approve ? 'dls.autorizada' : 'mcs.rechazada').tr, success: true);
    await _load();
  }

  Future<void> _cancel(DoubleLoadRequest r) async {
    setState(() => _busy.add(r.requestId));
    final res = await _service.cancelDoubleLoad(r.requestId);
    if (!mounted) return;
    setState(() => _busy.remove(r.requestId));
    if (!res.ok) {
      showMacroSnack(context, res.error!, error: true);
      return;
    }
    showMacroSnack(context, 'mp.solicitudCancelada'.tr, success: true);
    await _load();
  }

  void _openWeek(DoubleLoadRequest r) {
    if (r.microcycleId.isEmpty) return;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => MicroPlannerScreen(microcycleId: r.microcycleId)));
  }

  // ── UI ────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final pending = _inbox?.pendingIncoming ?? 0;
    final team = _inbox == null || _inbox!.incoming.isEmpty ? null : _inbox!.incoming.first.nationalTeamName;
    return DefaultTabController(
      length: 2,
      initialIndex: widget.initialTab.clamp(0, 1),
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: AppElevation.none,
          centerTitle: true,
          title: Column(children: [
            Text('menu.dobleCarga'.tr, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodyLg)),
            if (team != null) Text(team, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
          ]),
          bottom: TabBar(
            labelColor: AppColors.primary,
            indicatorColor: AppColors.primary,
            unselectedLabelColor: AppColors.textSecondary,
            tabs: [
              Tab(
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('doubleLoad.recibidas'.tr),
                  if (pending > 0) ...[
                    const SizedBox(width: AppSpace.s6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: 1),
                      decoration: BoxDecoration(color: AppColors.errorFill, borderRadius: BorderRadius.circular(AppRadius.sm)),
                      child: Text('$pending',
                          style: const TextStyle(color: AppColors.white, fontSize: AppType.caption, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ]),
              ),
              Tab(text: 'doubleLoad.enviadas'.tr),
            ],
          ),
        ),
        body: _loading && _inbox == null
            ? Center(child: CircularProgressIndicator(color: AppColors.primary))
            : _inbox == null
                ? _errorView()
                : TabBarView(children: [
                    _list(_inbox!.incoming, incoming: true),
                    _list(_inbox!.outgoing, incoming: false),
                  ]),
      ),
    );
  }

  Widget _errorView() => Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Symbols.cloud_off_rounded, color: AppColors.primary, size: 36),
            const SizedBox(height: AppSpace.s8),
            Text(_error ?? 'microPlan.noPudieronCargarAutorizaciones'.tr, textAlign: TextAlign.center),
            const SizedBox(height: AppSpace.s12),
            AppButton.primary(onPressed: _load, icon: const Icon(Symbols.refresh_rounded, size: 18), child: Text('ic.reintentar'.tr)),
          ]),
        ),
      );

  Widget _list(List<DoubleLoadRequest> items, {required bool incoming}) {
    final open = items.where((r) => r.pending).toList();
    final done = items.where((r) => !r.pending).toList();
    return RefreshIndicator(
      onRefresh: _load,
      child: LayoutBuilder(builder: (context, box) {
        final cols = box.maxWidth >= 1100 ? 3 : box.maxWidth >= 680 ? 2 : 1;
        Widget grid(List<DoubleLoadRequest> list) {
          if (cols == 1) return Column(children: [for (final r in list) _card(r, incoming: incoming)]);
          final w = (box.maxWidth - 32 - (cols - 1) * 12) / cols;
          return Wrap(spacing: AppSpace.s12, children: [for (final r in list) SizedBox(width: w, child: _card(r, incoming: incoming))]);
        }

        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s24),
          children: [
            _infoNote(incoming
                ? 'doubleLoad.seleccionTienePrioridadOtros'.tr
                : 'doubleLoad.loPedisteSeleccionPara'.tr),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.s40),
                child: Column(children: [
                  Icon(incoming ? Symbols.inbox_rounded : Symbols.outbox_rounded, size: 40, color: AppColors.iconMuted),
                  const SizedBox(height: AppSpace.s8),
                  Text(incoming ? 'doubleLoad.noTienesSolicitudes'.tr : 'doubleLoad.noHasEnviadoSolicitudes'.tr,
                      style: TextStyle(color: AppColors.textSecondary)),
                ]),
              ),
            if (open.isNotEmpty) grid(open),
            if (done.isNotEmpty) ...[
              Padding(
                padding: EdgeInsets.only(top: AppSpace.s16, bottom: AppSpace.s2),
                child: Text('doubleLoad.respondidas'.tr, style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
              ),
              grid(done),
            ],
          ],
        );
      }),
    );
  }

  Widget _infoNote(String text) => Container(
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Symbols.shield_rounded, size: 18, color: AppColors.primary),
          const SizedBox(width: AppSpace.s8),
          Expanded(child: Text(text, style: TextStyle(fontSize: AppType.label, color: AppColors.primary))),
        ]),
      );

  Widget _statusTag(String status) {
    final (String label, Color color) = switch (status) {
      DoubleLoadStatus.pending => ('mi.pendiente'.tr, AppColors.warning),
      DoubleLoadStatus.approved => ('dls.autorizadaCorta'.tr, AppColors.success),
      DoubleLoadStatus.rejected => ('mcs.rechazadaCorta'.tr, AppColors.error),
      _ => ('ic.estCancelada'.tr, AppColors.iconMuted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Text(label, style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: color)),
    );
  }

  Widget _card(DoubleLoadRequest r, {required bool incoming}) {
    final busy = _busy.contains(r.requestId);
    final who = incoming ? r.requesterName : r.nationalTeamName;
    final sub = incoming ? r.requesterTeamName : 'doubleLoad.seleccion'.tr;
    return Card(
      margin: const EdgeInsets.only(top: AppSpace.s8),
      elevation: AppElevation.none,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onTap: incoming ? null : () => _openWeek(r),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.chart3,
                child: Text(_initials(who),
                    style: const TextStyle(color: AppColors.white, fontWeight: FontWeight.w800, fontSize: AppType.bodySm)),
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Wrap(spacing: AppSpace.s6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text(who, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.bodySm)),
                    if (incoming)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: 1),
                        decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(AppRadius.sm)),
                        child: Text(r.levelLabel,
                            style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: AppColors.primary)),
                      ),
                  ]),
                  Text(sub, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                ]),
              ),
              _statusTag(r.status),
            ]),
            const SizedBox(height: AppSpace.s8),
            Container(
              padding: const EdgeInsets.all(AppSpace.s8),
              decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.md)),
              child: Row(children: [
                Icon(Symbols.event_rounded, size: 18, color: AppColors.error),
                const SizedBox(width: AppSpace.s8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${r.athleteName} · ${_date(r.date)}',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodySm)),
                    if ((r.nationalDetail ?? '').isNotEmpty)
                      Text('doubleLoad.eseDiaSeleccionTiene'.trParams({'a': '${r.nationalDetail!.toLowerCase()}'}),
                          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                  ]),
                ),
              ]),
            ),
            if ((r.reason ?? '').isNotEmpty) ...[
              const SizedBox(height: AppSpace.s8),
              Text('“${r.reason}”', style: const TextStyle(fontSize: AppType.label)),
            ],
            if ((r.decisionNote ?? '').isNotEmpty) ...[
              const SizedBox(height: AppSpace.s6),
              Text(
                '${incoming ? 'dls.tuNota'.tr : 'dls.notaDe'.trParams({'a': r.decidedByName ?? 'dls.laSeleccion'.tr})}: “${r.decisionNote}”',
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
              ),
            ],
            if (r.canDecide) ...[
              const SizedBox(height: AppSpace.s8),
              Row(children: [
                Expanded(
                  child: AppButton.secondary(onPressed: busy ? null : () => _reject(r), color: AppColors.error, child: Text('myOrganizations.rechazar'.tr)),
                ),
                const SizedBox(width: AppSpace.s8),
                Expanded(
                  child: AppButton.primary(onPressed: busy ? null : () => _approve(r), child: busy
                        ? const SizedBox(
                            width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white))
                        : Text('doubleLoad.autorizar'.tr)),
                ),
              ]),
            ] else if (r.canCancel) ...[
              const SizedBox(height: AppSpace.s6),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: busy ? null : () => _cancel(r), child: Text('profileVerification.cancelarSolicitud2'.tr)),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}
