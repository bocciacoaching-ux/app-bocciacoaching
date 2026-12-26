import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

import '../../../core/services/organization_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../data/models/geo.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/location_picker.dart';
import '../../../shared/widgets/profile_image_picker.dart';
import 'entity_widgets.dart';

const _kindKeys = ['federacion', 'liga', 'club', 'otra'];
String _kindLabel(String? k) => switch (k) {
      'federacion' => 'ent.kind.federacion'.tr,
      'liga' => 'ent.kind.liga'.tr,
      'club' => 'ent.kind.club'.tr,
      'otra' => 'pf.kindOtra'.tr,
      _ => 'ent.entidad'.tr,
    };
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
    _kind = _kindKeys.contains(p.kind) ? p.kind : 'liga';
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
      entitySnack(context, 'pf.nombreMin'.tr, error: true);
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
    entitySnack(context, r.data != null ? 'pf.guardado'.tr : (r.error ?? 'pf.noGuardado'.tr), error: r.data == null);
    if (r.data != null) widget.onSaved();
  }

  Future<void> _pickLogo() async {
    final hasLogo = (_newLogo != null) || (_profile?.logo != null && !_removeLogo);
    final choice = await ProfileImagePicker.pickOrRemove(
      context,
      canRemove: hasLogo,
      title: 'pf.logoTitulo'.tr,
      removeSubtitle: 'pf.logoIniciales'.tr,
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
      entitySnack(context, 'pf.logoMax'.tr, error: true);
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
      helpText: 'pf.fechaConstitucion'.tr,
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
          gradient: LinearGradient(colors: [AppColors.headerGradientTop, AppColors.headerGradientBottom]),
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
                  [_kindLabel(_kind), _location.countryName, _location.municipalityName ?? _location.city]
                      .whereType<String>()
                      .where((s) => s.isNotEmpty)
                      .join(' · '),
                  style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary),
                ),
                EntityTag(
                  text: p.legalComplete ? 'pf.datosCompletos'.tr : 'pf.datosPendientes'.tr,
                  tone: p.legalComplete ? EntityTone.success : EntityTone.warning,
                ),
              ]),
              TextButton(
                onPressed: _pickLogo,
                style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                child: Text('pf.cambiarLogo'.tr),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: AppSpace.s8),
        Text(
          'pf.vistaInfo'.tr,
          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
        ),
      ]),
    );

    final identity = _section(Symbols.account_balance_rounded, 'pf.secIdentidad'.tr, 'pf.secIdentidadSub'.tr, [
      _field('name', 'pf.nombrePublico'.tr, maxLength: 120),
      _pair(
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.s12),
          child: DropdownButtonFormField<String>(
            initialValue: _kind,
            decoration: _dec('pf.tipo'.tr),
            items: [for (final k in _kindKeys) DropdownMenuItem(value: k, child: Text(_kindLabel(k)))],
            onChanged: (v) => setState(() {
              _kind = v ?? _kind;
              _dirty = true;
            }),
          ),
        ),
        _field('shortName', 'pf.siglas'.tr, hint: 'entityProfile.ejLbc'.tr, maxLength: 20),
      ),
      _field('description', 'pf.descripcion'.tr, hint: 'pf.descripcionHint'.tr, maxLines: 4, maxLength: 1000),
      _pair(
        _field('website', 'pf.sitioWeb'.tr, hint: 'https://…', keyboard: TextInputType.url, icon: Symbols.language_rounded, maxLength: 300),
        _field('social', 'pf.redes'.tr, hint: '@usuario', icon: Symbols.alternate_email_rounded, maxLength: 200),
      ),
    ]);

    final contact = _section(Symbols.place_rounded, 'pf.secUbicacion'.tr, 'pf.secUbicacionSub'.tr, [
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
        _field('postalCode', 'pf.codigoPostal'.tr, maxLength: 20),
        _field('phone', 'pf.telefono'.tr, hint: '+57 300 000 0000', keyboard: TextInputType.phone, icon: Symbols.phone_rounded, maxLength: 30),
      ),
      _field('address', 'pf.direccion'.tr, icon: Symbols.home_work_rounded, maxLength: 200),
      _field('contactEmail', 'pf.correoContacto'.tr, keyboard: TextInputType.emailAddress, icon: Symbols.mail_outline_rounded, maxLength: 200),
    ]);

    final legal = _section(Symbols.gavel_rounded, 'pf.secLegales'.tr,
        _location.countryName == null ? 'pf.eligePais'.tr : 'pf.segunPais'.trParams({'pais': '${_location.countryName}'}), [
      _field('legalName', 'pf.razonSocial'.tr, maxLength: 200),
      _pair(
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.s12),
          child: DropdownButtonFormField<String?>(
            key: ValueKey('tax-${_location.countryCode}'),
            initialValue: _taxIdType,
            decoration: _dec('pf.tipoIdFiscal'.tr),
            items: [
              DropdownMenuItem<String?>(value: null, child: Text('pf.sinEspecificar'.tr)),
              for (final t in taxTypes) DropdownMenuItem<String?>(value: t, child: Text(t)),
              DropdownMenuItem<String?>(value: _other, child: Text('pf.otroPuntos'.tr)),
            ],
            onChanged: (v) => setState(() {
              _taxIdType = v;
              _dirty = true;
            }),
          ),
        ),
        _field('taxId', 'pf.numero'.tr, maxLength: 40),
      ),
      if (_taxIdType == _other) _field('taxIdOther', 'pf.nombreIdentificador'.tr, hint: 'entityProfile.ejVatAbnTin'.tr, maxLength: 40),
      _pair(
        _field('registryNumber', 'pf.registro'.tr, maxLength: 80),
        _field('registryIssuer', 'pf.otorgadoPor'.tr, maxLength: 120),
      ),
      InkWell(
        onTap: _pickDate,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InputDecorator(
          decoration: _dec('pf.fechaConstitucion'.tr, icon: Symbols.event_rounded).copyWith(
            suffixIcon: _foundedOn == null
                ? null
                : IconButton(
                    tooltip: 'pf.quitarFecha'.tr,
                    icon: const Icon(Symbols.close_rounded, size: 18),
                    onPressed: () => setState(() {
                      _foundedOn = null;
                      _dirty = true;
                    }),
                  ),
          ),
          child: Text(_foundedOn == null ? 'pf.sinFecha'.tr : entityDate(_foundedOn!),
              style: TextStyle(color: _foundedOn == null ? AppColors.textSecondary : AppColors.textPrimary)),
        ),
      ),
    ]);

    final rep = _section(Symbols.badge_rounded, 'pf.secRepresentante'.tr, 'pf.secRepresentanteSub'.tr, [
      _pair(_field('repName', 'pf.nombreCompleto'.tr, maxLength: 120), _field('repTitle', 'pf.cargo'.tr, hint: 'pf.cargoHint'.tr, maxLength: 80)),
      _pair(
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.s12),
          child: LayoutBuilder(
            builder: (context, c) => DropdownMenu<String>(
              controller: _c['repDocType'],
              width: c.maxWidth,
              label: Text('pf.tipoDocumento'.tr),
              hintText: 'pf.eligeEscribe'.tr,
              enableFilter: false,
              requestFocusOnTap: true,
              dropdownMenuEntries: [for (final d in representativeDocTypes) DropdownMenuEntry(value: d, label: d)],
            ),
          ),
        ),
        _field('repDocNumber', 'pf.numeroDocumento'.tr, maxLength: 40),
      ),
    ]);

    final affiliations = _section(Symbols.handshake_rounded, 'pf.secAfiliaciones'.tr, 'pf.secAfiliacionesSub'.tr, [
      if (_affiliations.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.s8),
          child: Text('pf.sinAfiliaciones'.tr, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
        ),
      for (final (i, a) in _affiliations.indexed) ...[
        if (i > 0) Divider(height: 1, color: AppColors.background),
        EntityListTile(
          leading: Icon(Symbols.verified_rounded, color: AppColors.primary),
          title: a.name,
          subtitle: [if ((a.kind ?? '').isNotEmpty) a.kind!, if ((a.code ?? '').isNotEmpty) 'entityProfile.codigo'.trParams({'a': '${a.code}'})].join(' · '),
          onTap: () => _editAffiliation(i),
          trailing: TextButton(
            onPressed: () => setState(() {
              _affiliations.removeAt(i);
              _dirty = true;
            }),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: Text('eq.quitar'.tr),
          ),
        ),
      ],
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: _affiliations.length >= 15 ? null : () => _editAffiliation(),
          icon: const Icon(Symbols.add_rounded),
          label: Text('pf.agregarAfiliacion'.tr),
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
              _dirty ? 'pf.cambiosSinGuardar'.tr : 'pf.todoGuardado'.tr,
              style: TextStyle(fontSize: AppType.label, color: _dirty ? AppColors.warning : AppColors.textSecondary),
            ),
          ),
          if (_dirty) ...[
            AppButton.secondary(
              onPressed: _saving ? null : () => setState(() => _fill(_profile!)),
              child: Text('pf.descartar'.tr),
            ),
            const SizedBox(width: AppSpace.s8),
          ],
          AppButton.primary(
            onPressed: _saving || !_dirty ? null : _save,
            loading: _saving,
            child: Text('pf.guardarCambios'.tr),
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
        title: Text(widget.initial == null ? 'pf.agregarAfiliacion'.tr : 'pf.editarAfiliacion'.tr),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
              controller: _name,
              autofocus: true,
              maxLength: 120,
              decoration: InputDecoration(labelText: 'pf.organismo'.tr, hintText: 'entityProfile.ejWorldBoccia'.tr, border: const OutlineInputBorder()),
            ),
            TextField(
              controller: _kind,
              maxLength: 60,
              decoration: InputDecoration(labelText: 'pf.tipoOpcional'.tr, border: const OutlineInputBorder()),
            ),
            Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
              for (final s in _suggestions) ActionChip(label: Text(s), onPressed: () => setState(() => _kind.text = s)),
            ]),
            const SizedBox(height: AppSpace.s12),
            TextField(
              controller: _code,
              maxLength: 40,
              decoration: InputDecoration(labelText: 'pf.codigoAfiliacion'.tr, border: const OutlineInputBorder()),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text('comun.cancelar'.tr)),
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
            child: Text('comun.guardar'.tr),
          ),
        ],
      );
}
