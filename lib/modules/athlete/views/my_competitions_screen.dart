import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

import '../../../core/i18n/i18n_dates.dart';
import '../../../core/services/competition_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../shared/views/competition_results_screen.dart';
import '../../../shared/widgets/notification_ui.dart';
import '../../../shared/widgets/profile_menu_button.dart';

/// "Mis competencias": a cuáles me convocaron, cuándo son y mi resultado.
class MyCompetitionsScreen extends StatefulWidget {
  const MyCompetitionsScreen({super.key});

  @override
  State<MyCompetitionsScreen> createState() => _MyCompetitionsScreenState();
}

class _MyCompetitionsScreenState extends State<MyCompetitionsScreen> {
  List<MyCompetition>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await CompetitionService.instance.mine();
    if (!mounted) return;
    setState(() {
      _items = r.data;
      _error = r.ok ? null : r.error;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      maxContentWidth: AppContentWidth.medium,
      backgroundColor: AppColors.background,
      drawer: const AppDrawer(activeRoute: AppDrawerRoute.misCompetencias),
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        title: Text('comp.misTitulo'.tr, style: const TextStyle(fontWeight: FontWeight.w600)),
        actions: [NotificationBell(), const ProfileMenuButton(), const SizedBox(width: AppSpace.s8)],
      ),
      body: SafeArea(child: RefreshIndicator(onRefresh: _load, child: _body())),
    );
  }

  Widget _body() {
    if (_error != null) {
      return ListView(padding: const EdgeInsets.all(AppSpace.s24), children: [
        Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm)),
      ]);
    }
    final items = _items;
    if (items == null) return const Center(child: CircularProgressIndicator());
    if (items.isEmpty) {
      return ListView(padding: const EdgeInsets.all(AppSpace.s24), children: [
        const SizedBox(height: AppSpace.s32),
        Icon(Symbols.emoji_events_rounded, size: 56, color: AppColors.iconMuted),
        const SizedBox(height: AppSpace.s12),
        Text(
          'comp.misVacio'.tr,
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm, height: 1.5),
        ),
      ]);
    }
    final upcoming = items.where((c) => c.status == 'scheduled').toList()
      ..sort((a, b) => (a.startDate ?? DateTime(2100)).compareTo(b.startDate ?? DateTime(2100)));
    final past = items.where((c) => c.status != 'scheduled').toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s32),
      children: [
        if (upcoming.isNotEmpty) ...[_title('comp.proximas'.tr), for (final c in upcoming) _card(c)],
        if (past.isNotEmpty) ...[_title('comp.anteriores'.tr), for (final c in past) _card(c)],
      ],
    );
  }

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.s12, bottom: AppSpace.s8),
        child: Text(
          text.toUpperCase(),
          style: TextStyle(
              fontSize: AppType.caption, fontWeight: FontWeight.w800, letterSpacing: 1.1, color: AppColors.primaryStrong),
        ),
      );

  Widget _card(MyCompetition c) {
    final cancelled = c.status == 'cancelled';
    final parts = [
      if (c.startDate != null) fechaCorta(c.startDate!),
      if ((c.location ?? '').isNotEmpty) c.location!,
      'comp.convoca'.trParams({'nombre': c.byName}),
    ];
    final (resultBg, resultFg, resultText) = switch (c.medal) {
      'oro' || 'plata' || 'bronce' => (
          AppColors.successContainer,
          AppColors.success,
          'comp.medalla.${c.medal}'.tr
        ),
      'participacion' => (
          AppColors.surfaceVariant,
          AppColors.textSecondary,
          c.position != null ? 'comp.puesto'.trParams({'n': '${c.position}'}) : 'comp.participacion'.tr
        ),
      _ => cancelled
          ? (AppColors.errorContainer, AppColors.error, 'comp.estado.cancelled'.tr)
          : (AppColors.primaryContainer, AppColors.primaryStrong, 'comp.nivel.${c.level}'.tr),
    };
    final card = Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.name,
                style: TextStyle(
                    fontSize: AppType.bodySm,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    decoration: cancelled ? TextDecoration.lineThrough : null)),
            const SizedBox(height: AppSpace.s4),
            Text(parts.join(' · '), style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ]),
        ),
        const SizedBox(width: AppSpace.s8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
          decoration: BoxDecoration(color: resultBg, borderRadius: BorderRadius.circular(AppRadius.full)),
          child: Text(resultText,
              style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: resultFg)),
        ),
        if (c.status == 'done') Icon(Symbols.chevron_right_rounded, size: 20, color: AppColors.iconMuted),
      ]),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s8),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        // Con los resultados ya guardados, se abre la tabla de todos los participantes.
        child: c.status != 'done'
            ? card
            : InkWell(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => CompetitionResultsScreen(competitionId: c.id, name: c.name, athlete: true),
                )),
                child: card,
              ),
      ),
    );
  }
}
