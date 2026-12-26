import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/services/feed_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/community_about.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../widgets/community_about_view.dart';
import '../widgets/feed_widgets.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

/// Edición del perfil propio de la comunidad: presentación, logros y experiencia,
/// cada parte con quién puede verla. Devuelve el perfil actualizado al cerrar.
class CommunityProfileEditScreen extends StatefulWidget {
  final CommunityAbout about;
  const CommunityProfileEditScreen({required this.about, super.key});

  @override
  State<CommunityProfileEditScreen> createState() => _CommunityProfileEditScreenState();
}

class _CommunityProfileEditScreenState extends State<CommunityProfileEditScreen> {
  final _svc = FeedService.instance;
  late CommunityAbout _about = widget.about;
  late final _headline = TextEditingController(text: widget.about.intro?.headline);
  late final _bio = TextEditingController(text: widget.about.intro?.bio);
  late final _years = TextEditingController(text: widget.about.intro?.yearsExperience?.toString());
  late final _education = TextEditingController(text: widget.about.intro?.education);
  late final _languages = TextEditingController(text: widget.about.intro?.languages);
  late final _roles = TextEditingController(text: widget.about.intro?.otherRoles);
  late ProfileVisibility _visibility = widget.about.intro?.visibility ?? ProfileVisibility.public;
  bool _saving = false;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    for (final c in [_headline, _bio, _years, _education, _languages, _roles]) {
      c.addListener(_markDirty);
    }
  }

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
  }

  @override
  void dispose() {
    for (final c in [_headline, _bio, _years, _education, _languages, _roles]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _saveIntro() async {
    final years = int.tryParse(_years.text.trim());
    if (_years.text.trim().isNotEmpty && (years == null || years < 0 || years > 70)) {
      return feedSnack(context, 'communityProfileEdit.anosExperienciaDebenEstar'.tr, error: true);
    }
    setState(() => _saving = true);
    final r = await _svc.saveIntro(
      CommunityIntro(
        headline: _t(_headline),
        bio: _t(_bio),
        yearsExperience: years,
        education: _t(_education),
        languages: _t(_languages),
        otherRoles: _t(_roles),
      ),
      _visibility,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (!r.ok) return feedSnack(context, r.error!, error: true);
    setState(() {
      _about = r.data!;
      _dirty = false;
    });
    feedSnack(context, 'communityProfileEdit.presentacionGuardada'.tr);
  }

  Future<void> _editItem(String kind, [CommunityItem? item]) async {
    final saved = await showCommunityItemEditor(context, kind: kind, item: item);
    if (saved == null || !mounted) return;
    final r = await _svc.saveItem(saved);
    if (!mounted) return;
    if (!r.ok) return feedSnack(context, r.error!, error: true);
    setState(() => _about = r.data!);
  }

  Future<void> _deleteItem(CommunityItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(item.isAchievement ? 'communityProfileEdit.eliminarLogro'.tr : 'communityProfileEdit.eliminarExperiencia'.tr),
        content: Text('communityProfileEdit.eliminarTuPerfil'.trParams({'a': '${item.title}'})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text('comun.cancelar'.tr)),
          AppButton.danger(onPressed: () => Navigator.pop(c, true), child: Text('privacySecurity.eliminar'.tr)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final r = await _svc.deleteItem(item.id);
    if (!mounted) return;
    if (!r.ok) return feedSnack(context, r.error!, error: true);
    setState(() => _about = r.data!);
  }

  Future<bool> _confirmLeave() async {
    if (!_dirty) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('communityProfileEdit.cambiosSinGuardar'.tr),
        content: Text('communityProfileEdit.tuPresentacionTieneCambios'.tr),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text('communityProfileEdit.seguirEditando'.tr)),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text('changePassword.salir'.tr)),
        ],
      ),
    );
    return leave == true;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmLeave() && context.mounted) Navigator.of(context).pop(_about);
      },
      child: AppScaffold(
        maxContentWidth: AppContentWidth.wide,
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: AppElevation.none,
          title: Text('communityProfileEdit.editarMiPerfil'.tr, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodyLg)),
          actions: [
            TextButton(
              onPressed: _saving || !_dirty ? null : _saveIntro,
              child: _saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text('comun.guardar'.tr),
            ),
            const SizedBox(width: AppSpace.s8),
          ],
        ),
        body: LayoutBuilder(builder: (context, c) {
          final intro = _introCard();
          final achievements = _itemsCard('achievement');
          final experience = _itemsCard('experience');
          // Solo entrenadores (o quien ya fue marcado en un logro).
          final showAthletes = (context.read<SessionProvider>().session?.isCoach ?? false) ||
              (_about.athletes?.items.isNotEmpty ?? false);
          final athletes = showAthletes ? _athletesCard() : const SizedBox.shrink();
          return ListView(padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s40), children: [
            if (c.maxWidth >= 900)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: intro),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Column(children: [
                    achievements,
                    const SizedBox(height: AppSpace.s12),
                    experience,
                    const SizedBox(height: AppSpace.s12),
                    athletes,
                  ]),
                ),
              ])
            else ...[
              intro,
              const SizedBox(height: AppSpace.s12),
              achievements,
              const SizedBox(height: AppSpace.s12),
              experience,
              const SizedBox(height: AppSpace.s12),
              athletes,
            ],
          ]);
        }),
      ),
    );
  }

  Widget _card({required String title, required String subtitle, IconData? icon, required List<Widget> children}) =>
      Container(
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            if (icon != null) ...[Icon(icon, size: 18, color: AppColors.primary), const SizedBox(width: AppSpace.s8)],
            Text(title, style: const TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: AppSpace.s2),
          Text(subtitle, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          const SizedBox(height: AppSpace.s12),
          ...children,
        ]),
      );

  Widget _field(TextEditingController c, String label,
          {int maxLength = 120, int maxLines = 1, TextInputType? keyboard, List<TextInputFormatter>? formatters}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.s8),
        child: TextField(
          controller: c,
          maxLength: maxLength,
          maxLines: maxLines,
          minLines: maxLines > 1 ? 4 : 1,
          keyboardType: keyboard,
          inputFormatters: formatters,
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), counterText: maxLines > 1 ? null : ''),
        ),
      );

  Widget _introCard() => _card(
        title: 'communityProfileEdit.presentacion'.tr,
        subtitle: 'communityProfileEdit.loPrimeroVenAbrir'.tr,
        icon: Symbols.person_outline_rounded,
        children: [
          _field(_headline, 'communityProfileEdit.titularEjEntrenadorSeleccion'.tr),
          _field(_bio, 'communityProfileEdit.sobreMi'.tr, maxLength: 1000, maxLines: 8),
          LayoutBuilder(builder: (context, c) {
            final two = c.maxWidth >= 420;
            final fields = [
              _field(_years, 'communityProfileEdit.anosExperiencia'.tr,
                  maxLength: 2, keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly]),
              _field(_education, 'communityProfileEdit.formacion'.tr),
              _field(_languages, 'cpe.idiomas'.tr),
              _field(_roles, 'cpe.otrosRoles'.tr),
            ];
            if (!two) return Column(children: fields);
            return Column(children: [
              for (var i = 0; i < fields.length; i += 2)
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: fields[i]),
                  const SizedBox(width: AppSpace.s8),
                  Expanded(child: fields[i + 1]),
                ]),
            ]);
          }),
          Text('communityProfileEdit.quienVePresentacion'.tr, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          const SizedBox(height: AppSpace.s6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<ProfileVisibility>(
              showSelectedIcon: false,
              segments: [
                for (final v in ProfileVisibility.values)
                  ButtonSegment(value: v, label: Text(v.label), tooltip: v.description),
              ],
              selected: {_visibility},
              onSelectionChanged: (s) => setState(() {
                _visibility = s.first;
                _dirty = true;
              }),
            ),
          ),
        ],
      );

  Future<void> _setAthletesVisibility(ProfileVisibility v) async {
    final r = await _svc.setAthletesVisibility(v);
    if (!mounted) return;
    if (!r.ok) return feedSnack(context, r.error!, error: true);
    setState(() => _about = r.data!);
  }

  Widget _athletesCard() {
    final a = _about.athletes;
    final count = a?.items.length ?? 0;
    final hidden = a?.items.where((i) => i.hidden).length ?? 0;
    return _card(
      title: 'communityProfileEdit.logrosMisDeportistas'.tr,
      subtitle: count == 0
          ? 'communityProfileEdit.aparecenCuandoTusDeportistas'.tr
          : 'cpe.logrosResumen'.trParams({
              'a': (count == 1 ? 'cpe.logroMarcado1' : 'cpe.logrosMarcadosN').trParams({'a': '$count'}),
              'b': hidden > 0 ? ' · ${(hidden == 1 ? 'cpe.oculto1' : 'cpe.ocultosN').trParams({'a': '$hidden'})}' : '',
            }),
      icon: Symbols.military_tech_rounded,
      children: [
        Text('communityProfileEdit.quienVeEstaSeccion'.tr, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        const SizedBox(height: AppSpace.s6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SegmentedButton<ProfileVisibility>(
            showSelectedIcon: false,
            segments: [
              for (final v in ProfileVisibility.values)
                ButtonSegment(value: v, label: Text(v.label), tooltip: v.description),
            ],
            selected: {a?.visibility ?? ProfileVisibility.public},
            onSelectionChanged: (s) => _setAthletesVisibility(s.first),
          ),
        ),
      ],
    );
  }

  Widget _itemsCard(String kind) {
    final achievements = kind == 'achievement';
    final items = achievements ? _about.achievements : _about.experience;
    final thisYear = DateTime.now().year;
    return _card(
      title: achievements ? 'athleteProfile.logros'.tr : 'communityProfileEdit.experiencia'.tr,
      subtitle: achievements
          ? 'communityProfileEdit.medallasTitulosReconocimientosCe'.tr
          : 'communityProfileEdit.cargosEquiposClubesDonde'.tr,
      icon: achievements ? Symbols.emoji_events_rounded : Symbols.work_outline_rounded,
      children: [
        for (final item in items)
          Container(
            margin: const EdgeInsets.only(bottom: AppSpace.s8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.background),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.only(left: AppSpace.s12, right: AppSpace.s4),
              leading: Text(achievements ? item.category.emoji : '💼', style: const TextStyle(fontSize: AppType.title)),
              title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.body)),
              subtitle: Text(item.subtitle(thisYear), style: const TextStyle(fontSize: AppType.label)),
              onTap: () => _editItem(kind, item),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                VisibilityPill(item.visibility ?? ProfileVisibility.public),
                PopupMenuButton<String>(
                  tooltip: 'mi.opciones'.tr,
                  onSelected: (v) => v == 'edit' ? _editItem(kind, item) : _deleteItem(item),
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'edit', child: Text('comp.editar'.tr)),
                    PopupMenuItem(value: 'delete', child: Text('privacySecurity.eliminar'.tr, style: TextStyle(color: AppColors.error))),
                  ],
                ),
              ]),
            ),
          ),
        AppButton.secondary(onPressed: () => _editItem(kind), icon: const Icon(Symbols.add_rounded), child: Text(achievements ? 'communityProfileEdit.agregarLogro'.tr : 'communityProfileEdit.agregarExperiencia'.tr)),
      ],
    );
  }
}

/// Formulario de un logro o una experiencia (hoja en el celular, diálogo en pantallas anchas).
/// Devuelve el elemento listo para guardar o null si se cancela.
Future<CommunityItem?> showCommunityItemEditor(BuildContext context, {required String kind, CommunityItem? item}) {
  final wide = MediaQuery.sizeOf(context).width >= 700;
  final form = _ItemForm(kind: kind, item: item);
  if (wide) {
    return showDialog<CommunityItem>(
      context: context,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.all(AppSpace.s24),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: form),
      ),
    );
  }
  return showModalBottomSheet<CommunityItem>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (c) => Padding(padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom), child: form),
  );
}

class _ItemForm extends StatefulWidget {
  final String kind;
  final CommunityItem? item;
  const _ItemForm({required this.kind, this.item});

  @override
  State<_ItemForm> createState() => _ItemFormState();
}

class _ItemFormState extends State<_ItemForm> {
  late final bool _achievement = widget.kind == 'achievement';
  late final _title = TextEditingController(text: widget.item?.title);
  late final _org = TextEditingController(text: widget.item?.organization);
  late final _place = TextEditingController(text: widget.item?.place);
  late final _start = TextEditingController(text: widget.item?.startYear?.toString());
  late final _end = TextEditingController(text: widget.item?.endYear?.toString());
  late final _desc = TextEditingController(text: widget.item?.description);
  late AchievementCategory _category = widget.item?.category ?? AchievementCategory.gold;
  late ProfileVisibility _visibility = widget.item?.visibility ?? ProfileVisibility.public;
  late bool _current = widget.item == null ? true : widget.item!.endYear == null;
  String? _error;

  @override
  void dispose() {
    for (final c in [_title, _org, _place, _start, _end, _desc]) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    final thisYear = DateTime.now().year;
    final start = int.tryParse(_start.text.trim());
    final end = _achievement || _current ? null : int.tryParse(_end.text.trim());
    String? error;
    if (_title.text.trim().isEmpty) {
      error = _achievement ? 'communityProfileEdit.escribeLogro'.tr : 'communityProfileEdit.escribeCargo'.tr;
    } else if (_start.text.trim().isNotEmpty && (start == null || start < 1950 || start > thisYear + 1)) {
      error = 'communityProfileEdit.anoNoValido'.tr;
    } else if (!_achievement && !_current && _end.text.trim().isNotEmpty && (end == null || end < 1950 || end > thisYear + 1)) {
      error = 'communityProfileEdit.anoFinNoValido'.tr;
    } else if (start != null && end != null && end < start) {
      error = 'communityProfileEdit.anoFinNoPuede'.tr;
    }
    if (error != null) return setState(() => _error = error);
    String? t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    Navigator.of(context).pop(CommunityItem(
      id: widget.item?.id ?? '',
      kind: widget.kind,
      category: _category,
      title: _title.text.trim(),
      organization: t(_org),
      place: t(_place),
      description: t(_desc),
      startYear: start,
      endYear: end,
      visibility: _visibility,
    ));
  }

  Widget _f(TextEditingController c, String label, {int max = 150, bool number = false, int lines = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.s8),
        child: TextField(
          controller: c,
          maxLength: max,
          maxLines: lines,
          keyboardType: number ? TextInputType.number : null,
          inputFormatters: number ? [FilteringTextInputFormatter.digitsOnly] : null,
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), counterText: lines > 1 ? null : ''),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final editing = widget.item != null;
    Widget pair(Widget a, Widget b) =>
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const SizedBox(width: AppSpace.s8), Expanded(child: b)]);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(
          (_achievement ? (editing ? 'achievements.editarLogro' : 'achievements.nuevoLogro') : (editing ? 'cpe.editarExp' : 'cpe.nuevaExp')).tr,
          style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpace.s12),
        if (_achievement) ...[
          Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
            for (final c in AchievementCategory.values)
              ChoiceChip(
                label: Text('${c.emoji} ${c.label}'),
                selected: _category == c,
                onSelected: (_) => setState(() => _category = c),
              ),
          ]),
          const SizedBox(height: AppSpace.s12),
          _f(_title, 'communityProfileEdit.logroEjCampeonNacional'.tr),
          pair(_f(_org, 'communityProfileEdit.eventoUOrganizacion'.tr), _f(_start, 'communityProfileEdit.ano'.tr, max: 4, number: true)),
          pair(_f(_place, 'tmx.lugar'.tr, max: 120), _f(_desc, 'communityProfileEdit.deportistaDetalleOpcional'.tr, max: 500)),
        ] else ...[
          _f(_title, 'cpe.cargo'.tr),
          pair(_f(_org, 'communityProfileEdit.equipoClubUOrganizacion'.tr), _f(_place, 'tmx.lugar'.tr, max: 120)),
          pair(
            _f(_start, 'communityProfileEdit.anoInicio'.tr, max: 4, number: true),
            _current
                ? Padding(
                    padding: EdgeInsets.only(top: AppSpace.s16),
                    child: Text('communityProfileEdit.hastaHoy'.tr, style: TextStyle(color: AppColors.textSecondary)),
                  )
                : _f(_end, 'communityProfileEdit.anoFin'.tr, max: 4, number: true),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _current,
            onChanged: (v) => setState(() => _current = v ?? false),
            title: Text('communityProfileEdit.trabajoAquiActualmente'.tr),
          ),
          _f(_desc, 'communityProfileEdit.descripcionOpcional'.tr, max: 500, lines: 3),
        ],
        Text('communityProfileEdit.quienPuedeVerlo'.tr, style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700)),
        for (final v in ProfileVisibility.values)
          RadioListTile<ProfileVisibility>(
            contentPadding: EdgeInsets.zero,
            value: v,
            groupValue: _visibility,
            onChanged: (x) => setState(() => _visibility = x ?? _visibility),
            title: Text(v.label),
            subtitle: Text(v.description, style: const TextStyle(fontSize: AppType.label)),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s6),
            child: Text(_error!, style: TextStyle(color: AppColors.error)),
          ),
        const SizedBox(height: AppSpace.s12),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text('comun.cancelar'.tr)),
          const SizedBox(width: AppSpace.s8),
          AppButton.primary(onPressed: _submit, size: AppButtonSize.sm, child: Text('comun.guardar'.tr)),
        ]),
      ]),
    );
  }
}
