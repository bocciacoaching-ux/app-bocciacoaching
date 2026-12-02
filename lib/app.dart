import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';
import 'core/theme/app_theme.dart';
import 'core/routes/app_pages.dart';
import 'core/routes/app_routes.dart';
import 'core/constants/app_constants.dart';
import 'core/network/app_messenger.dart';
import 'modules/wellness/wellness_gate.dart';

/// Widget raíz de la aplicación — usa GetMaterialApp.
/// Las pantallas existentes siguen usando Navigator estándar,
/// que es compatible con GetMaterialApp.
class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      // Permite mostrar avisos (403, 429, sesion expirada) desde la capa HTTP.
      scaffoldMessengerKey: AppMessenger.key,
      // Al volver a primer plano en otro dia, vuelve a aplicar el gate de
      // bienestar del atleta.
      builder: (context, child) =>
          WellnessLifecycleWatcher(child: child ?? const SizedBox.shrink()),
      theme: AppTheme.light,
      initialRoute: AppRoutes.splash,
      getPages: AppPages.pages,
      // Una URL desconocida (o escrita a mano en web) pasa por el splash,
      // que valida la sesion y lleva al dashboard o al login.
      unknownRoute: AppPages.unknown,
      defaultTransition: Transition.cupertino,
      locale: const Locale('es', 'ES'),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('es', 'ES'),
        Locale('en', 'US'),
      ],
    );
  }
}
