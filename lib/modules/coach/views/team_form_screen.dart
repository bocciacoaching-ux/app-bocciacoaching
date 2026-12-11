import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/services/team_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/geo.dart';
import '../../../data/models/team.dart';
import '../../../data/providers/session_provider.dart';
import '../../../data/providers/team_provider.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/location_picker.dart';
import '../../../shared/widgets/profile_image_picker.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../widgets/macrocycle_style.dart';
import '../../../core/theme/app_dimens.dart';

/// Formulario para crear o editar un equipo, con la línea gráfica de la app:
/// encabezado con la foto del equipo (cámara o galería, como la foto de
/// perfil), datos generales, ubicación del catálogo geográfico, categorías y
/// modalidades. En pantallas anchas va a dos columnas.
class TeamFormScreen extends StatefulWidget {
  /// Equipo existente a editar. Si es `null` se trata de creación.
  final Team? team;

  const TeamFormScreen({super.key, this.team});

  @override
  State<TeamFormScreen> createState() => _TeamFormScreenState();
}

class _TeamFormScreenState extends State<TeamFormScreen> {
  static const int _maxPhotoBytes = 2 * 1024 * 1024;
  static const int _maxDescription = 500;

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descriptionCtrl;

  String? _legacyCountry;
  String? _legacyRegion;
  GeoLocation _location = GeoLocation.empty;

  // Foto
  String? _currentImage;
  Uint8List? _newPhoto;
  String? _newPhotoMime;
  bool _removePhoto = false;

  // Categorías y modalidades
  bool _bc1 = false;
  bool _bc2 = false;
  bool _bc3 = false;
  bool _bc4 = false;
  bool _pairs = false;
  bool _teams = false;

  /// Nivel del equipo: club | liga | regional | federacion.
  String _level = 'club';

  bool _isSaving = false;
  bool _dirty = false;
  bool _triedSave = false;
  String? _errorMessage;

  bool get _isEditing => widget.team != null;
  bool get _hasCategory => _bc1 || _bc2 || _bc3 || _bc4 || _pairs || _teams;
  bool get _hasPhoto => _newPhoto != null || (!_removePhoto && (_currentImage ?? '').isNotEmpty);

  @override
  void initState() {
    super.initState();
    final t = widget.team;
    _nameCtrl = TextEditingController(text: t?.nameTeam ?? '')..addListener(_markDirty);
    _descriptionCtrl = TextEditingController(text: t?.description ?? '')..addListener(_markDirty);
    _currentImage = t?.image;
    _legacyCountry = t?.country;
    _legacyRegion = t?.region;
    if ((t?.countryCode ?? '').isNotEmpty) _location = t!.location;
    _bc1 = t?.bc1 ?? false;
    _bc2 = t?.bc2 ?? false;
    _bc3 = t?.bc3 ?? false;
    _bc4 = t?.bc4 ?? false;
    _pairs = t?.pairs ?? false;
    _teams = t?.teams ?? false;
    _level = t?.level ?? 'club';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descriptionCtrl.dispose();
    super.dispose();
  }

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
  }

  void _set(VoidCallback change) {
    setState(() {
      change();
      _dirty = true;
    });
  }

  // ── Foto ────────────────────────────────────────────────────────────────

  Future<void> _pickPhoto() async {
    final choice = await ProfileImagePicker.pickOrRemove(
      context,
      canRemove: _hasPhoto,
      title: 'Foto del equipo',
      removeSubtitle: 'Volver a mostrar el escudo',
      frontCamera: false,
    );
    if (choice == null || !mounted) return;
    if (choice.remove) {
      _set(() {
        _newPhoto = null;
        _removePhoto = true;
      });
      return;
    }
    final file = choice.file!;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    if (bytes.length > _maxPhotoBytes) {
      showMacroSnack(context, 'La foto supera el máximo de 2 MB. Elige una más liviana.', error: true);
      return;
    }
    _set(() {
      _newPhoto = bytes;
      _newPhotoMime = file.mimeType ?? (file.name.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg');
      _removePhoto = false;
    });
  }

  // ── Guardar ─────────────────────────────────────────────────────────────

  Future<void> _save() async {
    setState(() {
      _errorMessage = null;
      _triedSave = true;
    });
    final formOk = _formKey.currentState!.validate();
    if (!formOk || !_hasCategory) {
      setState(() => _errorMessage = !_hasCategory
          ? 'Elige al menos una categoría o modalidad que entrenará el equipo.'
          : 'Revisa los campos marcados.');
      return;
    }

    final session = context.read<SessionProvider>().session;
    if (session == null) {
      setState(() => _errorMessage = 'Sesión no válida. Vuelve a iniciar sesión.');
      return;
    }

    setState(() => _isSaving = true);
    final description = _descriptionCtrl.text.trim();
    final result = await TeamService().saveTeam(
      teamId: widget.team?.teamId,
      coachId: session.userId,
      nameTeam: _nameCtrl.text.trim(),
      description: description.isEmpty ? null : description,
      image: _newPhoto == null ? null : 'data:${_newPhotoMime ?? 'image/jpeg'};base64,${base64Encode(_newPhoto!)}',
      removeImage: _removePhoto && _newPhoto == null,
      bc1: _bc1,
      bc2: _bc2,
      bc3: _bc3,
      bc4: _bc4,
      pairs: _pairs,
      teams: _teams,
      country: _location.isEmpty ? _legacyCountry : _location.countryName,
      region: _location.isEmpty ? _legacyRegion : _location.subdivisionName,
      location: _location.isEmpty ? null : _location,
      level: _level,
    );

    if (!mounted) return;
    if (!result.ok) {
      setState(() {
        _isSaving = false;
        _errorMessage = result.message ??
            (_isEditing ? 'No se pudo actualizar el equipo. Intenta nuevamente.' : 'No se pudo crear el equipo. Intenta nuevamente.');
      });
      return;
    }

    await context.read<TeamProvider>().fetchTeams(session.userId);
    if (!mounted) return;
    setState(() {
      _isSaving = false;
      _dirty = false;
    });
    showMacroSnack(context, _isEditing ? 'Equipo actualizado' : 'Equipo creado', success: true);
    Navigator.of(context).pop(true);
  }

  Future<bool> _confirmDiscard() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Salir sin guardar?'),
        content: const Text('Perderás los cambios que hiciste en el equipo.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Seguir editando')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.errorFill),
            child: const Text('Salir'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  // ── Build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_dirty || _isSaving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard() && context.mounted) {
          setState(() => _dirty = false);
          Navigator.of(context).pop();
        }
      },
      child: AppScaffold(
        maxContentWidth: AppContentWidth.medium,
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: 0,
          title: Text(
            _isEditing ? 'Editar equipo' : 'Nuevo equipo',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        body: SafeArea(
          top: false,
          child: Form(
            key: _formKey,
            autovalidateMode: _triedSave ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
            child: LayoutBuilder(builder: (context, c) {
              final wide = c.maxWidth >= 860;
              final left = [
                _section('Información general', Icons.info_outline_rounded, _generalCard()),
                _section('Nivel', Icons.account_tree_outlined, _levelCard(),
                    subtitle: 'Club local, liga, regional o federación nacional'),
                _section('Ubicación', Icons.place_outlined, _locationCard(),
                    subtitle: 'País, departamento o estado y municipio'),
              ];
              final right = [
                _section('Categorías', Icons.workspace_premium_outlined, _categoriesCard(),
                    subtitle: 'Clasificaciones que entrenará el equipo'),
                _section('Modalidades', Icons.groups_outlined, _modalitiesCard()),
              ];
              return ListView(
                padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s32),
                children: [
                  _header(),
                  const SizedBox(height: AppSpace.s8),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: Column(children: left)),
                        const SizedBox(width: AppSpace.s16),
                        Expanded(child: Column(children: right)),
                      ],
                    )
                  else
                    ...left,
                  if (!wide) ...right,
                  if (_errorMessage != null) ...[
                    const SizedBox(height: AppSpace.s16),
                    _errorBanner(_errorMessage!),
                  ],
                  const SizedBox(height: AppSpace.s20),
                  _actions(wide),
                ],
              );
            }),
          ),
        ),
      ),
    );
  }

  // ── Encabezado con la foto ──────────────────────────────────────────────

  Widget _header() {
    final name = _nameCtrl.text.trim();
    final categories = [
      if (_bc1) 'BC1',
      if (_bc2) 'BC2',
      if (_bc3) 'BC3',
      if (_bc4) 'BC4',
    ];
    final place = _location.isEmpty
        ? [_legacyRegion, _legacyCountry].whereType<String>().where((s) => s.isNotEmpty).join(', ')
        : _location.shortDisplay;
    return MacroHeader(
      icon: _isEditing ? Icons.edit_outlined : Icons.group_add_outlined,
      title: name.isEmpty ? (_isEditing ? 'Editar equipo' : 'Nuevo equipo') : name,
      subtitle: _isEditing
          ? 'Actualiza la foto, los datos, la ubicación y las categorías.'
          : 'Registra tu equipo de boccia: foto, datos, ubicación y categorías.',
      chips: [
        if (categories.isNotEmpty) MacroHeaderChip(icon: Icons.workspace_premium_outlined, label: categories.join(' · '), highlight: true),
        if (_pairs) const MacroHeaderChip(icon: Icons.people_outline, label: 'Parejas'),
        if (_teams) const MacroHeaderChip(icon: Icons.groups_outlined, label: 'Equipos'),
        if (place.isNotEmpty) MacroHeaderChip(icon: Icons.place_outlined, label: place),
      ],
      bottom: Padding(
        padding: const EdgeInsets.only(top: AppSpace.s16),
        child: Row(
          children: [
            _photo(),
            const SizedBox(width: AppSpace.s16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Foto del equipo',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: AppType.body)),
                  const SizedBox(height: AppSpace.s4),
                  Text(
                    _hasPhoto ? 'Toca la foto para cambiarla o quitarla.' : 'Toma una foto o elígela de la galería (máx. 2 MB).',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: AppType.label, height: 1.35),
                  ),
                  const SizedBox(height: AppSpace.s8),
                  OutlinedButton.icon(
                    onPressed: _isSaving ? null : _pickPhoto,
                    icon: Icon(_hasPhoto ? Icons.photo_camera_outlined : Icons.add_a_photo_outlined, size: 18),
                    label: Text(_hasPhoto ? 'Cambiar foto' : 'Agregar foto'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(color: Colors.white.withValues(alpha: 0.6)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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

  Widget _photo() {
    const size = 96.0;
    final radius = BorderRadius.circular(22);
    final initials = _nameCtrl.text
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: radius,
      ),
      child: initials.isEmpty
          ? const Icon(Icons.shield_outlined, color: Colors.white, size: 40)
          : Text(initials, style: const TextStyle(color: Colors.white, fontSize: AppType.headlineLg, fontWeight: FontWeight.w800)),
    );
    final Widget image = _newPhoto != null
        ? ClipRRect(borderRadius: radius, child: Image.memory(_newPhoto!, width: size, height: size, fit: BoxFit.cover, semanticLabel: 'Foto del equipo'))
        : (!_removePhoto && (_currentImage ?? '').isNotEmpty)
            ? AppImage(source: _currentImage, width: size, height: size, borderRadius: radius, fallback: fallback)
            : fallback;
    return Semantics(
      button: true,
      label: 'Foto del equipo',
      child: InkWell(
        onTap: _isSaving ? null : _pickPhoto,
        borderRadius: radius,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: [BoxShadow(color: AppColors.shadow.withAlpha(0x33), blurRadius: 10, offset: Offset(0, 4))],
              ),
              child: image,
            ),
            Positioned(
              right: -6,
              bottom: -6,
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.primaryFill,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2.5),
                ),
                child: const Icon(Icons.photo_camera_rounded, color: Colors.white, size: 17),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Secciones ───────────────────────────────────────────────────────────

  Widget _section(String title, IconData icon, Widget card, {String? subtitle}) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.s12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MacroSectionTitle(title: title, icon: icon, subtitle: subtitle),
            card,
          ],
        ),
      );

  InputDecoration _dec(String label, IconData icon, {String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, size: 20, color: AppColors.iconMuted),
        filled: true,
        fillColor: AppColors.surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.primary, width: 1.6),
        ),
      );

  Widget _generalCard() => MacroCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              maxLength: 100,
              onChanged: (_) => setState(() {}),
              decoration: _dec('Nombre del equipo *', Icons.shield_outlined, hint: 'Ej. Selección Córdoba de Boccia')
                  .copyWith(counterText: ''),
              validator: (v) {
                final value = v?.trim() ?? '';
                if (value.isEmpty) return 'Escribe el nombre del equipo';
                if (value.length < 3) return 'Mínimo 3 caracteres';
                return null;
              },
            ),
            const SizedBox(height: AppSpace.s12),
            TextFormField(
              controller: _descriptionCtrl,
              minLines: 3,
              maxLines: 5,
              maxLength: _maxDescription,
              textCapitalization: TextCapitalization.sentences,
              decoration: _dec('Descripción (opcional)', Icons.notes_rounded,
                  hint: 'Objetivos, sede de entrenamiento, logros…'),
            ),
          ],
        ),
      );

  Widget _locationCard() => MacroCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LocationPicker(
              initial: _location,
              rowBreakpoint: 9999, // siempre en columna: la tarjeta es angosta
              decoration: (label, icon, {hint}) => _dec(label, icon, hint: hint),
              onChanged: (v) => _set(() => _location = v),
            ),
            if (_location.isEmpty && ((_legacyCountry ?? '').isNotEmpty || (_legacyRegion ?? '').isNotEmpty))
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.s8),
                child: Text(
                  'Guardado antes como "${[_legacyRegion, _legacyCountry].whereType<String>().join(', ')}". '
                  'Elige el país de la lista para completarlo.',
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                ),
              ),
          ],
        ),
      );

  static const _categoryInfo = {
    'BC1': 'Lanza con la mano o el pie; puede tener asistente.',
    'BC2': 'Lanza con la mano, sin asistente.',
    'BC3': 'Lanza con canaleta y asistente.',
    'BC4': 'Lanza sin asistente; discapacidad no cerebral.',
  };

  Widget _categoriesCard() {
    final items = <(String, bool, ValueChanged<bool>)>[
      ('BC1', _bc1, (v) => _set(() => _bc1 = v)),
      ('BC2', _bc2, (v) => _set(() => _bc2 = v)),
      ('BC3', _bc3, (v) => _set(() => _bc3 = v)),
      ('BC4', _bc4, (v) => _set(() => _bc4 = v)),
    ];
    return MacroCard(
      child: LayoutBuilder(builder: (context, c) {
        final cols = c.maxWidth >= 380 ? 2 : 1;
        final w = (c.maxWidth - 10 * (cols - 1)) / cols;
        return Wrap(
          spacing: AppSpace.s8,
          runSpacing: AppSpace.s8,
          children: [
            for (final it in items)
              SizedBox(
                width: w,
                child: _ToggleTile(
                  title: it.$1,
                  subtitle: _categoryInfo[it.$1]!,
                  selected: it.$2,
                  onTap: () => it.$3(!it.$2),
                  showError: _triedSave && !_hasCategory,
                ),
              ),
          ],
        );
      }),
    );
  }

  Widget _levelCard() {
    const items = [
      ('club', 'Club local', 'Club o escuela del municipio.', Icons.home_work_outlined),
      ('liga', 'Liga', 'Liga departamental o estatal.', Icons.emoji_events_outlined),
      ('regional', 'Regional', 'Selección o centro regional.', Icons.map_outlined),
      ('federacion', 'Federación nacional', 'Selección o federación del país.', Icons.flag_outlined),
    ];
    return MacroCard(
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpace.s8),
            _ToggleTile(
              title: items[i].$2,
              subtitle: items[i].$3,
              icon: items[i].$4,
              selected: _level == items[i].$1,
              onTap: () => _set(() => _level = items[i].$1),
              showError: false,
            ),
          ],
          const SizedBox(height: AppSpace.s8),
          Text(
            'Los entrenadores de un atleta pueden ser de equipos de distintos niveles; todos ven su mismo macro.',
            style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _modalitiesCard() => MacroCard(
        child: Column(
          children: [
            _ToggleTile(
              title: 'Parejas',
              subtitle: 'Dos atletas por lado (BC3 o BC4).',
              icon: Icons.people_outline,
              selected: _pairs,
              onTap: () => _set(() => _pairs = !_pairs),
              showError: _triedSave && !_hasCategory,
            ),
            const SizedBox(height: AppSpace.s8),
            _ToggleTile(
              title: 'Equipos',
              subtitle: 'Tres atletas por lado (BC1 y BC2).',
              icon: Icons.groups_outlined,
              selected: _teams,
              onTap: () => _set(() => _teams = !_teams),
              showError: _triedSave && !_hasCategory,
            ),
          ],
        ),
      );

  Widget _errorBanner(String message) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.errorBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.error.withAlpha(76)),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: AppColors.error, size: 18),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: Text(message,
                  style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm, fontWeight: FontWeight.w500)),
            ),
          ],
        ),
      );

  Widget _actions(bool wide) {
    final save = FilledButton.icon(
      onPressed: _isSaving ? null : _save,
      icon: _isSaving
          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
          : Icon(_isEditing ? Icons.save_outlined : Icons.add_rounded),
      label: Text(_isEditing ? 'Guardar cambios' : 'Crear equipo'),
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primaryFill,
        minimumSize: const Size(180, 52),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.body),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
    final cancel = OutlinedButton(
      onPressed: _isSaving ? null : () => Navigator.of(context).maybePop(),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(120, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: const Text('Cancelar'),
    );
    if (wide) {
      return Row(mainAxisAlignment: MainAxisAlignment.end, children: [cancel, const SizedBox(width: AppSpace.s12), save]);
    }
    return Row(children: [Expanded(child: cancel), const SizedBox(width: AppSpace.s12), Expanded(flex: 2, child: save)]);
  }
}

/// Opción seleccionable con título, descripción y marca.
class _ToggleTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData? icon;
  final bool selected;
  final bool showError;
  final VoidCallback onTap;

  const _ToggleTile({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.icon,
    this.showError = false,
  });

  @override
  Widget build(BuildContext context) {
    final border = selected
        ? AppColors.primary
        : showError
            ? AppColors.error.withValues(alpha: 0.5)
            : AppColors.border;
    return Semantics(
      checked: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(AppSpace.s12),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary10 : AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: border, width: selected ? 1.6 : 1),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? AppColors.primaryFill : AppColors.background,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: icon != null
                    ? Icon(icon, size: 20, color: selected ? Colors.white : AppColors.iconMuted)
                    : Text(title,
                        style: TextStyle(
                          fontSize: AppType.label,
                          fontWeight: FontWeight.w800,
                          color: selected ? Colors.white : AppColors.textSecondary,
                        )),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                    const SizedBox(height: AppSpace.s2),
                    Text(subtitle, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, height: 1.3)),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                color: selected ? AppColors.primary : AppColors.iconMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
