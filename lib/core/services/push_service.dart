import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../data/providers/notification_provider.dart';
import '../../firebase_options.dart';
import '../../shared/widgets/notification_ui.dart';
import '../../shared/widgets/notifications_bottom_sheet.dart';
import '../constants/app_config.dart';
import '../network/app_messenger.dart';
import '../network/http_logger.dart';
import 'auth_service.dart';
import 'time_zone_service.dart';
import '../i18n/language_controller.dart';

/// Mensajes que llegan con la app cerrada o en segundo plano (Android/iOS).
/// El sistema muestra la notificación solo; aquí no hay nada más que hacer.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

/// Notificaciones push con Firebase Cloud Messaging.
///
/// - Al iniciar sesión pide permiso, obtiene el token del dispositivo (en web
///   con la llave VAPID) y lo registra en `POST /v1/me/push-tokens`.
/// - Antes de cerrar sesión borra el token del servidor y del dispositivo.
/// - Con la app abierta muestra el aviso dentro de la app y actualiza la campana.
abstract final class PushService {
  /// Llave pública VAPID de Firebase → Cloud Messaging → Certificados push web.
  /// Se puede cambiar sin tocar el código con `--dart-define=FCM_VAPID_KEY=...`.
  static const String vapidKey = String.fromEnvironment(
    'FCM_VAPID_KEY',
    defaultValue: 'BIylC_A1KCerkA5RdiYq4HFVBQ3rQTNylSo33AhJEOIsKIwuvvuA3522aMVwNLH6XPg_2cRcfzZ7AXZaWe7MF-E',
  );

  static bool _started = false;
  static String? _token;
  static StreamSubscription<String>? _refreshSub;

  static String get _base => '${AppConfig.baseUrl}/v1/me/push-tokens';

  static String get _platform {
    if (kIsWeb) return 'web';
    return defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
  }

  /// Se llama una vez en `main()`, después de `Firebase.initializeApp`.
  static void start() {
    if (_started) return;
    _started = true;
    try {
      if (!kIsWeb) FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      FirebaseMessaging.onMessage.listen(_onForeground);
      // Al tocar la notificación: abre la pantalla a la que pertenece (o la
      // campana si no tiene destino).
      FirebaseMessaging.onMessageOpenedApp.listen(_openFromMessage);
      unawaited(FirebaseMessaging.instance.getInitialMessage().then((m) {
        // App abierta desde la notificación: se espera a que pase el splash.
        if (m != null) Future<void>.delayed(const Duration(seconds: 3), () => _openFromMessage(m));
      }).catchError((Object _) {}));
      // Web: la notificación abre la app con el destino en la consulta.
      if (kIsWeb) _openFromLaunchUrl();

      AuthService.beforeLogout = unregister;
      AuthService.events.listen((e) {
        if (e == AuthEvent.loggedIn || e == AuthEvent.loggedInElsewhere) {
          unawaited(register());
        } else if (e == AuthEvent.loggedOut) {
          unawaited(_forgetDeviceToken());
        }
      });
      unawaited(AuthService.ready.then((_) {
        if (AuthService.instance.isAuthenticated()) return register();
      }));
    } catch (e) {
      debugPrint('Push no disponible: $e');
    }
  }

  /// Pide permiso y registra el token de este dispositivo para el usuario actual.
  static Future<void> register() async {
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(alert: true, badge: true, sound: true);
      if (settings.authorizationStatus == AuthorizationStatus.denied ||
          settings.authorizationStatus == AuthorizationStatus.notDetermined) {
        return;
      }
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        await messaging.setForegroundNotificationPresentationOptions(alert: false, badge: true, sound: true);
        // En iOS el token de FCM necesita antes el de APNs.
        for (var i = 0; i < 5 && await messaging.getAPNSToken() == null; i++) {
          await Future<void>.delayed(const Duration(seconds: 1));
        }
      }
      final token = await messaging.getToken(vapidKey: kIsWeb ? vapidKey : null);
      if (token == null || token.isEmpty) return;
      await _send(token);

      await _refreshSub?.cancel();
      _refreshSub = messaging.onTokenRefresh.listen((t) => unawaited(_send(t)));
    } catch (e) {
      debugPrint('No se pudo registrar el dispositivo para push: $e');
    }
  }

  static Future<void> _send(String token) async {
    if (!AuthService.instance.isAuthenticated()) return;
    final res = await HttpLogger.post(
      Uri.parse(_base),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({
        'token': token,
        'platform': _platform,
        // Zona horaria del dispositivo: la API la usa para los recordatorios.
        'timeZone': TimeZoneService.instance.timeZone,
        // Idioma efectivo: el servidor manda notificaciones y push en este idioma.
        'language': LanguageController.instance.code,
      }),
      showErrorNotices: false,
    );
    if (res.statusCode >= 200 && res.statusCode < 300) _token = token;
  }

  /// Borra el token del servidor (antes de cerrar sesión: aún hay credenciales).
  static Future<void> unregister() async {
    final token = _token;
    if (token == null) return;
    try {
      await HttpLogger.delete(
        Uri.parse(_base).replace(queryParameters: {'token': token}),
        showErrorNotices: false,
      ).timeout(const Duration(seconds: 5));
    } catch (_) {}
  }

  /// Invalida el token del dispositivo: así no llegan avisos de la cuenta anterior.
  static Future<void> _forgetDeviceToken() async {
    _token = null;
    await _refreshSub?.cancel();
    _refreshSub = null;
    try {
      await FirebaseMessaging.instance.deleteToken();
    } catch (_) {}
  }

  static void _onForeground(RemoteMessage m) {
    final n = m.notification;
    final text = [n?.title, n?.body].whereType<String>().where((s) => s.isNotEmpty).join(': ');
    if (text.isNotEmpty) AppMessenger.show(text);
    _refreshBell();
  }

  /// Lee `?nid=&nk=&nr=&nt=` del enlace con que se abrió la app web y, tras
  /// el splash, abre la pantalla de la notificación.
  static void _openFromLaunchUrl() {
    final q = Uri.base.queryParameters;
    if (!q.containsKey('nt') && !q.containsKey('nk')) return;
    final data = <String, dynamic>{
      'notificationId': q['nid'],
      'kind': q['nk'],
      'referenceId': q['nr'],
      'target': q['nt'],
    };
    Future<void>.delayed(const Duration(seconds: 3), () {
      final ctx = Get.context;
      if (ctx == null || !AuthService.instance.isAuthenticated()) return;
      try {
        openNotificationFromPush(ctx, data);
      } catch (_) {}
    });
  }

  static void _openFromMessage(RemoteMessage m) {
    _refreshBell();
    final ctx = Get.context;
    if (ctx == null || !AuthService.instance.isAuthenticated()) return;
    try {
      if (openNotificationFromPush(ctx, m.data, title: m.notification?.title)) return;
    } catch (_) {}
    _openBell();
  }

  static void _openBell() {
    _refreshBell();
    final ctx = Get.context;
    if (ctx == null || !AuthService.instance.isAuthenticated()) return;
    try {
      showNotificationsBottomSheet(ctx);
    } catch (_) {}
  }

  static void _refreshBell() {
    final ctx = Get.context;
    if (ctx == null) return;
    try {
      unawaited(ctx.read<NotificationProvider>().refreshSilently());
    } catch (_) {}
  }
}
