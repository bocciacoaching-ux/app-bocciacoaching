import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'app.dart';
import 'core/theme/theme_controller.dart';
import 'core/utils/menu_collapse.dart';
import 'core/i18n/language_controller.dart';
import 'firebase_options.dart';
import 'core/network/api_client.dart';
import 'core/services/auth_service.dart';
import 'core/services/time_zone_service.dart';
import 'core/services/storage_service.dart';
import 'data/providers/direction_test_provider.dart';
import 'data/providers/force_test_provider.dart';
import 'data/providers/macrocycle_provider.dart';
import 'data/providers/saremas_provider.dart';
import 'data/providers/session_provider.dart';
import 'data/providers/feature_provider.dart';
import 'data/providers/team_provider.dart';
import 'data/providers/statistics_provider.dart';
import 'data/providers/training_session_provider.dart';
import 'data/providers/athlete_session_provider.dart';
import 'data/providers/onboarding_provider.dart';
import 'data/providers/notification_provider.dart';
import 'data/providers/microcycle_type_provider.dart';
import 'data/providers/wellness_provider.dart';
import 'core/services/app_update_service.dart';
import 'core/services/push_service.dart';
import 'core/offline/offline_outbox.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ── Firebase (Google Sign-In) ───────────────────────────────────
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // ── Datos del usuario: se cargan ANTES de restaurar los tokens ──
  // En web, recargar o abrir una URL (p. ej. /dashboard) no pasa por el
  // splash: si no se cargan aqui, la pantalla abre sin usuario. Se crea
  // antes de AuthService.init para no perder el evento de sesion cerrada
  // si el refresh inicial falla.
  final sessionProvider = SessionProvider();
  await sessionProvider.loadSession();

  // ── Inyección de dependencias globales (GetX) ──────────────────
  await _initServices();

  // ── Trabajo sin conexión: carga lo pendiente y lo envía cuando la app
  // abre o vuelve a primer plano con sesión restaurada.
  await OfflineOutbox.instance.load();
  unawaited(AuthService.ready.then((_) => OfflineOutbox.instance.sync()));
  WidgetsBinding.instance.addObserver(_OutboxLifecycleObserver());

  // ── Funcionalidades por plan (candados). Se recargan solas al iniciar
  // sesion; si ya habia sesion, se cargan cuando termine de restaurarse.
  final featureProvider = FeatureProvider();
  unawaited(AuthService.ready.then((_) => featureProvider.load()));

  // ── MultiProvider para compatibilidad con pantallas existentes ─
  // Tema guardado (automático, claro u oscuro) antes de la primera pantalla.
  await ThemeController.instance.init();
  // Idioma guardado (o el del dispositivo) antes de la primera pantalla.
  await LanguageController.instance.init();
  // Menú lateral contraído o expandido, como lo dejó la persona.
  await MenuCollapse.instance.init();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ForceTestProvider()),
        ChangeNotifierProvider(create: (_) => DirectionTestProvider()),
        ChangeNotifierProvider(create: (_) => SaremasProvider()),
        ChangeNotifierProvider.value(value: sessionProvider),
        ChangeNotifierProvider.value(value: featureProvider),
        ChangeNotifierProvider(create: (_) => TeamProvider()),
        ChangeNotifierProvider(create: (_) => StatisticsProvider()),
        ChangeNotifierProvider(create: (_) => MacrocycleProvider()),
        ChangeNotifierProvider(create: (_) => TrainingSessionProvider()),
        ChangeNotifierProvider(create: (_) => AthleteSessionProvider()),
        ChangeNotifierProvider(create: (_) => OnboardingProvider()),
        ChangeNotifierProvider(create: (_) => NotificationProvider()),
        ChangeNotifierProvider(create: (_) => MicrocycleTypeProvider()),
        ChangeNotifierProvider(create: (_) => WellnessProvider()),
      ],
      child: const App(),
    ),
  );

  // Web: avisa cuando hay una versión nueva desplegada (no-op en móvil).
  AppUpdateService.start();

  // Notificaciones push: registra el dispositivo al iniciar sesión.
  PushService.start();
}

/// Registra servicios globales en GetX antes de iniciar la app.
Future<void> _initServices() async {
  // Almacenamiento local
  final storage = StorageService();
  await storage.init();
  Get.put(storage, permanent: true);

  // Cliente HTTP
  Get.put(ApiClient(), permanent: true);

  // Sesion JWT (equivalente a APP_INITIALIZER): carga los tokens guardados
  // y, si el access token falta o expiro pero el refresh token sigue
  // vigente, renueva la sesion en segundo plano. El splash espera a
  // `AuthService.ready` antes de decidir a donde navegar.
  await AuthService.instance.init();

  // Zona horaria IANA del dispositivo (cabecera X-Time-Zone de bienestar).
  await TimeZoneService.instance.init();
}

/// Reintenta enviar lo guardado sin conexión cada vez que la app vuelve a
/// primer plano (p. ej. al salir del coliseo y recuperar señal).
class _OutboxLifecycleObserver with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      OfflineOutbox.instance.sync();
    }
  }
}
