import 'package:get/get.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/services/geo_service.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/geo.dart';
import 'app_modal.dart';
import '../../core/theme/app_dimens.dart';

typedef GeoDecoration = InputDecoration Function(String label, IconData icon, {String? hint});

InputDecoration _defaultDecoration(String label, IconData icon, {String? hint}) => InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, size: 20),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      isDense: true,
    );

/// Selector de ubicación por niveles: país (ISO 3166-1) → departamento/estado
/// (ISO 3166-2) → municipio (DIVIPOLA en Colombia, IBGE en Brasil) o ciudad
/// escrita a mano en los demás países.
class LocationPicker extends StatefulWidget {
  final GeoLocation initial;
  final ValueChanged<GeoLocation> onChanged;

  /// Muestra el municipio (o la ciudad en países sin municipios).
  final bool showCity;

  /// Muestra el departamento/estado.
  final bool showSubdivision;

  /// Desde este ancho los campos van en una fila.
  final double rowBreakpoint;
  final GeoDecoration? decoration;
  final bool enabled;

  const LocationPicker({
    super.key,
    this.initial = GeoLocation.empty,
    required this.onChanged,
    this.showCity = true,
    this.showSubdivision = true,
    this.rowBreakpoint = 640,
    this.decoration,
    this.enabled = true,
  });

  @override
  State<LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends State<LocationPicker> {
  final _geo = GeoService.instance;
  late GeoLocation _value;
  GeoCountry? _country;
  bool _hasSubdivisions = true;
  late final TextEditingController _city;
  String? _error;

  GeoDecoration get _dec => widget.decoration ?? _defaultDecoration;

  @override
  void initState() {
    super.initState();
    _value = widget.initial;
    _city = TextEditingController(text: _value.city ?? '');
    _hydrate();
  }

  @override
  void dispose() {
    _city.dispose();
    super.dispose();
  }

  /// Completa los nombres y los datos del país de la ubicación inicial.
  Future<void> _hydrate() async {
    final v = _value;
    if (v.isEmpty) return;
    try {
      var full = v;
      if (v.countryName == null ||
          (v.subdivisionCode != null && v.subdivisionName == null) ||
          (v.municipalityCode != null && v.municipalityName == null)) {
        full = await _geo.resolve(
          countryCode: v.countryCode,
          subdivisionCode: v.subdivisionCode,
          municipalityCode: v.municipalityCode,
          city: v.city,
        );
      }
      final c = await _geo.country(full.countryCode);
      final subs = c == null ? const <GeoSubdivision>[] : await _geo.subdivisions(c.code);
      if (!mounted) return;
      setState(() {
        _value = full;
        _country = c;
        _hasSubdivisions = subs.isNotEmpty;
      });
    } on GeoException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {}
  }

  void _emit(GeoLocation v) {
    setState(() => _value = v);
    widget.onChanged(v);
  }

  Future<void> _pickCountry() async {
    final c = await showGeoSheet<GeoCountry>(
      context,
      title: 'register.pais'.tr,
      load: _geo.countries,
      label: (c) => c.name,
      leading: (c) => c.flag,
      searchKeys: (c) => [c.name, c.nameEn, c.code, c.alpha3],
      selected: (c) => c.code == _value.countryCode,
    );
    if (c == null || c.code == _value.countryCode) return;
    _city.clear();
    List<GeoSubdivision> subs = const [];
    try {
      subs = await _geo.subdivisions(c.code);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _country = c;
      _hasSubdivisions = subs.isNotEmpty;
    });
    _emit(GeoLocation(countryCode: c.code, countryName: c.name));
  }

  Future<void> _pickSubdivision() async {
    final cc = _value.countryCode;
    if (cc == null) return;
    final s = await showGeoSheet<GeoSubdivision>(
      context,
      title: _subLabel,
      load: () => _geo.subdivisions(cc),
      label: (s) => s.name,
      subtitle: (s) => s.type,
      searchKeys: (s) => [s.name, s.code],
      selected: (s) => s.code == _value.subdivisionCode,
    );
    if (s == null || s.code == _value.subdivisionCode) return;
    _emit(GeoLocation(
      countryCode: _value.countryCode,
      countryName: _value.countryName,
      subdivisionCode: s.code,
      subdivisionName: s.name,
      city: _country?.hasMunicipalities == true ? null : _value.city,
    ));
  }

  Future<void> _pickMunicipality() async {
    final sc = _value.subdivisionCode;
    if (sc == null) return;
    final m = await showGeoSheet<GeoMunicipality>(
      context,
      title: _munLabel,
      load: () => _geo.municipalities(sc),
      label: (m) => m.name,
      subtitle: (m) => m.type == 'Municipio' || m.type == _munLabel ? null : m.type,
      searchKeys: (m) => [m.name, m.code],
      selected: (m) => m.code == _value.municipalityCode,
    );
    if (m == null) return;
    _emit(GeoLocation(
      countryCode: _value.countryCode,
      countryName: _value.countryName,
      subdivisionCode: _value.subdivisionCode,
      subdivisionName: _value.subdivisionName,
      municipalityCode: m.code,
      municipalityName: m.name,
    ));
  }

  String get _subLabel => _country?.subdivisionLabel ?? 'Departamento / estado';
  String get _munLabel => _country?.municipalityTitle ?? 'Municipio';

  @override
  Widget build(BuildContext context) {
    final hasCountry = _value.countryCode != null;
    final muni = _country?.hasMunicipalities == true;
    final fields = <Widget>[
      _GeoField(
        decoration: _dec('register.pais'.tr, Symbols.public_rounded),
        value: hasCountry ? '${_country?.flag ?? ''} ${_value.countryName ?? _value.countryCode}'.trim() : null,
        placeholder: 'locationPicker.seleccionaPais'.tr,
        enabled: widget.enabled,
        onTap: _pickCountry,
        onClear: hasCountry && widget.enabled
            ? () {
                _city.clear();
                setState(() => _country = null);
                _emit(GeoLocation.empty);
              }
            : null,
      ),
      if (widget.showSubdivision && (!hasCountry || _hasSubdivisions))
        _GeoField(
          decoration: _dec(_subLabel, Symbols.map_rounded),
          value: _value.subdivisionName,
          placeholder: hasCountry ? 'editProfile.selecciona'.tr : 'locationPicker.primeroPais'.tr,
          enabled: widget.enabled && hasCountry,
          onTap: _pickSubdivision,
          onClear: _value.subdivisionCode != null && widget.enabled
              ? () => _emit(GeoLocation(
                    countryCode: _value.countryCode,
                    countryName: _value.countryName,
                    city: muni ? null : _value.city,
                  ))
              : null,
        ),
      if (widget.showCity)
        muni
            ? _GeoField(
                decoration: _dec(_munLabel, Symbols.location_city_rounded),
                value: _value.municipalityName,
                placeholder: _value.subdivisionCode == null ? 'locationPicker.primero'.trParams({'a': '${_subLabel.toLowerCase()}'}) : 'editProfile.selecciona'.tr,
                enabled: widget.enabled && _value.subdivisionCode != null,
                onTap: _pickMunicipality,
                onClear: _value.municipalityCode != null && widget.enabled
                    ? () => _emit(GeoLocation(
                          countryCode: _value.countryCode,
                          countryName: _value.countryName,
                          subdivisionCode: _value.subdivisionCode,
                          subdivisionName: _value.subdivisionName,
                        ))
                    : null,
              )
            : TextField(
                controller: _city,
                enabled: widget.enabled && hasCountry,
                textCapitalization: TextCapitalization.words,
                maxLength: 100,
                decoration: _dec('Ciudad', Symbols.location_city_rounded, hint: hasCountry ? 'locationPicker.escribeCiudad'.tr : 'locationPicker.primeroPais'.tr)
                    .copyWith(counterText: ''),
                onChanged: (t) => _emit(GeoLocation(
                  countryCode: _value.countryCode,
                  countryName: _value.countryName,
                  subdivisionCode: _value.subdivisionCode,
                  subdivisionName: _value.subdivisionName,
                  city: t.trim().isEmpty ? null : t.trim(),
                )),
              ),
    ];

    return LayoutBuilder(builder: (context, c) {
      final row = c.maxWidth >= widget.rowBreakpoint && fields.length > 1;
      final content = row
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < fields.length; i++) ...[
                  if (i > 0) const SizedBox(width: AppSpace.s12),
                  Expanded(child: fields[i]),
                ],
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < fields.length; i++) ...[
                  if (i > 0) const SizedBox(height: AppSpace.s12),
                  fields[i],
                ],
              ],
            );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          content,
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.s6),
              child: Text(_error!, style: TextStyle(color: AppColors.error, fontSize: AppType.label)),
            ),
        ],
      );
    });
  }
}

/// Campo de un solo lugar para eventos y torneos: busca municipios,
/// departamentos y países en un mismo cuadro y guarda el código más específico.
class PlaceSearchField extends StatefulWidget {
  /// Código guardado: municipio (DIVIPOLA/IBGE), ISO 3166-2 o país.
  final String? initialCode;
  final ValueChanged<GeoLocation?> onChanged;
  final String? _label;
  String get label => _label ?? 'lp.ciudad'.tr;
  final GeoDecoration? decoration;

  const PlaceSearchField({
    super.key,
    this.initialCode,
    required this.onChanged,
    String? label,
    this.decoration,
  }) : _label = label;

  @override
  State<PlaceSearchField> createState() => _PlaceSearchFieldState();
}

class _PlaceSearchFieldState extends State<PlaceSearchField> {
  GeoLocation? _value;

  @override
  void initState() {
    super.initState();
    final code = widget.initialCode;
    if (code != null && code.isNotEmpty) {
      GeoService.instance.resolvePlace(code).then((v) {
        if (mounted && v != null) setState(() => _value = v);
      });
    }
  }

  Future<void> _open() async {
    final picked = await showAppModal<GeoLocation>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _PlaceSearchSheet(),
    );
    if (picked == null) return;
    setState(() => _value = picked);
    widget.onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final dec = (widget.decoration ?? _defaultDecoration)(widget.label, Symbols.place_rounded);
    return _GeoField(
      decoration: dec,
      value: _value?.display,
      placeholder: 'locationPicker.buscaCiudadDepartamentoPais'.tr,
      onTap: _open,
      onClear: _value == null
          ? null
          : () {
              setState(() => _value = null);
              widget.onChanged(null);
            },
    );
  }
}

class _PlaceSearchSheet extends StatefulWidget {
  const _PlaceSearchSheet();

  @override
  State<_PlaceSearchSheet> createState() => _PlaceSearchSheetState();
}

class _PlaceSearchSheetState extends State<_PlaceSearchSheet> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  List<GeoLocation> _results = const [];
  List<GeoCountry> _countries = const [];
  bool _loading = false;
  String? _error;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    GeoService.instance.countries().then((c) {
      if (mounted) setState(() => _countries = c);
    }).catchError((Object e) {
      if (mounted) setState(() => _error = e.toString());
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onQuery(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 280), () => _search(q.trim()));
  }

  Future<void> _search(String q) async {
    final seq = ++_seq;
    if (q.length < 2) {
      setState(() {
        _results = const [];
        _loading = false;
      });
      return;
    }
    setState(() => _loading = true);
    try {
      final r = await GeoService.instance.search(q, limit: 25);
      if (!mounted || seq != _seq) return;
      setState(() {
        _results = r;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = normalizeGeo(_ctrl.text.trim());
    final countryMatches = q.length < 2
        ? const <GeoCountry>[]
        : _countries
            .where((c) => normalizeGeo(c.name).contains(q) || normalizeGeo(c.nameEn).contains(q))
            .take(6)
            .toList();
    return _SheetFrame(
      title: 'locationPicker.buscarLugar'.tr,
      search: TextField(
        controller: _ctrl,
        autofocus: true,
        onChanged: (v) {
          setState(() {});
          _onQuery(v);
        },
        decoration: _searchDecoration('locationPicker.monteriaAntioquiaBrasil'.tr),
      ),
      child: _ctrl.text.trim().length < 2
          ? _SheetHint('locationPicker.escribeMenos2Letras'.tr)
          : _loading && _results.isEmpty && countryMatches.isEmpty
              ? const Center(child: Padding(padding: EdgeInsets.all(AppSpace.s24), child: CircularProgressIndicator()))
              : (_results.isEmpty && countryMatches.isEmpty)
                  ? _SheetHint(_error ?? 'locationPicker.sinResultados'.tr)
                  : ListView(
                      shrinkWrap: true,
                      children: [
                        for (final c in countryMatches)
                          ListTile(
                            leading: Text(c.flag, style: const TextStyle(fontSize: AppType.title)),
                            title: Text(c.name),
                            subtitle: Text('register.pais'.tr),
                            onTap: () => Navigator.pop(context, GeoLocation(countryCode: c.code, countryName: c.name)),
                          ),
                        for (final p in _results)
                          ListTile(
                            leading: Icon(
                              p.municipalityCode != null ? Symbols.location_city_rounded : Symbols.map_rounded,
                              color: AppColors.primary,
                            ),
                            title: Text(p.municipalityName ?? p.subdivisionName ?? ''),
                            subtitle: Text([
                              if (p.municipalityCode != null) p.subdivisionName,
                              p.countryName,
                            ].whereType<String>().join(', ')),
                            onTap: () => Navigator.pop(context, p),
                          ),
                      ],
                    ),
    );
  }
}

// ── Piezas comunes ──────────────────────────────────────────────────────

class _GeoField extends StatelessWidget {
  final InputDecoration decoration;
  final String? value;
  final String placeholder;
  final bool enabled;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  const _GeoField({
    required this.decoration,
    required this.value,
    required this.placeholder,
    required this.onTap,
    this.enabled = true,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final has = value != null && value!.isNotEmpty;
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InputDecorator(
        isEmpty: false,
        decoration: decoration.copyWith(
          enabled: enabled,
          suffixIcon: onClear != null
              ? IconButton(
                  tooltip: 'eq.quitar'.tr,
                  icon: const Icon(Symbols.close_rounded, size: 18),
                  onPressed: onClear,
                )
              : const Icon(Symbols.expand_more_rounded),
        ),
        child: Text(
          has ? value! : placeholder,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: has ? AppColors.textPrimary : AppColors.textSecondary),
        ),
      ),
    );
  }
}

InputDecoration _searchDecoration(String hint) => InputDecoration(
      hintText: hint,
      prefixIcon: const Icon(Symbols.search_rounded),
      filled: true,
      fillColor: AppColors.background,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md), borderSide: BorderSide.none),
      isDense: true,
    );

class _SheetFrame extends StatelessWidget {
  final String title;
  final Widget search;
  final Widget child;
  const _SheetFrame({required this.title, required this.search, required this.child});

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Container(
          height: mq.size.height * 0.8,
          margin: EdgeInsets.only(top: mq.padding.top + AppSpace.s24),
          padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
          ),
          child: Column(
            children: [
              const SizedBox(height: AppSpace.s8),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s12, AppSpace.s8, AppSpace.s4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(title, style: const TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w700)),
                    ),
                    IconButton(tooltip: 'comun.cerrar'.tr, onPressed: () => Navigator.pop(context), icon: const Icon(Symbols.close_rounded)),
                  ],
                ),
              ),
              Padding(padding: const EdgeInsets.fromLTRB(AppSpace.s16, 0, AppSpace.s16, AppSpace.s8), child: search),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetHint extends StatelessWidget {
  final String text;
  const _SheetHint(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(AppSpace.s24),
        child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
      );
}

/// Minúsculas y sin tildes, para buscar.
String normalizeGeo(String s) {
  const from = 'áàäâãéèëêíìïîóòöôõúùüûñç';
  const to = 'aaaaaeeeeiiiiooooouuuunc';
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    // Apóstrofos fuera y guiones como espacio: "Santa Bárbara d'Oeste", "Olhos-d'Água".
    if ("'’‘`´".contains(ch)) continue;
    if (ch == '-') {
      b.write(' ');
      continue;
    }
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch);
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ');
}

/// Hoja con buscador para elegir un elemento del catálogo.
Future<T?> showGeoSheet<T>(
  BuildContext context, {
  required String title,
  required Future<List<T>> Function() load,
  required String Function(T) label,
  String? Function(T)? subtitle,
  String Function(T)? leading,
  required List<String> Function(T) searchKeys,
  bool Function(T)? selected,
}) {
  return showAppModal<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _GeoListSheet<T>(
      title: title,
      load: load,
      label: label,
      subtitle: subtitle,
      leading: leading,
      searchKeys: searchKeys,
      selected: selected,
    ),
  );
}

class _GeoListSheet<T> extends StatefulWidget {
  final String title;
  final Future<List<T>> Function() load;
  final String Function(T) label;
  final String? Function(T)? subtitle;
  final String Function(T)? leading;
  final List<String> Function(T) searchKeys;
  final bool Function(T)? selected;

  const _GeoListSheet({
    required this.title,
    required this.load,
    required this.label,
    required this.searchKeys,
    this.subtitle,
    this.leading,
    this.selected,
  });

  @override
  State<_GeoListSheet<T>> createState() => _GeoListSheetState<T>();
}

class _GeoListSheetState<T> extends State<_GeoListSheet<T>> {
  late Future<List<T>> _future;
  String _q = '';

  @override
  void initState() {
    super.initState();
    _future = widget.load();
  }

  @override
  Widget build(BuildContext context) {
    return _SheetFrame(
      title: widget.title,
      search: TextField(
        autofocus: MediaQuery.sizeOf(context).width >= 600,
        onChanged: (v) => setState(() => _q = normalizeGeo(v.trim())),
        decoration: _searchDecoration('Buscar'),
      ),
      child: FutureBuilder<List<T>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _SheetHint(snap.error.toString()),
                TextButton.icon(
                  onPressed: () => setState(() => _future = widget.load()),
                  icon: const Icon(Symbols.refresh_rounded),
                  label: Text('ic.reintentar'.tr),
                ),
              ],
            );
          }
          final all = snap.data ?? const [];
          final items = _q.isEmpty
              ? all
              : all.where((e) => widget.searchKeys(e).any((k) => normalizeGeo(k).contains(_q))).toList();
          if (items.isEmpty) return _SheetHint('locationPicker.sinResultados'.tr);
          return ListView.builder(
            itemCount: items.length,
            itemBuilder: (_, i) {
              final e = items[i];
              final sel = widget.selected?.call(e) ?? false;
              final sub = widget.subtitle?.call(e);
              return ListTile(
                leading: widget.leading == null
                    ? null
                    : Text(widget.leading!(e), style: const TextStyle(fontSize: AppType.title)),
                title: Text(widget.label(e),
                    style: TextStyle(fontWeight: sel ? FontWeight.w700 : FontWeight.w500)),
                subtitle: sub == null || sub.isEmpty ? null : Text(sub),
                trailing: sel ? Icon(Symbols.check_rounded, color: AppColors.primary) : null,
                selected: sel,
                onTap: () => Navigator.pop(context, e),
              );
            },
          );
        },
      ),
    );
  }
}
