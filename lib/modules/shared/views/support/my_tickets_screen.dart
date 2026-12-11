import 'package:flutter/material.dart';

import '../../../../core/services/support_ticket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_scaffold.dart';
import 'support_flow.dart';
import 'support_ticket_ui.dart';
import 'ticket_detail_screen.dart';
import '../../../../core/theme/app_dimens.dart';

/// Lista de los tickets de soporte del usuario, con filtro por estado y
/// paginación ("Cargar más").
class MyTicketsScreen extends StatefulWidget {
  /// Si es true, abre directamente el formulario de nuevo ticket.
  final bool openCreate;

  const MyTicketsScreen({super.key, this.openCreate = false});

  @override
  State<MyTicketsScreen> createState() => _MyTicketsScreenState();
}

class _MyTicketsScreenState extends State<MyTicketsScreen> {
  final _service = SupportTicketService.instance;

  static const _filters = <String?, String>{
    null: 'Todos',
    'Abierto': 'Abiertos',
    'EnProgreso': 'En progreso',
    'EsperandoUsuario': 'Esperan tu respuesta',
    'Resuelto': 'Resueltos',
    'Cerrado': 'Cerrados',
  };

  String? _status;

  /// Ticket abierto al lado de la lista (tablet/computador).
  String? _selectedId;
  SupportTicketDetail? _selectedInitial;
  final List<SupportTicketSummary> _items = [];
  int _page = 1;
  bool _hasMore = false;
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reload();
    if (widget.openCreate) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _create());
    }
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await _service.mine(page: 1, status: _status);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result.ok) {
        _items
          ..clear()
          ..addAll(result.data!.items);
        _page = 1;
        _hasMore = result.data!.hasMore;
        _total = result.data!.totalItems;
        // Lado a lado: se abre el primero para no dejar el panel vacío.
        if (_split && _selectedId == null && _items.isNotEmpty) _selectedId = _items.first.ticketId;
      } else {
        _error = result.error;
      }
    });
  }

  Future<void> _loadMore() async {
    setState(() => _loadingMore = true);
    final result = await _service.mine(page: _page + 1, status: _status);
    if (!mounted) return;
    setState(() {
      _loadingMore = false;
      if (result.ok) {
        _items.addAll(result.data!.items);
        _page = result.data!.page;
        _hasMore = result.data!.hasMore;
      }
    });
  }

  /// Lista y conversación lado a lado desde este ancho.
  static const double _splitBreakpoint = 900;
  bool get _split => MediaQuery.sizeOf(context).width >= _splitBreakpoint;

  Future<void> _create() async {
    // El formulario se abre encima de la lista (hoja o ventana), sin otra pantalla.
    final created = await SupportFlow.create(context);
    if (created == null || !mounted) return;
    _reload();
    await _open(created.ticketId, initial: created);
  }

  Future<void> _open(String ticketId, {SupportTicketDetail? initial}) async {
    if (_split) {
      setState(() {
        _selectedId = ticketId;
        _selectedInitial = initial;
      });
      return;
    }
    await SupportFlow.open(context, ticketId, initial: initial);
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final split = _split;
    return AppScaffold(
      maxContentWidth: split ? AppContentWidth.wide : AppContentWidth.compact,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        scrolledUnderElevation: 1,
        leading: IconButton(tooltip: 'Volver',
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          color: AppColors.textSecondary,
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          if (split)
            Padding(
              padding: const EdgeInsets.only(right: AppSpace.s12),
              child: FilledButton.icon(
                onPressed: _create,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Nuevo ticket'),
                style: FilledButton.styleFrom(backgroundColor: AppColors.primaryFill),
              ),
            ),
        ],
        title: Text(
          'Mis tickets de soporte',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: AppType.bodyLg,
          ),
        ),
      ),
      floatingActionButton: split
          ? null
          : FloatingActionButton.extended(
        onPressed: _create,
        backgroundColor: AppColors.primaryFill,
        foregroundColor: AppColors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nuevo ticket'),
      ),
      body: split
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: 400, child: _listPane()),
                VerticalDivider(width: 1, color: AppColors.border),
                Expanded(child: _detailPane()),
              ],
            )
          : _listPane(),
    );
  }

  /// Conversación del ticket elegido, al lado de la lista.
  Widget _detailPane() {
    final id = _selectedId;
    if (id == null) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpace.s32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.forum_outlined, size: 56, color: AppColors.iconMuted),
              SizedBox(height: AppSpace.s12),
              Text('Elige un ticket para ver la conversación',
                  textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
            ],
          ),
        ),
      );
    }
    return TicketDetailScreen(
      key: ValueKey(id),
      ticketId: id,
      initial: _selectedInitial,
      embedded: true,
      onChanged: _reload,
      onCreated: (t) {
        _reload();
        _open(t.ticketId, initial: t);
      },
    );
  }

  Widget _listPane() {
    return Column(
        children: [
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s6),
              children: _filters.entries.map((e) {
                final selected = e.key == _status;
                return Padding(
                  padding: const EdgeInsets.only(right: AppSpace.s8),
                  child: ChoiceChip(
                    label: Text(e.value),
                    selected: selected,
                    showCheckmark: false,
                    selectedColor: AppColors.primaryFill,
                    backgroundColor: AppColors.surface,
                    labelStyle: TextStyle(
                      color: selected ? AppColors.white : AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: AppType.label,
                    ),
                    side: BorderSide(
                        color: selected ? AppColors.primary : AppColors.border),
                    onSelected: (_) {
                      if (selected) return;
                      setState(() => _status = e.key);
                      _reload();
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(child: _content()),
        ],
      );
  }

  Widget _content() {
    if (_loading && _items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _items.isEmpty) {
      return _empty(
        icon: Icons.cloud_off_rounded,
        title: 'No se pudieron cargar tus tickets',
        text: _error!,
        action: OutlinedButton(onPressed: _reload, child: const Text('Reintentar')),
      );
    }
    if (_items.isEmpty) {
      return _empty(
        icon: Icons.support_agent_rounded,
        title: _status == null ? 'Aún no tienes tickets' : 'No hay tickets con este estado',
        text: '¿Algo no funciona como esperabas? Repórtalo con capturas de pantalla '
            'y sigue la respuesta del equipo de soporte aquí.',
        action: _status == null
            ? FilledButton.icon(
                onPressed: _create,
                icon: const Icon(Icons.bug_report_outlined),
                label: const Text('Reportar una falla'),
              )
            : null,
      );
    }

    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
            AppSpace.s16, AppSpace.s8, AppSpace.s16, 96 + MediaQuery.of(context).padding.bottom),
        itemCount: _items.length + 1,
        separatorBuilder: (_, __) => const SizedBox(height: AppSpace.s8),
        itemBuilder: (context, i) {
          if (i == _items.length) {
            if (_hasMore) {
              return Center(
                child: _loadingMore
                    ? const Padding(
                        padding: EdgeInsets.all(AppSpace.s8),
                        child: CircularProgressIndicator(),
                      )
                    : TextButton(
                        onPressed: _loadMore,
                        child: Text('Cargar más (${_items.length} de $_total)'),
                      ),
              );
            }
            return Padding(
              padding: const EdgeInsets.only(top: AppSpace.s4),
              child: Text(
                '$_total ticket${_total == 1 ? '' : 's'}',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
              ),
            );
          }
          return TicketSummaryCard(
            ticket: _items[i],
            selected: _split && _items[i].ticketId == _selectedId,
            onTap: () => _open(_items[i].ticketId),
          );
        },
      ),
    );
  }

  Widget _empty({
    required IconData icon,
    required String title,
    required String text,
    Widget? action,
  }) =>
      ListView(
        padding: const EdgeInsets.all(AppSpace.s32),
        children: [
          const SizedBox(height: AppSpace.s40),
          Icon(icon, size: 56, color: AppColors.iconMuted),
          const SizedBox(height: AppSpace.s12),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.bodyLg)),
          const SizedBox(height: AppSpace.s6),
          Text(text,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm, height: 1.4)),
          if (action != null) ...[
            const SizedBox(height: AppSpace.s16),
            Center(child: action),
          ],
        ],
      );
}

/// Tarjeta de un ticket en las listas (Mis tickets y Ayuda y soporte).
class TicketSummaryCard extends StatelessWidget {
  final SupportTicketSummary ticket;
  final VoidCallback onTap;
  final bool selected;

  const TicketSummaryCard({super.key, required this.ticket, required this.onTap, this.selected = false});

  @override
  Widget build(BuildContext context) {
    final waitingForMe = ticket.status == 'EsperandoUsuario';
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(AppSpace.s12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: selected ? AppColors.primary10 : null,
            border: Border.all(
              color: selected
                  ? AppColors.primary
                  : waitingForMe
                      ? AppColors.warning
                      : Colors.transparent,
              width: selected ? 1.6 : 1.2,
            ),
            boxShadow: const [
              BoxShadow(
                  color: Color.fromRGBO(0, 0, 0, 0.03),
                  blurRadius: 6,
                  offset: Offset(0, 2)),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary10,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  TicketLabels.categoryIcons[ticket.category] ?? Icons.help_outline_rounded,
                  color: AppColors.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ticket.subject,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: AppType.body,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: AppSpace.s4),
                    Text(
                      '${ticket.ticketNumber} · ${TicketLabels.category(ticket.category)} · '
                      '${relativeTicketDate(ticket.updatedAt ?? ticket.createdAt)}',
                      style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: AppSpace.s8),
                    TicketStatusChip(status: ticket.status, dense: true),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios_rounded,
                  size: 14, color: AppColors.iconMuted),
            ],
          ),
        ),
      ),
    );
  }
}
