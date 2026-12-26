import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

import '../../../core/services/organization_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import 'entity_widgets.dart';

/// Avisos de la entidad a sus miembros: "entrenamiento cancelado", "concentración el sábado".
/// Cada aviso llega como notificación (y push) a la audiencia elegida.

String announcementAudienceLabel(String audience) => switch (audience) {
      'coaches' => 'av.entrenadores'.tr,
      'athletes' => 'av.atletas'.tr,
      _ => 'av.todos'.tr,
    };

Future<void> showEntityAnnouncementDialog(BuildContext context, OrgSummary org, {VoidCallback? onDone}) async {
  final sent = await showDialog<bool>(
    context: context,
    builder: (_) => _AnnouncementDialog(org: org),
  );
  if (sent == true) onDone?.call();
}

class _AnnouncementDialog extends StatefulWidget {
  final OrgSummary org;
  const _AnnouncementDialog({required this.org});

  @override
  State<_AnnouncementDialog> createState() => _AnnouncementDialogState();
}

class _AnnouncementDialogState extends State<_AnnouncementDialog> {
  final _title = TextEditingController();
  final _message = TextEditingController();
  String _audience = 'all';
  int? _recipients;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _count();
  }

  @override
  void dispose() {
    _title.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _count() async {
    final audience = _audience;
    final r = await OrganizationService.instance.announcementRecipients(widget.org.id, audience);
    if (!mounted || audience != _audience) return;
    setState(() => _recipients = r.data);
  }

  Future<void> _send() async {
    final title = _title.text.trim();
    final message = _message.text.trim();
    if (title.length < 5) {
      setState(() => _error = 'av.tituloMin'.tr);
      return;
    }
    if (message.length < 10) {
      setState(() => _error = 'av.mensajeMin'.tr);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final r = await OrganizationService.instance
        .sendAnnouncement(widget.org.id, title: title, message: message, audience: _audience);
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _sending = false;
        _error = r.error;
      });
      return;
    }
    entitySnack(context, r.message ?? 'av.enviado'.tr);
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final count = _recipients;
    final who = count == null
        ? 'av.contando'.tr
        : count == 0
            ? 'av.nadie'.tr
            : 'av.llegara'.trParams({'q': '$count ${count == 1 ? 'av.persona'.tr : 'av.personas'.tr}'});
    return AlertDialog(
      title: Text('ent.enviarAviso'.tr),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'all', label: Text('av.todos'.tr), icon: const Icon(Symbols.groups_rounded)),
                ButtonSegment(value: 'coaches', label: Text('av.entrenadores'.tr), icon: const Icon(Symbols.sports_rounded)),
                ButtonSegment(value: 'athletes', label: Text('av.atletas'.tr), icon: const Icon(Symbols.directions_run_rounded)),
              ],
              selected: {_audience},
              onSelectionChanged: (s) {
                setState(() {
                  _audience = s.first;
                  _recipients = null;
                });
                _count();
              },
            ),
            const SizedBox(height: AppSpace.s8),
            Text(who,
                style: TextStyle(
                    fontSize: AppType.label, color: count == 0 ? AppColors.error : AppColors.textSecondary)),
            const SizedBox(height: AppSpace.s12),
            TextField(
              controller: _title,
              autofocus: true,
              maxLength: 150,
              decoration: InputDecoration(
                  labelText: 'av.titulo'.tr, hintText: 'av.tituloHint'.tr, border: const OutlineInputBorder(), counterText: ''),
            ),
            const SizedBox(height: AppSpace.s12),
            TextField(
              controller: _message,
              minLines: 3,
              maxLines: 6,
              maxLength: 2000,
              decoration: InputDecoration(
                labelText: 'av.mensaje'.tr,
                hintText: 'av.mensajeHint'.tr,
                border: const OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpace.s8),
              Text(_error!, style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm)),
            ],
          ]),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => showEntitySentAnnouncementsDialog(context, widget.org),
          child: Text('av.enviados'.tr),
        ),
        TextButton(onPressed: _sending ? null : () => Navigator.pop(context), child: Text('comun.cancelar'.tr)),
        AppButton.primary(
          onPressed: _sending || count == 0 ? null : _send,
          loading: _sending,
          child: Text('ent.enviarAviso'.tr),
        ),
      ],
    );
  }
}

/// Los últimos avisos que la entidad envió.
Future<void> showEntitySentAnnouncementsDialog(BuildContext context, OrgSummary org) => showDialog<void>(
      context: context,
      builder: (_) => _SentDialog(org: org),
    );

class _SentDialog extends StatefulWidget {
  final OrgSummary org;
  const _SentDialog({required this.org});

  @override
  State<_SentDialog> createState() => _SentDialogState();
}

class _SentDialogState extends State<_SentDialog> {
  List<OrgAnnouncement>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await OrganizationService.instance.announcements(widget.org.id);
    if (!mounted) return;
    setState(() {
      _items = r.data;
      _error = r.ok ? null : r.error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return AlertDialog(
      title: Text('av.avisosEnviados'.tr),
      content: SizedBox(
        width: 460,
        child: _error != null
            ? Text(_error!, style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm))
            : items == null
                ? const Padding(
                    padding: EdgeInsets.all(AppSpace.s16),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : items.isEmpty
                    ? Text('av.sinEnviados'.tr,
                        style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary))
                    : SizedBox(
                        height: 360,
                        child: ListView.separated(
                          itemCount: items.length,
                          separatorBuilder: (_, __) => Divider(height: AppSpace.s16, color: AppColors.border),
                          itemBuilder: (_, i) {
                            final a = items[i];
                            final when = a.createdAt == null ? '' : ' · ${entityDate(a.createdAt!)}';
                            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(a.title,
                                  style: TextStyle(
                                      fontSize: AppType.bodySm, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                              const SizedBox(height: AppSpace.s2),
                              Text(a.message,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                              const SizedBox(height: AppSpace.s4),
                              Text(
                                '${announcementAudienceLabel(a.audience)} · ${a.recipients} '
                                '${a.recipients == 1 ? 'av.persona'.tr : 'av.personas'.tr}$when',
                                style: TextStyle(fontSize: AppType.label, color: AppColors.iconMuted),
                              ),
                            ]);
                          },
                        ),
                      ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text('comun.cerrar'.tr)),
      ],
    );
  }
}
