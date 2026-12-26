import 'package:get/get.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/services/data_share_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/data_share.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../shared/widgets/app_notice.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

/// Quién abre el formulario.
enum DataShareMode {
  /// Un entrenador del atleta comparte con otro entrenador.
  coachShare,

  /// Un entrenador pide ver la información del atleta.
  request,

  /// El atleta comparte con uno de sus entrenadores (queda aprobado).
  athlete,
}

const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
String shareDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// Formulario para compartir o pedir información de un atleta. Devuelve el
/// permiso creado (o null si se cerró).
Future<DataShare?> showDataShareSheet(
  BuildContext context, {
  required String athleteId,
  required String athleteName,
  required DataShareMode mode,
  List<ShareScope>? initialScopes,
}) =>
    showAppModal<DataShare>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      maxWidth: 620,
      builder: (_) => DataShareSheet(
        athleteId: athleteId,
        athleteName: athleteName,
        mode: mode,
        initialScopes: initialScopes,
      ),
    );

class DataShareSheet extends StatefulWidget {
  final String athleteId;
  final String athleteName;
  final DataShareMode mode;
  final List<ShareScope>? initialScopes;

  const DataShareSheet({
    super.key,
    required this.athleteId,
    required this.athleteName,
    required this.mode,
    this.initialScopes,
  });

  @override
  State<DataShareSheet> createState() => _DataShareSheetState();
}

class _DataShareSheetState extends State<DataShareSheet> {
  final _service = DataShareService.instance;
  final _search = TextEditingController();
  final _message = TextEditingController();
  Timer? _debounce;

  List<SharePerson>? _coaches;
  List<SharePerson>? _found;
  bool _searching = false;
  SharePerson? _recipient;

  late final Set<ShareScope> _scopes = {...(widget.initialScopes ?? const [ShareScope.evaluations])};
  bool _byItems = false;
  int? _days = 90;
  List<ShareEvaluation>? _evaluations;
  final Set<String> _picked = {};
  bool _sending = false;
  String? _error;

  bool get _needsRecipient => widget.mode != DataShareMode.request;
  String get _first => widget.athleteName.split(' ').firstWhere((w) => w.isNotEmpty, orElse: () => widget.athleteName);

  @override
  void initState() {
    super.initState();
    if (_needsRecipient) _loadCoaches();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _loadCoaches() async {
    final r = await _service.coaches(widget.athleteId);
    if (!mounted) return;
    setState(() => _coaches = r.data ?? const []);
  }

  void _onSearch(String q) {
    _debounce?.cancel();
    if (q.trim().length < 3) {
      setState(() {
        _found = null;
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      final r = await _service.coaches(widget.athleteId, search: q);
      if (!mounted || _search.text.trim() != q.trim()) return;
      setState(() {
        _found = r.data ?? const [];
        _searching = false;
      });
    });
  }

  Future<void> _loadEvaluations() async {
    if (_evaluations != null) return;
    final r = await _service.evaluations(widget.athleteId);
    if (!mounted) return;
    setState(() => _evaluations = r.data ?? const []);
  }

  bool get _valid {
    if (_needsRecipient && _recipient == null) return false;
    if (_byItems) return _picked.isNotEmpty;
    return _scopes.isNotEmpty;
  }

  Future<void> _send() async {
    if (!_valid || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    final items = [
      for (final e in _evaluations ?? const <ShareEvaluation>[])
        if (_picked.contains(e.key)) e,
    ];
    final r = await _service.create(
      athleteId: widget.athleteId,
      recipientId: _recipient?.id,
      request: widget.mode == DataShareMode.request,
      scopes: _scopes.toList(),
      byItems: _byItems,
      durationDays: _days,
      items: items,
      message: _message.text,
    );
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _sending = false;
        _error = r.error;
      });
      return;
    }
    final text = switch (widget.mode) {
      DataShareMode.athlete => 'dataShare.compartisteTuInformacionCon'.trParams({'a': '${_recipient!.name}'}),
      DataShareMode.request => 'dataShare.lePedimosApruebeTu'.trParams({'a': '$_first'}),
      DataShareMode.coachShare => 'dataShare.enviadoDebeAprobarloAntes'.trParams({'a': '$_first', 'b': '${_recipient!.name}'}),
    };
    ScaffoldMessenger.of(context).showSnackBar(AppNotice.snackBar(text, type: NoticeType.success));
    Navigator.of(context).pop(r.data);
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (widget.mode) {
      DataShareMode.coachShare => 'dataShare.compartirInformacion'.trParams({'a': '$_first'}),
      DataShareMode.request => 'dataShare.pedirInformacion'.trParams({'a': '$_first'}),
      DataShareMode.athlete => 'dataShare.compartirMiInformacion'.tr,
    };
    final subtitle = switch (widget.mode) {
      DataShareMode.coachShare => 'dataShare.tendraAprobarloSoloVera'.trParams({'a': '$_first', 'b': '$_first'}),
      DataShareMode.request => 'dataShare.decideSiLoAprueba'.trParams({'a': '$_first'}),
      DataShareMode.athlete => 'dataShare.entrenadorVeraSoloLo'.tr,
    };
    final button = switch (widget.mode) {
      DataShareMode.coachShare => 'dataShare.enviarAtletaParaAprobar'.tr,
      DataShareMode.request => 'dataShare.pedirAtleta'.tr,
      DataShareMode.athlete => 'Compartir',
    };

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s8, AppSpace.s20, AppSpace.s12),
              children: [
                Text(title, style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                const SizedBox(height: AppSpace.s4),
                Text(subtitle, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary, height: 1.35)),
                if (_needsRecipient) ...[
                  _label('dataShare.conQuien'.tr),
                  _recipientPicker(),
                ],
                _label('dataShare.informacion'.tr),
                if (widget.mode != DataShareMode.request)
                  _modeSwitch(),
                const SizedBox(height: AppSpace.s8),
                if (_byItems) _itemsPicker() else ...[
                  _scopeChips(),
                  _label('dataShare.porCuantoTiempo'.tr),
                  _durationChips(),
                ],
                _label('dataShare.mensajeOpcional'.tr),
                TextField(
                  controller: _message,
                  maxLength: 300,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: widget.mode == DataShareMode.request
                        ? 'dataShare.ejEstamosPreparandoConvocatoria'.tr
                        : 'dataShare.ejParaSeleccionVea'.tr,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                    isDense: true,
                  ),
                ),
                if (_error != null)
                  Container(
                    margin: const EdgeInsets.only(top: AppSpace.s4),
                    padding: const EdgeInsets.all(AppSpace.s8),
                    decoration: BoxDecoration(color: AppColors.errorBg, borderRadius: BorderRadius.circular(AppRadius.md)),
                    child: Text(_error!, style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm)),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s8, AppSpace.s20, AppSpace.s16),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
            child: Row(children: [
              Icon(Symbols.lock_outline_rounded, size: 16, color: AppColors.textSecondary),
              const SizedBox(width: AppSpace.s6),
              Expanded(
                child: Text(
                  widget.mode == DataShareMode.athlete ? 'dataShare.soloLecturaLoQuitas'.tr : 'dataShare.nadaComparteSinAprobacion'.tr,
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                ),
              ),
              const SizedBox(width: AppSpace.s8),
              AppButton.primary(onPressed: _valid && !_sending ? _send : null, icon: _sending
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white))
                    : Icon(widget.mode == DataShareMode.athlete ? Symbols.share_rounded : Symbols.send_rounded, size: 18), child: Text(button)),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.s16, bottom: AppSpace.s8),
        child: Text(t, style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
      );

  Widget _recipientPicker() {
    final list = _found ?? _coaches;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        controller: _search,
        onChanged: _onSearch,
        decoration: InputDecoration(
          prefixIcon: const Icon(Symbols.search_rounded, size: 20),
          hintText: 'dataShare.buscarOtroEntrenadorPor'.tr,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
          isDense: true,
          suffixIcon: _searching
              ? const Padding(
                  padding: EdgeInsets.all(AppSpace.s12),
                  child: SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                )
              : null,
        ),
      ),
      const SizedBox(height: AppSpace.s8),
      if (_found == null && (_coaches?.isNotEmpty ?? false))
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.s4),
          child: Text(
            widget.mode == DataShareMode.athlete ? 'dataShare.tusEntrenadores'.tr : 'dataShare.otrosEntrenadores'.trParams({'a': '$_first'}),
            style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
          ),
        ),
      if (list == null)
        const Padding(padding: EdgeInsets.all(AppSpace.s12), child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
      else if (list.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
          child: Text(
            _found != null
                ? 'dataShare.noEncontramosEntrenadoresCon'.tr
                : 'dataShare.noTieneOtrosEntrenadores'.trParams({'a': '$_first'}),
            style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
          ),
        )
      else
        for (final c in list) _coachTile(c),
    ]);
  }

  Widget _coachTile(SharePerson c) {
    final selected = _recipient?.id == c.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s6),
      child: Material(
        color: selected ? AppColors.primary10 : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: selected ? AppColors.primary : AppColors.border, width: selected ? 1.5 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: () => setState(() => _recipient = selected ? null : c),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
            child: Row(children: [
              UserAvatar(image: c.image, name: c.name, radius: 18),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.body)),
                  if (c.detail != null)
                    Text(c.detail!, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                ]),
              ),
              Icon(selected ? Symbols.check_circle_rounded : Symbols.radio_button_unchecked_rounded, fill: selected ? 1 : 0,
                  color: selected ? AppColors.primary : AppColors.iconMuted),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _modeSwitch() => SegmentedButton<bool>(
        segments: [
          ButtonSegment(value: false, icon: Icon(Symbols.schedule_rounded, size: 18), label: Text('dataShare.accesoPorTiempo'.tr)),
          ButtonSegment(value: true, icon: Icon(Symbols.checklist_rounded, size: 18), label: Text('dataShare.soloLoElija'.tr)),
        ],
        selected: {_byItems},
        showSelectedIcon: false,
        onSelectionChanged: (s) {
          setState(() => _byItems = s.first);
          if (_byItems) _loadEvaluations();
        },
      );

  static const _scopeIcons = {
    ShareScope.evaluations: Symbols.assignment_rounded,
    ShareScope.wellness: Symbols.favorite_rounded,
    ShareScope.training: Symbols.fitness_center_rounded,
    ShareScope.achievements: Symbols.emoji_events_rounded,
  };

  Widget _scopeChips() => Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
        for (final s in ShareScope.values)
          FilterChip(
            avatar: Icon(_scopeIcons[s], size: 18, color: _scopes.contains(s) ? AppColors.primary : AppColors.iconMuted),
            label: Text(s.label),
            selected: _scopes.contains(s),
            showCheckmark: false,
            selectedColor: AppColors.primary10,
            side: BorderSide(color: _scopes.contains(s) ? AppColors.primary : AppColors.border),
            onSelected: (v) => setState(() => v ? _scopes.add(s) : _scopes.remove(s)),
          ),
      ]);

  Widget _durationChips() => Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
        for (final d in const [30, 90, 180, null])
          ChoiceChip(
            label: Text(d == null ? 'dataShare.hastaQuite'.tr : 'dataShare.dias'.trParams({'a': '$d'})),
            selected: _days == d,
            showCheckmark: false,
            selectedColor: AppColors.primary10,
            side: BorderSide(color: _days == d ? AppColors.primary : AppColors.border),
            onSelected: (_) => setState(() => _days = d),
          ),
      ]);

  Widget _itemsPicker() {
    final list = _evaluations;
    if (list == null) {
      return const Padding(padding: EdgeInsets.all(AppSpace.s16), child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
    }
    if (list.isEmpty) {
      return Text(
        widget.mode == DataShareMode.athlete
            ? 'dataShare.todaviaNoTienesEvaluaciones'.tr
            : 'dataShare.noTieneEvaluacionesTus'.trParams({'a': '$_first'}),
        style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('dataShare.elegidas'.trParams({'a': '${_picked.length}', 'b': '${list.length}'}),
          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
      const SizedBox(height: AppSpace.s6),
      for (final e in list.take(60))
        CheckboxListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _picked.contains(e.key),
          onChanged: (v) => setState(() => v == true ? _picked.add(e.key) : _picked.remove(e.key)),
          title: Text('${e.kindLabel} · ${shareDate(e.date)}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: AppType.bodySm)),
          subtitle: Text(
            [
              if (e.teamName != null) e.teamName!,
              '${e.throws} lanzamientos',
              if (e.percent != null) '${e.percent!.toStringAsFixed(0)} %',
            ].join(' · '),
            style: const TextStyle(fontSize: AppType.label),
          ),
        ),
    ]);
  }
}
