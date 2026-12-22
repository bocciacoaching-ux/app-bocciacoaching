import 'package:flutter/material.dart';

import '../../../data/models/notification_message.dart';
import '../../../shared/widgets/notification_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_scaffold.dart';

import '../../../shared/widgets/app_notice.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../core/services/reminder_settings_service.dart';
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

  // ── Recordatorios (guardados en el servidor) ──
  ReminderSettings? _reminders;
  bool _savingReminders = false;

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
    _loadReminders();
  }

  Future<void> _loadReminders() async {
    final r = await ReminderSettingsService.instance.get();
    if (mounted && r != null) setState(() => _reminders = r);
  }

  /// Los recordatorios viven en el servidor (los envía la API aunque la app
  /// esté cerrada): se guardan apenas cambian, sin esperar al botón Guardar.
  Future<void> _saveReminders(ReminderSettings next) async {
    final previous = _reminders;
    setState(() {
      _reminders = next;
      _savingReminders = true;
    });
    final ok = await ReminderSettingsService.instance.save(next);
    if (!mounted) return;
    setState(() {
      _savingReminders = false;
      if (!ok) _reminders = previous;
    });
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo guardar el recordatorio. Revisa tu conexión.')),
      );
    }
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
          colorScheme: Theme.of(ctx).colorScheme.copyWith(
            primary: AppColors.primaryFill,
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
      body: Column(children: [
        NotificationsHeader(
          title: 'Preferencias',
          subtitle: 'Elige qué avisos recibes y cómo',
          icon: Icons.tune_rounded,
          actions: [
            TextButton(
              onPressed: _saveSettings,
              style: TextButton.styleFrom(foregroundColor: AppColors.white),
              child: const Text('Guardar'),
            ),
          ],
        ),
        Expanded(child: FadeTransition(
        opacity: _fadeIn,
        child: SlideTransition(
          position: _slideUp,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
                AppSpace.s16, AppSpace.s20, AppSpace.s16, AppSpace.s20 + MediaQuery.of(context).padding.bottom),
            children: [
              // ── Recordatorios automáticos (servidor) ────────────────
              _sectionTitle('Recordatorios automáticos'),
              const SizedBox(height: AppSpace.s12),
              if (_reminders == null)
                Container(
                  padding: const EdgeInsets.all(AppSpace.s16),
                  decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.lg)),
                  child: Row(children: [
                    const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                    const SizedBox(width: AppSpace.s12),
                    Text('Cargando recordatorios…', style: TextStyle(color: AppColors.textSecondary)),
                  ]),
                )
              else ...[
                _channelCard(
                  icon: Icons.alarm_rounded,
                  iconColor: AppColors.primary,
                  title: 'Sesión programada',
                  subtitle: 'Te avisamos una hora antes de cada sesión con hora',
                  value: _reminders!.sessionReminders,
                  onChanged: (v) {
                    if (!_savingReminders) _saveReminders(_reminders!.copyWith(sessionReminders: v));
                  },
                ),
                const SizedBox(height: AppSpace.s8),
                _channelCard(
                  icon: Icons.wb_sunny_outlined,
                  iconColor: AppColors.primary,
                  title: 'Bienestar diario',
                  subtitle: 'Recordatorio a las ${_reminders!.wellnessHour.toString().padLeft(2, '0')}:00 si aún no lo respondes (atletas con equipo)',
                  value: _reminders!.wellnessReminders,
                  onChanged: (v) {
                    if (!_savingReminders) _saveReminders(_reminders!.copyWith(wellnessReminders: v));
                  },
                ),
                if (_reminders!.wellnessReminders) ...[
                  const SizedBox(height: AppSpace.s8),
                  Container(
                    decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.lg)),
                    child: ListTile(
                      leading: Icon(Icons.schedule_rounded, color: AppColors.primary),
                      title: const Text('Hora del recordatorio de bienestar'),
                      subtitle: Text('${_reminders!.wellnessHour.toString().padLeft(2, '0')}:00, hora de tu dispositivo'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: _savingReminders
                          ? null
                          : () => _pickTime(
                                initial: TimeOfDay(hour: _reminders!.wellnessHour, minute: 0),
                                onPicked: (t) => _saveReminders(_reminders!.copyWith(wellnessHour: t.hour)),
                              ),
                    ),
                  ),
                ],
              ],
              const SizedBox(height: AppSpace.s24),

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
                iconColor: AppColors.primary,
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
                iconColor: AppColors.primary,
                title: 'Sonido',
                subtitle: 'Reproducir sonido al recibir notificaciones',
                value: _soundEnabled,
                onChanged: (v) => setState(() => _soundEnabled = v),
              ),
              const SizedBox(height: AppSpace.s8),
              _channelCard(
                icon: Icons.vibration_rounded,
                iconColor: AppColors.primary,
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
                  icon: NotificationStyle.icon(NotificationKind.training),
                  iconColor: NotificationStyle.color(NotificationKind.training),
                  title: 'Alertas de entrenamiento',
                  subtitle: 'Sesiones completadas, ausencias y avances',
                  value: _trainingAlerts,
                  onChanged: (v) => setState(() => _trainingAlerts = v),
                ),
                _divider(),
                _categoryRow(
                  icon: NotificationStyle.icon(NotificationKind.evaluation),
                  iconColor: NotificationStyle.color(NotificationKind.evaluation),
                  title: 'Recordatorios de evaluación',
                  subtitle: 'Evaluaciones programadas y pendientes',
                  value: _evaluationReminders,
                  onChanged: (v) =>
                      setState(() => _evaluationReminders = v),
                ),
                _divider(),
                _categoryRow(
                  icon: NotificationStyle.icon(NotificationKind.performance),
                  iconColor: NotificationStyle.color(NotificationKind.performance),
                  title: 'Actualizaciones de deportistas',
                  subtitle: 'Cambios en perfiles y logros alcanzados',
                  value: _athleteUpdates,
                  onChanged: (v) => setState(() => _athleteUpdates = v),
                ),
                _divider(),
                _categoryRow(
                  icon: NotificationStyle.icon(NotificationKind.team),
                  iconColor: NotificationStyle.color(NotificationKind.team),
                  title: 'Noticias del equipo',
                  subtitle: 'Cambios en equipos y convocatorias',
                  value: _teamNews,
                  onChanged: (v) => setState(() => _teamNews = v),
                ),
                _divider(),
                _categoryRow(
                  icon: Icons.bar_chart_rounded,
                  iconColor: NotificationStyle.color(NotificationKind.performance),
                  title: 'Reporte semanal',
                  subtitle: 'Resumen de rendimiento cada lunes',
                  value: _weeklyReport,
                  onChanged: (v) => setState(() => _weeklyReport = v),
                ),
                _divider(),
                _categoryRow(
                  icon: Icons.system_update_outlined,
                  iconColor: NotificationStyle.color(NotificationKind.general),
                  title: 'Actualizaciones de la app',
                  subtitle: 'Nuevas funciones y correcciones',
                  value: _appUpdates,
                  onChanged: (v) => setState(() => _appUpdates = v),
                ),
                _divider(),
                _categoryRow(
                  icon: NotificationStyle.icon(NotificationKind.alert),
                  iconColor: NotificationStyle.color(NotificationKind.alert),
                  title: 'Alertas del sistema',
                  subtitle: 'Problemas de sincronización y seguridad',
                  value: _systemAlerts,
                  onChanged: (v) => setState(() => _systemAlerts = v),
                ),
                _divider(),
                _categoryRow(
                  icon: Icons.local_offer_outlined,
                  iconColor: NotificationStyle.color(NotificationKind.general),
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
                iconColor: AppColors.primary,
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
      )),
      ]),
    );
  }

  // ── Widgets privados ────────────────────────────────────────────────

  Widget _sectionTitle(String text) {
    return Text(
      text,
      style: TextStyle(
        fontWeight: FontWeight.w600,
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
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.md),
          boxShadow: AppShadow.sm,
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: NotificationStyle.bgOf(iconColor),
                borderRadius: BorderRadius.circular(AppRadius.md),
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
                      fontWeight: FontWeight.w600,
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
        borderRadius: BorderRadius.circular(AppRadius.md),
        boxShadow: AppShadow.sm,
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
              color: NotificationStyle.bgOf(iconColor),
              borderRadius: BorderRadius.circular(AppRadius.sm),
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
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.all(AppSpace.s16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border),
          boxShadow: AppShadow.sm,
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
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Text(
                        _formatTime(_quietStart),
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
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
                      fontWeight: FontWeight.w600)),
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
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Text(
                        _formatTime(_quietEnd),
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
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
