import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/services/data_share_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/data_share.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/app_notice.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../widgets/data_share_sheet.dart';

/// Atleta: solicitudes para compartir su información (aprobar o rechazar),
/// accesos vigentes (quitar) e historial. Un entrenador ve aquí lo que envió.
class MySharedInfoScreen extends StatefulWidget {
  const MySharedInfoScreen({super.key});

  @override
  State<MySharedInfoScreen> createState() => _MySharedInfoScreenState();
}

class _MySharedInfoScreenState extends State<MySharedInfoScreen> {
  final _service = DataShareService.instance;
  MyDataShares? _data;
  String? _error;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await _service.mine();
    if (!mounted) return;
    setState(() {
      _data = r.data ?? _data;
      _error = r.ok ? null : r.error;
    });
  }

  void _notice(String msg, {bool error = false}) => ScaffoldMessenger.of(context)
      .showSnackBar(AppNotice.snackBar(msg, type: error ? NoticeType.error : NoticeType.success));

  Future<void> _act(DataShare s, Future<ShareResult<DataShare>> Function(String id) call, String done) async {
    setState(() => _busy.add(s.id));
    final r = await call(s.id);
    if (!mounted) return;
    setState(() => _busy.remove(s.id));
    if (!r.ok) {
      _notice(r.error!, error: true);
      return;
    }
    _notice(done);
    await _load();
  }

  Future<void> _revoke(DataShare s, bool athlete) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.pending ? '¿Cancelar la solicitud?' : '¿Quitar el acceso?'),
        content: Text(s.pending
            ? 'La solicitud se cancela y ${athlete ? 'no se comparte nada' : 'el atleta ya no la verá'}.'
            : '${s.recipient.name} dejará de ver la información de ${s.athlete.name} de inmediato.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Volver')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: Text(s.pending ? 'Cancelar solicitud' : 'Quitar acceso'),
          ),
        ],
      ),
    );
    if (ok == true) await _act(s, _service.revoke, s.pending ? 'Solicitud cancelada.' : 'Acceso quitado.');
  }

  Future<void> _shareNew() async {
    final session = context.read<SessionProvider>().session;
    if (session == null) return;
    final r = await showDataShareSheet(context,
        athleteId: session.userId, athleteName: session.fullName, mode: DataShareMode.athlete);
    if (r != null) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final athlete = context.watch<SessionProvider>().session?.isAthlete ?? false;
    final d = _data;
    return AppScaffold(
      maxContentWidth: AppContentWidth.compact,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        elevation: 0,
        title: Text(athlete ? 'Mi información compartida' : 'Información compartida',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
        centerTitle: true,
      ),
      floatingActionButton: athlete
          ? FloatingActionButton.extended(
              onPressed: _shareNew,
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Compartir con un entrenador'),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
          children: [
            _intro(athlete),
            if (d == null && _error == null)
              const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
            else if (d == null)
              Text(_error!, style: const TextStyle(color: AppColors.textSecondary))
            else ...[
              if (athlete) ...[
                _section('Por aprobar', d.pending.length, Icons.pending_actions_rounded),
                if (d.pending.isEmpty) _empty('No tienes solicitudes pendientes.'),
                for (final s in d.pending) _card(s, athlete: true),
              ],
              if (d.sent.isNotEmpty) ...[
                _section(athlete ? 'Enviadas por ti' : 'Esperando al atleta', d.sent.length, Icons.outbox_outlined),
                for (final s in d.sent) _card(s, athlete: athlete),
              ],
              _section('Activos', d.active.length, Icons.lock_open_rounded),
              if (d.active.isEmpty)
                _empty(athlete
                    ? 'Nadie más ve tu información. Tus entrenadores solo ven lo de sus equipos.'
                    : 'No has compartido información de tus atletas.'),
              for (final s in d.active) _card(s, athlete: athlete),
              if (d.history.isNotEmpty) ...[
                _section('Historial', d.history.length, Icons.history_rounded),
                for (final s in d.history) _card(s, athlete: athlete),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _intro(bool athlete) => Container(
        padding: const EdgeInsets.all(14),
        margin: const EdgeInsets.only(bottom: 4),
        decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(14)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.verified_user_outlined, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              athlete
                  ? 'Tú decides quién ve tu información. Un entrenador de otro equipo solo la ve si la apruebas, siempre en solo lectura, y puedes quitar el acceso cuando quieras.'
                  : 'Lo que compartes de tus atletas solo se ve cuando ellos lo aprueban.',
              style: const TextStyle(fontSize: 13, height: 1.35, color: AppColors.textPrimary),
            ),
          ),
        ]),
      );

  Widget _section(String t, int n, IconData icon) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Row(children: [
          Icon(icon, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Text(t, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(width: 6),
          if (n > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
              decoration: BoxDecoration(color: AppColors.neutral8, borderRadius: BorderRadius.circular(10)),
              child: Text('$n', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ),
        ]),
      );

  Widget _empty(String t) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.neutral8),
        ),
        child: Text(t, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
      );

  (Color, Color) _statusColors(String status) => switch (status) {
        'approved' => (AppColors.success, AppColors.successBg),
        'pending' => (AppColors.warning, AppColors.warningBg),
        'rejected' || 'revoked' => (AppColors.error, AppColors.errorBg),
        _ => (AppColors.neutral4, AppColors.neutral8),
      };

  Widget _card(DataShare s, {required bool athlete}) {
    final busy = _busy.contains(s.id);
    final (fg, bg) = _statusColors(s.status);
    final head = athlete
        ? (s.initiator == 'athlete' ? 'Con ${s.recipient.name}' : s.requestLine)
        : '${s.athlete.name} → ${s.recipient.name}';
    final person = athlete ? s.recipient : s.athlete;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: s.pending && s.canDecide ? AppColors.warning : AppColors.neutral8),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          UserAvatar(image: person.image, name: person.name, radius: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(head, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
              if (athlete && s.recipient.detail != null)
                Text(s.recipient.detail!, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
            child: Text(s.statusLabel, style: TextStyle(color: fg, fontSize: 11.5, fontWeight: FontWeight.w700)),
          ),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          _pill(Icons.folder_shared_outlined, s.what),
          _pill(Icons.schedule_rounded,
              s.active && s.expiresAt != null ? 'Hasta el ${shareDate(s.expiresAt!)}' : s.durationLabel),
          _pill(Icons.visibility_outlined, 'Solo lectura'),
        ]),
        if (s.message != null) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: AppColors.neutral9, borderRadius: BorderRadius.circular(10)),
            child: Text('“${s.message!}”', style: const TextStyle(fontSize: 13, fontStyle: FontStyle.italic)),
          ),
        ],
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: Text('${s.requestedBy.name} · ${shareDate(s.createdAt)}',
                style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
          ),
          if (busy)
            const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
          else if (s.canDecide) ...[
            TextButton(
              onPressed: () => _act(s, _service.reject, 'Solicitud rechazada.'),
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              child: const Text('Rechazar'),
            ),
            const SizedBox(width: 6),
            FilledButton(
              onPressed: () => _act(s, _service.approve, 'Aprobado. ${s.recipient.name} ya puede verlo.'),
              style: FilledButton.styleFrom(backgroundColor: AppColors.success),
              child: const Text('Aprobar'),
            ),
          ] else if (s.canRevoke)
            OutlinedButton(
              onPressed: () => _revoke(s, athlete),
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.error, side: const BorderSide(color: AppColors.error)),
              child: Text(s.pending ? 'Cancelar' : 'Quitar'),
            ),
        ]),
      ]),
    );
  }

  Widget _pill(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: AppColors.neutral9, borderRadius: BorderRadius.circular(8)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: AppColors.neutral4),
          const SizedBox(width: 4),
          Flexible(child: Text(text, style: const TextStyle(fontSize: 12, color: AppColors.textPrimary))),
        ]),
      );
}
