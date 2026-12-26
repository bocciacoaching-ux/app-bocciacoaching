import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_constants.dart';
import '../../../data/providers/session_provider.dart';
import '../help/help_guide_detail_screen.dart';
import '../help/help_guides_data.dart';
import '../help/help_guides_screen.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../core/services/support_ticket_service.dart';
import 'support/my_tickets_screen.dart';
import 'support/support_flow.dart';

import '../../../shared/widgets/app_notice.dart';
import '../../../core/theme/app_dimens.dart';
class HelpSupportScreen extends StatefulWidget {
  const HelpSupportScreen({super.key});

  @override
  State<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

class _HelpSupportScreenState extends State<HelpSupportScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _fadeIn;
  late final Animation<Offset> _slideUp;

  // Tickets recientes, aquí mismo (sin entrar a "Mis tickets").
  List<SupportTicketSummary> _recent = const [];
  int _ticketTotal = 0;
  bool _ticketsLoading = true;

  // Guías de uso y preguntas frecuentes: vienen de assets/help/guias.json.
  final Future<HelpContent> _help = HelpGuidesRepository.instance.load();

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeIn = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _slideUp = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _animController.forward();
    _loadTickets();
  }

  Future<void> _loadTickets() async {
    final r = await SupportTicketService.instance.mine(page: 1);
    if (!mounted) return;
    setState(() {
      _ticketsLoading = false;
      if (r.ok) {
        _recent = r.data!.items.take(3).toList();
        _ticketTotal = r.data!.totalItems;
      }
    });
  }

  Future<void> _report() async {
    await SupportFlow.reportAndOpen(context);
    if (mounted) _loadTickets();
  }

  Future<void> _openTicket(String id) async {
    await SupportFlow.open(context, id);
    if (mounted) _loadTickets();
  }

  Future<void> _allTickets() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyTicketsScreen()));
    if (mounted) _loadTickets();
  }

  /// Reportar una falla (formulario encima) + los últimos tickets con acceso directo.
  List<Widget> _supportSection() {
    final waiting = _recent.where((t) => t.status == 'EsperandoUsuario').length;
    return [
      _contactCard(
        icon: Symbols.bug_report_rounded,
        iconColor: AppColors.error,
        title: 'helpSupport.reportarFalla'.tr,
        subtitle: 'helpSupport.cuentanosPasoAdjuntaCapturas'.tr,
        onTap: _report,
      ),
      const SizedBox(height: AppSpace.s16),
      Row(
        children: [
          Expanded(
            child: Text(
              waiting > 0
                  ? (waiting == 1 ? 'hs.ticketsEspera1' : 'hs.ticketsEsperanN').trParams({'a': '$waiting'})
                  : 'helpSupport.misTickets'.tr,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: AppType.body,
                color: waiting > 0 ? AppColors.warning : AppColors.textPrimary,
              ),
            ),
          ),
          if (_ticketTotal > 0)
            TextButton(
              onPressed: _allTickets,
              child: Text(_ticketTotal > _recent.length ? 'helpSupport.verTodos'.trParams({'a': '$_ticketTotal'}) : 'tablero.verTodos'.tr),
            ),
        ],
      ),
      const SizedBox(height: AppSpace.s6),
      if (_ticketsLoading)
        const Padding(
          padding: EdgeInsets.all(AppSpace.s16),
          child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))),
        )
      else if (_recent.isEmpty)
        Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpace.s8),
          child: Text('helpSupport.aunNoTienesTickets'.tr,
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, height: 1.4)),
        )
      else
        for (final t in _recent) ...[
          TicketSummaryCard(ticket: t, onTap: () => _openTicket(t.ticketId)),
          const SizedBox(height: AppSpace.s8),
        ],
    ];
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      maxContentWidth: AppContentWidth.compact,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        scrolledUnderElevation: 1,
        shadowColor: AppColors.border,
        leading: IconButton(tooltip: 'bn.volver'.tr,
          icon: const Icon(Symbols.arrow_back_ios_new_rounded, size: 18),
          color: AppColors.textSecondary,
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'perfil.ayuda'.tr,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: AppType.bodyLg,
          ),
        ),
      ),
      body: FadeTransition(
        opacity: _fadeIn,
        child: SlideTransition(
          position: _slideUp,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
                AppSpace.s16, AppSpace.s20, AppSpace.s16, AppSpace.s20 + MediaQuery.of(context).padding.bottom),
            children: [
              // ── Tickets de soporte ───────────────────────────────────
              _sectionTitle('helpSupport.soporteTecnico'.tr),
              const SizedBox(height: AppSpace.s12),
              ..._supportSection(),
              const SizedBox(height: AppSpace.s16),

              // ── Contacto rápido ──────────────────────────────────────
              _sectionTitle('helpSupport.contactarSoporte'.tr),
              const SizedBox(height: AppSpace.s12),
              _contactCard(
                icon: Symbols.chat_bubble_outline_rounded,
                iconColor: AppColors.primary,
                title: 'helpSupport.chatVivo'.tr,
                subtitle: 'helpSupport.lunesViernes800'.tr,
                onTap: () => _showComingSoon(context),
              ),
              const SizedBox(height: AppSpace.s12),
              _contactCard(
                icon: Symbols.email_rounded,
                iconColor: AppColors.chart6,
                title: 'editProfile.correoElectronico'.tr,
                subtitle: 'soporte@bocciacoaching.com',
                onTap: () => _showComingSoon(context),
              ),
              const SizedBox(height: AppSpace.s12),
              _contactCard(
                icon: Symbols.phone_rounded,
                iconColor: AppColors.primary,
                title: 'pf.telefono'.tr,
                subtitle: '+1 800 123 4567',
                onTap: () => _showComingSoon(context),
              ),
              const SizedBox(height: AppSpace.s24),

              // ── Tutoriales ───────────────────────────────────────────
              _sectionTitle('helpSupport.tutorialesGuias'.tr),
              const SizedBox(height: AppSpace.s12),
              ..._guidesSection(),
              const SizedBox(height: AppSpace.s24),

              // ── Preguntas frecuentes ─────────────────────────────────
              _sectionTitle('helpSupport.preguntasFrecuentes'.tr),
              const SizedBox(height: AppSpace.s12),
              FutureBuilder<HelpContent>(
                future: _help,
                builder: (context, snap) => Column(
                  children: [
                    for (final f in snap.data?.faqs ?? const <HelpFaq>[])
                      _FaqTile(item: _FaqItem(question: f.question, answer: f.answer.replaceAll('**', ''))),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.s24),

              // ── Versión de la app ────────────────────────────────────
              Center(
                child: Column(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.primary10,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Icon(Symbols.sports_rounded,
                          color: AppColors.primary, size: 26),
                    ),
                    const SizedBox(height: AppSpace.s8),
                    Text(
                      'helpSupport.bocciaCoachingApp'.tr,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                        fontSize: AppType.bodySm,
                      ),
                    ),
                    const SizedBox(height: AppSpace.s2),
                    Text(
                      'helpSupport.version100'.tr,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: AppType.label,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Guías de uso ──────────────────────────────────────────────────

  /// Guías destacadas según el rol, la lista completa y el manual en PDF.
  List<Widget> _guidesSection() {
    final isAthlete = context.read<SessionProvider>().session?.isAthlete ?? false;
    final featured = isAthlete
        ? const ['unirse-equipo', 'realizar-sesion', 'ver-evaluaciones']
        : const ['agregar-atletas', 'crear-sesiones', 'crear-evaluacion'];
    return [
      _contactCard(
        icon: Symbols.menu_book_rounded,
        iconColor: AppColors.primary,
        title: 'helpSupport.guiasUso'.tr,
        subtitle: isAthlete
            ? 'helpSupport.pasoPasoUnirteEquipo'.tr
            : 'helpSupport.pasoPasoCrearEquipo'.tr,
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HelpGuidesScreen())),
      ),
      FutureBuilder<HelpContent>(
        future: _help,
        builder: (context, snap) {
          final content = snap.data;
          if (content == null) return const SizedBox.shrink();
          return Column(children: [
            for (final id in featured)
              if (content.byId(id) case final g?)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.s12),
                  child: _tutorialCard(
                    icon: g.icon,
                    iconColor: AppColors.chart4,
                    title: g.title,
                    duration: '${g.minutes} min',
                    onTap: () =>
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => HelpGuideDetailScreen(guide: g))),
                  ),
                ),
          ]);
        },
      ),
      const SizedBox(height: AppSpace.s12),
      _tutorialCard(
        icon: Symbols.picture_as_pdf_rounded,
        iconColor: AppColors.chart2,
        title: 'helpSupport.manualUsuarioCompletoPdf'.tr,
        duration: 'hx.abrir'.tr,
        onTap: _openManual,
      ),
    ];
  }

  Future<void> _openManual() async {
    final ok = await launchUrl(Uri.parse(AppConstants.userManualUrl), mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      AppNotice.error(context, 'helpSupport.noPudoAbrirManual'.tr);
    }
  }

  // ── Helpers de UI ─────────────────────────────────────────────────

  Widget _sectionTitle(String text) {
    return Text(
      text,
      style: TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: AppType.body,
        color: AppColors.textPrimary,
      ),
    );
  }

  Widget _contactCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return _AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: iconColor.withAlpha((0.12 * 255).round()),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Center(child: Icon(icon, color: iconColor, size: 22)),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: AppType.body,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: AppSpace.s2),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: AppType.label,
                  ),
                ),
              ],
            ),
          ),
          Icon(Symbols.arrow_forward_ios_rounded,
              size: 14, color: AppColors.iconMuted),
        ],
      ),
    );
  }

  Widget _tutorialCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String duration,
    required VoidCallback onTap,
  }) {
    return _AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: iconColor.withAlpha((0.12 * 255).round()),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Center(child: Icon(icon, color: iconColor, size: 22)),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: AppType.body,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
            decoration: BoxDecoration(
              color: AppColors.primary10,
              borderRadius: BorderRadius.circular(AppRadius.xl),
            ),
            child: Text(
              duration,
              style: TextStyle(
                fontSize: AppType.caption,
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showComingSoon(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      AppNotice.snackBar('privacySecurity.proximamenteDisponible'.tr),
    );
  }
}

// ── FAQ Tile con expansión ────────────────────────────────────────────

class _FaqItem {
  final String question;
  final String answer;
  const _FaqItem({required this.question, required this.answer});
}

class _FaqTile extends StatefulWidget {
  final _FaqItem item;
  const _FaqTile({required this.item});

  @override
  State<_FaqTile> createState() => _FaqTileState();
}

class _FaqTileState extends State<_FaqTile>
    with SingleTickerProviderStateMixin {
  bool _expanded = false;
  late final AnimationController _ctrl;
  late final Animation<double> _rotation;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _rotation = Tween<double>(begin: 0, end: 0.5).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() => _expanded = !_expanded);
    _expanded ? _ctrl.forward() : _ctrl.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s8),
      child: _AppCard(
        onTap: _toggle,
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpace.s16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(Symbols.help_rounded,
                        color: AppColors.primary, size: 18),
                  ),
                  const SizedBox(width: AppSpace.s12),
                  Expanded(
                    child: Text(
                      widget.item.question,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: AppType.bodySm,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.s8),
                  RotationTransition(
                    turns: _rotation,
                    child: Icon(Symbols.keyboard_arrow_down_rounded,
                        color: AppColors.iconMuted, size: 20),
                  ),
                ],
              ),
            ),
            AnimatedCrossFade(
              firstChild: const SizedBox.shrink(),
              secondChild: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(AppSpace.s48, 0, AppSpace.s16, AppSpace.s16),
                child: Text(
                  widget.item.answer,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: AppType.bodySm,
                    height: 1.5,
                  ),
                ),
              ),
              crossFadeState: _expanded
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              duration: const Duration(milliseconds: 250),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Tarjeta genérica reutilizable ─────────────────────────────────────

class _AppCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;

  const _AppCard({required this.child, this.onTap, this.padding});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          padding: padding ?? const EdgeInsets.all(AppSpace.s16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            boxShadow: AppShadow.sm,
          ),
          child: child,
        ),
      ),
    );
  }
}
