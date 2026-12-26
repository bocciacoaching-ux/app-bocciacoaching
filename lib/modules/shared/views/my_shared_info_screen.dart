import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../../core/services/data_share_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/data_share.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/app_notice.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../widgets/data_share_sheet.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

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
        title: Text(s.pending ? 'profileVerification.cancelarSolicitud'.tr : 'mySharedInfo.quitarAcceso'.tr),
        content: Text(s.pending
            ? (athlete ? 'msi.cancelaNada' : 'msi.cancelaAtleta').tr
            : 'mySharedInfo.dejaraVerInformacionInmediato'.trParams({'a': '${s.recipient.name}', 'b': '${s.athlete.name}'})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('bn.volver'.tr)),
          AppButton.danger(onPressed: () => Navigator.pop(ctx, true), child: Text(s.pending ? 'profileVerification.cancelarSolicitud2'.tr : 'mySharedInfo.quitarAcceso2'.tr)),
        ],
      ),
    );
    if (ok == true) await _act(s, _service.revoke, (s.pending ? 'msi.cancelada' : 'msi.quitado').tr);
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
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        title: Text(athlete ? 'profile.miInformacionCompartida'.tr : 'mySharedInfo.informacionCompartida'.tr,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.titleSm)),
        centerTitle: true,
      ),
      floatingActionButton: athlete
          ? FloatingActionButton.extended(
              onPressed: _shareNew,
              backgroundColor: AppColors.primaryFill,
              foregroundColor: AppColors.white,
              icon: const Icon(Symbols.add_rounded),
              label: Text('mySharedInfo.compartirConEntrenador'.tr),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, 96),
          children: [
            _intro(athlete),
            if (d == null && _error == null)
              const Padding(padding: EdgeInsets.all(AppSpace.s32), child: Center(child: CircularProgressIndicator()))
            else if (d == null)
              Text(_error!, style: TextStyle(color: AppColors.textSecondary))
            else ...[
              if (athlete) ...[
                _section('mySharedInfo.porAprobar'.tr, d.pending.length, Symbols.pending_actions_rounded),
                if (d.pending.isEmpty) _empty('mySharedInfo.noTienesSolicitudesPendientes'.tr),
                for (final s in d.pending) _card(s, athlete: true),
              ],
              if (d.sent.isNotEmpty) ...[
                _section(athlete ? 'mySharedInfo.enviadasPorTi'.tr : 'mySharedInfo.esperandoAtleta'.tr, d.sent.length, Symbols.outbox_rounded),
                for (final s in d.sent) _card(s, athlete: athlete),
              ],
              _section('as.activos'.tr, d.active.length, Symbols.lock_open_rounded),
              if (d.active.isEmpty)
                _empty(athlete
                    ? 'mySharedInfo.nadieMasVeTu'.tr
                    : 'mySharedInfo.noHasCompartidoInformacion'.tr),
              for (final s in d.active) _card(s, athlete: athlete),
              if (d.history.isNotEmpty) ...[
                _section('ae.historial'.tr, d.history.length, Symbols.history_rounded),
                for (final s in d.history) _card(s, athlete: athlete),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _intro(bool athlete) => Container(
        padding: const EdgeInsets.all(AppSpace.s12),
        margin: const EdgeInsets.only(bottom: AppSpace.s4),
        decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Symbols.verified_user_rounded, color: AppColors.primary),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(
              athlete
                  ? 'mySharedInfo.tuDecidesQuienVe'.tr
                  : 'mySharedInfo.loCompartesTusAtletas'.tr,
              style: TextStyle(fontSize: AppType.bodySm, height: 1.35, color: AppColors.textPrimary),
            ),
          ),
        ]),
      );

  Widget _section(String t, int n, IconData icon) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.s20, bottom: AppSpace.s8),
        child: Row(children: [
          Icon(icon, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: AppSpace.s6),
          Text(t, style: const TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w800)),
          const SizedBox(width: AppSpace.s6),
          if (n > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: 1),
              decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(AppRadius.md)),
              child: Text('$n', style: const TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700)),
            ),
        ]),
      );

  Widget _empty(String t) => Container(
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(t, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
      );

  (Color, Color) _statusColors(String status) => switch (status) {
        'approved' => (AppColors.success, AppColors.successBg),
        'pending' => (AppColors.warning, AppColors.warningBg),
        'rejected' || 'revoked' => (AppColors.error, AppColors.errorBg),
        _ => (AppColors.iconMuted, AppColors.surfaceVariant),
      };

  Widget _card(DataShare s, {required bool athlete}) {
    final busy = _busy.contains(s.id);
    final (fg, bg) = _statusColors(s.status);
    final head = athlete
        ? (s.initiator == 'athlete' ? 'mySharedInfo.con'.trParams({'a': '${s.recipient.name}'}) : s.requestLine)
        : '${s.athlete.name} → ${s.recipient.name}';
    final person = athlete ? s.recipient : s.athlete;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.s8),
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: s.pending && s.canDecide ? AppColors.warning : AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          UserAvatar(image: person.image, name: person.name, radius: 20),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(head, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.body)),
              if (athlete && s.recipient.detail != null)
                Text(s.recipient.detail!, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.xl)),
            child: Text(s.statusLabel, style: TextStyle(color: fg, fontSize: AppType.caption, fontWeight: FontWeight.w700)),
          ),
        ]),
        const SizedBox(height: AppSpace.s8),
        Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
          _pill(Symbols.folder_shared_rounded, s.what),
          _pill(Symbols.schedule_rounded,
              s.active && s.expiresAt != null ? 'mySharedInfo.hasta'.trParams({'a': '${shareDate(s.expiresAt!)}'}) : s.durationLabel),
          _pill(Symbols.visibility_rounded, 'msi.lectura'.tr),
        ]),
        if (s.message != null) ...[
          const SizedBox(height: AppSpace.s8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpace.s8),
            decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Text('“${s.message!}”', style: const TextStyle(fontSize: AppType.bodySm, fontStyle: FontStyle.italic)),
          ),
        ],
        const SizedBox(height: AppSpace.s8),
        Row(children: [
          Expanded(
            child: Text('${s.requestedBy.name} · ${shareDate(s.createdAt)}',
                style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
          ),
          if (busy)
            const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
          else if (s.canDecide) ...[
            TextButton(
              onPressed: () => _act(s, _service.reject, 'mcs.rechazada'.tr),
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              child: Text('myOrganizations.rechazar'.tr),
            ),
            const SizedBox(width: AppSpace.s6),
            AppButton.primary(onPressed: () => _act(s, _service.approve, 'mySharedInfo.aprobadoYaPuedeVerlo'.trParams({'a': '${s.recipient.name}'})), color: AppColors.successFill, child: Text('mySharedInfo.aprobar'.tr)),
          ] else if (s.canRevoke)
            AppButton.secondary(onPressed: () => _revoke(s, athlete), color: AppColors.error, child: Text(s.pending ? 'comun.cancelar'.tr : 'eq.quitar'.tr)),
        ]),
      ]),
    );
  }

  Widget _pill(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
        decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.sm)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: AppColors.iconMuted),
          const SizedBox(width: AppSpace.s4),
          Flexible(child: Text(text, style: TextStyle(fontSize: AppType.label, color: AppColors.textPrimary))),
        ]),
      );
}
