import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/auth_service.dart';
import '../../core/theme/app_colors.dart';
import '../../data/providers/session_provider.dart';
import '../../data/providers/team_provider.dart';

/// Al abrir o recargar la app (sobre todo en web, en una página distinta de
/// Inicio) los equipos solo se cargaban desde el dashboard, así que pantallas
/// como Atletas o Macrociclos abrían sin equipo y sin datos.
///
/// Este gate, solo al arrancar y solo si ya había sesión, espera a que se
/// restaure la sesión y se carguen los equipos (con el equipo elegido la última
/// vez) antes de construir las pantallas. Después no vuelve a intervenir: el
/// inicio de sesión normal sigue cargando los equipos desde el dashboard.
class SessionBootstrapGate extends StatefulWidget {
  final Widget child;
  const SessionBootstrapGate({super.key, required this.child});

  @override
  State<SessionBootstrapGate> createState() => _SessionBootstrapGateState();
}

class _SessionBootstrapGateState extends State<SessionBootstrapGate> {
  /// Solo la primera vez que se construye la app.
  static bool _done = false;
  bool _waiting = false;

  @override
  void initState() {
    super.initState();
    if (_done) return;
    final session = context.read<SessionProvider>().session;
    if (session == null) {
      _done = true;
      return;
    }
    _waiting = true;
    unawaited(_bootstrap(session.userId));
  }

  Future<void> _bootstrap(String userId) async {
    try {
      // Restaurar la sesión (refresh del token) sin bloquear más de 20 s.
      await AuthService.ready.timeout(const Duration(seconds: 20), onTimeout: () {});
      if (!mounted) return;
      if (AuthService.instance.isAuthenticated()) {
        await context
            .read<TeamProvider>()
            .ensureLoaded(userId)
            .timeout(const Duration(seconds: 25), onTimeout: () {});
      }
    } catch (_) {
      // Si falla, la app sigue: cada pantalla mostrará su propio error o reintento.
    } finally {
      _done = true;
      if (mounted) setState(() => _waiting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_waiting) return widget.child;
    return const ColoredBox(
      color: AppColors.primary,
      child: Center(
        child: SizedBox(
          width: 34,
          height: 34,
          child: CircularProgressIndicator(color: AppColors.white, strokeWidth: 3),
        ),
      ),
    );
  }
}
