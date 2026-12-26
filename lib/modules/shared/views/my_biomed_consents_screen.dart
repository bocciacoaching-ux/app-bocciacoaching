import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

import '../../../core/services/biomed_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_dialog.dart';
import '../../entity/views/entity_widgets.dart';

/// El atleta decide qué profesionales del equipo biomédico de su entidad ven
/// su bienestar y llevan su historia clínica. Puede quitar el permiso cuando quiera.
class MyBiomedConsentsScreen extends StatefulWidget {
  const MyBiomedConsentsScreen({super.key});

  @override
  State<MyBiomedConsentsScreen> createState() => _MyBiomedConsentsScreenState();
}

class _MyBiomedConsentsScreenState extends State<MyBiomedConsentsScreen> {
  final _service = BiomedService.instance;
  List<MyBiomedConsent>? _items;
  String? _error;
  String? _busy;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await _service.myConsents();
    if (!mounted) return;
    setState(() {
      _items = r.data ?? _items;
      _error = r.error;
    });
  }

  Future<void> _decide(MyBiomedConsent c, bool grant) async {
    if (!grant && c.granted) {
      final ok = await AppDialog.confirm(
        context,
        title: 'bio.cons.quitarTitulo'.trParams({'a': c.professionalName}),
        message: 'bio.cons.quitarMensaje'.tr,
        confirmLabel: 'bio.cons.quitar'.tr,
        icon: Symbols.lock_outline_rounded,
      );
      if (!ok || !mounted) return;
    }
    setState(() => _busy = c.professionalId);
    final r = await _service.decide(c, grant: grant);
    if (!mounted) return;
    setState(() {
      _busy = null;
      if (r.data != null) _items = r.data;
    });
    entitySnack(
      context,
      r.ok ? (grant ? 'bio.cons.autorizado'.trParams({'a': c.professionalName}) : 'bio.cons.listo'.tr) : r.error!,
      error: !r.ok,
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        centerTitle: true,
        title: Text('bio.cons.titulo'.tr, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.titleSm)),
      ),
      body: items == null
          ? Center(
              child: _error == null ? CircularProgressIndicator(color: AppColors.primary) : EntityError(message: _error!, onRetry: _load),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: EntityPage(maxWidth: 640, children: [
                Text('bio.cons.intro'.tr, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
                const SizedBox(height: AppSpace.s12),
                if (items.isEmpty)
                  EntityEmpty(
                    icon: Symbols.health_and_safety_rounded,
                    title: 'bio.cons.vacioTitulo'.tr,
                    text: 'bio.cons.vacioTexto'.tr,
                    compact: true,
                  ),
                for (final c in items) _card(c),
              ]),
            ),
    );
  }

  Widget _card(MyBiomedConsent c) {
    final busy = _busy == c.professionalId;
    final (tone, status) = switch (c.status) {
      'granted' => (EntityTone.success, 'bio.cons.estado.granted'.tr),
      'declined' => (EntityTone.warning, 'bio.cons.estado.declined'.tr),
      'revoked' => (EntityTone.warning, 'bio.cons.estado.revoked'.tr),
      _ => (EntityTone.info, 'bio.cons.estado.pending'.tr),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s12),
      child: EntityCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          EntityListTile(
            leading: EntityAvatar(text: c.professionalName),
            title: c.professionalName,
            subtitle: '${specialtyLabel(c.specialty)} · ${c.organizationName}',
            trailing: EntityTag(text: status, tone: tone),
          ),
          if (c.pending) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('bio.cons.podra'.tr, style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
                for (final k in ['bio.cons.puede1', 'bio.cons.puede2', 'bio.cons.puede3'])
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.s4),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(Symbols.check_rounded, size: 18, color: AppColors.success),
                      const SizedBox(width: AppSpace.s6),
                      Expanded(child: Text(k.tr, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary))),
                    ]),
                  ),
              ]),
            ),
            EntityNotice(text: 'bio.cons.noPodra'.tr),
            const SizedBox(height: AppSpace.s8),
          ],
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            if (c.pending) ...[
              AppButton.secondary(onPressed: busy ? null : () => _decide(c, false), child: Text('bio.cons.ahoraNo'.tr)),
              const SizedBox(width: AppSpace.s8),
              AppButton.primary(onPressed: busy ? null : () => _decide(c, true), loading: busy, child: Text('bio.cons.autorizar'.tr)),
            ] else if (c.granted)
              TextButton(
                onPressed: busy ? null : () => _decide(c, false),
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                child: Text('bio.cons.quitar'.tr),
              )
            else
              AppButton.secondary(onPressed: busy ? null : () => _decide(c, true), loading: busy, child: Text('bio.cons.autorizar'.tr)),
          ]),
        ]),
      ),
    );
  }
}

/// Al entrar, si el atleta tiene profesionales por autorizar, lo avisa una vez por sesión.
abstract final class BiomedConsentPrompt {
  static final Set<String> _shownFor = {};

  static Future<void> check(String userId) async {
    if (userId.isEmpty || _shownFor.contains(userId)) return;
    final r = await BiomedService.instance.myConsents();
    final pending = r.data?.where((c) => c.pending).toList() ?? const <MyBiomedConsent>[];
    if (pending.isEmpty) return;
    final context = Get.context;
    if (context == null || !context.mounted) return;
    _shownFor.add(userId);
    final first = pending.first;
    final open = await AppDialog.confirm(
      context,
      title: pending.length == 1
          ? 'bio.cons.promptUno'.trParams({'a': first.professionalName})
          : 'bio.cons.promptVarios'.trParams({'n': '${pending.length}'}),
      message: 'bio.cons.promptMsj'.trParams({'a': first.organizationName}),
      confirmLabel: 'bio.cons.revisar'.tr,
      cancelLabel: 'myOrganizations.masTarde'.tr,
      icon: Symbols.health_and_safety_rounded,
    );
    if (open && context.mounted) {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyBiomedConsentsScreen()));
    }
  }
}
