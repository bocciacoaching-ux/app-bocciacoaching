import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/network/app_messenger.dart';
import '../../../core/services/competition_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

/// «Agregar participante», «Agregar pareja» o «Agregar equipo».
String competitionAddLabel(String event) => switch (competitionEventSize(event)) {
      1 => 'comp.res.agregarParticipante'.tr,
      2 => 'comp.res.agregarPareja'.tr,
      _ => 'comp.res.agregarEquipo'.tr,
    };

String _plain(String s) {
  const from = 'áàäâãéèëêíìïîóòöôõúùüûñç';
  const to = 'aaaaaeeeeiiiiooooouuuunc';
  final b = StringBuffer();
  for (final ch in s.trim().toLowerCase().split('')) {
    final i = from.indexOf(ch);
    b.write(i < 0 ? ch : to[i]);
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ');
}

/// Campos de una persona del participante y la cuenta que se eligió para ella.
class _MemberFields {
  final first = TextEditingController();
  final last = TextEditingController();
  final firstFocus = FocusNode();
  final lastFocus = FocusNode();

  ParticipantSuggestion? picked;

  /// Se quitó el enlace a propósito: no se vuelve a enlazar por el nombre.
  bool unlinked = false;

  void pick(ParticipantSuggestion s) {
    // Primero los textos: con la persona ya puesta, contarían como un cambio de nombre.
    picked = null;
    unlinked = false;
    first.text = s.firstName;
    last.text = s.lastName;
    picked = s;
  }

  /// Si se cambia el nombre después de elegir, ya no es esa persona.
  bool dropIfChanged() {
    final p = picked;
    if (p == null || (first.text.trim() == p.firstName && last.text.trim() == p.lastName)) return false;
    picked = null;
    return true;
  }

  void clear() {
    picked = null;
    unlinked = false;
    first.clear();
    last.clear();
  }

  void dispose() {
    first.dispose();
    last.dispose();
    firstFocus.dispose();
    lastFocus.dispose();
  }
}

/// Formulario de un participante. Mientras se escribe el nombre sugiere a las
/// personas registradas en Boccia Coaching; si no está, se escribe a mano.
///
/// Con [inline] va en una sola fila sobre la tabla (escritorio); si no, es el
/// contenido de [CompetitionEntryDialog].
class CompetitionEntryEditor extends StatefulWidget {
  final String competitionId;
  final String event;
  final String branch;
  final CompetitionEntry? entry;

  /// Delegaciones ya usadas en la competencia, para sugerirlas.
  final List<String> Function() delegations;
  final ValueChanged<CompetitionBoard> onSaved;
  final bool inline;

  const CompetitionEntryEditor({
    super.key,
    required this.competitionId,
    required this.event,
    required this.branch,
    required this.delegations,
    required this.onSaved,
    this.entry,
    this.inline = false,
  });

  @override
  State<CompetitionEntryEditor> createState() => CompetitionEntryEditorState();
}

class CompetitionEntryEditorState extends State<CompetitionEntryEditor> {
  late final List<_MemberFields> _members =
      List.generate(competitionEventSize(widget.event), (_) => _MemberFields());
  final _delegation = TextEditingController();
  final _delegationFocus = FocusNode();
  final _position = TextEditingController();

  /// Los propios atletas que faltan en esta categoría.
  List<ParticipantSuggestion> _own = const [];
  bool saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    if (e != null) {
      _delegation.text = e.delegation;
      _position.text = e.position?.toString() ?? '';
      for (var i = 0; i < _members.length && i < e.members.length; i++) {
        final m = e.members[i];
        _members[i].first.text = m.firstName;
        _members[i].last.text = m.lastName;
        if (m.userId != null) {
          _members[i].picked = ParticipantSuggestion(
              userId: m.userId!, firstName: m.firstName, lastName: m.lastName, mine: m.mine);
        }
      }
    }
    for (final m in _members) {
      void check() {
        if (m.dropIfChanged() && mounted) setState(() {});
      }

      m.first.addListener(check);
      m.last.addListener(check);
    }
    _loadOwn();
  }

  @override
  void dispose() {
    for (final m in _members) {
      m.dispose();
    }
    _delegation.dispose();
    _delegationFocus.dispose();
    _position.dispose();
    super.dispose();
  }

  Future<void> _loadOwn() async {
    final list = await CompetitionService.instance.suggest(widget.competitionId, '', widget.event);
    if (mounted) setState(() => _own = list);
  }

  void _pick(_MemberFields m, ParticipantSuggestion s) {
    setState(() {
      m.pick(s);
      if (_delegation.text.trim().isEmpty && (s.delegation ?? '').isNotEmpty) _delegation.text = s.delegation!;
      _error = null;
    });
  }

  /// Guarda; devuelve si se pudo. Deja el formulario en blanco al agregar.
  Future<bool> save() async {
    if (saving) return false;
    String? error;
    if (_members.any((m) => m.first.text.trim().isEmpty || m.last.text.trim().isEmpty)) {
      error = 'comp.res.faltanNombres'.tr;
    } else if (_delegation.text.trim().isEmpty) {
      error = 'comp.res.faltaDelegacion'.tr;
    }
    final rawPosition = _position.text.trim();
    final position = int.tryParse(rawPosition);
    if (error == null && rawPosition.isNotEmpty && (position == null || position < 1 || position > 999)) {
      error = 'comp.res.puestoInvalido'.tr;
    }
    if (error != null) {
      setState(() => _error = error);
      return false;
    }
    setState(() {
      saving = true;
      _error = null;
    });
    final r = await CompetitionService.instance.saveEntry(
      widget.competitionId,
      entryId: widget.entry?.id,
      event: widget.event,
      branch: widget.branch,
      delegation: _delegation.text.trim(),
      position: position,
      members: [
        for (final m in _members)
          (userId: _accountOf(m), firstName: m.first.text.trim(), lastName: m.last.text.trim()),
      ],
    );
    if (!mounted) return r.ok;
    setState(() {
      saving = false;
      _error = r.error;
    });
    if (!r.ok) return false;
    widget.onSaved(r.data!);
    if (widget.entry == null) {
      for (final m in _members) {
        m.clear();
      }
      _delegation.clear();
      _position.clear();
      _members.first.firstFocus.requestFocus();
      _loadOwn();
    }
    return true;
  }

  /// Si se escribió a mano el nombre completo de un atleta propio, se enlaza:
  /// si no, su puesto no llegaría al palmarés.
  String? _accountOf(_MemberFields m) {
    if (m.picked != null) return m.picked!.userId;
    if (m.unlinked) return null;
    final name = _plain('${m.first.text} ${m.last.text}');
    final same = _own.where((s) => _plain(s.fullName) == name).toList();
    final used = _members.where((x) => x != m).map((x) => x.picked?.userId);
    return same.length == 1 && !used.contains(same.first.userId) ? same.first.userId : null;
  }

  // ── Campos ────────────────────────────────────────────────────────

  InputDecoration _decoration(String label, {String? hint, IconData? icon}) => InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: icon == null ? null : Icon(icon, size: 20),
        border: const OutlineInputBorder(),
        filled: widget.inline,
        fillColor: AppColors.surface,
        isDense: widget.inline,
        counterText: '',
      );

  Future<Iterable<ParticipantSuggestion>> _search(_MemberFields m, String text) async {
    final q = text.trim();
    if (q.length < 2 || m.picked != null) return const [];
    // Espera una pausa al escribir para no consultar con cada letra.
    await Future<void>.delayed(const Duration(milliseconds: 280));
    if (!mounted || m.picked != null || m.first.text.trim() != q) return const [];
    final found = await CompetitionService.instance.suggest(widget.competitionId, q, widget.event);
    if (!mounted || m.picked != null || m.first.text.trim() != q) return const [];
    final used = _members.map((x) => x.picked?.userId).whereType<String>().toSet();
    return found.where((s) => !used.contains(s.userId));
  }

  Widget _firstName(_MemberFields m) => LayoutBuilder(
        builder: (context, box) => RawAutocomplete<ParticipantSuggestion>(
          textEditingController: m.first,
          focusNode: m.firstFocus,
          displayStringForOption: (s) => s.firstName,
          optionsBuilder: (v) => _search(m, v.text),
          onSelected: (s) {
            _pick(m, s);
            FocusScope.of(context).unfocus();
          },
          fieldViewBuilder: (context, controller, focus, submit) => TextField(
            controller: controller,
            focusNode: focus,
            maxLength: 100,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: _decoration('comp.res.nombre'.tr, icon: widget.inline ? null : Symbols.search_rounded),
          ),
          optionsViewBuilder: (context, select, options) => _SuggestionList(
            width: math.max(box.maxWidth, 320),
            query: m.first.text.trim(),
            options: options.toList(),
            onSelect: select,
            onManual: m.lastFocus.requestFocus,
          ),
        ),
      );

  Widget _lastName(_MemberFields m) => TextField(
        controller: m.last,
        focusNode: m.lastFocus,
        maxLength: 100,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.next,
        decoration: _decoration('comp.res.apellido'.tr),
      );

  Widget _delegationField() => LayoutBuilder(
        builder: (context, box) => RawAutocomplete<String>(
          textEditingController: _delegation,
          focusNode: _delegationFocus,
          optionsBuilder: (v) {
            final q = _plain(v.text);
            return widget.delegations().where((d) => _plain(d).contains(q) && _plain(d) != q).take(6);
          },
          fieldViewBuilder: (context, controller, focus, submit) => TextField(
            controller: controller,
            focusNode: focus,
            maxLength: 150,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: _decoration(widget.inline ? 'comp.res.delegacion'.tr : 'comp.res.delegacionQue'.tr,
                hint: 'comp.res.delegacionHint'.tr, icon: widget.inline ? null : Symbols.flag_rounded),
          ),
          optionsViewBuilder: (context, select, options) => _OptionsBox(
            width: math.max(box.maxWidth, 200),
            children: [
              for (final d in options)
                InkWell(
                  onTap: () => select(d),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpace.s12),
                    child: Text(d, style: TextStyle(fontSize: AppType.body, color: AppColors.textPrimary)),
                  ),
                ),
            ],
          ),
        ),
      );

  Widget _positionField() => TextField(
        controller: _position,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
        onSubmitted: widget.inline ? (_) => save() : null,
        decoration: _decoration('comp.puestoLabel'.tr),
      );

  Widget _linkedBadge(_MemberFields m) => Row(children: [
        Icon(Symbols.check_rounded, size: 16, color: AppColors.success),
        const SizedBox(width: AppSpace.s4),
        Flexible(
          child: Text('comp.res.registrado'.tr,
              style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600, color: AppColors.success)),
        ),
        IconButton(
          tooltip: 'comp.res.desvincular'.tr,
          icon: Icon(Symbols.close_rounded, size: 16, color: AppColors.iconMuted),
          onPressed: () => setState(() {
            m.picked = null;
            m.unlinked = true;
          }),
        ),
      ]);

  Widget _errorText() => Padding(
        padding: const EdgeInsets.only(top: AppSpace.s8),
        child: Semantics(
          liveRegion: true,
          child: Text(_error!, style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (widget.inline) {
      final m = _members.first;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          SizedBox(width: 112, child: _positionField()),
          const SizedBox(width: AppSpace.s8),
          Expanded(child: _firstName(m)),
          const SizedBox(width: AppSpace.s8),
          Expanded(child: _lastName(m)),
          const SizedBox(width: AppSpace.s8),
          Expanded(child: _delegationField()),
          const SizedBox(width: AppSpace.s8),
          AppButton.primary(onPressed: saving ? null : save, loading: saving, child: Text('comp.res.agregar'.tr)),
        ]),
        if (m.picked != null) _linkedBadge(m),
        if (_error != null) _errorText(),
      ]);
    }
    final picked = _members.map((m) => m.picked?.userId).whereType<String>().toSet();
    final own = widget.entry != null ? const <ParticipantSuggestion>[] : _own.where((s) => !picked.contains(s.userId)).toList();
    final free = _members.where((m) => m.first.text.trim().isEmpty && m.last.text.trim().isEmpty).firstOrNull;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (own.isNotEmpty && free != null) ...[
        Text('comp.res.elegirMio'.tr, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
        const SizedBox(height: AppSpace.s6),
        Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s4, children: [
          for (final s in own)
            ActionChip(
              avatar: Icon(Symbols.add_rounded, size: 16, color: AppColors.primaryStrong),
              label: Text(s.fullName),
              onPressed: saving ? null : () => _pick(free, s),
            ),
        ]),
        const SizedBox(height: AppSpace.s16),
      ],
      for (final (i, m) in _members.indexed) ...[
        if (_members.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.s8),
            child: Text('comp.res.atletaN'.trParams({'n': '${i + 1}'}),
                style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
          ),
        _firstName(m),
        const SizedBox(height: AppSpace.s12),
        _lastName(m),
        if (m.picked != null) _linkedBadge(m),
        const SizedBox(height: AppSpace.s16),
      ],
      _delegationField(),
      const SizedBox(height: AppSpace.s16),
      Align(alignment: Alignment.centerLeft, child: SizedBox(width: 140, child: _positionField())),
      const SizedBox(height: AppSpace.s4),
      Text('comp.res.puestoAyuda'.tr, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
      if (_error != null) _errorText(),
    ]);
  }
}

/// Lista flotante bajo un campo.
class _OptionsBox extends StatelessWidget {
  final double width;
  final List<Widget> children;
  const _OptionsBox({required this.width, required this.children});

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: const EdgeInsets.only(top: AppSpace.s4),
          child: Material(
            elevation: AppElevation.lg,
            color: AppColors.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              side: BorderSide(color: AppColors.border),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: width, maxWidth: width, maxHeight: 320),
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
              ),
            ),
          ),
        ),
      );
}

/// Personas registradas que coinciden, con su categoría y delegación.
class _SuggestionList extends StatelessWidget {
  final double width;
  final String query;
  final List<ParticipantSuggestion> options;
  final ValueChanged<ParticipantSuggestion> onSelect;
  final VoidCallback onManual;

  const _SuggestionList({
    required this.width,
    required this.query,
    required this.options,
    required this.onSelect,
    required this.onManual,
  });

  @override
  Widget build(BuildContext context) => _OptionsBox(width: width, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s12, AppSpace.s6),
          child: Text('comp.res.registrados'.tr,
              style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
        ),
        for (final s in options)
          InkWell(
            onTap: () => onSelect(s),
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s6),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
              child: Row(children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(s.fullName,
                          style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
                      if ([s.category, s.delegation].any((x) => (x ?? '').isNotEmpty))
                        Text([s.category, s.delegation].where((x) => (x ?? '').isNotEmpty).join(' · '),
                            style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                if (s.mine)
                  Text('comp.res.miEquipo'.tr,
                      style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600, color: AppColors.primaryStrong)),
              ]),
            ),
          ),
        InkWell(
          onTap: onManual,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
            child: Row(children: [
              Icon(Symbols.edit_rounded, size: 18, color: AppColors.primaryStrong),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text('comp.res.aMano'.tr,
                    style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600, color: AppColors.primaryStrong)),
              ),
            ]),
          ),
        ),
      ]);
}

/// Agregar o corregir un participante: pantalla completa en celular y modal
/// centrado en tablet y escritorio.
class CompetitionEntryDialog extends StatefulWidget {
  final String competitionId;
  final String event;
  final String branch;
  final CompetitionEntry? entry;
  final List<String> Function() delegations;
  final ValueChanged<CompetitionBoard> onSaved;

  const CompetitionEntryDialog({
    super.key,
    required this.competitionId,
    required this.event,
    required this.branch,
    required this.delegations,
    required this.onSaved,
    this.entry,
  });

  @override
  State<CompetitionEntryDialog> createState() => _CompetitionEntryDialogState();
}

class _CompetitionEntryDialogState extends State<CompetitionEntryDialog> {
  final _editor = GlobalKey<CompetitionEntryEditorState>();
  bool _busy = false;

  Future<void> _save({required bool another}) async {
    setState(() => _busy = true);
    final ok = await _editor.currentState?.save() ?? false;
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return;
    if (!another) Navigator.pop(context);
  }

  Future<void> _remove() async {
    final e = widget.entry!;
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('comp.res.quitarTitulo'.tr),
        content: Text('comp.res.quitarMsj'.trParams({'nombre': e.names})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('comun.cancelar'.tr)),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('comp.res.quitar'.tr, style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() => _busy = true);
    final r = await CompetitionService.instance.removeEntry(widget.competitionId, e.id);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) {
      AppMessenger.show(r.error!, isError: true);
      return;
    }
    widget.onSaved(r.data!);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final phone = size.width < 600;
    final editing = widget.entry != null;
    final title = editing ? 'comp.res.editar'.tr : competitionAddLabel(widget.event);
    final subtitle = [
      competitionEventLabel(widget.event),
      if (competitionEventSize(widget.event) == 1) '${'comp.res.rama'.tr}: ${'comp.res.rama.${widget.branch}'.tr.toLowerCase()}',
    ].join(' · ');
    final form = CompetitionEntryEditor(
      key: _editor,
      competitionId: widget.competitionId,
      event: widget.event,
      branch: widget.branch,
      entry: widget.entry,
      delegations: widget.delegations,
      onSaved: widget.onSaved,
    );
    final secondary = editing
        ? AppButton.secondary(
            onPressed: _busy ? null : _remove,
            color: AppColors.error,
            expand: phone,
            child: Text('comp.res.quitar'.tr),
          )
        : AppButton.secondary(
            onPressed: _busy ? null : () => _save(another: true),
            expand: phone,
            child: Text('comp.res.guardarOtro'.tr),
          );
    final primary = AppButton.primary(
      onPressed: _busy ? null : () => _save(another: false),
      loading: _busy,
      expand: phone,
      child: Text('comun.guardar'.tr),
    );
    final header = Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(title, style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
          Text(subtitle, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ]),
      ),
      IconButton(
        tooltip: 'comun.cerrar'.tr,
        icon: const Icon(Symbols.close_rounded),
        onPressed: _busy ? null : () => Navigator.pop(context),
      ),
    ]);
    final body = Column(mainAxisSize: phone ? MainAxisSize.max : MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s8, AppSpace.s8), child: header),
      const Divider(height: 1),
      if (phone)
        Expanded(child: SingleChildScrollView(padding: const EdgeInsets.all(AppSpace.s16), child: form))
      else
        Flexible(child: SingleChildScrollView(padding: const EdgeInsets.all(AppSpace.s16), child: form)),
      const Divider(height: 1),
      Padding(
        padding: const EdgeInsets.all(AppSpace.s12),
        child: phone
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [primary, const SizedBox(height: AppSpace.s8), secondary])
            : Row(mainAxisAlignment: MainAxisAlignment.end, children: [secondary, const SizedBox(width: AppSpace.s8), primary]),
      ),
    ]);
    if (phone) {
      return Dialog.fullscreen(backgroundColor: AppColors.surface, child: SafeArea(child: body));
    }
    return Dialog(
      backgroundColor: AppColors.surface,
      insetPadding: const EdgeInsets.all(AppSpace.s24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 520, maxHeight: size.height - 48),
        child: body,
      ),
    );
  }
}
