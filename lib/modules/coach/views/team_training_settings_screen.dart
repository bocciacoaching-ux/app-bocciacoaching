import 'package:flutter/material.dart';

import '../../../core/services/location_service.dart';
import '../../../core/services/training_rules_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../data/models/team.dart';
import '../../../data/models/micro_plan.dart' show splitSets, setsLabel;
import '../../../shared/widgets/app_scaffold.dart';
import '../widgets/macrocycle_style.dart';
import '../../../core/theme/app_dimens.dart';

/// Reglas de las sesiones de entrenamiento del equipo: verificar que el atleta
/// esté en el escenario, fotos de evidencia obligatorias y control de ritmo
/// según el tiempo por bola (VPM) de cada atleta.
class TeamTrainingSettingsScreen extends StatefulWidget {
  final Team team;
  const TeamTrainingSettingsScreen({super.key, required this.team});

  @override
  State<TeamTrainingSettingsScreen> createState() => _TeamTrainingSettingsScreenState();
}

class _TeamTrainingSettingsScreenState extends State<TeamTrainingSettingsScreen> {
  final _service = TrainingRulesService.instance;
  final _venue = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  bool _locating = false;
  String? _error;

  bool _requireLocation = false;
  double? _lat;
  double? _lng;
  int _radius = 150;
  bool _requirePhotos = false;
  int _minPhotos = 1;
  bool _enforcePace = true;

  /// Lanzamientos por tanda por defecto (0 = sin dividir).
  int _throwsPerSet = 0;
  DateTime? _updatedAt;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _venue.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final r = await _service.settings(widget.team.teamId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (!r.ok) {
        _error = r.error;
        return;
      }
      final s = r.data!;
      _requireLocation = s.requireLocation;
      _venue.text = s.venueName ?? '';
      _lat = s.venueLatitude;
      _lng = s.venueLongitude;
      _radius = s.venueRadiusMeters.clamp(20, 5000);
      _requirePhotos = s.requirePhotos;
      _minPhotos = s.minPhotos.clamp(1, 4);
      _enforcePace = s.enforcePace;
      _throwsPerSet = (s.throwsPerSet ?? 0).clamp(0, 100);
      _updatedAt = s.updatedAt;
    });
  }

  Future<void> _useCurrentLocation() async {
    setState(() => _locating = true);
    final r = await LocationService.current();
    if (!mounted) return;
    setState(() {
      _locating = false;
      if (r.ok) {
        _lat = r.fix!.latitude;
        _lng = r.fix!.longitude;
      }
    });
    if (r.ok) {
      showMacroSnack(context, 'Ubicación del escenario tomada (precisión ±${r.fix!.accuracy.round()} m).', success: true);
    } else {
      showMacroSnack(context, r.error!, error: true);
    }
  }

  Future<void> _save() async {
    if (_requireLocation && (_lat == null || _lng == null)) {
      showMacroSnack(context, 'Toma la ubicación del escenario estando en él.', error: true);
      return;
    }
    setState(() => _saving = true);
    final r = await _service.save(TeamTrainingSettings(
      teamId: widget.team.teamId,
      requireLocation: _requireLocation,
      venueName: _venue.text.trim().isEmpty ? null : _venue.text.trim(),
      venueLatitude: _lat,
      venueLongitude: _lng,
      venueRadiusMeters: _radius,
      requirePhotos: _requirePhotos,
      minPhotos: _minPhotos,
      enforcePace: _enforcePace,
      throwsPerSet: _throwsPerSet > 0 ? _throwsPerSet : null,
    ));
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (r.ok) _updatedAt = r.data?.updatedAt;
    });
    if (r.ok) {
      showMacroSnack(context, 'Reglas guardadas', success: true);
    } else {
      showMacroSnack(context, r.error!, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: Text('Reglas de entrenamiento',
            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: AppType.titleSm)),
      ),
      body: SafeArea(
        top: false,
        child: ResponsiveUtils.constrainedContainer(
          maxWidth: 720,
          child: _loading
              ? Center(child: CircularProgressIndicator(color: AppColors.primary))
              : _error != null
                  ? _errorView()
                  : _content(),
        ),
      ),
    );
  }

  Widget _errorView() => Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.cloud_off_rounded, size: 40, color: AppColors.primary),
            const SizedBox(height: AppSpace.s8),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: AppSpace.s12),
            FilledButton(onPressed: _load, child: const Text('Reintentar')),
          ]),
        ),
      );

  Widget _content() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s32),
      children: [
        MacroHeader(
          title: widget.team.nameTeam,
          subtitle: 'Cómo deben realizar los atletas sus sesiones de entrenamiento',
          icon: Icons.rule_rounded,
          chips: [
            if (_updatedAt != null)
              MacroHeaderChip(icon: Icons.update_rounded, label: 'Actualizado ${MacroStyle.date(_updatedAt!)}'),
          ],
        ),
        const SizedBox(height: AppSpace.s16),

        // ── Ubicación ─────────────────────────────────────────────────
        MacroCard(
          accent: _requireLocation ? AppColors.primary : null,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _switchRow(
              icon: Icons.location_on_outlined,
              title: 'Verificar que el atleta esté en el escenario',
              subtitle: 'Al iniciar la sesión se pide la ubicación del celular y se compara con la del escenario.',
              value: _requireLocation,
              onChanged: (v) => setState(() => _requireLocation = v),
            ),
            if (_requireLocation) ...[
              const SizedBox(height: AppSpace.s12),
              TextField(
                controller: _venue,
                maxLength: 150,
                decoration: const InputDecoration(
                  labelText: 'Nombre del escenario',
                  hintText: 'Ej.: Coliseo Happy Lora',
                  prefixIcon: Icon(Icons.stadium_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpace.s6),
              Container(
                padding: const EdgeInsets.all(AppSpace.s12),
                decoration: BoxDecoration(
                  color: _lat == null ? AppColors.warningBg : AppColors.successBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(children: [
                  Icon(_lat == null ? Icons.location_off_outlined : Icons.my_location_rounded,
                      color: _lat == null ? AppColors.warning : AppColors.success),
                  const SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: Text(
                      _lat == null
                          ? 'Aún no hay ubicación. Párate en el escenario y toca "Usar mi ubicación".'
                          : 'Escenario: ${_lat!.toStringAsFixed(5)}, ${_lng!.toStringAsFixed(5)}',
                      style: const TextStyle(fontSize: AppType.label),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: AppSpace.s8),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: _locating ? null : _useCurrentLocation,
                  icon: _locating
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.my_location_rounded, size: 18),
                  label: Text(_lat == null ? 'Usar mi ubicación' : 'Actualizar con mi ubicación'),
                ),
              ),
              const SizedBox(height: AppSpace.s12),
              Text('Radio permitido: $_radius m',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodySm)),
              Slider(
                value: _radius.toDouble().clamp(50, 1000),
                min: 50,
                max: 1000,
                divisions: 19,
                label: '$_radius m',
                onChanged: (v) => setState(() => _radius = v.round()),
              ),
              Text(
                'Se tolera además la imprecisión del GPS del celular (hasta 100 m).',
                style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
              ),
            ],
          ]),
        ),
        const SizedBox(height: AppSpace.s12),

        // ── Fotos ─────────────────────────────────────────────────────
        MacroCard(
          accent: _requirePhotos ? AppColors.primary : null,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _switchRow(
              icon: Icons.photo_camera_outlined,
              title: 'Fotos de evidencia obligatorias',
              subtitle: _requirePhotos
                  ? 'El atleta no puede terminar la sesión sin subirlas.'
                  : 'Las fotos son opcionales: el atleta puede subir hasta 4.',
              value: _requirePhotos,
              onChanged: (v) => setState(() => _requirePhotos = v),
            ),
            if (_requirePhotos) ...[
              const SizedBox(height: AppSpace.s12),
              const Text('¿Cuántas fotos?', style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodySm)),
              const SizedBox(height: AppSpace.s8),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 1, label: Text('1')),
                  ButtonSegment(value: 2, label: Text('2')),
                  ButtonSegment(value: 3, label: Text('3')),
                  ButtonSegment(value: 4, label: Text('4')),
                ],
                selected: {_minPhotos},
                onSelectionChanged: (v) => setState(() => _minPhotos = v.first),
              ),
            ],
          ]),
        ),
        const SizedBox(height: AppSpace.s12),

        // ── Ritmo ─────────────────────────────────────────────────────
        MacroCard(
          accent: _enforcePace ? AppColors.primary : null,
          child: _switchRow(
            icon: Icons.speed_rounded,
            title: 'Limitar la velocidad según el VPM',
            subtitle: 'Cada tanda tiene un tiempo mínimo: lanzamientos × tiempo por bola del atleta '
                '(prueba de 10 bolas), con 10 % de margen. Si el atleta no tiene prueba, no hay límite.',
            value: _enforcePace,
            onChanged: (v) => setState(() => _enforcePace = v),
          ),
        ),
        const SizedBox(height: AppSpace.s12),

        // ── Tandas ────────────────────────────────────────────────────
        MacroCard(
          accent: _throwsPerSet > 0 ? AppColors.primary : null,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.view_week_rounded, color: AppColors.primary),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Lanzamientos por tanda', style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
                  SizedBox(height: AppSpace.s2),
                  Text('Valor por defecto del equipo. Lo puedes cambiar en cada ejercicio al planificar.',
                      style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                ]),
              ),
            ]),
            const SizedBox(height: AppSpace.s8),
            Row(children: [
              IconButton.filledTonal(tooltip: 'Restar',
                onPressed: _throwsPerSet <= 0 ? null : () => setState(() => _throwsPerSet = _throwsPerSet <= 1 ? 0 : _throwsPerSet - 1),
                icon: const Icon(Icons.remove_rounded),
              ),
              Expanded(
                child: Text(
                  _throwsPerSet == 0 ? 'Sin dividir' : '$_throwsPerSet lanzamientos',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.bodyLg),
                ),
              ),
              IconButton.filledTonal(tooltip: 'Sumar',
                onPressed: _throwsPerSet >= 100 ? null : () => setState(() => _throwsPerSet = _throwsPerSet == 0 ? 10 : _throwsPerSet + 1),
                icon: const Icon(Icons.add_rounded),
              ),
            ]),
            const SizedBox(height: AppSpace.s6),
            Text(
              _throwsPerSet == 0
                  ? 'Cada ejercicio es una sola tanda: 100 lanzamientos se registran de una vez.'
                  : 'Ejemplo: 100 lanzamientos = ${setsLabel(splitSets(100, _throwsPerSet))}. '
                      'Si no da exacto se reparte parejo: 32 = ${setsLabel(splitSets(32, _throwsPerSet))}.',
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
            ),
          ]),
        ),
        const SizedBox(height: AppSpace.s20),
        SizedBox(
          height: 50,
          child: FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.save_outlined),
            label: const Text('Guardar reglas', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ),
      ],
    );
  }

  Widget _switchRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) =>
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: AppColors.primary),
        ),
        const SizedBox(width: AppSpace.s12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
            const SizedBox(height: AppSpace.s2),
            Text(subtitle, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ]),
        ),
        Switch(value: value, onChanged: onChanged),
      ]);
}
