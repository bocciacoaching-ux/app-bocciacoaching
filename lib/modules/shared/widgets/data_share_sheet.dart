import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/services/data_share_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/data_share.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../shared/widgets/app_notice.dart';
import '../../../shared/widgets/user_avatar.dart';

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
      DataShareMode.athlete => 'Compartiste tu información con ${_recipient!.name}.',
      DataShareMode.request => 'Le pedimos a $_first que apruebe tu solicitud.',
      DataShareMode.coachShare => 'Enviado. $_first debe aprobarlo antes de que ${_recipient!.name} lo vea.',
    };
    ScaffoldMessenger.of(context).showSnackBar(AppNotice.snackBar(text, type: NoticeType.success));
    Navigator.of(context).pop(r.data);
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (widget.mode) {
      DataShareMode.coachShare => 'Compartir información de $_first',
      DataShareMode.request => 'Pedir información de $_first',
      DataShareMode.athlete => 'Compartir mi información',
    };
    final subtitle = switch (widget.mode) {
      DataShareMode.coachShare => '$_first tendrá que aprobarlo. Solo verá lo de $_first, no el resto de tu equipo.',
      DataShareMode.request => '$_first decide si lo aprueba. Verás solo lectura.',
      DataShareMode.athlete => 'El entrenador verá solo lo que elijas y puedes quitarlo cuando quieras.',
    };
    final button = switch (widget.mode) {
      DataShareMode.coachShare => 'Enviar al atleta para aprobar',
      DataShareMode.request => 'Pedir al atleta',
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
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              children: [
                Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                const SizedBox(height: 4),
                Text(subtitle, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.35)),
                if (_needsRecipient) ...[
                  _label('¿Con quién?'),
                  _recipientPicker(),
                ],
                _label('¿Qué información?'),
                if (widget.mode != DataShareMode.request)
                  _modeSwitch(),
                const SizedBox(height: 10),
                if (_byItems) _itemsPicker() else ...[
                  _scopeChips(),
                  _label('¿Por cuánto tiempo?'),
                  _durationChips(),
                ],
                _label('Mensaje (opcional)'),
                TextField(
                  controller: _message,
                  maxLength: 300,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: widget.mode == DataShareMode.request
                        ? 'Ej.: Estamos preparando la convocatoria y queremos ver sus pruebas de fuerza.'
                        : 'Ej.: Para que la selección vea cómo viene en el club.',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    isDense: true,
                  ),
                ),
                if (_error != null)
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: AppColors.errorBg, borderRadius: BorderRadius.circular(10)),
                    child: Text(_error!, style: const TextStyle(color: AppColors.error, fontSize: 13)),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.neutral8))),
            child: Row(children: [
              const Icon(Icons.lock_outline_rounded, size: 16, color: AppColors.textSecondary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  widget.mode == DataShareMode.athlete ? 'Solo lectura · lo quitas cuando quieras' : 'Nada se comparte sin aprobación del atleta',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _valid && !_sending ? _send : null,
                icon: _sending
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white))
                    : Icon(widget.mode == DataShareMode.athlete ? Icons.share_outlined : Icons.send_rounded, size: 18),
                label: Text(button),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text(t, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
      );

  Widget _recipientPicker() {
    final list = _found ?? _coaches;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        controller: _search,
        onChanged: _onSearch,
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search_rounded, size: 20),
          hintText: 'Buscar otro entrenador por nombre o correo',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          isDense: true,
          suffixIcon: _searching
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                )
              : null,
        ),
      ),
      const SizedBox(height: 8),
      if (_found == null && (_coaches?.isNotEmpty ?? false))
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(
            widget.mode == DataShareMode.athlete ? 'Tus entrenadores' : 'Otros entrenadores de $_first',
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
        ),
      if (list == null)
        const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
      else if (list.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            _found != null
                ? 'No encontramos entrenadores con ese nombre.'
                : '$_first no tiene otros entrenadores en sus equipos. Busca al entrenador por su nombre.',
            style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
          ),
        )
      else
        for (final c in list) _coachTile(c),
    ]);
  }

  Widget _coachTile(SharePerson c) {
    final selected = _recipient?.id == c.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected ? AppColors.primary10 : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: selected ? AppColors.primary : AppColors.neutral8, width: selected ? 1.5 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _recipient = selected ? null : c),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(children: [
              UserAvatar(image: c.image, name: c.name, radius: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  if (c.detail != null)
                    Text(c.detail!, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ]),
              ),
              Icon(selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  color: selected ? AppColors.primary : AppColors.neutral6),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _modeSwitch() => SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: false, icon: Icon(Icons.schedule_rounded, size: 18), label: Text('Acceso por un tiempo')),
          ButtonSegment(value: true, icon: Icon(Icons.checklist_rounded, size: 18), label: Text('Solo lo que elija')),
        ],
        selected: {_byItems},
        showSelectedIcon: false,
        onSelectionChanged: (s) {
          setState(() => _byItems = s.first);
          if (_byItems) _loadEvaluations();
        },
      );

  static const _scopeIcons = {
    ShareScope.evaluations: Icons.assignment_outlined,
    ShareScope.wellness: Icons.favorite_outline_rounded,
    ShareScope.training: Icons.fitness_center_rounded,
    ShareScope.achievements: Icons.emoji_events_outlined,
  };

  Widget _scopeChips() => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final s in ShareScope.values)
          FilterChip(
            avatar: Icon(_scopeIcons[s], size: 18, color: _scopes.contains(s) ? AppColors.primary : AppColors.neutral4),
            label: Text(s.label),
            selected: _scopes.contains(s),
            showCheckmark: false,
            selectedColor: AppColors.primary10,
            side: BorderSide(color: _scopes.contains(s) ? AppColors.primary : AppColors.neutral7),
            onSelected: (v) => setState(() => v ? _scopes.add(s) : _scopes.remove(s)),
          ),
      ]);

  Widget _durationChips() => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final d in const [30, 90, 180, null])
          ChoiceChip(
            label: Text(d == null ? 'Hasta que se quite' : '$d días'),
            selected: _days == d,
            showCheckmark: false,
            selectedColor: AppColors.primary10,
            side: BorderSide(color: _days == d ? AppColors.primary : AppColors.neutral7),
            onSelected: (_) => setState(() => _days = d),
          ),
      ]);

  Widget _itemsPicker() {
    final list = _evaluations;
    if (list == null) {
      return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
    }
    if (list.isEmpty) {
      return Text(
        widget.mode == DataShareMode.athlete
            ? 'Todavía no tienes evaluaciones para compartir.'
            : '$_first no tiene evaluaciones en tus equipos.',
        style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('${_picked.length} de ${list.length} elegidas',
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      const SizedBox(height: 6),
      for (final e in list.take(60))
        CheckboxListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _picked.contains(e.key),
          onChanged: (v) => setState(() => v == true ? _picked.add(e.key) : _picked.remove(e.key)),
          title: Text('${e.kindLabel} · ${shareDate(e.date)}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
          subtitle: Text(
            [
              if (e.teamName != null) e.teamName!,
              '${e.throws} lanzamientos',
              if (e.percent != null) '${e.percent!.toStringAsFixed(0)} %',
            ].join(' · '),
            style: const TextStyle(fontSize: 12),
          ),
        ),
    ]);
  }
}
