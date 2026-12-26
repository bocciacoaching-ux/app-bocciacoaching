import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/services/profile_verification_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/profile_verification.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/verified_badge.dart';
import '../../shared/views/profile_verification_screen.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
String _date(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// Atletas que le pidieron un aval al entrenador para verificar su perfil.
class VerificationEndorsementsScreen extends StatefulWidget {
  const VerificationEndorsementsScreen({super.key});

  @override
  State<VerificationEndorsementsScreen> createState() => _VerificationEndorsementsScreenState();
}

class _VerificationEndorsementsScreenState extends State<VerificationEndorsementsScreen> {
  final _service = ProfileVerificationService.instance;
  List<EndorsementRequest>? _items;
  String? _error;
  bool? _coachVerified;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final (list, mine) = await (_service.endorsements(), _service.mine()).wait;
    if (!mounted) return;
    setState(() {
      _items = list.data ?? _items;
      _error = list.ok ? null : list.error;
      _coachVerified = mine.data?.isVerified;
    });
  }

  Future<void> _answer(EndorsementRequest r, bool accept) async {
    if (!accept) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('verificationEndorsements.noConoces'.trParams({'a': '${r.athleteName}'})),
          content: Text('verificationEndorsements.suSolicitudSeguiraRevision'.tr),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('bn.volver'.tr)),
            AppButton.danger(onPressed: () => Navigator.pop(ctx, true), child: Text('verificationEndorsements.noConozco'.tr)),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() => _busy.add(r.verificationId));
    final res = await _service.endorse(r.verificationId, accept);
    if (!mounted) return;
    setState(() => _busy.remove(r.verificationId));
    if (!res.ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res.error!), backgroundColor: AppColors.errorFill));
      return;
    }
    setState(() => _items = (_items ?? []).where((i) => i.verificationId != r.verificationId).toList());
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(accept ? 'verificationEndorsements.avalaste'.trParams({'a': '${r.athleteName}'}) : 'verificationEndorsements.respuestaRegistrada'.tr),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return AppScaffold(
      maxContentWidth: AppContentWidth.compact,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        title: Text('perfil.avales'.tr, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.titleSm)),
        centerTitle: true,
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s32),
          children: [
            if (_coachVerified == false)
              Container(
                padding: const EdgeInsets.all(AppSpace.s12),
                margin: const EdgeInsets.only(bottom: AppSpace.s12),
                decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(AppRadius.md)),
                child: Row(children: [
                  Icon(Symbols.info_rounded, color: AppColors.warning),
                  const SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: Text('verificationEndorsements.paraAvalarTusAtletas'.tr,
                        style: TextStyle(fontSize: AppType.label)),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const ProfileVerificationScreen())).then((_) => _load()),
                    child: Text('verificationEndorsements.verificarme'.tr),
                  ),
                ]),
              ),
            if (items == null && _error == null)
              Padding(
                padding: EdgeInsets.all(AppSpace.s32),
                child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
              )
            else if (_error != null && items == null)
              Text(_error!, style: TextStyle(color: AppColors.textSecondary))
            else if (items!.isEmpty)
              Container(
                padding: const EdgeInsets.all(AppSpace.s16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(children: [
                  VerifiedSeal(size: 22),
                  SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: Text('verificationEndorsements.noTienesAvalesPendientes'.tr,
                        style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
                  ),
                ]),
              )
            else
              for (final r in items) _card(r),
            const SizedBox(height: AppSpace.s12),
            Text(
              'verificationEndorsements.tuAvalQuedaRegistrado'.tr,
              style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(EndorsementRequest r) {
    final busy = _busy.contains(r.verificationId);
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.s8),
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.primaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.primary20, width: 1.4),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('verificationEndorsements.tePidioAval'.trParams({'a': '${r.athleteName}'}), style: const TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w800)),
        if (r.submittedAt != null)
          Text('verificationEndorsements.desdeVerificacionPerfil'.trParams({'a': '${_date(r.submittedAt!)}'}),
              style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
        const SizedBox(height: AppSpace.s8),
        Text(
          (r.teamName == null ? 'pv.diceSerAtleta' : 'pv.diceSerAtletaEquipo').trParams({
            'a': r.category == null ? '' : ' ${r.category}',
            'b': r.teamName ?? '',
          }),
          style: const TextStyle(fontSize: AppType.label, height: 1.4),
        ),
        const SizedBox(height: AppSpace.s8),
        Wrap(spacing: AppSpace.s12, runSpacing: AppSpace.s4, children: [
          if (r.memberSince != null) _fact('tablero.kpiEnTuEquipo'.tr, 'desde ${_date(r.memberSince!)}'),
          _fact('tablero.kpiSesiones'.tr, 've.registradas'.trParams({'a': '${r.sessions}'})),
          if (r.club != null) _fact('Club', r.club!),
        ]),
        const SizedBox(height: AppSpace.s12),
        Row(children: [
          Expanded(
            child: AppButton.primary(onPressed: busy || _coachVerified == false ? null : () => _answer(r, true), color: AppColors.successFill, child: busy
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text('verificationEndorsements.siEsMiAtleta'.tr)),
          ),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: AppButton.secondary(onPressed: busy || _coachVerified == false ? null : () => _answer(r, false), color: AppColors.error, child: Text('verificationEndorsements.noLoConozco'.tr)),
          ),
        ]),
      ]),
    );
  }

  Widget _fact(String k, String v) => Text.rich(TextSpan(children: [
        TextSpan(text: '$k: ', style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        TextSpan(text: v, style: const TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700)),
      ]));
}
