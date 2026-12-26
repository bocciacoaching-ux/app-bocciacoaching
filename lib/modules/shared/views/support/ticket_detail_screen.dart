import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/services/support_ticket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_scaffold.dart';
import 'support_ticket_ui.dart';
import 'support_flow.dart';

import '../../../../shared/widgets/app_notice.dart';
import '../../../../core/theme/app_dimens.dart';
import '../../../../shared/widgets/app_button.dart';
/// Seguimiento de un ticket: descripción, conversación con soporte,
/// imágenes adjuntas y respuesta con imágenes.
class TicketDetailScreen extends StatefulWidget {
  final String ticketId;

  /// Detalle ya cargado (p. ej. recién creado) para mostrarlo sin esperar.
  final SupportTicketDetail? initial;

  /// Se muestra al lado de la lista (tablet/computador): sin botón de volver.
  final bool embedded;

  /// Al crear un ticket nuevo desde uno cerrado. Si es null, se reemplaza
  /// esta pantalla por la del ticket nuevo.
  final ValueChanged<SupportTicketDetail>? onCreated;

  /// Cambió el estado del ticket (respuesta o cierre): para refrescar la lista.
  final VoidCallback? onChanged;

  const TicketDetailScreen({
    super.key,
    required this.ticketId,
    this.initial,
    this.embedded = false,
    this.onCreated,
    this.onChanged,
  });

  @override
  State<TicketDetailScreen> createState() => _TicketDetailScreenState();
}

class _TicketDetailScreenState extends State<TicketDetailScreen> {
  final _service = SupportTicketService.instance;
  final _replyCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<PendingTicketImage> _images = [];

  SupportTicketDetail? _ticket;
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _ticket = widget.initial;
    _load();
  }

  @override
  void dispose() {
    _replyCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await _service.detail(widget.ticketId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result.ok) {
        _ticket = result.data;
      } else {
        _error = result.error;
      }
    });
  }

  Future<void> _addImages() async {
    final picked = await TicketImagePicker.pick(
      context,
      remaining: SupportTicketService.maxImagesPerSend - _images.length,
    );
    if (picked.isEmpty || !mounted) return;
    setState(() => _images.addAll(picked));
  }

  Future<void> _send() async {
    var text = _replyCtrl.text.trim();
    if (text.isEmpty && _images.isEmpty) return;
    if (text.length < 2) {
      text = _images.isNotEmpty ? 'ticketDetail.adjuntoImagenes'.tr : text;
      if (text.length < 2) {
        _snack('ticketDetail.escribeMensajePocoMas'.tr, error: true);
        return;
      }
    }

    setState(() => _sending = true);
    final result = await _service.reply(widget.ticketId,
        message: text, images: List.of(_images));
    if (!mounted) return;
    setState(() => _sending = false);

    if (!result.ok) {
      _snack(result.error ?? 'ticketDetail.noPudoEnviarMensaje'.tr, error: true);
      return;
    }
    setState(() {
      _ticket = result.data;
      _images.clear();
      _replyCtrl.clear();
    });
    widget.onChanged?.call();
    _scrollToEnd();
  }

  Future<void> _close() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('ticketDetail.cerrarTicket'.tr),
        content: Text(
            'ticketDetail.cierraTicketSiTu'.tr),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('comun.cancelar'.tr),
          ),
          AppButton.primary(onPressed: () => Navigator.of(ctx).pop(true), child: Text('ticketDetail.cerrarTicket'.tr)),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _sending = true);
    final result = await _service.close(widget.ticketId);
    if (!mounted) return;
    setState(() => _sending = false);
    if (!result.ok) {
      _snack(result.error ?? 'ticketDetail.noPudoCerrarTicket'.tr, error: true);
      return;
    }
    setState(() => _ticket = result.data);
    widget.onChanged?.call();
    _snack('ticketDetail.ticketCerradoGraciasPor'.tr);
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _snack(String text, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      AppNotice.snackBar(text, type: NoticeType.fromColor(error ? AppColors.error : AppColors.success)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ticket = _ticket;
    return AppScaffold(
        maxContentWidth: AppContentWidth.compact,
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: AppElevation.none,
          scrolledUnderElevation: 1,
          automaticallyImplyLeading: false,
          leading: widget.embedded
              ? null
              : IconButton(tooltip: 'bn.volver'.tr,
                  icon: const Icon(Symbols.arrow_back_ios_new_rounded, size: 18),
                  color: AppColors.textSecondary,
                  onPressed: () => Navigator.of(context).pop(),
                ),
          title: Text(
            ticket?.ticketNumber ?? 'ticketDetail.ticket'.tr,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.bold,
              fontSize: AppType.bodyLg,
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'ticketDetail.actualizar'.tr,
              icon: Icon(Symbols.refresh_rounded, color: AppColors.textSecondary),
              onPressed: _loading ? null : _load,
            ),
            if (ticket != null && !ticket.isClosed)
              PopupMenuButton<String>(
                icon: Icon(Symbols.more_vert_rounded, color: AppColors.textSecondary),
                onSelected: (v) {
                  if (v == 'close') _close();
                },
                itemBuilder: (_) => [
                  PopupMenuItem<String>(
                    value: 'close',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Symbols.check_circle_rounded),
                      title: Text('ticketDetail.cerrarTicket'.tr),
                    ),
                  ),
                ],
              ),
          ],
        ),
        body: _body(ticket),
    );
  }

  Widget _body(SupportTicketDetail? ticket) {
    if (ticket == null) {
      if (_loading) return const Center(child: CircularProgressIndicator());
      return _ErrorState(message: _error ?? 'ticketDetail.noEncontroTicket'.tr, onRetry: _load);
    }

    final visibleMessages = ticket.messages;
    return Column(
      children: [
        if (_loading) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              controller: _scrollCtrl,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s16),
              children: [
                _header(ticket),
                const SizedBox(height: AppSpace.s16),
                if (ticket.status == 'EsperandoUsuario') ...[
                  _banner(
                    icon: Symbols.reply_rounded,
                    color: AppColors.warning,
                    bg: AppColors.warningBg,
                    text: 'ticketDetail.equipoSoporteEsperaTu'.tr,
                  ),
                  const SizedBox(height: AppSpace.s16),
                ],
                if (ticket.status == 'Resuelto') ...[
                  _banner(
                    icon: Symbols.task_alt_rounded,
                    color: AppColors.success,
                    bg: AppColors.successBg,
                    text: 'ticketDetail.marcamosEsteTicketComo'.tr,
                    action: TextButton(
                      onPressed: _sending ? null : _close,
                      child: Text('comun.cerrar'.tr),
                    ),
                  ),
                  const SizedBox(height: AppSpace.s16),
                ],
                Text('ticketDetail.seguimiento'.tr,
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body)),
                const SizedBox(height: AppSpace.s8),
                if (visibleMessages.isEmpty)
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpace.s12),
                    child: Text(
                      'ticketDetail.aunNoHayRespuestas'.tr,
                      style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm),
                    ),
                  ),
                ...visibleMessages.map((m) => _MessageBubble(ticket: ticket, message: m)),
              ],
            ),
          ),
        ),
        ticket.isClosed ? _closedFooter() : _composer(),
      ],
    );
  }

  Widget _header(SupportTicketDetail t) {
    return Container(
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        boxShadow: AppShadow.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  t.subject,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: AppType.bodyLg,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.s8),
              TicketStatusChip(status: t.status),
            ],
          ),
          const SizedBox(height: AppSpace.s8),
          Wrap(
            spacing: AppSpace.s12,
            runSpacing: AppSpace.s6,
            children: [
              _meta(TicketLabels.categoryIcons[t.category] ?? Symbols.label_outline_rounded,
                  TicketLabels.category(t.category)),
              _meta(Symbols.flag_rounded, 'Prioridad ${TicketLabels.priority(t.priority)}',
                  color: TicketLabels.priorityColor(t.priority)),
              _meta(Symbols.schedule_rounded, formatTicketDate(t.createdAt)),
            ],
          ),
          const Divider(height: 24),
          SelectableText(
            t.description,
            style: TextStyle(fontSize: AppType.body, height: 1.45, color: AppColors.textPrimary),
          ),
          if (t.initialAttachments.isNotEmpty) ...[
            const SizedBox(height: AppSpace.s12),
            TicketAttachmentsWrap(ticketId: t.ticketId, attachments: t.initialAttachments),
          ],
        ],
      ),
    );
  }

  Widget _meta(IconData icon, String text, {Color? color}) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color ?? AppColors.textSecondary),
          const SizedBox(width: AppSpace.s4),
          Text(text,
              style: TextStyle(fontSize: AppType.label, color: color ?? AppColors.textSecondary)),
        ],
      );

  Widget _banner({
    required IconData icon,
    required Color color,
    required Color bg,
    required String text,
    Widget? action,
  }) =>
      Container(
        padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s8, AppSpace.s8),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Row(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: Text(text,
                  style: TextStyle(fontSize: AppType.bodySm, color: color, height: 1.35)),
            ),
            if (action != null) action,
          ],
        ),
      );

  Widget _composer() {
    final bottom = MediaQuery.of(context).padding.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s12, AppSpace.s8 + bottom),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: AppShadow.sm,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PendingImagesStrip(
            images: _images,
            size: 60,
            onRemove: (i) => setState(() => _images.removeAt(i)),
          ),
          if (_images.isNotEmpty) const SizedBox(height: AppSpace.s6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IconButton(
                tooltip: 'ticketDetail.adjuntarImagenes'.tr,
                onPressed: _sending ||
                        _images.length >= SupportTicketService.maxImagesPerSend
                    ? null
                    : _addImages,
                icon: const Icon(Symbols.add_photo_alternate_rounded),
                color: AppColors.primary,
              ),
              Expanded(
                child: TextField(
                  controller: _replyCtrl,
                  enabled: !_sending,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: 4000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: 'ticketDetail.escribeMensaje'.tr,
                    counterText: '',
                    isDense: true,
                    filled: true,
                    fillColor: AppColors.background,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadius.xl),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.s6),
              _sending
                  ? const Padding(
                      padding: EdgeInsets.all(AppSpace.s12),
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : IconButton.filled(
                      tooltip: 'ticketDetail.enviar'.tr,
                      onPressed: _send,
                      style: IconButton.styleFrom(backgroundColor: AppColors.primaryFill),
                      icon: const Icon(Symbols.send_rounded, color: AppColors.white, size: 20),
                    ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _closedFooter() {
    final bottom = MediaQuery.of(context).padding.bottom;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s12 + bottom),
      color: AppColors.surface,
      child: Row(
        children: [
          Icon(Symbols.lock_outline_rounded, color: AppColors.textSecondary, size: 18),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text('ticketDetail.esteTicketEstaCerrado'.tr,
                style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm)),
          ),
          TextButton.icon(
            onPressed: () async {
              final navigator = Navigator.of(context);
              final created = await SupportFlow.create(context);
              if (created == null || !mounted) return;
              if (widget.onCreated != null) {
                widget.onCreated!(created);
              } else {
                navigator.pushReplacement(MaterialPageRoute(
                  builder: (_) => TicketDetailScreen(
                      ticketId: created.ticketId, initial: created),
                ));
              }
            },
            icon: const Icon(Symbols.add_rounded, size: 18),
            label: Text('ticketDetail.nuevoTicket'.tr),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final SupportTicketDetail ticket;
  final SupportTicketMessage message;

  const _MessageBubble({required this.ticket, required this.message});

  @override
  Widget build(BuildContext context) {
    if (message.isSystem) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s6),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s6),
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(AppRadius.xl),
            ),
            child: Text(
              '${message.body} · ${relativeTicketDate(message.createdAt)}',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
            ),
          ),
        ),
      );
    }

    final mine = message.isFromRequester;
    final attachments = message.attachmentIds
        .map(ticket.attachmentById)
        .whereType<SupportTicketAttachment>()
        .toList();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s6),
      child: Row(
        mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!mine) ...[
            CircleAvatar(
              radius: 14,
              backgroundColor: AppColors.primary10,
              child: Icon(Symbols.support_agent_rounded, size: 16, color: AppColors.primary),
            ),
            const SizedBox(width: AppSpace.s8),
          ],
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s12, AppSpace.s8),
                decoration: BoxDecoration(
                  color: mine ? AppColors.primaryFill : AppColors.surface,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(AppRadius.md),
                    topRight: const Radius.circular(AppRadius.md),
                    bottomLeft: Radius.circular(mine ? 14 : 4),
                    bottomRight: Radius.circular(mine ? 4 : 14),
                  ),
                  boxShadow: AppShadow.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!mine)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpace.s4),
                        child: Text(
                          message.authorName ?? 'ticketDetail.equipoSoporte'.tr,
                          style: TextStyle(
                            fontSize: AppType.label,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    SelectableText(
                      message.body,
                      style: TextStyle(
                        fontSize: AppType.body,
                        height: 1.4,
                        color: mine ? AppColors.white : AppColors.textPrimary,
                      ),
                    ),
                    if (attachments.isNotEmpty) ...[
                      const SizedBox(height: AppSpace.s8),
                      TicketAttachmentsWrap(
                        ticketId: ticket.ticketId,
                        attachments: attachments,
                        size: 76,
                      ),
                    ],
                    const SizedBox(height: AppSpace.s4),
                    Align(
                      alignment: Alignment.bottomRight,
                      child: Text(
                        formatTicketDate(message.createdAt),
                        style: TextStyle(
                          fontSize: AppType.caption,
                          color: mine
                              ? AppColors.white.withAlpha(190)
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Symbols.cloud_off_rounded, size: 48, color: AppColors.iconMuted),
              const SizedBox(height: AppSpace.s12),
              Text(message,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: AppSpace.s12),
              AppButton.secondary(onPressed: onRetry, child: Text('ic.reintentar'.tr)),
            ],
          ),
        ),
      );
}
