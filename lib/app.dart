import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';
import 'core/i18n/app_translations.dart';
import 'core/i18n/language_controller.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'core/routes/app_pages.dart';
import 'core/routes/app_routes.dart';
import 'core/constants/app_constants.dart';
import 'core/network/app_messenger.dart';
import 'core/utils/menu_collapse.dart';
import 'modules/wellness/wellness_gate.dart';
import 'shared/widgets/session_bootstrap_gate.dart';

/// Widget raíz de la aplicación — usa GetMaterialApp.
/// Las pantallas existentes siguen usando Navigator estándar,
/// que es compatible con GetMaterialApp.
class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    AppTheme.registerFontLicense();
    // Se vuelve a armar el tema cuando la persona cambia claro/oscuro.
    return ListenableBuilder(
      // Tema e idioma: al cambiar cualquiera se vuelve a dibujar la app.
      listenable: Listenable.merge([ThemeController.instance, LanguageController.instance]),
      builder: (context, _) => GetMaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      // Permite mostrar avisos (403, 429, sesion expirada) desde la capa HTTP.
      scaffoldMessengerKey: AppMessenger.key,
      // Al volver a primer plano en otro dia, vuelve a aplicar el gate de
      // bienestar del atleta.
      // Al recargar en cualquier página, espera la sesión y los equipos antes de
      // construir las pantallas (si no, abrían sin equipo ni datos).
      builder: (context, child) => MenuCollapseScope(
        child: SessionBootstrapGate(
          child: WellnessLifecycleWatcher(child: child ?? const SizedBox.shrink()),
        ),
      ),
      theme: AppTheme.light,
      initialRoute: AppRoutes.splash,
      getPages: AppPages.pages,
      // Una URL desconocida (o escrita a mano en web) pasa por el splash,
      // que valida la sesion y lleva al dashboard o al login.
      unknownRoute: AppPages.unknown,
      defaultTransition: Transition.cupertino,
      // Textos propios en español, inglés y portugués ('clave'.tr).
      translations: AppTranslations(),
      locale: LanguageController.instance.locale,
      fallbackLocale: const Locale('es'),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('es', 'ES'),
        Locale('en', 'US'),
        Locale('pt', 'BR'),
      ],
      ),
    );
  }
}
