import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../../core/services/organization_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../data/providers/feature_provider.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_dialog.dart';
import '../../entity/views/entity_widgets.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/navigation_helper.dart';
import '../../../data/providers/session_provider.dart';
import '../../../core/services/biomed_service.dart' show specialtyLabel;

/// Entidades del entrenador o atleta: invitaciones por responder y entidades a las que pertenece.
class MyOrganizationsScreen extends StatefulWidget {
  const MyOrganizationsScreen({super.key});

  @override
  State<MyOrganizationsScreen> createState() => _MyOrganizationsScreenState();
}

class _MyOrganizationsScreenState extends State<MyOrganizationsScreen> {
  final _service = OrganizationService.instance;
  MyOrganizations? _data;
  String? _error;
  String? _busy;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await _service.myOrganizations();
    if (!mounted) return;
    setState(() {
      _data = r.data ?? _data;
      _error = r.error;
    });
  }

  Future<void> _apply(Future<OrgResult<MyOrganizations>> request, String id, String okMessage) async {
    setState(() => _busy = id);
    final r = await request;
    if (!mounted) return;
    setState(() {
      _busy = null;
      if (r.data != null) _data = r.data;
    });
    entitySnack(context, r.ok ? okMessage : r.error!, error: !r.ok);
    // Cambia el plan que se aplica: se vuelven a leer las funcionalidades.
    if (r.ok) context.read<FeatureProvider>().load(maxAge: Duration.zero);
  }

  Future<void> _accept(MyOrgMembership m) async {
    if (m.role == 'biomed') return _acceptBiomed(m);
    final ok = await AppDialog.confirm(
      context,
      title: 'myOrganizations.unirte'.trParams({'a': '${m.organizationName}'}),
      message: (m.planName == null ? 'mo.aceptarMsj' : 'mo.aceptarMsjPlan').trParams({
        'a': orgRoleLabel(m.role).toLowerCase(),
        'b': m.planName ?? '',
        'c': '${m.organizationName}',
      }),
      confirmLabel: 'myOrganizations.aceptar'.tr,
      icon: Symbols.verified_user_rounded,
    );
    if (ok) await _apply(_service.accept(m.memberId), m.memberId, 'myOrganizations.yaEresParte'.trParams({'a': '${m.organizationName}'}));
  }

  /// Equipo biomédico: al aceptar recibe el rol con su propia interfaz; se
  /// renueva la sesión para tenerlo y se ofrece abrirla.
  Future<void> _acceptBiomed(MyOrgMembership m) async {
    final ok = await AppDialog.confirm(
      context,
      title: 'myOrganizations.unirte'.trParams({'a': m.organizationName}),
      message: 'bio.mo.aceptarMsj'.trParams({'a': specialtyLabel(m.specialty).toLowerCase(), 'b': m.organizationName}),
      confirmLabel: 'myOrganizations.aceptar'.tr,
      icon: Symbols.health_and_safety_rounded,
    );
    if (!ok || !mounted) return;
    await _apply(_service.accept(m.memberId), m.memberId, 'myOrganizations.yaEresParte'.trParams({'a': m.organizationName}));
    if (!mounted || _data?.memberships.any((x) => x.memberId == m.memberId) != true) return;
    final auth = AuthService.instance;
    try {
      await auth.refresh(failedAccessToken: auth.accessToken, redirectOnFailure: false);
    } catch (_) {}
    if (!mounted) return;
    final session = context.read<SessionProvider>();
    if (!session.availableRoleIds.contains(AppConstants.roleBiomedicalId)) return;
    final open = await AppDialog.confirm(
      context,
      title: 'bio.mo.abrirTitulo'.tr,
      message: 'bio.mo.abrirMsj'.tr,
      confirmLabel: 'bio.mo.abrir'.tr,
      cancelLabel: 'myOrganizations.masTarde'.tr,
      icon: Symbols.health_and_safety_rounded,
    );
    if (!open || !mounted) return;
    if (await session.switchRole(AppConstants.roleBiomedicalId) && mounted) {
      NavigationHelper.restartAtDashboard(context);
    }
  }

  Future<void> _leave(MyOrgMembership m) async {
    final ok = await AppDialog.confirm(
      context,
      title: 'myOrganizations.salir'.trParams({'a': '${m.organizationName}'}),
      message: 'myOrganizations.dejaraVerTuRendimiento'.tr,
      confirmLabel: 'changePassword.salir'.tr,
      icon: Symbols.logout_rounded,
    );
    if (ok) await _apply(_service.leave(m.organizationId), m.memberId, 'myOrganizations.saliste'.trParams({'a': '${m.organizationName}'}));
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: Text('perfil.misEntidades'.tr, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.titleSm)),
        centerTitle: true,
      ),
      body: d == null
          ? Center(
              child: _error == null
                  ? CircularProgressIndicator(color: AppColors.primary)
                  : EntityError(message: _error!, onRetry: _load),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: EntityPage(maxWidth: 640, children: [
                Text(
                  'myOrganizations.federacionesLigasClubesPueden'.tr,
                  style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary),
                ),
                if (d.invitations.isNotEmpty) ...[
                  EntitySectionTitle('nkind.invitation'.tr),
                  for (final m in d.invitations) _invitation(m),
                ],
                EntitySectionTitle('perfil.misEntidades'.tr),
                if (d.memberships.isEmpty)
                  EntityEmpty(
                    icon: Symbols.account_balance_rounded,
                    title: 'myOrganizations.noPertenecesNingunaEntidad'.tr,
                    text: 'myOrganizations.cuandoFederacionLigaClub'.tr,
                    compact: true,
                  ),
                for (final m in d.memberships)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.s8),
                    child: EntityCard(
                      child: EntityListTile(
                        leading: EntityAvatar(text: m.organizationName, image: m.organizationLogo),
                        title: m.organizationName,
                        subtitle: '${orgKindLabel(m.kind)} · ${m.role == 'biomed' ? specialtyLabel(m.specialty) : orgRoleLabel(m.role)}'
                            '${m.planName == null ? '' : ' · plan ${m.planName}'}'
                            '${m.joinedAt == null ? '' : ' · desde ${entityDate(m.joinedAt!)}'}',
                        trailing: TextButton(
                          onPressed: _busy == null ? () => _leave(m) : null,
                          style: TextButton.styleFrom(foregroundColor: AppColors.error),
                          child: Text('changePassword.salir'.tr),
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
    );
  }

  Widget _invitation(MyOrgMembership m) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.s8),
        child: EntityCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            EntityListTile(
              leading: EntityAvatar(text: m.organizationName, image: m.organizationLogo),
              title: m.organizationName,
              subtitle: '${orgKindLabel(m.kind)} · ${'mo.teInvitaComo'.trParams({'a': (m.role == 'biomed' ? specialtyLabel(m.specialty) : orgRoleLabel(m.role)).toLowerCase()})}'
                  '${m.invitedBy == null || m.invitedBy!.isEmpty ? '' : ' · ${m.invitedBy}'}'
                  '${m.teamName == null ? '' : ' · ${'mo.equipoN'.trParams({'a': '${m.teamName}'})}'}',
            ),
            if ((m.organizationDescription ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.s8),
                child: Text(m.organizationDescription!,
                    maxLines: 3, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
              ),
            EntityNotice(
              tone: m.cannotAcceptReason == null ? EntityTone.info : EntityTone.warning,
              text: m.cannotAcceptReason ??
                  (m.role == 'biomed'
                      ? 'bio.mo.alAceptar'.tr
                      : (m.planName == null ? 'mo.alAceptar' : 'mo.alAceptarPlan').trParams({'a': m.planName ?? ''})),
            ),
            Row(children: [
              Expanded(
                child: AppButton.secondary(
                  onPressed: _busy == null
                      ? () => _apply(_service.decline(m.memberId), m.memberId, 'myOrganizations.invitacionRechazada'.tr)
                      : null,
                  expand: true,
                  child: Text('myOrganizations.rechazar'.tr),
                ),
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: AppButton.primary(
                  onPressed: _busy == null && m.cannotAcceptReason == null ? () => _accept(m) : null,
                  loading: _busy == m.memberId,
                  expand: true,
                  child: Text('myOrganizations.aceptar'.tr),
                ),
              ),
            ]),
          ]),
        ),
      );
}

/// Al entrar a la app, si hay invitaciones de entidades por responder, lo avisa una vez por sesión.
abstract final class OrgInvitationPrompt {
  static final Set<String> _shownFor = {};

  static Future<void> check(String userId) async {
    if (userId.isEmpty || _shownFor.contains(userId)) return;
    final r = await OrganizationService.instance.myOrganizations();
    final pending = r.data?.invitations.where((i) => i.cannotAcceptReason == null).toList() ?? const [];
    if (pending.isEmpty) return;
    final context = Get.context;
    if (context == null || !context.mounted) return;
    _shownFor.add(userId);
    final first = pending.first;
    final open = await AppDialog.confirm(
      context,
      title: pending.length == 1 ? 'myOrganizations.teInvita'.trParams({'a': '${first.organizationName}'}) : 'myOrganizations.tienesInvitaciones'.trParams({'a': '${pending.length}'}),
      message: pending.length == 1
          ? 'myOrganizations.teInvitaronComoRevisa'.trParams({'a': '${orgRoleLabel(first.role).toLowerCase()}'})
          : 'myOrganizations.federacionesLigasClubesTe'.tr,
      confirmLabel: 'myOrganizations.verInvitacion'.tr,
      cancelLabel: 'myOrganizations.masTarde'.tr,
      icon: Symbols.account_balance_rounded,
    );
    if (open && context.mounted) {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyOrganizationsScreen()));
    }
  }
}
