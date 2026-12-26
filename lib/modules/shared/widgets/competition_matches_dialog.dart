import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

import '../../../core/i18n/i18n_dates.dart';
import '../../../core/network/app_messenger.dart';
import '../../../core/services/competition_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

/// Revisa las posibles cuentas de quienes no tenían cuenta en [competition]
/// (convocados o participantes escritos a mano). Nada se une solo: quien
/// gestiona confirma «Es la misma persona» o descarta con «No es».
Future<void> showCompetitionMatches(BuildContext context, Competition competition) => showDialog<void>(
      context: context,
      builder: (_) => _MatchesDialog(competition: competition),
    );

class _MatchesDialog extends StatefulWidget {
  final Competition competition;
  const _MatchesDialog({required this.competition});

  @override
  State<_MatchesDialog> createState() => _MatchesDialogState();
}

class _MatchesDialogState extends State<_MatchesDialog> {
  List<CompetitionMatch>? _items;
  String? _error;
  String? _busy;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await CompetitionService.instance.matches(widget.competition.id);
    if (!mounted) return;
    setState(() {
      _items = r.data ?? const [];
      _error = r.ok ? null : r.error;
    });
  }

  Future<void> _decide(CompetitionMatch m, bool same) async {
    setState(() => _busy = m.id);
    final r = await CompetitionService.instance.decideMatch(widget.competition.id, m.id, same: same);
    if (!mounted) return;
    setState(() => _busy = null);
    if (!r.ok) {
      AppMessenger.show(r.error!, isError: true);
      return;
    }
    AppMessenger.show(same
        ? 'comp.vin.vinculado'.trParams({'a': '${m.candidateFirstName} ${m.candidateLastName}'.trim()})
        : 'comp.vin.descartado'.tr);
    setState(() => _items = r.data ?? const []);
    if ((r.data ?? const []).isEmpty) Navigator.pop(context);
  }

  String _origin(CompetitionMatch m) {
    if (m.sourceKind == 'guest') {
      return [
        'comp.vin.convocado'.tr,
        if (m.category != null) m.category!,
      ].join(' · ');
    }
    return [
      'comp.vin.tabla'.tr,
      if (m.event != null) competitionEventLabel(m.event!),
      if ((m.delegation ?? '').isNotEmpty) m.delegation!,
      if (m.position != null) 'comp.vin.puesto'.trParams({'n': '${m.position}'}),
    ].join(' · ');
  }

  Widget _card(CompetitionMatch m) {
    final busy = _busy == m.id;
    final candidate = '${m.candidateFirstName} ${m.candidateLastName}'.trim();
    final initials = candidate
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    final meta = [
      if (m.candidateCategory != null) m.candidateCategory!,
      if ((m.candidateTeam ?? '').isNotEmpty) m.candidateTeam!,
      if (m.candidateSince != null) 'comp.vin.desde'.trParams({'a': fechaCorta(m.candidateSince!)}),
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text('${m.firstName} ${m.lastName}',
              style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
            decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(AppRadius.full)),
            child: Text('comp.res.sinCuenta'.tr,
                style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
          ),
        ]),
        const SizedBox(height: AppSpace.s2),
        Text(_origin(m), style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        const SizedBox(height: AppSpace.s8),
        Row(children: [
          Icon(Symbols.link_rounded, size: 15, color: AppColors.iconMuted),
          const SizedBox(width: AppSpace.s4),
          Expanded(
            child: Text(m.sameCategory ? 'comp.vin.porNombreCategoria'.tr : 'comp.vin.porNombre'.tr,
                style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
          ),
        ]),
        const SizedBox(height: AppSpace.s8),
        Container(
          padding: const EdgeInsets.all(AppSpace.s8),
          decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.md)),
          child: Row(children: [
            CircleAvatar(
              radius: 19,
              backgroundColor: AppColors.primaryContainer,
              child: Text(initials,
                  style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: AppColors.primaryStrong)),
            ),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(candidate,
                    style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
                if (meta.isNotEmpty)
                  Text(meta, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: AppSpace.s8),
        Row(children: [
          Expanded(
            child: AppButton.secondary(
              onPressed: _busy != null ? null : () => _decide(m, false),
              expand: true,
              child: Text('comp.vin.noEs'.tr),
            ),
          ),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            flex: 3,
            child: AppButton.primary(
              onPressed: _busy != null ? null : () => _decide(m, true),
              loading: busy,
              expand: true,
              icon: const Icon(Symbols.check_rounded, size: 18),
              child: Text('comp.vin.esLaMisma'.tr, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        ]),
      ]),
    );
  }

  Widget _body() {
    final items = _items;
    if (items == null) return const Padding(padding: EdgeInsets.all(AppSpace.s32), child: Center(child: CircularProgressIndicator()));
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.all(AppSpace.s16),
      children: [
        Text('comp.vin.explica'.tr, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary, height: 1.5)),
        const SizedBox(height: AppSpace.s12),
        if (_error != null)
          Text(_error!, style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm))
        else if (items.isEmpty)
          Text('comp.vin.ninguna'.tr, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary))
        else
          for (final m in items) Padding(padding: const EdgeInsets.only(bottom: AppSpace.s12), child: _card(m)),
        Text('comp.vin.pie'.tr, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, height: 1.45)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final title = 'comp.vin.titulo'.tr;
    if (size.width < 600) {
      return Dialog.fullscreen(
        child: Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: AppColors.surface,
            elevation: AppElevation.none,
            leading: IconButton(
              tooltip: 'comun.cerrar'.tr,
              icon: const Icon(Symbols.close_rounded),
              onPressed: () => Navigator.pop(context),
            ),
            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          body: SafeArea(child: _body()),
        ),
      );
    }
    return Dialog(
      insetPadding: const EdgeInsets.all(AppSpace.s24),
      backgroundColor: AppColors.background,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 560, maxHeight: size.height - 48),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s8, 0),
            child: Row(children: [
              Expanded(
                child: Text(title, style: TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
              ),
              IconButton(
                tooltip: 'comun.cerrar'.tr,
                icon: const Icon(Symbols.close_rounded),
                onPressed: () => Navigator.pop(context),
              ),
            ]),
          ),
          Flexible(child: _body()),
        ]),
      ),
    );
  }
}
