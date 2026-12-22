import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/services/organization_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../data/models/geo.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/location_picker.dart';
import '../../../shared/widgets/profile_image_picker.dart';
import 'entity_widgets.dart';

const _kinds = {'federacion': 'Federación', 'liga': 'Liga', 'club': 'Club', 'otra': 'Otra entidad'};
const _other = 'Otro';
const _maxLogoBytes = 2 * 1024 * 1024;

/// Perfil de la entidad (identidad, ubicación y contacto, datos legales, representante y
/// afiliaciones). Sirve para cualquier país: la ubicación usa el catálogo geográfico y la
/// identificación fiscal sugiere el tipo de cada país, con la opción de escribir otro.
class EntityProfileTab extends StatefulWidget {
  final OrgSummary org;
  final VoidCallback onSaved;
  const EntityProfileTab({super.key, required this.org, required this.onSaved});

  @override
  State<EntityProfileTab> createState() => _EntityProfileTabState();
}

class _EntityProfileTabState extends State<EntityProfileTab> {
  OrgProfile? _profile;
  String? _error;
  bool _saving = false;
  bool _dirty = false;

  final _c = <String, TextEditingController>{
    for (final k in [
      'name', 'shortName', 'description', 'website', 'social', 'postalCode', 'address', 'contactEmail', 'phone',
      'legalName', 'taxId', 'taxIdOther', 'registryNumber', 'registryIssuer', 'repName', 'repTitle', 'repDocType',
      'repDocNumber',
    ])
      k: TextEditingController(),
  };
  String _kind = 'liga';
  String? _taxIdType;
  DateTime? _foundedOn;
  GeoLocation _location = GeoLocation.empty;
  List<OrgAffiliation> _affiliations = [];
  Uint8List? _newLogo;
  String _newLogoMime = 'image/png';
  bool _removeLogo = false;

  @override
  void initState() {
    super.initState();
    for (final c in _c.values) {
      c.addListener(_touch);
    }
    _load();
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _touch() {
    if (!_dirty && _profile != null) setState(() => _dirty = true);
  }

  Future<void> _load() async {
    final r = await OrganizationService.instance.profile(widget.org.id);
    if (!mounted) return;
    setState(() {
      _error = r.error;
      if (r.data != null) _fill(r.data!);
    });
  }

  void _fill(OrgProfile p) {
    _profile = null; // evita marcar cambios mientras se llenan los campos
    void set(String k, String? v) => _c[k]!.text = v ?? '';
    set('name', p.name);
    set('shortName', p.shortName);
    set('description', p.description);
    set('website', p.website);
    set('social', p.social);
    set('postalCode', p.postalCode);
    set('address', p.address);
    set('contactEmail', p.contactEmail);
    set('phone', p.phone);
    set('legalName', p.legalName);
    set('taxId', p.taxId);
    set('registryNumber', p.registryNumber);
    set('registryIssuer', p.registryIssuer);
    set('repName', p.repName);
    set('repTitle', p.repTitle);
    set('repDocType', p.repDocType);
    set('repDocNumber', p.repDocNumber);
    _kind = _kinds.containsKey(p.kind) ? p.kind : 'liga';
    _location = p.location;
    final suggested = taxIdTypesFor(p.location.countryCode);
    if (p.taxIdType == null || suggested.contains(p.taxIdType)) {
      _taxIdType = p.taxIdType;
      _c['taxIdOther']!.text = '';
    } else {
      _taxIdType = _other;
      _c['taxIdOther']!.text = p.taxIdType!;
    }
    _foundedOn = p.foundedOn;
    _affiliations = [...p.affiliations];
    _newLogo = null;
    _removeLogo = false;
    _profile = p;
    _dirty = false;
  }

  String? _t(String k) => _c[k]!.text.trim().isEmpty ? null : _c[k]!.text.trim();

  Future<void> _save() async {
    if ((_t('name') ?? '').length < 3) {
      entitySnack(context, 'Escribe el nombre de la entidad (mínimo 3 letras).', error: true);
      return;
    }
    setState(() => _saving = true);
    final taxType = _taxIdType == _other ? _t('taxIdOther') : _taxIdType;
    final body = <String, dynamic>{
      'name': _t('name'),
      'kind': _kind,
      'shortName': _t('shortName'),
      'description': _t('description'),
      'website': _t('website'),
      'social': _t('social'),
      ..._location.toApi(),
      'postalCode': _t('postalCode'),
      'address': _t('address'),
      'contactEmail': _t('contactEmail'),
      'phone': _t('phone'),
      'legalName': _t('legalName'),
      'taxIdType': taxType,
      'taxId': _t('taxId'),
      'registryNumber': _t('registryNumber'),
      'registryIssuer': _t('registryIssuer'),
      'foundedOn': _foundedOn == null
          ? null
          : DateTime.utc(_foundedOn!.year, _foundedOn!.month, _foundedOn!.day, 12).toIso8601String(),
      'repName': _t('repName'),
      'repTitle': _t('repTitle'),
      'repDocType': _t('repDocType'),
      'repDocNumber': _t('repDocNumber'),
      'affiliations': [for (final a in _affiliations) a.toJson()],
      'logo': _newLogo == null ? null : 'data:$_newLogoMime;base64,${base64Encode(_newLogo!)}',
      'removeLogo': _removeLogo,
    };
    final r = await OrganizationService.instance.saveProfile(widget.org.id, body);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (r.data != null) _fill(r.data!);
    });
    entitySnack(context, r.data != null ? 'Perfil de la entidad guardado.' : (r.error ?? 'No se pudo guardar.'), error: r.data == null);
    if (r.data != null) widget.onSaved();
  }

  Future<void> _pickLogo() async {
    final hasLogo = (_newLogo != null) || (_profile?.logo != null && !_removeLogo);
    final choice = await ProfileImagePicker.pickOrRemove(
      context,
      canRemove: hasLogo,
      title: 'Logo de la entidad',
      removeSubtitle: 'Volver a mostrar las iniciales',
      frontCamera: false,
    );
    if (choice == null || !mounted) return;
    if (choice.remove) {
      setState(() {
        _newLogo = null;
        _removeLogo = true;
        _dirty = true;
      });
      return;
    }
    final file = choice.file!;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    if (bytes.length > _maxLogoBytes) {
      entitySnack(context, 'El logo supera el máximo de 2 MB. Elige uno más liviano.', error: true);
      return;
    }
    setState(() {
      _newLogo = bytes;
      _newLogoMime = file.mimeType ?? (file.name.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg');
      _removeLogo = false;
      _dirty = true;
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _foundedOn ?? DateTime(now.year - 5),
      firstDate: DateTime(1800),
      lastDate: now,
      helpText: 'Fecha de constitución',
    );
    if (picked != null) {
      setState(() {
        _foundedOn = picked;
        _dirty = true;
      });
    }
  }

  Future<void> _editAffiliation([int? index]) async {
    final current = index == null ? null : _affiliations[index];
    final result = await showDialog<OrgAffiliation>(context: context, builder: (_) => _AffiliationDialog(initial: current));
    if (result == null || !mounted) return;
    setState(() {
      if (index == null) {
        _affiliations.add(result);
      } else {
        _affiliations[index] = result;
      }
      _dirty = true;
    });
  }

  // ── UI ────────────────────────────────────────────────────────────

  InputDecoration _dec(String label, {String? hint, IconData? icon}) => InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: icon == null ? null : Icon(icon, size: 20),
        isDense: true,
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      );

  Widget _field(String key, String label,
          {String? hint, IconData? icon, TextInputType? keyboard, int maxLines = 1, int? maxLength}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.s12),
        child: TextField(
          controller: _c[key],
          keyboardType: keyboard,
          maxLines: maxLines,
          minLines: 1,
          maxLength: maxLength,
          decoration: _dec(label, hint: hint, icon: icon).copyWith(counterText: ''),
        ),
      );

  /// Dos campos lado a lado cuando hay espacio.
  Widget _pair(Widget a, Widget b) => LayoutBuilder(
        builder: (context, c) => c.maxWidth < 420
            ? Column(children: [a, b])
            : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: a),
                const SizedBox(width: AppSpace.s12),
                Expanded(child: b),
              ]),
      );

  Widget _section(IconData icon, String title, String subtitle, List<Widget> children) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.s16),
        child: EntityCard(
          padding: const EdgeInsets.all(AppSpace.s16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(AppRadius.sm)),
                child: Icon(icon, size: 18, color: AppColors.primary),
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.bold, color: AppColors.textStrong)),
                  Text(subtitle, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                ]),
              ),
            ]),
            const SizedBox(height: AppSpace.s16),
            ...children,
          ]),
        ),
      );

  Widget _logo(double size) {
    ImageProvider? image;
    if (_newLogo != null) {
      image = MemoryImage(_newLogo!);
    } else if (!_removeLogo && _profile?.logo != null) {
      final data = _profile!.logo!;
      final comma = data.indexOf(',');
      try {
        image = MemoryImage(base64Decode(comma >= 0 ? data.substring(comma + 1) : data));
      } catch (_) {}
    }
    final initials = (_t('shortName') ?? _t('name') ?? '?');
    return InkWell(
      onTap: _pickLogo,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          gradient: LinearGradient(colors: [const Color(0xFF2F5D78), AppColors.primaryFill]),
          image: image == null ? null : DecorationImage(image: image, fit: BoxFit.cover),
        ),
        alignment: Alignment.center,
        child: image != null
            ? null
            : Text(
                initials.length <= 4 ? initials.toUpperCase() : initials.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(3).map((w) => w[0].toUpperCase()).join(),
                style: TextStyle(color: AppColors.white, fontWeight: FontWeight.w800, fontSize: size * 0.28),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _profile;
    if (p == null) {
      return Center(
        child: _error == null ? CircularProgressIndicator(color: AppColors.primary) : EntityError(message: _error!, onRetry: _load),
      );
    }
    final taxTypes = taxIdTypesFor(_location.countryCode);

    final header = EntityCard(
      padding: const EdgeInsets.all(AppSpace.s16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _logo(72),
          const SizedBox(width: AppSpace.s16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_t('name') ?? p.name, style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w800)),
              const SizedBox(height: AppSpace.s2),
              Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(
                  [_kinds[_kind] ?? 'Entidad', _location.countryName, _location.municipalityName ?? _location.city]
                      .whereType<String>()
                      .where((s) => s.isNotEmpty)
                      .join(' · '),
                  style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary),
                ),
                EntityTag(
                  text: p.legalComplete ? 'Datos legales completos' : 'Datos legales pendientes',
                  tone: p.legalComplete ? EntityTone.success : EntityTone.warning,
                ),
              ]),
              TextButton(
                onPressed: _pickLogo,
                style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                child: const Text('Cambiar logo · JPG o PNG, máx. 2 MB'),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: AppSpace.s8),
        Text(
          'El nombre, el logo y la descripción los ven tus miembros en las invitaciones y en la app. '
          'Los datos legales solo los ven los administradores de la entidad y el equipo de Boccia Coaching.',
          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
        ),
      ]),
    );

    final identity = _section(Icons.account_balance_outlined, 'Identidad', 'Cómo te ven tus miembros', [
      _field('name', 'Nombre público', maxLength: 120),
      _pair(
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.s12),
          child: DropdownButtonFormField<String>(
            initialValue: _kind,
            decoration: _dec('Tipo'),
            items: [for (final e in _kinds.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (v) => setState(() {
              _kind = v ?? _kind;
              _dirty = true;
            }),
          ),
        ),
        _field('shortName', 'Siglas', hint: 'Ej.: LBC', maxLength: 20),
      ),
      _field('description', 'Descripción', hint: 'A qué se dedica la entidad, desde cuándo, a quién representa…', maxLines: 4, maxLength: 1000),
      _pair(
        _field('website', 'Sitio web', hint: 'https://…', keyboard: TextInputType.url, icon: Icons.language_rounded, maxLength: 300),
        _field('social', 'Redes sociales', hint: '@usuario', icon: Icons.alternate_email_rounded, maxLength: 200),
      ),
    ]);

    final contact = _section(Icons.place_outlined, 'Ubicación y contacto', 'Dirección y medios de contacto oficiales', [
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.s12),
        child: LocationPicker(
          key: ValueKey('loc-${p.organizationId}'),
          initial: _location,
          rowBreakpoint: 9999,
          onChanged: (v) => setState(() {
            _location = v;
            _dirty = true;
            // Cambió el país: si el tipo elegido no es de ese país, se conserva como "Otro".
            final types = taxIdTypesFor(v.countryCode);
            if (_taxIdType != null && _taxIdType != _other && !types.contains(_taxIdType)) {
              _c['taxIdOther']!.text = _taxIdType!;
              _taxIdType = _other;
            }
          }),
        ),
      ),
      _pair(
        _field('postalCode', 'Código postal', maxLength: 20),
        _field('phone', 'Teléfono', hint: '+57 300 000 0000', keyboard: TextInputType.phone, icon: Icons.phone_outlined, maxLength: 30),
      ),
      _field('address', 'Dirección', icon: Icons.home_work_outlined, maxLength: 200),
      _field('contactEmail', 'Correo de contacto', keyboard: TextInputType.emailAddress, icon: Icons.mail_outline_rounded, maxLength: 200),
    ]);

    final legal = _section(Icons.gavel_rounded, 'Datos legales',
        _location.countryName == null ? 'Elige el país para sugerir el tipo de identificación' : 'Según ${_location.countryName}', [
      _field('legalName', 'Razón social o nombre legal', maxLength: 200),
      _pair(
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.s12),
          child: DropdownButtonFormField<String?>(
            key: ValueKey('tax-${_location.countryCode}'),
            initialValue: _taxIdType,
            decoration: _dec('Tipo de identificación fiscal'),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('Sin especificar')),
              for (final t in taxTypes) DropdownMenuItem<String?>(value: t, child: Text(t)),
              const DropdownMenuItem<String?>(value: _other, child: Text('Otro…')),
            ],
            onChanged: (v) => setState(() {
              _taxIdType = v;
              _dirty = true;
            }),
          ),
        ),
        _field('taxId', 'Número', maxLength: 40),
      ),
      if (_taxIdType == _other) _field('taxIdOther', 'Nombre del identificador', hint: 'Ej.: VAT, ABN, TIN…', maxLength: 40),
      _pair(
        _field('registryNumber', 'Registro o personería jurídica', maxLength: 80),
        _field('registryIssuer', 'Otorgado por', maxLength: 120),
      ),
      InkWell(
        onTap: _pickDate,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InputDecorator(
          decoration: _dec('Fecha de constitución', icon: Icons.event_outlined).copyWith(
            suffixIcon: _foundedOn == null
                ? null
                : IconButton(
                    tooltip: 'Quitar fecha',
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () => setState(() {
                      _foundedOn = null;
                      _dirty = true;
                    }),
                  ),
          ),
          child: Text(_foundedOn == null ? 'Sin fecha' : entityDate(_foundedOn!),
              style: TextStyle(color: _foundedOn == null ? AppColors.textSecondary : AppColors.textPrimary)),
        ),
      ),
    ]);

    final rep = _section(Icons.badge_outlined, 'Representante legal', 'Persona que firma por la entidad', [
      _pair(_field('repName', 'Nombre completo', maxLength: 120), _field('repTitle', 'Cargo', hint: 'Ej.: Presidente', maxLength: 80)),
      _pair(
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.s12),
          child: LayoutBuilder(
            builder: (context, c) => DropdownMenu<String>(
              controller: _c['repDocType'],
              width: c.maxWidth,
              label: const Text('Tipo de documento'),
              hintText: 'Elige o escribe',
              enableFilter: false,
              requestFocusOnTap: true,
              dropdownMenuEntries: [for (final d in representativeDocTypes) DropdownMenuEntry(value: d, label: d)],
            ),
          ),
        ),
        _field('repDocNumber', 'Número de documento', maxLength: 40),
      ),
    ]);

    final affiliations = _section(Icons.handshake_outlined, 'Afiliaciones', 'Organismos a los que pertenece', [
      if (_affiliations.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.s8),
          child: Text('Sin afiliaciones registradas.', style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
        ),
      for (final (i, a) in _affiliations.indexed) ...[
        if (i > 0) Divider(height: 1, color: AppColors.background),
        EntityListTile(
          leading: Icon(Icons.verified_outlined, color: AppColors.primary),
          title: a.name,
          subtitle: [if ((a.kind ?? '').isNotEmpty) a.kind!, if ((a.code ?? '').isNotEmpty) 'código ${a.code}'].join(' · '),
          onTap: () => _editAffiliation(i),
          trailing: TextButton(
            onPressed: () => setState(() {
              _affiliations.removeAt(i);
              _dirty = true;
            }),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Quitar'),
          ),
        ),
      ],
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: _affiliations.length >= 15 ? null : () => _editAffiliation(),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Agregar afiliación'),
        ),
      ),
    ]);

    return Column(children: [
      Expanded(
        child: LayoutBuilder(builder: (context, c) {
          final wide = c.maxWidth >= 1000;
          return ListView(
            padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s24),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1440),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    header,
                    const SizedBox(height: AppSpace.s16),
                    if (wide)
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(child: Column(children: [identity, contact])),
                        const SizedBox(width: AppSpace.s16),
                        Expanded(child: Column(children: [legal, rep, affiliations])),
                      ])
                    else ...[
                      identity,
                      contact,
                      legal,
                      rep,
                      affiliations,
                    ],
                  ]),
                ),
              ),
            ],
          );
        }),
      ),
      // Barra para guardar, siempre visible.
      Container(
        decoration: BoxDecoration(color: AppColors.surface, border: Border(top: BorderSide(color: AppColors.border))),
        padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s12 + MediaQuery.of(context).padding.bottom),
        child: Row(children: [
          Expanded(
            child: Text(
              _dirty ? 'Tienes cambios sin guardar.' : 'Todo guardado.',
              style: TextStyle(fontSize: AppType.label, color: _dirty ? AppColors.warning : AppColors.textSecondary),
            ),
          ),
          if (_dirty) ...[
            AppButton.secondary(
              onPressed: _saving ? null : () => setState(() => _fill(_profile!)),
              child: const Text('Descartar'),
            ),
            const SizedBox(width: AppSpace.s8),
          ],
          AppButton.primary(
            onPressed: _saving || !_dirty ? null : _save,
            loading: _saving,
            child: const Text('Guardar cambios'),
          ),
        ]),
      ),
    ]);
  }
}

class _AffiliationDialog extends StatefulWidget {
  final OrgAffiliation? initial;
  const _AffiliationDialog({this.initial});

  @override
  State<_AffiliationDialog> createState() => _AffiliationDialogState();
}

class _AffiliationDialogState extends State<_AffiliationDialog> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final _kind = TextEditingController(text: widget.initial?.kind ?? '');
  late final _code = TextEditingController(text: widget.initial?.code ?? '');

  static const _suggestions = ['Federación nacional', 'Comité paralímpico', 'Federación internacional', 'Liga regional', 'Ministerio o ente deportivo'];

  @override
  void dispose() {
    _name.dispose();
    _kind.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.initial == null ? 'Agregar afiliación' : 'Editar afiliación'),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
              controller: _name,
              autofocus: true,
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'Organismo', hintText: 'Ej.: World Boccia', border: OutlineInputBorder()),
            ),
            TextField(
              controller: _kind,
              maxLength: 60,
              decoration: const InputDecoration(labelText: 'Tipo (opcional)', border: OutlineInputBorder()),
            ),
            Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
              for (final s in _suggestions) ActionChip(label: Text(s), onPressed: () => setState(() => _kind.text = s)),
            ]),
            const SizedBox(height: AppSpace.s12),
            TextField(
              controller: _code,
              maxLength: 40,
              decoration: const InputDecoration(labelText: 'Código de afiliación (opcional)', border: OutlineInputBorder()),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          AppButton.primary(
            onPressed: () {
              final name = _name.text.trim();
              if (name.isEmpty) return;
              Navigator.pop(
                context,
                OrgAffiliation(
                  name: name,
                  kind: _kind.text.trim().isEmpty ? null : _kind.text.trim(),
                  code: _code.text.trim().isEmpty ? null : _code.text.trim(),
                ),
              );
            },
            child: const Text('Guardar'),
          ),
        ],
      );
}
