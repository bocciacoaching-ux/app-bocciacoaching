import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/services/availability_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/profile_menu_button.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../core/i18n/i18n_dates.dart';

/// "Mis días de entrenamiento": el atleta indica qué días puede entrenar, en qué
/// franjas (mañana, tarde, noche) y cuántas sesiones puede hacer cada día.
/// Es una guía para su entrenador al programar las sesiones.
class AvailabilityScreen extends StatefulWidget {
  const AvailabilityScreen({super.key});

  @override
  State<AvailabilityScreen> createState() => _AvailabilityScreenState();
}

class _AvailabilityScreenState extends State<AvailabilityScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _notes = TextEditingController();
  List<AvailabilityDay>? _days;
  bool _isSet = false;
  DateTime? _updatedAt;
  String? _error;
  bool _saving = false;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    final r = await AvailabilityService.instance.mine();
    if (!mounted) return;
    setState(() {
      if (r.ok) {
        final a = r.data!;
        _isSet = a.isSet;
        // Si aún no la definió: lunes a viernes como punto de partida.
        _days = a.isSet ? a.days : AthleteAvailability.defaultDays;
        _notes.text = a.notes ?? '';
        _updatedAt = a.updatedAt;
        _dirty = !a.isSet;
      } else {
        _error = r.error;
      }
    });
  }

  void _setDay(AvailabilityDay d) => setState(() {
        _days = [for (final x in _days!) x.dayOfWeek == d.dayOfWeek ? d : x];
        _dirty = true;
      });

  Future<void> _save() async {
    final days = _days;
    if (days == null || _saving) return;
    if (!days.any((d) => d.available)) {
      _snack('availability.marcaMenosDiaPuedas'.tr, error: true);
      return;
    }
    if (days.any((d) => d.available && d.slots.isEmpty)) {
      _snack('availability.eligeMenosFranjaManana'.tr, error: true);
      return;
    }
    setState(() => _saving = true);
    final r = await AvailabilityService.instance.save(days, _notes.text.trim().isEmpty ? null : _notes.text.trim());
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (r.ok) {
        _isSet = true;
        _dirty = false;
        _days = r.data!.days;
        _updatedAt = r.data!.updatedAt ?? DateTime.now();
      }
    });
    _snack(r.ok ? (r.message ?? 'av.guardada'.tr) : r.error!, error: !r.ok);
  }

  void _snack(String text, {bool error = false}) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(text),
        backgroundColor: error ? AppColors.error : AppColors.success,
        behavior: SnackBarBehavior.floating,
      ));

  @override
  Widget build(BuildContext context) {
    final days = _days;
    return AppScaffold(
      key: _scaffoldKey,
      maxContentWidth: AppContentWidth.medium,
      backgroundColor: AppColors.background,
      drawer: const AppDrawer(activeRoute: AppDrawerRoute.disponibilidad),
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        leading: Navigator.of(context).canPop() && !AppScaffold.usesPersistentDrawer(context)
            ? IconButton(tooltip: 'bn.volver'.tr,
                icon: Icon(Symbols.arrow_back_rounded, color: AppColors.textSecondary),
                onPressed: () => Navigator.of(context).maybePop(),
              )
            : (AppScaffold.usesPersistentDrawer(context)
                ? null
                : IconButton(tooltip: 'athletes.abrirMenu'.tr,
                    icon: Icon(Symbols.menu_rounded, color: AppColors.textSecondary),
                    onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                  )),
        title: Text('menu.misDias'.tr, style: AppTextStyles.titleLarge.copyWith(fontSize: AppType.titleSm)),
        centerTitle: true,
        actions: const [ProfileMenuButton(), SizedBox(width: AppSpace.s8)],
      ),
      body: days == null
          ? Center(
              child: _error == null
                  ? CircularProgressIndicator(color: AppColors.primary)
                  : Padding(
                      padding: const EdgeInsets.all(AppSpace.s24),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Symbols.cloud_off_rounded, size: 40, color: AppColors.iconMuted),
                        const SizedBox(height: AppSpace.s8),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: AppSpace.s8),
                        AppButton.secondary(onPressed: _load, child: Text('ic.reintentar'.tr)),
                      ]),
                    ),
            )
          : LayoutBuilder(builder: (context, c) {
              final wide = c.maxWidth >= 760;
              final cards = [for (final d in days) _DayCard(day: d, onChanged: _setDay)];
              return ListView(
                padding: EdgeInsets.fromLTRB(wide ? AppSpace.s20 : AppSpace.s16, AppSpace.s12, wide ? AppSpace.s20 : AppSpace.s16, 100),
                children: [
                  _intro(),
                  const SizedBox(height: AppSpace.s12),
                  AvailabilityWeekStrip(days: days),
                  const SizedBox(height: AppSpace.s12),
                  if (wide)
                    Wrap(spacing: AppSpace.s12, runSpacing: AppSpace.s12, children: [
                      for (final card in cards) SizedBox(width: (c.maxWidth - 40 - 12) / 2, child: card),
                    ])
                  else
                    ...[for (final card in cards) Padding(padding: const EdgeInsets.only(bottom: AppSpace.s8), child: card)],
                  const SizedBox(height: AppSpace.s6),
                  TextField(
                    controller: _notes,
                    maxLines: 3,
                    maxLength: 300,
                    onChanged: (_) => setState(() => _dirty = true),
                    decoration: InputDecoration(
                      labelText: 'availability.notasParaTuEntrenador'.tr,
                      hintText: 'availability.ejMartesSalgoClase'.tr,
                      filled: true,
                      fillColor: AppColors.surface,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                    ),
                  ),
                  const SizedBox(height: AppSpace.s8),
                  SizedBox(
                    height: 52,
                    child: AppButton.primary(onPressed: _saving || !_dirty ? null : _save, icon: _saving
                          ? const SizedBox(
                              width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white))
                          : const Icon(Symbols.save_rounded), child: Text(_saving ? 'availability.guardando'.tr : (_dirty ? 'av.guardarDisp' : 'av.guardadaCorto').tr)),
                  ),
                ],
              );
            }),
    );
  }

  Widget _intro() => Container(
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.primary10,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Symbols.event_available_rounded, color: AppColors.primary),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(
              _isSet
                  ? 'av.tuEntrenadorVe'.tr +
                      (_updatedAt == null ? '' : ' ${'av.ultimaAct'.trParams({'a': fechaCorta(_updatedAt!)})}')
                  : 'availability.aunNoHasIndicado'.tr,
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.primary, height: 1.4),
            ),
          ),
        ]),
      );
}

/// Tarjeta de un día: disponible, franjas y máximo de sesiones.
class _DayCard extends StatelessWidget {
  final AvailabilityDay day;
  final ValueChanged<AvailabilityDay> onChanged;
  const _DayCard({required this.day, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final d = day;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s8, AppSpace.s12),
      decoration: BoxDecoration(
        color: d.available ? AppColors.surface : AppColors.background,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: d.available ? AppColors.primary.withValues(alpha: 0.35) : AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(d.name,
                style: TextStyle(
                  fontSize: AppType.bodyLg,
                  fontWeight: FontWeight.w800,
                  color: d.available ? AppColors.primaryStrong : AppColors.textSecondary,
                )),
          ),
          Text(d.available ? 'availability.puedo'.tr : 'availability.noPuedo'.tr,
              style: TextStyle(fontSize: AppType.label, color: d.available ? AppColors.success : AppColors.textSecondary)),
          Switch(
            value: d.available,
            activeTrackColor: AppColors.primary,
            onChanged: (v) => onChanged(v
                ? d.copyWith(available: true, morning: true, afternoon: true, evening: true, maxSessions: d.maxSessions < 1 ? 1 : d.maxSessions)
                : d.copyWith(available: false)),
          ),
        ]),
        if (d.available) ...[
          Text('availability.franjas'.tr, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          const SizedBox(height: AppSpace.s6),
          Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
            for (final s in DaySlot.values)
              FilterChip(
                avatar: Icon(s.icon, size: 16, color: d.hasSlot(s) ? AppColors.white : AppColors.primary),
                label: Text(s.label),
                tooltip: s.hours,
                selected: d.hasSlot(s),
                showCheckmark: false,
                // Alto de 44 px para tocar cómodo en el teléfono.
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4, vertical: AppSpace.s8),
                selectedColor: AppColors.primaryFill,
                backgroundColor: AppColors.primary10,
                side: BorderSide.none,
                labelStyle: TextStyle(
                  color: d.hasSlot(s) ? AppColors.white : AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (v) => onChanged(d.withSlot(s, v)),
              ),
          ]),
          if (d.slots.isEmpty)
            Padding(
              padding: EdgeInsets.only(top: AppSpace.s6),
              child: Text('availability.eligeMenosFranja'.tr, style: TextStyle(fontSize: AppType.label, color: AppColors.error)),
            ),
          const SizedBox(height: AppSpace.s8),
          Row(children: [
            Expanded(
              child: Text('availability.sesionesPuedoHacerEse'.tr,
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            ),
            IconButton(tooltip: 'teamTrainingSettings.restar'.tr,
              onPressed: d.maxSessions > 1 ? () => onChanged(d.copyWith(maxSessions: d.maxSessions - 1)) : null,
              icon: const Icon(Symbols.remove_circle_rounded),
              color: AppColors.primary,
            ),
            Text('${d.maxSessions}', style: const TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w800)),
            IconButton(tooltip: 'teamTrainingSettings.sumar'.tr,
              onPressed: d.maxSessions < 4 ? () => onChanged(d.copyWith(maxSessions: d.maxSessions + 1)) : null,
              icon: const Icon(Symbols.add_circle_rounded),
              color: AppColors.primary,
            ),
          ]),
        ],
      ]),
    );
  }
}

/// Franja L-D con la disponibilidad del atleta (la usan el atleta y su entrenador).
class AvailabilityWeekStrip extends StatelessWidget {
  final List<AvailabilityDay> days;
  const AvailabilityWeekStrip({super.key, required this.days});

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      for (var i = 0; i < 7; i++) ...[
        if (i > 0) const SizedBox(width: AppSpace.s4),
        Expanded(
          child: Builder(builder: (context) {
            final d = days.firstWhere((x) => x.dayOfWeek == i + 1, orElse: () => AvailabilityDay(dayOfWeek: i + 1));
            return Tooltip(
              message: '${d.name}: ${d.summary}',
              child: Container(
                height: 58,
                decoration: BoxDecoration(
                  color: d.available ? AppColors.primaryFill : AppColors.background,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: d.available ? AppColors.primary : AppColors.border),
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(availabilityDayShort[i],
                      style: TextStyle(
                        fontSize: AppType.label,
                        fontWeight: FontWeight.w900,
                        color: d.available ? AppColors.white : AppColors.textSecondary,
                      )),
                  const SizedBox(height: AppSpace.s2),
                  if (d.available)
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      for (final s in d.slots) Icon(s.icon, size: 11, color: AppColors.white),
                    ])
                  else
                    Icon(Symbols.block_rounded, size: 13, color: AppColors.iconMuted),
                  if (d.available && d.maxSessions > 1)
                    Text('×${d.maxSessions}',
                        style: const TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: AppColors.white)),
                ]),
              ),
            );
          }),
        ),
      ],
    ]);
  }
}
