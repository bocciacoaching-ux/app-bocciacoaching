import 'package:get/get.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../../core/services/macro_collab_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/macro_collab.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/verified_badge.dart';
import '../widgets/macro_collab_widgets.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_menu.dart';

const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

String _when(DateTime d) {
  final now = DateTime.now();
  final hh = d.hour.toString().padLeft(2, '0');
  final mm = d.minute.toString().padLeft(2, '0');
  final sameDay = d.year == now.year && d.month == now.month && d.day == now.day;
  return sameDay ? '$hh:$mm' : '${d.day} ${_months[d.month - 1]} · $hh:$mm';
}

/// Macro compartido: chat en vivo entre los entrenadores del atleta y
/// solicitudes de cambio (quien edita acepta o rechaza; el cambio se aplica solo).
class MacroCollabScreen extends StatefulWidget {
  final String macroId;

  /// 0 = Chat, 1 = Solicitudes.
  final int initialTab;
  const MacroCollabScreen({super.key, required this.macroId, this.initialTab = 0});

  @override
  State<MacroCollabScreen> createState() => _MacroCollabScreenState();
}

class _MacroCollabScreenState extends State<MacroCollabScreen> with SingleTickerProviderStateMixin {
  final _svc = MacroCollabService.instance;
  late final TabController _tabs = TabController(length: 2, vsync: this, initialIndex: widget.initialTab.clamp(0, 1));
  final _input = TextEditingController();
  final _scroll = ScrollController();

  MacroCollab? _collab;
  List<ChangeRequest> _requests = [];
  final List<MacroComment> _comments = [];
  String? _error;
  bool _alive = true;
  bool _changed = false;
  bool _online = true;
  DateTime? _cursor;
  DateTime? _reqStamp;
  final Set<String> _busy = {};
  int _localSeq = 0;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _alive = false;
    _tabs.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    final (c, r, m) = await (_svc.get(widget.macroId), _svc.requests(widget.macroId), _svc.comments(widget.macroId)).wait;
    if (!mounted) return;
    if (!c.ok) {
      setState(() => _error = c.error);
      return;
    }
    setState(() {
      _error = null;
      _collab = c.data;
      _requests = r.data ?? [];
      if (m.ok) {
        _reqStamp = m.data!.requestsStamp;
        _merge(m.data!);
      }
    });
    _toBottom(jump: true);
    unawaited(_live());
  }

  /// Une los mensajes nuevos (sin duplicar) y mueve el cursor.
  void _merge(MacroCommentsPage page) {
    for (final c in page.items) {
      if (_comments.any((x) => x.id == c.id)) continue;
      // Reemplaza el mensaje local que estaba "enviando" con el confirmado.
      final local = _comments.indexWhere((x) => x.sending && c.mine && x.text == c.text);
      if (local >= 0) {
        _comments[local] = c;
      } else {
        _comments.add(c);
      }
    }
    _comments.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    DateTime? maxOf(DateTime? a, DateTime? b) => a == null ? b : (b == null || a.isAfter(b) ? a : b);
    final lastItem = page.items.isEmpty ? null : page.items.map((e) => e.createdAt.toUtc()).reduce(maxOf2);
    _cursor = maxOf(maxOf(_cursor, page.serverTime?.toUtc().subtract(const Duration(seconds: 1))), lastItem);
    _cursor = maxOf(_cursor, page.requestsStamp?.toUtc());
  }

  static DateTime maxOf2(DateTime a, DateTime b) => a.isAfter(b) ? a : b;

  /// Bucle en vivo: la API espera hasta 25 s y responde apenas llega un mensaje
  /// o cambia una solicitud.
  Future<void> _live() async {
    while (_alive && mounted) {
      final before = _comments.length;
      final r = await _svc.comments(widget.macroId, after: _cursor, wait: 25);
      if (!_alive || !mounted) return;
      if (!r.ok) {
        if (_online) setState(() => _online = false);
        await Future<void>.delayed(const Duration(seconds: 3));
        continue;
      }
      final stamp = r.data!.requestsStamp;
      final stampChanged = stamp != null && (_reqStamp == null || stamp.isAfter(_reqStamp!));
      final atBottom = !_scroll.hasClients || _scroll.position.extentAfter < 80;
      setState(() {
        _online = true;
        _merge(r.data!);
      });
      if (_comments.length != before && atBottom) _toBottom();
      if (stampChanged) {
        _reqStamp = stamp;
        unawaited(_reloadRequests());
      }
    }
  }

  Future<void> _reloadRequests() async {
    final (c, r) = await (_svc.get(widget.macroId), _svc.requests(widget.macroId)).wait;
    if (!mounted) return;
    setState(() {
      if (c.ok) _collab = c.data;
      if (r.ok) _requests = r.data!;
    });
  }

  void _toBottom({bool jump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      jump ? _scroll.jumpTo(end) : _scroll.animateTo(end, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
    });
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    final local = MacroComment.local(id: 'local-${_localSeq++}', text: text);
    setState(() {
      _comments.add(local);
      _input.clear();
    });
    _toBottom();
    final r = await _svc.post(widget.macroId, text);
    if (!mounted) return;
    setState(() {
      final i = _comments.indexWhere((x) => x.id == local.id);
      if (r.ok) {
        final exists = _comments.any((x) => x.id == r.data!.id);
        if (i >= 0) exists ? _comments.removeAt(i) : _comments[i] = r.data!;
      } else if (i >= 0) {
        _comments.removeAt(i);
        _input.text = text;
      }
    });
    if (!r.ok) _snack(r.error!, error: true);
  }

  void _snack(String msg, {bool error = false}) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg), backgroundColor: error ? AppColors.error : null));

  Future<void> _decide(ChangeRequest req, bool accept) async {
    String? note;
    if (!accept) {
      final ctrl = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('macroCollab.rechazarSolicitud'.tr),
          content: SizedBox(
            width: 400,
            child: TextField(
              controller: ctrl,
              autofocus: true,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'mcs.cuentale'.trParams({'a': req.requester.name.split(' ').first}),
                hintText: 'macroCollab.ejEsaSemanaYa'.tr,
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('comun.cancelar'.tr)),
            AppButton.danger(onPressed: () {
                if (ctrl.text.trim().length >= 3) Navigator.pop(ctx, true);
              }, child: Text('myOrganizations.rechazar'.tr)),
          ],
        ),
      );
      if (ok != true) return;
      note = ctrl.text.trim();
    }
    setState(() => _busy.add(req.id));
    final r = await _svc.decide(req.id, accept: accept, note: note);
    if (!mounted) return;
    setState(() => _busy.remove(req.id));
    if (!r.ok) return _snack(r.error!, error: true);
    if (accept) _changed = true;
    _snack(accept
        ? (req.autoApplies ? 'macroCollab.solicitudAceptadaCambioYa'.tr : 'macroCollab.solicitudAceptadaAplicaCambio'.tr)
        : 'mcs.rechazada'.tr);
    await _reloadRequests();
  }

  Future<void> _cancel(ChangeRequest req) async {
    setState(() => _busy.add(req.id));
    final r = await _svc.cancelRequest(req.id);
    if (!mounted) return;
    setState(() => _busy.remove(req.id));
    if (!r.ok) return _snack(r.error!, error: true);
    await _reloadRequests();
  }

  Future<void> _offerEdit() async {
    final c = _collab!;
    final others = c.coaches.where((x) => !x.isEditor).toList();
    if (others.isEmpty) return _snack('macroCollab.noTieneOtrosEntrenadores'.trParams({'a': '${c.athleteName}'}));
    final to = await showDialog<MacroCoach>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('macroCollab.pasarEdicion'.tr),
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(AppSpace.s24, 0, AppSpace.s24, AppSpace.s8),
            child: Text('macroCollab.cuandoAcepteSoloEsa'.tr,
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ),
          for (final o in others)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, o),
              child: MacroCoachTile(o),
            ),
        ],
      ),
    );
    if (to == null) return;
    final r = await _svc.offerEdit(widget.macroId, to.userId);
    if (!mounted) return;
    if (!r.ok) return _snack(r.error!, error: true);
    setState(() => _collab = r.data);
    _snack('macroCollab.leOfrecisteEdicionLe'.trParams({'a': '${to.name}'}));
  }

  Future<void> _respondEdit(bool accept) async {
    final r = await _svc.respondEdit(widget.macroId, accept);
    if (!mounted) return;
    if (!r.ok) return _snack(r.error!, error: true);
    _changed = true;
    setState(() => _collab = r.data);
    _snack(accept ? 'macroCollab.ahoraTuEditasEste'.tr : 'macroCollab.rechazasteEditarMacro'.tr);
  }

  Future<void> _toggleArchive() async {
    final c = _collab!;
    final archive = !c.archived;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(archive ? 'macroCollab.archivarMacro'.tr : 'macroCollab.activarMacro'.tr),
        content: Text(archive
            ? 'macroCollab.macroPasaHistorialPor'.trParams({'a': '${c.athleteName}'})
            : 'macroCollab.vuelveSerMacroActivo'.trParams({'a': '${c.athleteName}'})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('comun.cancelar'.tr)),
          AppButton.primary(onPressed: () => Navigator.pop(ctx, true), child: Text(archive ? 'macroCollab.archivar'.tr : 'macroCollab.activar'.tr)),
        ],
      ),
    );
    if (ok != true) return;
    final r = await _svc.setArchived(widget.macroId, archive);
    if (!mounted) return;
    if (!r.ok) return _snack(r.error!, error: true);
    _changed = true;
    setState(() => _collab = r.data);
  }

  @override
  Widget build(BuildContext context) {
    final c = _collab;
    final pending = _requests.where((r) => r.pending).length;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: AppScaffold(
        maxContentWidth: AppContentWidth.wide,
        backgroundColor: AppColors.background,
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: AppElevation.none,
          leading: BackButton(onPressed: () => Navigator.of(context).pop(_changed)),
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c?.name ?? 'macroCollab.macroCompartido'.tr, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodyLg)),
            if (c != null)
              Text('${c.athleteName} · ${c.coaches.length} ${c.coaches.length == 1 ? 'entrenador' : 'entrenadores'}',
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ]),
          actions: [
            if (!_online)
              Padding(
                padding: EdgeInsets.only(right: AppSpace.s8),
                child: Tooltip(message: 'macroCollab.reconectandoChat'.tr, child: Icon(Symbols.cloud_off_rounded, color: AppColors.warning)),
              ),
            if (c != null && c.canEdit)
              AppMenu<String>(
                onSelected: (v) => v == 'transfer' ? _offerEdit() : _toggleArchive(),
                items: [
                  if (!c.archived)
                    AppMenuItem('transfer', 'macroCollab.pasarEdicionOtroEntrenador'.tr, icon: Symbols.swap_horiz_rounded),
                  AppMenuItem('archive', c.archived ? 'macroCollab.activarMacro'.tr : 'macroCollab.archivarFinTemporada'.tr,
                      icon: c.archived ? Symbols.unarchive_rounded : Symbols.archive_rounded),
                ],
              ),
          ],
          bottom: c == null
              ? null
              : TabBar(
                  controller: _tabs,
                  labelColor: AppColors.primary,
                  indicatorColor: AppColors.primary,
                  tabs: [
                    Tab(text: 'macroCollab.chat'.tr),
                    Tab(text: pending > 0 ? 'macroCollab.solicitudes'.trParams({'a': '$pending'}) : 'macroCollab.solicitudes2'.tr),
                  ],
                ),
        ),
        body: _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.s24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: AppSpace.s12),
                    AppButton.secondary(onPressed: _loadAll, child: Text('ic.reintentar'.tr)),
                  ]),
                ),
              )
            : c == null
                ? const Center(child: CircularProgressIndicator())
                : LayoutBuilder(builder: (context, box) {
                    final wide = box.maxWidth >= 980;
                    final side = SizedBox(width: 300, child: _coachesPanel(c));
                    final tabs = TabBarView(controller: _tabs, children: [_chat(c), _requestsList(c)]);
                    return wide
                        ? Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            Expanded(child: tabs),
                            const VerticalDivider(width: 1),
                            side,
                          ])
                        : tabs;
                  }),
      ),
    );
  }

  Widget _banner(MacroCollab c) {
    if (c.transferOfferedToMe) {
      return Container(
        margin: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s12, 0),
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('mcs.teOfrece'.trParams({'a': c.editor?.name ?? 'mcs.quienEdita'.tr}),
              style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: AppSpace.s8),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            TextButton(onPressed: () => _respondEdit(false), child: Text('macroCollab.noGracias'.tr)),
            const SizedBox(width: AppSpace.s6),
            AppButton.primary(onPressed: () => _respondEdit(true), child: Text('macroCollab.aceptarEdicion'.tr)),
          ]),
        ]),
      );
    }
    if (c.pendingEditor != null && c.canEdit) {
      return Container(
        margin: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s12, 0),
        padding: const EdgeInsets.all(AppSpace.s8),
        decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Text('macroCollab.esperandoAcepteEditarMacro'.trParams({'a': '${c.pendingEditor!.name}'}),
            style: const TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700)),
      );
    }
    return const SizedBox.shrink();
  }

  // ── Chat ───────────────────────────────────────────────────────────

  Widget _chat(MacroCollab c) => Column(children: [
        _banner(c),
        Expanded(
          child: _comments.isEmpty
              ? Center(
                  child: Padding(
                    padding: EdgeInsets.all(AppSpace.s24),
                    child: Text('macroCollab.aunNoHayMensajes'.tr,
                        textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
                  ),
                )
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s12, AppSpace.s8),
                  itemCount: _comments.length,
                  itemBuilder: (_, i) {
                    final m = _comments[i];
                    final prev = i > 0 ? _comments[i - 1] : null;
                    final grouped = prev != null &&
                        prev.authorId == m.authorId &&
                        prev.mine == m.mine &&
                        m.createdAt.difference(prev.createdAt).inMinutes < 5;
                    return _bubble(m, showAuthor: !grouped, request: _requestOf(m.changeRequestId));
                  },
                ),
        ),
        _composer(c),
      ]);

  ChangeRequest? _requestOf(String? id) {
    if (id == null) return null;
    for (final r in _requests) {
      if (r.id == id) return r;
    }
    return null;
  }

  Widget _bubble(MacroComment m, {required bool showAuthor, ChangeRequest? request}) {
    final mine = m.mine;
    final bg = mine ? AppColors.primary : AppColors.white;
    final fg = mine ? Colors.white : AppColors.textPrimary;
    return Padding(
      padding: EdgeInsets.only(top: showAuthor ? AppSpace.s8 : AppSpace.s2),
      child: Row(
        mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                if (showAuthor && !mine)
                  Padding(
                    padding: const EdgeInsets.only(left: AppSpace.s4, bottom: AppSpace.s2),
                    child: Wrap(spacing: AppSpace.s6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      VerifiedName(m.authorName,
                          verified: m.authorVerified,
                          sealSize: 13,
                          style: const TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w800)),
                      TeamLevelChip(m.authorLevel),
                    ]),
                  ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
                  decoration: BoxDecoration(
                    color: bg,
                    border: mine ? null : Border.all(color: AppColors.border),
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(AppRadius.md),
                      topRight: const Radius.circular(AppRadius.md),
                      bottomLeft: Radius.circular(mine ? 14 : 4),
                      bottomRight: Radius.circular(mine ? 4 : 14),
                    ),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    if (request != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpace.s4),
                        child: Text('macroCollab.sobre'.trParams({'a': '${request.targetLabel}'}),
                            style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: fg.withValues(alpha: 0.75))),
                      ),
                    SelectableText(m.text, style: TextStyle(fontSize: AppType.body, color: fg, height: 1.35)),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.s2, left: AppSpace.s4, right: AppSpace.s4),
                  child: Text(m.sending ? 'createTicket.enviando'.tr : _when(m.createdAt),
                      style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _composer(MacroCollab c) => SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s8, AppSpace.s8),
          decoration: BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: TextField(
                controller: _input,
                minLines: 1,
                maxLines: 5,
                maxLength: 2000,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: 'mcs.escribe'.trParams({'a': c.athleteName.split(' ').first}),
                  isDense: true,
                  filled: true,
                  fillColor: AppColors.background,
                  contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.xl), borderSide: BorderSide.none),
                ),
              ),
            ),
            const SizedBox(width: AppSpace.s6),
            IconButton.filled(
              onPressed: _send,
              style: IconButton.styleFrom(backgroundColor: AppColors.primaryFill),
              icon: const Icon(Symbols.send_rounded, size: 20),
              tooltip: 'ticketDetail.enviar'.tr,
            ),
          ]),
        ),
      );

  // ── Solicitudes ────────────────────────────────────────────────────

  Widget _requestsList(MacroCollab c) {
    final pending = _requests.where((r) => r.pending).toList();
    final done = _requests.where((r) => !r.pending).toList();
    return RefreshIndicator(
      onRefresh: _reloadRequests,
      child: ListView(padding: const EdgeInsets.all(AppSpace.s12), children: [
        _banner(c),
        if (!c.canEdit && !c.archived)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.s8),
            child: Text(
              'mcs.paraProponer'.trParams({'a': c.editor?.name.split(' ').first ?? 'mcs.quienEdita'.tr}),
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
            ),
          ),
        if (_requests.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpace.s40),
            child: Text('macroCollab.noHaySolicitudesCambio'.tr, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
          ),
        if (pending.isNotEmpty) _sectionTitle('tablero.pendientes'.tr),
        for (final r in pending) _requestCard(c, r),
        if (done.isNotEmpty) _sectionTitle('ae.historial'.tr),
        for (final r in done) _requestCard(c, r),
      ]),
    );
  }

  Widget _sectionTitle(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.s4, AppSpace.s12, AppSpace.s4, AppSpace.s6),
        child: Text(t.toUpperCase(),
            style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, letterSpacing: .6, color: AppColors.textSecondary)),
      );

  Widget _requestCard(MacroCollab c, ChangeRequest r) {
    final busy = _busy.contains(r.id);
    final (statusText, statusBg, statusFg) = switch (r.status) {
      'accepted' => ('mcs.aceptada'.tr, AppColors.successBg, AppColors.success),
      'rejected' => ('mcs.rechazadaCorta'.tr, AppColors.errorBg, AppColors.error),
      'cancelled' => ('mcs.retirada'.tr, AppColors.background, AppColors.textSecondary),
      _ => ('mi.pendiente'.tr, AppColors.warningBg, AppColors.warning),
    };
    final me = context.read<SessionProvider>().session?.userId;
    final mineRequest = r.pending && me != null && r.requester.userId == me;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.s8),
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: r.pending ? AppColors.warning.withAlpha(80) : AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        MacroCoachTile(
          r.requester,
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
            decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(AppRadius.sm)),
            child: Text(statusText, style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: statusFg)),
          ),
        ),
        const SizedBox(height: AppSpace.s8),
        Text(r.targetLabel, style: const TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w800)),
        const SizedBox(height: AppSpace.s6),
        if (r.currentValue != null && r.currentValue!.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: AppSpace.s4),
            padding: const EdgeInsets.all(AppSpace.s8),
            decoration: BoxDecoration(color: AppColors.errorContainer, borderRadius: BorderRadius.circular(AppRadius.sm)),
            child: Text(r.currentValue!,
                style: TextStyle(fontSize: AppType.label, color: AppColors.error, decoration: TextDecoration.lineThrough)),
          ),
        Container(
          padding: const EdgeInsets.all(AppSpace.s8),
          decoration: BoxDecoration(color: AppColors.successContainer, borderRadius: BorderRadius.circular(AppRadius.sm)),
          child: Text(r.proposedValue,
              style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: AppColors.success)),
        ),
        const SizedBox(height: AppSpace.s8),
        Text('«${r.reason}»', style: const TextStyle(fontSize: AppType.bodySm, fontStyle: FontStyle.italic, height: 1.35)),
        const SizedBox(height: AppSpace.s4),
        Text(
          [
            if (r.createdAt != null) _when(r.createdAt!),
            if (r.pending && r.autoApplies) 'macroCollab.aplicaSolaAceptarla'.tr,
            if (r.decidedByName != null) '${(r.status == 'accepted' ? 'mcs.acepto' : r.status == 'rejected' ? 'mcs.rechazo' : 'mcs.cerro').tr}: ${r.decidedByName}',
          ].join(' · '),
          style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
        ),
        if (r.decisionNote != null && r.decisionNote!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s6),
            child: Text('macroCollab.nota'.trParams({'a': '${r.decisionNote}'}), style: const TextStyle(fontSize: AppType.label)),
          ),
        const SizedBox(height: AppSpace.s8),
        Wrap(alignment: WrapAlignment.end, spacing: AppSpace.s8, runSpacing: AppSpace.s6, children: [
          TextButton.icon(
            onPressed: () => _commentOn(r),
            icon: const Icon(Symbols.chat_bubble_outline_rounded, size: 16),
            label: Text(r.comments > 0 ? 'macroCollab.comentar'.trParams({'a': '${r.comments}'}) : 'macroCollab.comentar2'.tr),
          ),
          if (busy)
            const Padding(
              padding: EdgeInsets.all(AppSpace.s8),
              child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (c.canEdit && r.pending) ...[
            AppButton.secondary(onPressed: () => _decide(r, false), color: AppColors.error, child: Text('myOrganizations.rechazar'.tr)),
            AppButton.primary(onPressed: () => _decide(r, true), color: AppColors.successFill, child: Text('myOrganizations.aceptar'.tr)),
          ] else if (mineRequest)
            TextButton(onPressed: () => _cancel(r), child: Text('mi.retirar'.tr)),
        ]),
      ]),
    );
  }

  Future<void> _commentOn(ChangeRequest r) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('macroCollab.comentar3'.trParams({'a': '${r.targetLabel}'})),
        content: SizedBox(
          width: 400,
          child: TextField(
            controller: ctrl,
            autofocus: true,
            maxLines: 4,
            maxLength: 2000,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(hintText: 'macroCollab.tuComentarioApareceChat'.tr),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('comun.cancelar'.tr)),
          AppButton.primary(onPressed: () {
              if (ctrl.text.trim().isNotEmpty) Navigator.pop(ctx, true);
            }, child: Text('ticketDetail.enviar'.tr)),
        ],
      ),
    );
    if (ok != true) return;
    final res = await _svc.post(widget.macroId, ctrl.text.trim(), changeRequestId: r.id);
    if (!mounted) return;
    if (!res.ok) return _snack(res.error!, error: true);
    setState(() {
      if (!_comments.any((x) => x.id == res.data!.id)) _comments.add(res.data!);
    });
    _tabs.animateTo(0);
    _toBottom();
  }

  // ── Entrenadores ───────────────────────────────────────────────────

  Widget _coachesPanel(MacroCollab c) => ListView(padding: const EdgeInsets.all(AppSpace.s16), children: [
        _sectionTitle('mcs.entrenadoresDe'.trParams({'a': c.athleteName.split(' ').first})),
        for (final coach in c.coaches)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.s12),
            child: MacroCoachTile(
              coach,
              trailing: coach.isEditor
                  ? Tooltip(message: 'macroCollab.editaMacro'.tr, child: Icon(Symbols.edit_rounded, size: 16, color: AppColors.primary))
                  : null,
            ),
          ),
        const SizedBox(height: AppSpace.s8),
        Text(
          'macroCollab.todosVenMismoMacro'.tr,
          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, height: 1.4),
        ),
      ]);
}
