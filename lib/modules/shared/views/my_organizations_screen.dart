import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../../core/services/organization_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../data/providers/feature_provider.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_dialog.dart';
import '../../entity/views/entity_widgets.dart';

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
    final ok = await AppDialog.confirm(
      context,
      title: 'Unirte a ${m.organizationName}',
      message: 'Como ${orgRoleLabel(m.role).toLowerCase()}'
          '${m.planName == null ? '' : ' usarás el plan ${m.planName} de la entidad sin costo'}. '
          'Autorizas que ${m.organizationName} vea tu rendimiento: evaluaciones, estadísticas y sesiones. '
          'Puedes salir cuando quieras y dejará de verlo.',
      confirmLabel: 'Aceptar',
      icon: Icons.verified_user_outlined,
    );
    if (ok) await _apply(_service.accept(m.memberId), m.memberId, 'Ya eres parte de ${m.organizationName}.');
  }

  Future<void> _leave(MyOrgMembership m) async {
    final ok = await AppDialog.confirm(
      context,
      title: 'Salir de ${m.organizationName}',
      message: 'Dejará de ver tu rendimiento, sales de sus equipos y vuelves a tu plan propio. Tus datos siguen siendo tuyos.',
      confirmLabel: 'Salir',
      icon: Icons.logout_rounded,
    );
    if (ok) await _apply(_service.leave(m.organizationId), m.memberId, 'Saliste de ${m.organizationName}.');
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: const Text('Mis entidades', style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.titleSm)),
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
                  'Federaciones, ligas y clubes pueden invitarte. Al unirte usas su plan y ven tu rendimiento.',
                  style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary),
                ),
                if (d.invitations.isNotEmpty) ...[
                  const EntitySectionTitle('Invitaciones'),
                  for (final m in d.invitations) _invitation(m),
                ],
                const EntitySectionTitle('Mis entidades'),
                if (d.memberships.isEmpty)
                  const EntityEmpty(
                    icon: Icons.account_balance_outlined,
                    title: 'No perteneces a ninguna entidad',
                    text: 'Cuando una federación, liga o club te invite, aparecerá aquí.',
                    compact: true,
                  ),
                for (final m in d.memberships)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.s8),
                    child: EntityCard(
                      child: EntityListTile(
                        leading: EntityAvatar(text: m.organizationName, image: m.organizationLogo),
                        title: m.organizationName,
                        subtitle: '${orgKindLabel(m.kind)} · ${orgRoleLabel(m.role)}'
                            '${m.planName == null ? '' : ' · plan ${m.planName}'}'
                            '${m.joinedAt == null ? '' : ' · desde ${entityDate(m.joinedAt!)}'}',
                        trailing: TextButton(
                          onPressed: _busy == null ? () => _leave(m) : null,
                          style: TextButton.styleFrom(foregroundColor: AppColors.error),
                          child: const Text('Salir'),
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
              subtitle: '${orgKindLabel(m.kind)} · te invita como ${orgRoleLabel(m.role).toLowerCase()}'
                  '${m.invitedBy == null || m.invitedBy!.isEmpty ? '' : ' · ${m.invitedBy}'}'
                  '${m.teamName == null ? '' : ' · equipo ${m.teamName}'}',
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
                  'Al aceptar${m.planName == null ? '' : ' usas el plan ${m.planName} sin costo y'} la entidad ve tu rendimiento '
                      '(evaluaciones, estadísticas y sesiones). Puedes salir cuando quieras.',
            ),
            Row(children: [
              Expanded(
                child: AppButton.secondary(
                  onPressed: _busy == null
                      ? () => _apply(_service.decline(m.memberId), m.memberId, 'Invitación rechazada.')
                      : null,
                  expand: true,
                  child: const Text('Rechazar'),
                ),
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: AppButton.primary(
                  onPressed: _busy == null && m.cannotAcceptReason == null ? () => _accept(m) : null,
                  loading: _busy == m.memberId,
                  expand: true,
                  child: const Text('Aceptar'),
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
      title: pending.length == 1 ? '${first.organizationName} te invita' : 'Tienes ${pending.length} invitaciones',
      message: pending.length == 1
          ? 'Te invitaron como ${orgRoleLabel(first.role).toLowerCase()}. Revisa la invitación para aceptarla o rechazarla.'
          : 'Federaciones, ligas o clubes te invitaron a unirte. Revísalas para aceptarlas o rechazarlas.',
      confirmLabel: 'Ver invitación',
      cancelLabel: 'Más tarde',
      icon: Icons.account_balance_outlined,
    );
    if (open && context.mounted) {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyOrganizationsScreen()));
    }
  }
}
