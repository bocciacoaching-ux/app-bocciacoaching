import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import '../../data/providers/session_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/features/feature_keys.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/utils/menu_collapse.dart';
import '../../core/utils/menu_navigation.dart';
import '../../data/providers/feature_provider.dart';
import 'feature_lock.dart';
import '../../core/utils/navigation_helper.dart';
import '../../core/routes/app_routes.dart';
import 'app_scaffold.dart' show AppDrawerScope, AppScaffold;
import 'theme_mode_selector.dart';
import 'user_avatar.dart';
import '../../modules/coach/views/double_load_screen.dart';
import '../../modules/coach/views/exercise_bank_screen.dart';
import '../../modules/coach/views/shared_with_me_screen.dart';
import '../../core/theme/app_dimens.dart';

/// Rutas que tienen entrada en el menú lateral.
enum AppDrawerRoute {
  inicio,
  comunidad,
  evaluaciones,
  atletas,
  estadisticas,
  macrociclos,
  entrenamiento,
  enVivo,
  boccias,
  disponibilidad,
  miCalendario,
  misEvaluaciones,
  entrenar,
  mapaCorporal,
  bienestar,
  logros,
  competencias,
  misCompetencias,
  ranking,
  entidadMiembros,
  entidadEquipos,
  entidadRendimiento,
  entidadPerfil,
}

/// Menú lateral compartido por todas las pantallas de la app.
///
/// Parámetros:
/// - [activeRoute]   → ítem que se muestra como activo.
/// - [teamName]      → nombre del equipo activo (para navegar a Atletas).
/// - [teamFlag]      → bandera del equipo activo.
/// - [onHomeSelected] → callback opcional para cuando se selecciona Inicio;
///                      útil en el Dashboard, que maneja su propia navegación
///                      interna (índice de tab).
/// - [onEvaluationsSelected] → igual que el anterior para Evaluaciones.
class AppDrawer extends StatelessWidget {
  final AppDrawerRoute activeRoute;
  final String teamName;
  final String teamFlag;
  final VoidCallback? onHomeSelected;
  final VoidCallback? onEvaluationsSelected;
  final VoidCallback? onCalendarSelected;

  /// Entidad: secciones de su inicio (0 Inicio, 1 Miembros, 2 Equipos, 3 Rendimiento, 4 Perfil).
  final ValueChanged<int>? onEntitySection;

  const AppDrawer({
    super.key,
    required this.activeRoute,
    this.teamName = 'Sin equipo',
    this.teamFlag = '',
    this.onHomeSelected,
    this.onEvaluationsSelected,
    this.onCalendarSelected,
    this.onEntitySection,
  });

  /// Cierra el menu si se muestra como cajon modal. Cuando esta fijo al
  /// lado del contenido (escritorio) no hay nada que cerrar.
  static void _close(BuildContext context) {
    if (!AppDrawerScope.isEmbedded(context)) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final embedded = AppDrawerScope.isEmbedded(context);
    final collapsed = AppDrawerScope.isCollapsed(context);
    return Drawer(
      backgroundColor: AppColors.surface,
      width: embedded ? double.infinity : null,
      elevation: embedded ? 0 : null,
      shape: embedded ? RoundedRectangleBorder() : null,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Header con logo y botón de cierre (o de contraer) ───────
            if (collapsed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
                child: Column(children: [
                  // Isotipo a color (fondo, rayo y ave), como en el logo del menú abierto.
                  Image.asset('assets/images/isotipo-color.png',
                      semanticLabel: 'Boccia Coaching', height: 36, width: 36, fit: BoxFit.contain),
                  const SizedBox(height: AppSpace.s4),
                  const _CollapseButton(collapsed: true),
                ]),
              )
            else
            Container(
              padding: EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s20, AppSpace.s12, AppSpace.s20),
              color: AppColors.surface,
              child: Row(
                children: [
                  Expanded(
                    // En modo oscuro va la versión crema oficial del logo (pintar
                    // el PNG de un solo color tapaba el rayo del isotipo).
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: AppColors.isDark
                          ? SvgPicture.asset('assets/images/isologo-h-crema.svg',
                              semanticsLabel: 'Boccia Coaching', height: 40, fit: BoxFit.contain)
                          : Image.asset('assets/images/isologo-horizontal.png',
                              semanticLabel: 'Boccia Coaching', height: 40, fit: BoxFit.contain),
                    ),
                  ),
                  if (!embedded)
                    IconButton(
                      onPressed: () => _close(context),
                      icon: Icon(Symbols.close_rounded,
                          color: AppColors.iconMuted, size: 22),
                      tooltip: 'nav.cerrarMenu'.tr,
                    )
                  else
                    const _CollapseButton(collapsed: false),
                ],
              ),
            ),
            // Acento de color en la parte inferior del header
            Container(height: 3, color: AppColors.primaryFill),

            // ── Navegación principal ────────────────────────────────────
            Expanded(
              child: Builder(
                builder: (ctx) {
                  final session = ctx.watch<SessionProvider>().session;
                  final isAthlete = session?.isAthlete ?? false;
                  if (session?.isEntity ?? false) return _entityMenu(context);
                  if (session?.isBiomedical ?? false) return _biomedMenu(context);

                  return SingleChildScrollView(
                    padding: EdgeInsets.only(top: AppSpace.s16, bottom: AppSpace.s16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // — Sección principal
                        _sectionLabel('nav.secPrincipal'.tr),
                        _item(
                          context,
                          icon: Symbols.home_rounded,
                          activeIcon: Symbols.home_rounded,
                          label: 'menu.inicio'.tr,
                          active: activeRoute == AppDrawerRoute.inicio,
                          onTap: () {
                            _close(context);
                            if (onHomeSelected != null) {
                              onHomeSelected!();
                            } else {
                              MenuNavigation.go(context,
                                  NavigationHelper.dashboardRoute(context));
                            }
                          },
                        ),
                        // Comunidad: feed para atletas y entrenadores.
                        _item(
                          context,
                          icon: Symbols.forum_rounded,
                          activeIcon: Symbols.forum_rounded,
                          label: 'menu.comunidad'.tr,
                          active: activeRoute == AppDrawerRoute.comunidad,
                          onTap: () {
                            _close(context);
                            if (activeRoute != AppDrawerRoute.comunidad) {
                              MenuNavigation.go(context, AppRoutes.community);
                            }
                          },
                        ),
                        // Atleta ve "Mi Calendario" en vez de "Evaluaciones"
                        if (isAthlete)
                          _item(
                            context,
                            icon: Symbols.calendar_month_rounded,
                            activeIcon: Symbols.calendar_month_rounded,
                            label: 'menu.miCalendario'.tr,
                            featureKey: FeatureKeys.athleteCalendar,
                            active: activeRoute == AppDrawerRoute.miCalendario,
                            onTap: () {
                              _close(context);
                              if (onCalendarSelected != null) {
                                onCalendarSelected!();
                              } else {
                                // Mi Calendario es la 2.a pestaña del
                                // dashboard del deportista.
                                MenuNavigation.go(
                                    context, AppRoutes.athleteDashboard,
                                    arguments: DashboardTab.secondary);
                              }
                            },
                          ),
                        // Atleta: modo entrenamiento con racha.
                        if (isAthlete)
                          _item(
                            context,
                            icon: Symbols.local_fire_department_rounded,
                            activeIcon: Symbols.local_fire_department_rounded,
                            label: 'menu.entrenar'.tr,
                            featureKey: FeatureKeys.athleteCalendar,
                            active: activeRoute == AppDrawerRoute.entrenar,
                            onTap: () {
                              _close(context);
                              if (activeRoute != AppDrawerRoute.entrenar) {
                                MenuNavigation.go(context, AppRoutes.athleteTraining);
                              }
                            },
                          ),
                        // Atleta: sus resultados (no crea evaluaciones).
                        if (isAthlete)
                          _item(
                            context,
                            icon: Symbols.insights_rounded,
                            activeIcon: Symbols.insights_rounded,
                            label: 'menu.misEvaluaciones'.tr,
                            active: activeRoute == AppDrawerRoute.misEvaluaciones,
                            onTap: () {
                              _close(context);
                              if (activeRoute != AppDrawerRoute.misEvaluaciones) {
                                MenuNavigation.go(context, AppRoutes.myEvaluations);
                              }
                            },
                          ),
                        // Coach ve "Evaluaciones" (salvo que las tres estén apagadas).
                        if (!isAthlete && !_allHidden(context, const [
                          FeatureKeys.coachEvalStrength,
                          FeatureKeys.coachEvalDirection,
                          FeatureKeys.coachEvalSaremas,
                        ]))
                          _item(
                            context,
                            icon: Symbols.assignment_rounded,
                            activeIcon: Symbols.assignment_rounded,
                            label: 'menu.evaluaciones'.tr,
                            active: activeRoute == AppDrawerRoute.evaluaciones,
                            onTap: () {
                              _close(context);
                              if (onEvaluationsSelected != null) {
                                onEvaluationsSelected!();
                              } else {
                                // Evaluaciones es la 2.a pestaña del
                                // dashboard del entrenador.
                                MenuNavigation.go(context, AppRoutes.dashboard,
                                    arguments: DashboardTab.secondary);
                              }
                            },
                          ),
                        // Solo coach puede ver "Atletas"
                        if (!isAthlete)
                          _item(
                            context,
                            icon: Symbols.group_rounded,
                            activeIcon: Symbols.group_rounded,
                            label: 'menu.atletas'.tr,
                            featureKey: FeatureKeys.coachAthletes,
                            active: activeRoute == AppDrawerRoute.atletas,
                            onTap: () {
                              _close(context);
                              if (activeRoute != AppDrawerRoute.atletas) {
                                MenuNavigation.go(
                                  context,
                                  AppRoutes.athletes,
                                  arguments: {
                                    'teamName': teamName,
                                    'teamFlag': teamFlag
                                  },
                                );
                              }
                            },
                          ),

                        SizedBox(height: AppSpace.s8),
                        // — Sección análisis
                        _sectionLabel('nav.secAnalisis'.tr),
                        _item(
                          context,
                          icon: Symbols.bar_chart_rounded,
                          activeIcon: Symbols.bar_chart_rounded,
                          label: isAthlete
                              ? 'nav.misEstadisticas'.tr
                              : 'nav.estadisticas'.tr,
                          featureKey:
                              FeatureKeys.statistics(isAthlete: isAthlete),
                          active: activeRoute == AppDrawerRoute.estadisticas,
                          onTap: () {
                            _close(context);
                            if (activeRoute != AppDrawerRoute.estadisticas) {
                              MenuNavigation.go(
                                  context, AppRoutes.statistics);
                            }
                          },
                        ),
                        // Mapa corporal: oculto del menú; se usa desde el
                        // registro diario de bienestar.
                        // Bienestar: el atleta ve su historial; el
                        // entrenador, el resumen diario de su equipo.
                        _item(
                          context,
                          icon: Symbols.favorite_rounded,
                          activeIcon: Symbols.favorite_rounded,
                          label: isAthlete
                              ? 'nav.miBienestar'.tr
                              : 'nav.bienestarEquipo'.tr,
                          featureKey:
                              FeatureKeys.wellness(isAthlete: isAthlete),
                          active: activeRoute == AppDrawerRoute.bienestar,
                          onTap: () {
                            _close(context);
                            if (activeRoute != AppDrawerRoute.bienestar) {
                              MenuNavigation.go(
                                  context,
                                  isAthlete
                                      ? AppRoutes.wellnessHistory
                                      : AppRoutes.teamWellness);
                            }
                          },
                        ),

                        // Coach: competencias con convocatoria y resultados al palmarés.
                        if (!isAthlete)
                          _item(
                            context,
                            icon: Symbols.emoji_events_rounded,
                            activeIcon: Symbols.emoji_events_rounded,
                            label: 'menu.competencias'.tr,
                            featureKey: FeatureKeys.coachCompetitions,
                            active: activeRoute == AppDrawerRoute.competencias,
                            onTap: () {
                              _close(context);
                              // Desde la tabla de resultados, vuelve a la lista.
                              if (activeRoute != AppDrawerRoute.competencias ||
                                  Navigator.of(context).canPop()) {
                                MenuNavigation.go(
                                    context, AppRoutes.competitions);
                              }
                            },
                          ),

                        // Atleta: medallas y torneos con su entrenador.
                        if (isAthlete)
                          _item(
                            context,
                            icon: Symbols.emoji_events_rounded,
                            activeIcon: Symbols.emoji_events_rounded,
                            label: 'menu.misLogros'.tr,
                            featureKey: FeatureKeys.athleteAchievements,
                            active: activeRoute == AppDrawerRoute.logros,
                            onTap: () {
                              _close(context);
                              if (activeRoute != AppDrawerRoute.logros) {
                                MenuNavigation.go(
                                    context, AppRoutes.achievements);
                              }
                            },
                          ),

                        // Atleta: competencias a las que lo convocaron y sus resultados.
                        if (isAthlete)
                          _item(
                            context,
                            icon: Symbols.flag_rounded,
                            activeIcon: Symbols.flag_rounded,
                            label: 'menu.misCompetencias'.tr,
                            featureKey: FeatureKeys.athleteCompetitions,
                            active: activeRoute == AppDrawerRoute.misCompetencias,
                            onTap: () {
                              _close(context);
                              // Desde la tabla de resultados, vuelve a la lista.
                              if (activeRoute != AppDrawerRoute.misCompetencias ||
                                  Navigator.of(context).canPop()) {
                                MenuNavigation.go(
                                    context, AppRoutes.myCompetitions);
                              }
                            },
                          ),

                        // Ranking mundial y del país: mi puesto o los de mis atletas.
                        _item(
                          context,
                          icon: Symbols.leaderboard_rounded,
                          activeIcon: Symbols.leaderboard_rounded,
                          label: 'menu.ranking'.tr,
                          featureKey: FeatureKeys.ranking(isAthlete: isAthlete),
                          active: activeRoute == AppDrawerRoute.ranking,
                          onTap: () {
                            _close(context);
                            if (activeRoute != AppDrawerRoute.ranking) {
                              MenuNavigation.go(context, AppRoutes.ranking);
                            }
                          },
                        ),

                        // Atleta: días y franjas en que puede entrenar (guía para el entrenador).
                        if (isAthlete)
                          _item(
                            context,
                            icon: Symbols.event_available_rounded,
                            activeIcon: Symbols.event_available_rounded,
                            label: 'menu.misDias'.tr,
                            active: activeRoute == AppDrawerRoute.disponibilidad,
                            onTap: () {
                              _close(context);
                              if (activeRoute != AppDrawerRoute.disponibilidad) {
                                MenuNavigation.go(context, AppRoutes.availability);
                              }
                            },
                          ),

                        // Atleta (todas las categorías): ficha de sus bolas y
                        // rendimiento con cada cambio; en BC3, además, la calibración.
                        if (isAthlete)
                          _item(
                            context,
                            icon: Symbols.sports_baseball_rounded,
                            activeIcon: Symbols.sports_baseball_rounded,
                            label: 'menu.misBoccias'.tr,
                            active: activeRoute == AppDrawerRoute.boccias,
                            onTap: () {
                              _close(context);
                              if (activeRoute != AppDrawerRoute.boccias) {
                                MenuNavigation.go(
                                    context, AppRoutes.bocciaBalls);
                              }
                            },
                          ),

                        // — Sección planificación (solo coach)
                        if (!isAthlete) ...[
                          SizedBox(height: AppSpace.s8),
                          if (!_allHidden(context, const [FeatureKeys.coachMacrocycles, FeatureKeys.coachTraining]))
                            _sectionLabel('menu.secPlanificacion'.tr),
                          _item(
                            context,
                            icon: Symbols.calendar_month_rounded,
                            activeIcon: Symbols.calendar_month_rounded,
                            label: 'menu.macrociclos'.tr,
                            featureKey: FeatureKeys.coachMacrocycles,
                            active:
                                activeRoute == AppDrawerRoute.macrociclos,
                            onTap: () {
                              _close(context);
                              if (activeRoute !=
                                  AppDrawerRoute.macrociclos) {
                                MenuNavigation.go(
                                    context, AppRoutes.macrocycles);
                              }
                            },
                          ),
                          _item(
                            context,
                            icon: Symbols.fitness_center_rounded,
                            activeIcon: Symbols.fitness_center_rounded,
                            label: 'menu.entrenamiento'.tr,
                            featureKey: FeatureKeys.coachTraining,
                            active:
                                activeRoute == AppDrawerRoute.entrenamiento,
                            onTap: () {
                              _close(context);
                              if (activeRoute !=
                                  AppDrawerRoute.entrenamiento) {
                                MenuNavigation.go(
                                    context, AppRoutes.microcycleOverview);
                              }
                            },
                          ),
                          _item(
                            context,
                            icon: Symbols.sensors_rounded,
                            activeIcon: Symbols.sensors_rounded,
                            label: 'menu.enVivo'.tr,
                            featureKey: FeatureKeys.coachTraining,
                            active: activeRoute == AppDrawerRoute.enVivo,
                            onTap: () {
                              _close(context);
                              if (activeRoute != AppDrawerRoute.enVivo) {
                                MenuNavigation.go(
                                    context, AppRoutes.liveTrainings);
                              }
                            },
                          ),
                          _item(
                            context,
                            icon: Symbols.local_library_rounded,
                            activeIcon: Symbols.local_library_rounded,
                            label: 'menu.bancoEjercicios'.tr,
                            featureKey: FeatureKeys.coachTraining,
                            active: false,
                            onTap: () {
                              final nav = Navigator.of(context);
                              _close(context);
                              nav.push(MaterialPageRoute(
                                  builder: (_) => ExerciseBankScreen()));
                            },
                          ),
                          _item(
                            context,
                            icon: Symbols.shield_rounded,
                            activeIcon: Symbols.shield_rounded,
                            label: 'menu.dobleCarga'.tr,
                            featureKey: FeatureKeys.coachTraining,
                            active: false,
                            onTap: () {
                              final nav = Navigator.of(context);
                              _close(context);
                              nav.push(MaterialPageRoute(
                                  builder: (_) => DoubleLoadScreen()));
                            },
                          ),
                          _item(
                            context,
                            icon: Symbols.handshake_rounded,
                            activeIcon: Symbols.handshake_rounded,
                            label: 'menu.compartidoConmigo'.tr,
                            active: false,
                            onTap: () {
                              final nav = Navigator.of(context);
                              _close(context);
                              nav.push(MaterialPageRoute(
                                  builder: (_) => SharedWithMeScreen()));
                            },
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),

            // ── Footer: perfil del usuario y plan actual ────────────────
            // Al mostrarse el menu se revisa si cambio el plan (p. ej. lo
            // asigno un administrador desde el back office).
            _RefreshPlanOnShow(
              child: Builder(
              builder: (ctx) {
                // Con el menú fijo (escritorio) el perfil ya está en la barra
                // superior: no se repite aquí abajo.
                // El selector de tema sí queda.
                if (AppScaffold.usesPersistentDrawer(ctx)) {
                  return Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      border: Border(top: BorderSide(color: AppColors.border)),
                    ),
                    padding: EdgeInsets.symmetric(horizontal: collapsed ? AppSpace.s12 : AppSpace.s16, vertical: AppSpace.s12),
                    child: collapsed ? const _CollapsedThemeButton() : ThemeModeSelector(),
                  );
                }
                final session = ctx.watch<SessionProvider>().session;
                final planName = ctx.watch<FeatureProvider>().plan?.name;
                final fullName = session?.fullName ?? 'nav.usuario'.tr;
                final rolLabel = session != null
                    ? (session.isCoach
                        ? 'nav.entrenador'.tr
                        : session.isAthlete
                            ? 'nav.deportista'.tr
                            : 'nav.usuario'.tr)
                    : '';

                return Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    border: Border(top: BorderSide(color: AppColors.border)),
                  ),
                  padding:
                      EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                  // Tema: automático (como el dispositivo), claro u oscuro.
                  const ThemeModeSelector(),
                  SizedBox(height: AppSpace.s12),
                  InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    onTap: () {
                      _close(context);
                      Navigator.of(context).pushNamed('/profile');
                    },
                    child: Row(
                      children: [
                        UserAvatar(
                          image: session?.image,
                          name: fullName,
                          radius: 20,
                          fontSize: AppType.bodySm,
                        ),
                        SizedBox(width: AppSpace.s12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                fullName,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: AppType.bodySm,
                                  color: AppColors.textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (rolLabel.isNotEmpty || planName != null)
                                Text(
                                  [
                                    if (rolLabel.isNotEmpty) rolLabel,
                                    if (planName != null) 'nav.planN'.trParams({'plan': planName}),
                                  ].join(' · '),
                                  style: TextStyle(
                                      fontSize: AppType.caption,
                                      color: AppColors.textSecondary),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                        Icon(Symbols.arrow_forward_ios_rounded,
                            size: 13, color: AppColors.iconMuted),
                      ],
                    ),
                  ),
                    ],
                  ),
                );
              },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  /// Menú del administrador de una entidad: Inicio, Miembros, Equipos, Rendimiento y Comunidad.
  Widget _entityMenu(BuildContext context) {
    void section(int index) {
      _close(context);
      if (onEntitySection != null) {
        onEntitySection!(index);
      } else {
        MenuNavigation.go(context, AppRoutes.entityHome, arguments: DashboardTab(index));
      }
    }

    final items = [
      (Symbols.home_rounded, Symbols.home_rounded, 'menu.inicio'.tr, AppDrawerRoute.inicio),
      (Symbols.groups_2_rounded, Symbols.groups_2_rounded, 'menu.miembros'.tr, AppDrawerRoute.entidadMiembros),
      (Symbols.flag_rounded, Symbols.flag_rounded, 'menu.equipos'.tr, AppDrawerRoute.entidadEquipos),
      (Symbols.insights_rounded, Symbols.insights_rounded, 'menu.rendimiento'.tr, AppDrawerRoute.entidadRendimiento),
      (Symbols.badge_rounded, Symbols.badge_rounded, 'menu.perfilEntidad'.tr, AppDrawerRoute.entidadPerfil),
    ];
    return SingleChildScrollView(
      padding: EdgeInsets.only(top: AppSpace.s16, bottom: AppSpace.s16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _sectionLabel('menu.secEntidad'.tr),
        for (final (i, it) in items.indexed)
          _item(context, icon: it.$1, activeIcon: it.$2, label: it.$3, active: activeRoute == it.$4, onTap: () => section(i)),
        _sectionLabel('menu.secComunidad'.tr),
        _item(
          context,
          icon: Symbols.forum_rounded,
          activeIcon: Symbols.forum_rounded,
          label: 'menu.comunidad'.tr,
          active: activeRoute == AppDrawerRoute.comunidad,
          onTap: () {
            _close(context);
            if (activeRoute != AppDrawerRoute.comunidad) MenuNavigation.go(context, AppRoutes.community);
          },
        ),
      ]),
    );
  }

  /// Menú del equipo biomédico: sus atletas y la comunidad.
  Widget _biomedMenu(BuildContext context) => SingleChildScrollView(
        padding: EdgeInsets.only(top: AppSpace.s16, bottom: AppSpace.s16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _sectionLabel('bio.secMenu'.tr),
          _item(
            context,
            icon: Symbols.health_and_safety_rounded,
            activeIcon: Symbols.health_and_safety_rounded,
            label: 'bio.misAtletas'.tr,
            active: activeRoute == AppDrawerRoute.inicio,
            onTap: () {
              _close(context);
              if (activeRoute != AppDrawerRoute.inicio) MenuNavigation.go(context, AppRoutes.biomedHome);
            },
          ),
          _sectionLabel('menu.secComunidad'.tr),
          _item(
            context,
            icon: Symbols.forum_rounded,
            activeIcon: Symbols.forum_rounded,
            label: 'menu.comunidad'.tr,
            active: activeRoute == AppDrawerRoute.comunidad,
            onTap: () {
              _close(context);
              if (activeRoute != AppDrawerRoute.comunidad) MenuNavigation.go(context, AppRoutes.community);
            },
          ),
        ]),
      );

  static Widget _sectionLabel(String label) => _SectionLabel(label);

  /// Todas apagadas para la app (back office): la opción que las agrupa sobra.
  static bool _allHidden(BuildContext context, List<String> keys) {
    final features = context.watch<FeatureProvider>();
    return keys.every(features.isHidden);
  }

  static Widget _item(
    BuildContext context, {
    required IconData icon,
    IconData? activeIcon,
    required String label,
    bool active = false,
    String? badge,
    VoidCallback? onTap,
    String? featureKey,
  }) {
    // Apagada para toda la app (back office): la opción no aparece.
    if (featureKey != null && context.watch<FeatureProvider>().isHidden(featureKey)) {
      return const SizedBox.shrink();
    }
    // Funcionalidad fuera del plan: candado y, al tocarla, aviso de que esta
    // bloqueada en lugar de navegar.
    final locked = featureKey != null &&
        context.watch<FeatureProvider>().isLocked(featureKey);
    if (locked) {
      onTap = () {
        _close(context);
        showUpgradeSheet(context, featureKey);
      };
    }
    final Color iconColor = active ? AppColors.primary : AppColors.iconMuted;
    final Color textColor = active ? AppColors.primary : AppColors.textPrimary;
    final IconData displayIcon =
        active && activeIcon != null ? activeIcon : icon;

    // Menú contraído: solo el ícono, con el nombre al pasar el cursor y para
    // los lectores de pantalla.
    if (AppDrawerScope.isCollapsed(context)) {
      return Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Semantics(
          button: true,
          selected: active,
          label: label,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s2),
            child: Material(
              color: active ? AppColors.primary20 : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: onTap ?? () => _close(context),
                child: SizedBox(
                  height: 46,
                  child: Stack(alignment: Alignment.center, children: [
                    Icon(displayIcon, fill: active ? 1 : 0, color: iconColor, size: 22),
                    if (locked) Positioned(right: 4, bottom: 4, child: ExcludeSemantics(child: FeatureLockIcon(size: 12))),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return InkWell(
      onTap: onTap ?? () => _close(context),
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s2),
        decoration: BoxDecoration(
          color: active ? AppColors.primary10 : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          children: [
            // Barra de acento lateral
            Container(
              width: 4,
              height: 50,
              decoration: BoxDecoration(
                color: active ? AppColors.primary : Colors.transparent,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(AppRadius.md),
                  bottomLeft: Radius.circular(AppRadius.md),
                ),
              ),
            ),
            SizedBox(width: AppSpace.s12),
            // Ícono con fondo cuando está activo
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: active ? AppColors.primary20 : Colors.transparent,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(displayIcon, fill: active ? 1 : 0, color: iconColor, size: 20),
            ),
            SizedBox(width: AppSpace.s12),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpace.s12),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: AppType.body,
                    fontWeight: active ? FontWeight.bold : FontWeight.w500,
                    color: textColor,
                  ),
                ),
              ),
            ),
            if (locked) ...[
              FeatureLockIcon(size: 14),
              SizedBox(width: AppSpace.s8),
            ],
            if (badge != null) ...[
              Container(
                margin: EdgeInsets.only(right: AppSpace.s8),
                padding: EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
                decoration: BoxDecoration(
                  color: AppColors.chart5Bg,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontSize: AppType.caption,
                    fontWeight: FontWeight.bold,
                    color: AppColors.chart5Text,
                  ),
                ),
              ),
            ] else if (!active) ...[
              Padding(
                padding: EdgeInsets.only(right: AppSpace.s12),
                child: Icon(Symbols.arrow_forward_ios_rounded,
                    size: 12, color: AppColors.iconMuted),
              ),
            ] else ...[
              Padding(
                padding: EdgeInsets.only(right: AppSpace.s12),
                child: Icon(Symbols.circle_rounded, fill: 1, size: 8, color: AppColors.primary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel(this.label);

  @override
  Widget build(BuildContext context) {
    // Contraído no cabe el título: una línea separa las secciones.
    if (AppDrawerScope.isCollapsed(context)) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s20, vertical: AppSpace.s6),
        child: Divider(height: 1, color: AppColors.border),
      );
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s8, AppSpace.s16, AppSpace.s6),
      child: Text(
        label,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: AppType.caption,
          color: AppColors.textSecondary,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

/// Contrae o expande el menú fijo. Vale para todas las pantallas de la app.
class _CollapseButton extends StatelessWidget {
  final bool collapsed;
  const _CollapseButton({required this.collapsed});

  @override
  Widget build(BuildContext context) => IconButton(
        onPressed: MenuCollapse.instance.toggle,
        icon: Icon(collapsed ? Symbols.menu_rounded : Symbols.menu_open_rounded, color: AppColors.textSecondary, size: 22),
        tooltip: collapsed ? 'nav.expandirMenu'.tr : 'nav.contraerMenu'.tr,
      );
}

/// Tema con el menú contraído: un botón que abre las tres opciones.
class _CollapsedThemeButton extends StatelessWidget {
  const _CollapsedThemeButton();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: ThemeController.instance,
        builder: (context, _) {
          final mode = ThemeController.instance.mode;
          return PopupMenuButton<AppThemeMode>(
            tooltip: 'theme.semantica'.tr,
            icon: Icon(mode.icon, color: AppColors.textSecondary, size: 22),
            initialValue: mode,
            onSelected: ThemeController.instance.setMode,
            itemBuilder: (_) => [
              for (final m in AppThemeMode.values)
                PopupMenuItem(
                  value: m,
                  child: Row(children: [
                    Icon(m.icon, size: 18, color: AppColors.textSecondary),
                    const SizedBox(width: AppSpace.s12),
                    Text(themeModeLabel(m)),
                  ]),
                ),
            ],
          );
        },
      );
}

/// Refresca el plan del usuario cada vez que se muestra el menu (si los
/// datos tienen mas de un minuto), para reflejar cambios hechos desde el
/// back office.
class _RefreshPlanOnShow extends StatefulWidget {
  final Widget child;
  const _RefreshPlanOnShow({required this.child});

  @override
  State<_RefreshPlanOnShow> createState() => _RefreshPlanOnShowState();
}

class _RefreshPlanOnShowState extends State<_RefreshPlanOnShow> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context
          .read<FeatureProvider>()
          .load(maxAge: const Duration(minutes: 1));
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
