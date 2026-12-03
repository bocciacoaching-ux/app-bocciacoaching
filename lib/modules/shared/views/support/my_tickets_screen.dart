import 'package:flutter/material.dart';

import '../../../../core/services/support_ticket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_scaffold.dart';
import 'create_ticket_screen.dart';
import 'support_ticket_ui.dart';
import 'ticket_detail_screen.dart';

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

  Future<void> _create() async {
    final created = await Navigator.of(context).push<SupportTicketDetail>(
      MaterialPageRoute(builder: (_) => const CreateTicketScreen()),
    );
    if (created == null || !mounted) return;
    _reload();
    await _open(created.ticketId, initial: created);
  }

  Future<void> _open(String ticketId, {SupportTicketDetail? initial}) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TicketDetailScreen(ticketId: ticketId, initial: initial),
      ),
    );
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      maxContentWidth: AppContentWidth.compact,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        scrolledUnderElevation: 1,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          color: AppColors.textSecondary,
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Mis tickets de soporte',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nuevo ticket'),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              children: _filters.entries.map((e) {
                final selected = e.key == _status;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(e.value),
                    selected: selected,
                    showCheckmark: false,
                    selectedColor: AppColors.primary,
                    backgroundColor: AppColors.surface,
                    labelStyle: TextStyle(
                      color: selected ? AppColors.white : AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                    side: BorderSide(
                        color: selected ? AppColors.primary : AppColors.neutral7),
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
      ),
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
            16, 8, 16, 96 + MediaQuery.of(context).padding.bottom),
        itemCount: _items.length + 1,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          if (i == _items.length) {
            if (_hasMore) {
              return Center(
                child: _loadingMore
                    ? const Padding(
                        padding: EdgeInsets.all(8),
                        child: CircularProgressIndicator(),
                      )
                    : TextButton(
                        onPressed: _loadMore,
                        child: Text('Cargar más (${_items.length} de $_total)'),
                      ),
              );
            }
            return Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '$_total ticket${_total == 1 ? '' : 's'}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            );
          }
          return _TicketCard(
            ticket: _items[i],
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
        padding: const EdgeInsets.all(32),
        children: [
          const SizedBox(height: 40),
          Icon(icon, size: 56, color: AppColors.neutral5),
          const SizedBox(height: 14),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 6),
          Text(text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.4)),
          if (action != null) ...[
            const SizedBox(height: 18),
            Center(child: action),
          ],
        ],
      );
}

class _TicketCard extends StatelessWidget {
  final SupportTicketSummary ticket;
  final VoidCallback onTap;

  const _TicketCard({required this.ticket, required this.onTap});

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
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: waitingForMe ? AppColors.warning : Colors.transparent,
              width: 1.2,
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
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ticket.subject,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${ticket.ticketNumber} · ${TicketLabels.category(ticket.category)} · '
                      '${relativeTicketDate(ticket.updatedAt ?? ticket.createdAt)}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 8),
                    TicketStatusChip(status: ticket.status, dense: true),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios_rounded,
                  size: 14, color: AppColors.neutral5),
            ],
          ),
        ),
      ),
    );
  }
}
