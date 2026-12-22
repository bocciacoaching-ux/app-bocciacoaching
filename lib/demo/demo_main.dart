// MODO DEMO — solo para la vista previa local. No se versiona.
// Arranca la app sin Firebase y con una API simulada (ver mock_api.dart).
import 'dart:async';

import '../core/i18n/app_translations.dart';
import '../core/i18n/language_controller.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/app_constants.dart';
import '../core/network/api_client.dart';
import '../core/network/app_messenger.dart';
import '../core/network/http_logger.dart';
import '../core/routes/app_pages.dart';
import '../core/routes/app_routes.dart';
import '../core/services/auth_service.dart';
import '../core/services/google_auth_service.dart';
import '../core/services/storage_service.dart';
import '../core/services/time_zone_service.dart';
import '../core/theme/theme_controller.dart';
import '../core/theme/app_theme.dart';
import '../data/providers/athlete_session_provider.dart';
import '../data/providers/direction_test_provider.dart';
import '../data/providers/feature_provider.dart';
import '../data/providers/force_test_provider.dart';
import '../data/providers/macrocycle_provider.dart';
import '../data/providers/microcycle_type_provider.dart';
import '../data/providers/notification_provider.dart';
import '../data/providers/onboarding_provider.dart';
import '../data/providers/saremas_provider.dart';
import '../data/providers/session_provider.dart';
import '../data/providers/statistics_provider.dart';
import '../data/providers/team_provider.dart';
import '../data/providers/training_session_provider.dart';
import '../data/providers/wellness_provider.dart';
import '../modules/auth/views/login_screen.dart';
import '../modules/wellness/wellness_gate.dart';
import 'mock_api.dart';

class _FakeFirebaseAuth implements fb.FirebaseAuth {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('Google no está disponible en el modo demo.');
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  HttpLogger.client = MockApiClient();

  // En la demo el carrusel de bienvenida se muestra en cada inicio de sesión.
  final prefs = await SharedPreferences.getInstance();
  for (final k in prefs.getKeys().where((k) => k.startsWith('onboarding.introSeen.'))) {
    await prefs.remove(k);
  }

  // Igual que main(): datos del usuario antes de restaurar los tokens.
  final sessionProvider = SessionProvider();
  await sessionProvider.loadSession();

  final storage = StorageService();
  await storage.init();
  Get.put(storage, permanent: true);
  Get.put(ApiClient(), permanent: true);
  await AuthService.instance.init();
  await TimeZoneService.instance.init();

  // Funcionalidades por plan (igual que main()).
  final featureProvider = FeatureProvider();
  unawaited(AuthService.ready.then((_) => featureProvider.load()));

  final pages = AppPages.pages.map((p) {
    if (p.name != AppRoutes.login) return p;
    return GetPage(
      name: p.name,
      page: () => LoginScreen(
        googleAuthService: GoogleAuthService(
          firebaseAuth: _FakeFirebaseAuth(),
          googleSignIn: GoogleSignIn(),
        ),
      ),
    );
  }).toList();

  await ThemeController.instance.init();
  await LanguageController.instance.init();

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
      child: ListenableBuilder(
        listenable: Listenable.merge([ThemeController.instance, LanguageController.instance]),
        builder: (context, _) => GetMaterialApp(
        title: '${AppConstants.appName} (demo)',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: AppMessenger.key,
        theme: AppTheme.light,
        initialRoute: AppRoutes.splash,
        getPages: pages,
        unknownRoute: AppPages.unknown,
        defaultTransition: Transition.cupertino,
        translations: AppTranslations(),
        locale: LanguageController.instance.locale,
        fallbackLocale: const Locale('es'),
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('es', 'ES'), Locale('en', 'US'), Locale('pt', 'BR')],
        // Igual que la app real (gate de bienestar) + cinta DEMO.
        builder: (context, child) => Banner(
          message: 'DEMO',
          location: BannerLocation.topEnd,
          child: WellnessLifecycleWatcher(child: child ?? const SizedBox()),
        ),
      ),
      ),
    ),
  );
}
