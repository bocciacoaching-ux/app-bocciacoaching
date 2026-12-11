import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_scaffold.dart';

import '../../../shared/widgets/app_notice.dart';
import '../../../core/theme/app_dimens.dart';
class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _fadeIn;
  late final Animation<Offset> _slideUp;

  // ── Ajustes globales ──
  bool _pushEnabled = true;
  bool _emailEnabled = true;
  bool _soundEnabled = true;
  bool _vibrationEnabled = true;

  // ── Categorías de notificaciones ──
  bool _trainingAlerts = true;
  bool _evaluationReminders = true;
  bool _athleteUpdates = true;
  bool _teamNews = false;
  bool _appUpdates = true;
  bool _weeklyReport = true;
  bool _systemAlerts = true;
  bool _promotions = false;

  // ── Horario silencioso ──
  bool _quietHoursEnabled = false;
  TimeOfDay _quietStart = const TimeOfDay(hour: 22, minute: 0);
  TimeOfDay _quietEnd = const TimeOfDay(hour: 7, minute: 0);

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
    _loadSettings();
  }

  static const _prefix = 'notif_pref_';

  /// Preferencias guardadas en el dispositivo.
  Future<void> _loadSettings() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    bool b(String k, bool def) => p.getBool('$_prefix$k') ?? def;
    TimeOfDay time(String k, TimeOfDay def) {
      final v = p.getInt('$_prefix$k');
      return v == null ? def : TimeOfDay(hour: v ~/ 60, minute: v % 60);
    }

    setState(() {
      _pushEnabled = b('push', _pushEnabled);
      _emailEnabled = b('email', _emailEnabled);
      _soundEnabled = b('sound', _soundEnabled);
      _vibrationEnabled = b('vibration', _vibrationEnabled);
      _trainingAlerts = b('training', _trainingAlerts);
      _evaluationReminders = b('evaluations', _evaluationReminders);
      _athleteUpdates = b('athletes', _athleteUpdates);
      _teamNews = b('team', _teamNews);
      _appUpdates = b('app', _appUpdates);
      _weeklyReport = b('weekly', _weeklyReport);
      _systemAlerts = b('system', _systemAlerts);
      _promotions = b('promotions', _promotions);
      _quietHoursEnabled = b('quiet', _quietHoursEnabled);
      _quietStart = time('quietStart', _quietStart);
      _quietEnd = time('quietEnd', _quietEnd);
    });
  }

  Future<void> _persist() async {
    final p = await SharedPreferences.getInstance();
    final values = {
      'push': _pushEnabled,
      'email': _emailEnabled,
      'sound': _soundEnabled,
      'vibration': _vibrationEnabled,
      'training': _trainingAlerts,
      'evaluations': _evaluationReminders,
      'athletes': _athleteUpdates,
      'team': _teamNews,
      'app': _appUpdates,
      'weekly': _weeklyReport,
      'system': _systemAlerts,
      'promotions': _promotions,
      'quiet': _quietHoursEnabled,
    };
    for (final e in values.entries) {
      await p.setBool('$_prefix${e.key}', e.value);
    }
    await p.setInt('${_prefix}quietStart', _quietStart.hour * 60 + _quietStart.minute);
    await p.setInt('${_prefix}quietEnd', _quietEnd.hour * 60 + _quietEnd.minute);
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  String _formatTime(TimeOfDay t) {
    final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final m = t.minute.toString().padLeft(2, '0');
    final period = t.period == DayPeriod.am ? 'AM' : 'PM';
    return '$h:$m $period';
  }

  Future<void> _pickTime({
    required TimeOfDay initial,
    required ValueChanged<TimeOfDay> onPicked,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: ColorScheme.light(
            primary: AppColors.primary,
            onSurface: AppColors.textPrimary,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) onPicked(picked);
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      maxContentWidth: AppContentWidth.compact,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        scrolledUnderElevation: 1,
        shadowColor: AppColors.border,
        leading: IconButton(tooltip: 'Volver',
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          color: AppColors.textSecondary,
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Notificaciones',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: AppType.bodyLg,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saveSettings,
            child: Text(
              'Guardar',
              style: TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.bold,
                fontSize: AppType.body,
              ),
            ),
          ),
        ],
      ),
      body: FadeTransition(
        opacity: _fadeIn,
        child: SlideTransition(
          position: _slideUp,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
                AppSpace.s16, AppSpace.s20, AppSpace.s16, AppSpace.s20 + MediaQuery.of(context).padding.bottom),
            children: [
              // ── Canales de envío ─────────────────────────────────────
              _sectionTitle('Canales de notificación'),
              const SizedBox(height: AppSpace.s12),
              _channelCard(
                icon: Icons.notifications_active_outlined,
                iconColor: AppColors.primary,
                title: 'Notificaciones push',
                subtitle: 'Alertas en tiempo real en tu dispositivo',
                value: _pushEnabled,
                onChanged: (v) => setState(() => _pushEnabled = v),
              ),
              const SizedBox(height: AppSpace.s8),
              _channelCard(
                icon: Icons.email_outlined,
                iconColor: AppColors.chart6,
                title: 'Notificaciones por correo',
                subtitle: 'Resúmenes y alertas en tu email',
                value: _emailEnabled,
                onChanged: (v) => setState(() => _emailEnabled = v),
              ),
              const SizedBox(height: AppSpace.s24),

              // ── Sonido y vibración ───────────────────────────────────
              _sectionTitle('Sonido y vibración'),
              const SizedBox(height: AppSpace.s12),
              _channelCard(
                icon: Icons.volume_up_outlined,
                iconColor: AppColors.chart2,
                title: 'Sonido',
                subtitle: 'Reproducir sonido al recibir notificaciones',
                value: _soundEnabled,
                onChanged: (v) => setState(() => _soundEnabled = v),
              ),
              const SizedBox(height: AppSpace.s8),
              _channelCard(
                icon: Icons.vibration_rounded,
                iconColor: AppColors.chart4,
                title: 'Vibración',
                subtitle: 'Vibrar al recibir notificaciones',
                value: _vibrationEnabled,
                onChanged: (v) => setState(() => _vibrationEnabled = v),
              ),
              const SizedBox(height: AppSpace.s24),

              // ── Categorías ───────────────────────────────────────────
              _sectionTitle('Tipos de notificaciones'),
              const SizedBox(height: AppSpace.s4),
              _infoText(
                  'Selecciona qué tipos de alertas deseas recibir.'),
              const SizedBox(height: AppSpace.s12),
              _categoryGroup(children: [
                _categoryRow(
                  icon: Icons.fitness_center_rounded,
                  iconColor: AppColors.success,
                  title: 'Alertas de entrenamiento',
                  subtitle: 'Sesiones completadas, ausencias y avances',
                  value: _trainingAlerts,
                  onChanged: (v) => setState(() => _trainingAlerts = v),
                ),
                _divider(),
                _categoryRow(
                  icon: Icons.assignment_outlined,
                  iconColor: AppColors.warning,
                  title: 'Recordatorios de evaluación',
                  subtitle: 'Evaluaciones programadas y pendientes',
                  value: _evaluationReminders,
                  onChanged: (v) =>
                      setState(() => _evaluationReminders = v),
                ),
                _divider(),
                _categoryRow(
                  icon: Icons.person_outline_rounded,
                  iconColor: AppColors.chart6,
                  title: 'Actualizaciones de deportistas',
                  subtitle: 'Cambios en perfiles y logros alcanzados',
                  value: _athleteUpdates,
                  onChanged: (v) => setState(() => _athleteUpdates = v),
                ),
                _divider(),
                _categoryRow(
                  icon: Icons.group_outlined,
                  iconColor: AppColors.chart3,
                  title: 'Noticias del equipo',
                  subtitle: 'Cambios en equipos y convocatorias',
                  value: _teamNews,
                  onChanged: (v) => setState(() => _teamNews = v),
                ),
                _divider(),
                _categoryRow(
                  icon: Icons.bar_chart_rounded,
                  iconColor: AppColors.chart2,
                  title: 'Reporte semanal',
                  subtitle: 'Resumen de rendimiento cada lunes',
                  value: _weeklyReport,
                  onChanged: (v) => setState(() => _weeklyReport = v),
                ),
                _divider(),
                _categoryRow(
                  icon: Icons.system_update_outlined,
                  iconColor: AppColors.iconMuted,
                  title: 'Actualizaciones de la app',
                  subtitle: 'Nuevas funciones y correcciones',
                  value: _appUpdates,
                  onChanged: (v) => setState(() => _appUpdates = v),
                ),
                _divider(),
                _categoryRow(
                  icon: Icons.warning_amber_rounded,
                  iconColor: AppColors.error,
                  title: 'Alertas del sistema',
                  subtitle: 'Problemas de sincronización y seguridad',
                  value: _systemAlerts,
                  onChanged: (v) => setState(() => _systemAlerts = v),
                ),
                _divider(),
                _categoryRow(
                  icon: Icons.local_offer_outlined,
                  iconColor: AppColors.chart5,
                  title: 'Promociones y ofertas',
                  subtitle: 'Descuentos en planes y novedades',
                  value: _promotions,
                  onChanged: (v) => setState(() => _promotions = v),
                ),
              ]),
              const SizedBox(height: AppSpace.s24),

              // ── Horario silencioso ───────────────────────────────────
              _sectionTitle('Horario silencioso'),
              const SizedBox(height: AppSpace.s4),
              _infoText(
                  'Durante este horario no recibirás notificaciones, salvo alertas críticas del sistema.'),
              const SizedBox(height: AppSpace.s12),
              _channelCard(
                icon: Icons.bedtime_outlined,
                iconColor: AppColors.chart3,
                title: 'Activar horario silencioso',
                subtitle: 'Silenciar notificaciones en horas específicas',
                value: _quietHoursEnabled,
                onChanged: (v) => setState(() => _quietHoursEnabled = v),
              ),
              if (_quietHoursEnabled) ...[
                const SizedBox(height: AppSpace.s8),
                _quietHoursCard(),
              ],
              const SizedBox(height: AppSpace.s24),

              // ── Botón restablecer ────────────────────────────────────
              Center(
                child: TextButton.icon(
                  onPressed: _resetToDefaults,
                  icon: Icon(Icons.refresh_rounded,
                      color: AppColors.iconMuted, size: 18),
                  label: Text(
                    'Restablecer valores predeterminados',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: AppType.bodySm,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Widgets privados ────────────────────────────────────────────────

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

  Widget _infoText(String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: AppType.label,
        color: AppColors.textSecondary,
        height: 1.5,
      ),
    );
  }

  Widget _channelCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          boxShadow: const [
            BoxShadow(
              color: Color.fromRGBO(0, 0, 0, 0.03),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: iconColor.withAlpha((0.12 * 255).round()),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(child: Icon(icon, color: iconColor, size: 20)),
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
                      fontSize: AppType.bodySm,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: AppType.caption,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            Switch(
              value: value,
              onChanged: onChanged,
              activeThumbColor: AppColors.primary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _categoryGroup({required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.03),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(children: children),
    );
  }

  Widget _categoryRow({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconColor.withAlpha((0.12 * 255).round()),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(child: Icon(icon, color: iconColor, size: 18)),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: AppType.bodySm,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: AppType.caption,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: AppColors.primary,
          ),
        ],
      ),
    );
  }

  Widget _divider() {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 16,
      endIndent: 16,
      color: AppColors.border,
    );
  }

  Widget _quietHoursCard() {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(AppSpace.s16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.primary20),
          boxShadow: const [
            BoxShadow(
              color: Color.fromRGBO(0, 0, 0, 0.03),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Inicio',
                    style: TextStyle(
                      fontSize: AppType.label,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s4),
                  GestureDetector(
                    onTap: () => _pickTime(
                      initial: _quietStart,
                      onPicked: (t) =>
                          setState(() => _quietStart = t),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.s12, vertical: AppSpace.s8),
                      decoration: BoxDecoration(
                        color: AppColors.primary10,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _formatTime(_quietStart),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                          fontSize: AppType.bodyLg,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpace.s12),
              child: Text('—',
                  style: TextStyle(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.bold)),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Fin',
                    style: TextStyle(
                      fontSize: AppType.label,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s4),
                  GestureDetector(
                    onTap: () => _pickTime(
                      initial: _quietEnd,
                      onPicked: (t) =>
                          setState(() => _quietEnd = t),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.s12, vertical: AppSpace.s8),
                      decoration: BoxDecoration(
                        color: AppColors.primary10,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _formatTime(_quietEnd),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                          fontSize: AppType.bodyLg,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Acciones ──────────────────────────────────────────────────────

  Future<void> _saveSettings() async {
    await _persist();
    if (!mounted) return;
    AppNotice.success(context, 'Tus preferencias de notificaciones quedaron guardadas.');
  }

  void _resetToDefaults() {
    setState(() {
      _pushEnabled = true;
      _emailEnabled = true;
      _soundEnabled = true;
      _vibrationEnabled = true;
      _trainingAlerts = true;
      _evaluationReminders = true;
      _athleteUpdates = true;
      _teamNews = false;
      _appUpdates = true;
      _weeklyReport = true;
      _systemAlerts = true;
      _promotions = false;
      _quietHoursEnabled = false;
      _quietStart = const TimeOfDay(hour: 22, minute: 0);
      _quietEnd = const TimeOfDay(hour: 7, minute: 0);
    });
    _persist();
    AppNotice.info(context, 'Se restablecieron las preferencias por defecto.');
  }
}
