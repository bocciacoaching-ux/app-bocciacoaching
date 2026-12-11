import 'package:flutter/material.dart';

import '../../../core/services/micro_plan_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/double_load.dart';
import '../widgets/macrocycle_style.dart';
import 'micro_planner_screen.dart';
import '../../../shared/widgets/app_modal.dart';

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

  static const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
  static const _days = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];

  static String _date(DateTime? d) =>
      d == null ? '' : '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';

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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Autorizar doble carga'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${r.requesterName} (${r.requesterTeamName}) podrá programar a ${r.athleteName} el ${_date(r.date)}.'),
          const SizedBox(height: 12),
          TextField(
            controller: note,
            maxLength: 500,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: 'Indicaciones (opcional)',
              hintText: 'Ej.: solo técnica suave, máximo 150 lanzamientos',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Volver')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('Autorizar'),
          ),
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
          padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Rechazar doble carga', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            const SizedBox(height: 4),
            Text('${r.requesterName} · ${r.requesterTeamName} · ${_date(r.date)}',
                style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
            const SizedBox(height: 14),
            TextField(
              controller: note,
              autofocus: true,
              maxLength: 500,
              maxLines: 3,
              minLines: 2,
              onChanged: (_) => setSheet(() {}),
              decoration: InputDecoration(
                labelText: 'Motivo (obligatorio, le llega a ${r.requesterName.split(' ').first})',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                  child: const Text('Volver'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: note.text.trim().isEmpty ? null : () => Navigator.pop(ctx, true),
                  style: FilledButton.styleFrom(backgroundColor: AppColors.error, minimumSize: const Size.fromHeight(46)),
                  child: const Text('Rechazar'),
                ),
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
    showMacroSnack(context, approve ? 'Doble carga autorizada' : 'Solicitud rechazada', success: true);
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
    showMacroSnack(context, 'Solicitud cancelada', success: true);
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
          backgroundColor: AppColors.white,
          elevation: 0,
          centerTitle: true,
          title: Column(children: [
            const Text('Doble carga', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
            if (team != null) Text(team, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
          ]),
          bottom: TabBar(
            labelColor: AppColors.primary,
            indicatorColor: AppColors.primary,
            unselectedLabelColor: AppColors.textSecondary,
            tabs: [
              Tab(
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Text('Recibidas'),
                  if (pending > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(color: AppColors.error, borderRadius: BorderRadius.circular(9)),
                      child: Text('$pending',
                          style: const TextStyle(color: AppColors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ]),
              ),
              const Tab(text: 'Enviadas'),
            ],
          ),
        ),
        body: _loading && _inbox == null
            ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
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
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off_rounded, color: AppColors.primary, size: 36),
            const SizedBox(height: 10),
            Text(_error ?? 'No se pudieron cargar las autorizaciones.', textAlign: TextAlign.center),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _load,
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Reintentar'),
            ),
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
          return Wrap(spacing: 12, children: [for (final r in list) SizedBox(width: w, child: _card(r, incoming: incoming))]);
        }

        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          children: [
            _infoNote(incoming
                ? 'La Selección tiene prioridad. Otros equipos de tus atletas te piden permiso para programarles sesión en tus días.'
                : 'Lo que pediste a la Selección para programar a tus atletas en sus días.'),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 40),
                child: Column(children: [
                  Icon(incoming ? Icons.inbox_outlined : Icons.outbox_outlined, size: 40, color: AppColors.neutral5),
                  const SizedBox(height: 8),
                  Text(incoming ? 'No tienes solicitudes.' : 'No has enviado solicitudes.',
                      style: const TextStyle(color: AppColors.textSecondary)),
                ]),
              ),
            if (open.isNotEmpty) grid(open),
            if (done.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.only(top: 16, bottom: 2),
                child: Text('Respondidas', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              ),
              grid(done),
            ],
          ],
        );
      }),
    );
  }

  Widget _infoNote(String text) => Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(12)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.shield_outlined, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5, color: AppColors.primary))),
        ]),
      );

  Widget _statusTag(String status) {
    final (String label, Color color) = switch (status) {
      DoubleLoadStatus.pending => ('Pendiente', AppColors.warning),
      DoubleLoadStatus.approved => ('Autorizada', AppColors.success),
      DoubleLoadStatus.rejected => ('Rechazada', AppColors.error),
      _ => ('Cancelada', AppColors.neutral5),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
      child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: color)),
    );
  }

  Widget _card(DoubleLoadRequest r, {required bool incoming}) {
    final busy = _busy.contains(r.requestId);
    final who = incoming ? r.requesterName : r.nationalTeamName;
    final sub = incoming ? r.requesterTeamName : 'Selección';
    return Card(
      margin: const EdgeInsets.only(top: 10),
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.neutral8),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: incoming ? null : () => _openWeek(r),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.accent6,
                child: Text(_initials(who),
                    style: const TextStyle(color: AppColors.white, fontWeight: FontWeight.w800, fontSize: 13)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text(who, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                    if (incoming)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(7)),
                        child: Text(r.levelLabel,
                            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppColors.primary)),
                      ),
                  ]),
                  Text(sub, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ]),
              ),
              _statusTag(r.status),
            ]),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                const Icon(Icons.event_rounded, size: 18, color: AppColors.error),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${r.athleteName} · ${_date(r.date)}',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    if ((r.nationalDetail ?? '').isNotEmpty)
                      Text('Ese día la Selección tiene: ${r.nationalDetail!.toLowerCase()}',
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  ]),
                ),
              ]),
            ),
            if ((r.reason ?? '').isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('“${r.reason}”', style: const TextStyle(fontSize: 12.5)),
            ],
            if ((r.decisionNote ?? '').isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                '${incoming ? 'Tu nota' : 'Nota de ${r.decidedByName ?? 'la Selección'}'}: “${r.decisionNote}”',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ],
            if (r.canDecide) ...[
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: busy ? null : () => _reject(r),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: BorderSide(color: AppColors.error.withValues(alpha: 0.45)),
                      minimumSize: const Size.fromHeight(44),
                    ),
                    child: const Text('Rechazar'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: busy ? null : () => _approve(r),
                    style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(44)),
                    child: busy
                        ? const SizedBox(
                            width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white))
                        : const Text('Autorizar'),
                  ),
                ),
              ]),
            ] else if (r.canCancel) ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: busy ? null : () => _cancel(r), child: const Text('Cancelar solicitud')),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}
