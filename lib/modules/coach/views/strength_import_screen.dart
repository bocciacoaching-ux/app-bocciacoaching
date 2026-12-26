import 'package:get/get.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../../core/services/assess_strength_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/team_member.dart';
import '../../../data/providers/team_provider.dart';
import '../../../shared/widgets/app_notice.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/info_card.dart';
import '../services/strength_sheet_import.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

enum _RowStatus { listo, error, repetido, guardando, guardado, rechazado }

/// Un archivo elegido para importar.
class _ImportRow {
  final String fileName;
  final StrengthSheet? sheet;
  DateTime? date;
  bool include;
  _RowStatus status;
  String? message;

  _ImportRow({
    required this.fileName,
    this.sheet,
    this.date,
    this.include = true,
    this.status = _RowStatus.listo,
    this.message,
  });

  bool get canImport =>
      sheet != null && include && date != null &&
      (status == _RowStatus.listo || status == _RowStatus.repetido || status == _RowStatus.rechazado);
}

/// Importar evaluaciones de fuerza hechas a mano (planilla de Excel "CONTROL FUERZA")
/// al histórico de un atleta. Se pueden subir varios archivos a la vez; cada uno
/// se guarda como una evaluación terminada en la fecha indicada.
class StrengthImportScreen extends StatefulWidget {
  const StrengthImportScreen({super.key});

  @override
  State<StrengthImportScreen> createState() => _StrengthImportScreenState();
}

class _StrengthImportScreenState extends State<StrengthImportScreen> {
  final _service = AssessStrengthService();
  final List<_ImportRow> _rows = [];
  String? _athleteId;
  String? _hand; // null = sin especificar
  bool _picking = false;
  bool _saving = false;

  static const _excelGroup = XTypeGroup(
    label: 'Excel',
    extensions: ['xlsx'],
    mimeTypes: ['application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'],
    uniformTypeIdentifiers: ['org.openxmlformats.spreadsheetml.sheet'],
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final teams = context.read<TeamProvider>();
      final team = teams.selectedTeam;
      if (team != null && !teams.hasMembers && !teams.isMembersLoading) {
        teams.fetchMembers(team.teamId);
      }
    });
  }

  Future<void> _pickFiles() async {
    setState(() => _picking = true);
    try {
      final files = await openFiles(acceptedTypeGroups: const [_excelGroup]);
      for (final f in files) {
        final bytes = await f.readAsBytes();
        try {
          final sheet = StrengthSheetParser.parse(bytes, fileName: f.name);
          _rows.add(_ImportRow(fileName: f.name, sheet: sheet, date: sheet.proposedDate));
        } on StrengthSheetException catch (e) {
          _rows.add(_ImportRow(
              fileName: f.name, include: false, status: _RowStatus.error, message: e.message));
        }
      }
      _markRepeated();
      _guessAthlete();
    } catch (_) {
      if (mounted) AppNotice.error(context, 'strengthImport.noPudieronAbrirArchivos'.tr);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  /// Marca como repetido el archivo con la misma fecha y las mismas calificaciones
  /// que otro de la lista (y lo deja sin marcar para no guardarlo dos veces).
  void _markRepeated() {
    final seen = <String, String>{};
    for (final r in _rows) {
      if (r.sheet == null || r.status == _RowStatus.guardado) continue;
      final key = '${_day(r.date)}|${r.sheet!.fingerprint}';
      final first = seen[key];
      if (first != null && r.status == _RowStatus.listo) {
        r.status = _RowStatus.repetido;
        r.include = false;
        r.message = 'strengthImport.igualMismaFechaCalificaciones'.trParams({'a': '$first'});
      } else if (first == null) {
        seen[key] = r.fileName;
        if (r.status == _RowStatus.repetido) {
          r.status = _RowStatus.listo;
          r.message = null;
        }
      }
    }
  }

  /// Si aún no se eligió atleta y los archivos traen el nombre (hoja DATOS) de un
  /// solo atleta del equipo, se selecciona.
  void _guessAthlete() {
    if (_athleteId != null) return;
    final members = context.read<TeamProvider>().members;
    final ids = <String>{};
    for (final r in _rows) {
      final name = r.sheet?.athleteName;
      if (name == null) continue;
      for (final m in members) {
        if (_sameName(name, '${m.firstName} ${m.lastName}')) ids.add(m.userId);
      }
    }
    if (ids.length == 1) _athleteId = ids.first;
  }

  /// El nombre del archivo coincide con el atleta si todas sus palabras están en él
  /// (o al revés): "EUCLIDES GRISALES" ~ "Euclides Antonio Grisales".
  static bool _sameName(String a, String b) {
    Set<String> words(String s) => _plain(s)
        .split(RegExp(r'\s+'))
        .where((w) => w.length > 1)
        .toSet();
    final x = words(a), y = words(b);
    if (x.isEmpty || y.isEmpty) return false;
    return x.every(y.contains) || y.every(x.contains);
  }

  static String _plain(String s) {
    const from = 'áéíóúüñÁÉÍÓÚÜÑ';
    const to = 'aeiouunAEIOUUN';
    final b = StringBuffer();
    for (final ch in s.split('')) {
      final i = from.indexOf(ch);
      b.write(i >= 0 ? to[i] : ch);
    }
    return b.toString().toLowerCase().trim();
  }

  String? _selectedName() {
    for (final m in context.read<TeamProvider>().members) {
      if (m.userId == _athleteId) return '${m.firstName} ${m.lastName}';
    }
    return null;
  }

  Future<void> _pickDate(_ImportRow r) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: r.date ?? now,
      firstDate: DateTime(2000),
      lastDate: now,
      helpText: 'strengthImport.fechaEvaluacion'.tr,
    );
    if (picked != null) {
      setState(() {
        r.date = picked;
        _markRepeated();
      });
    }
  }

  Future<void> _import() async {
    final teamId = context.read<TeamProvider>().selectedTeam?.teamId;
    final athleteId = _athleteId;
    if (teamId == null || athleteId == null) return;
    final pending = _rows.where((r) => r.canImport).toList();
    if (pending.isEmpty) return;

    setState(() => _saving = true);
    var ok = 0;
    for (final r in pending) {
      setState(() => r.status = _RowStatus.guardando);
      final (saved, message) = await _service.importEvaluation(
        teamId: teamId,
        athleteId: athleteId,
        evaluationDate: r.date!,
        hand: _hand,
        fileName: r.fileName,
        throws: r.sheet!.throws.map((t) => t.toJson()).toList(),
      );
      if (!mounted) return;
      setState(() {
        r.status = saved ? _RowStatus.guardado : _RowStatus.rechazado;
        r.message = saved ? null : message;
        if (saved) ok++;
      });
    }
    setState(() => _saving = false);
    final failed = pending.length - ok;
    if (failed == 0) {
      AppNotice.success(context,
          ok == 1 ? 'strengthImport.importo1Evaluacion'.tr : 'strengthImport.importaronEvaluaciones'.trParams({'a': '$ok'}));
    } else {
      AppNotice.warning(context,
          'strengthImport.importaronRevisaArchivosMarcados'.trParams({'a': '$ok', 'b': '${pending.length}'}));
    }
  }

  @override
  Widget build(BuildContext context) {
    final teams = context.watch<TeamProvider>();
    final team = teams.selectedTeam;
    final athletes = teams.members;
    final ready = _rows.where((r) => r.canImport).length;
    final missingDate = _rows.where((r) => r.sheet != null && r.include && r.date == null).length;

    return AppScaffold(
      maxContentWidth: AppContentWidth.medium,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        scrolledUnderElevation: 1,
        shadowColor: AppColors.border,
        title: Text('strengthImport.importarEvaluacionesFuerza'.tr,
            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: AppType.bodyLg)),
      ),
      bottomNavigationBar: _rows.isEmpty
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _athleteId == null
                            ? 'strengthImport.eligeAtletaParaImportar'.tr
                            : missingDate > 0
                                ? (missingDate == 1 ? 'si.faltaFecha1' : 'si.faltaFechaN').trParams({'a': '$missingDate'})
                                : (ready == 1 ? 'si.listo1' : 'si.listosN').trParams({'a': '$ready'}),
                        style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary),
                      ),
                    ),
                    const SizedBox(width: AppSpace.s12),
                    AppButton.primary(onPressed: _saving || _athleteId == null || ready == 0 ? null : _import, icon: _saving
                          ? const SizedBox(
                              width: 16, height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white))
                          : const Icon(Symbols.cloud_upload_rounded, size: 18), child: Text(ready <= 1 ? 'strengthImport.importar'.tr : 'strengthImport.importar2'.trParams({'a': '$ready'}))),
                  ],
                ),
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s24),
        children: [
          InfoCard.info(
            title: 'strengthImport.pruebasHechasMano'.tr,
            message: 'strengthImport.subeExcelControlFuerza'.tr,
            margin: EdgeInsets.zero,
          ),
          const SizedBox(height: AppSpace.s16),
          _Section(
            title: 'strengthImport.n1Atleta'.tr,
            child: team == null
                ? Text('strengthImport.seleccionaEquipoPrimero'.tr,
                    style: TextStyle(color: AppColors.textSecondary))
                : teams.isMembersLoading && athletes.isEmpty
                    ? const LinearProgressIndicator()
                    : athletes.isEmpty
                        ? Text('strengthImport.esteEquipoNoTiene'.tr,
                            style: TextStyle(color: AppColors.textSecondary))
                        : Wrap(
                            spacing: AppSpace.s12,
                            runSpacing: AppSpace.s12,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 360),
                                child: DropdownButtonFormField<String>(
                                  initialValue: _athleteId,
                                  isExpanded: true,
                                  decoration: InputDecoration(
                                      labelText: 'bc.atleta'.tr, border: OutlineInputBorder()),
                                  items: [
                                    for (final TeamMember a in athletes)
                                      DropdownMenuItem(
                                        value: a.userId,
                                        child: Text('${a.firstName} ${a.lastName}'.trim(),
                                            overflow: TextOverflow.ellipsis),
                                      ),
                                  ],
                                  onChanged: _saving ? null : (v) => setState(() => _athleteId = v),
                                ),
                              ),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 220),
                                child: DropdownButtonFormField<String?>(
                                  initialValue: _hand,
                                  isExpanded: true,
                                  decoration: InputDecoration(
                                      labelText: 'ae.mano'.tr, border: OutlineInputBorder()),
                                  items: [
                                    DropdownMenuItem(value: null, child: Text('pf.sinEspecificar'.tr)),
                                    DropdownMenuItem(value: 'derecha', child: Text('eh.derecha'.tr)),
                                    DropdownMenuItem(value: 'izquierda', child: Text('eh.izquierda'.tr)),
                                  ],
                                  onChanged: _saving ? null : (v) => setState(() => _hand = v),
                                ),
                              ),
                            ],
                          ),
          ),
          const SizedBox(height: AppSpace.s12),
          _Section(
            title: 'strengthImport.n2Archivos'.tr,
            trailing: AppButton.secondary(onPressed: _picking || _saving ? null : _pickFiles, icon: _picking
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Symbols.upload_file_rounded, size: 18), child: Text(_rows.isEmpty ? 'strengthImport.elegirArchivos'.tr : 'strengthImport.agregarMas'.tr)),
            child: _rows.isEmpty
                ? Text(
                    'strengthImport.puedesElegirVariosVez'.tr,
                    style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm, height: 1.35))
                : Column(
                    children: [
                      for (final r in _rows)
                        _FileTile(
                          row: r,
                          otherAthlete: r.sheet?.athleteName != null &&
                              _selectedName() != null &&
                              !_sameName(r.sheet!.athleteName!, _selectedName()!),
                          busy: _saving,
                          onDate: () => _pickDate(r),
                          onToggle: (v) => setState(() => r.include = v),
                          onRemove: () => setState(() {
                            _rows.remove(r);
                            _markRepeated();
                          }),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

String _day(DateTime? d) => d == null
    ? ''
    : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

class _Section extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;
  const _Section({required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title,
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body, color: AppColors.textPrimary)),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: AppSpace.s12),
          child,
        ],
      ),
    );
  }
}

class _FileTile extends StatelessWidget {
  final _ImportRow row;
  final bool busy;

  /// El nombre escrito en el archivo no es el del atleta elegido.
  final bool otherAthlete;
  final VoidCallback onDate;
  final ValueChanged<bool> onToggle;
  final VoidCallback onRemove;

  const _FileTile({
    required this.row,
    required this.busy,
    this.otherAthlete = false,
    required this.onDate,
    required this.onToggle,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final s = row.sheet;
    final done = row.status == _RowStatus.guardado;
    final bad = row.status == _RowStatus.error || row.status == _RowStatus.rechazado;
    final color = done
        ? AppColors.success
        : bad
            ? AppColors.error
            : row.status == _RowStatus.repetido
                ? AppColors.warning
                : AppColors.surfaceVariant;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.s8),
      padding: const EdgeInsets.fromLTRB(AppSpace.s4, AppSpace.s8, AppSpace.s8, AppSpace.s8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: color, width: done || bad ? 1.4 : 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            value: done || (row.include && s != null),
            onChanged: s == null || done || busy ? null : (v) => onToggle(v ?? false),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.s12),
                  child: Text(row.fileName,
                      style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                      overflow: TextOverflow.ellipsis),
                ),
                if (s != null) ...[
                  const SizedBox(height: AppSpace.s4),
                  Text(
                    'si.resumen'.trParams({
                          'a': '${s.hits}',
                          'b': '${s.count}',
                          'c': s.accuracy.toStringAsFixed(1),
                          'd': '${s.points}',
                          'e': '${s.maxPoints}',
                          'f': s.effectiveness.toStringAsFixed(1),
                        }) +
                        (s.hasDeviation ? ' · ${'si.conDesviacion'.tr}' : '') +
                        (s.isPreviousFormat ? ' · ${'si.formatoAnterior'.tr}' : ''),
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: AppSpace.s8),
                  Wrap(
                    spacing: AppSpace.s8,
                    runSpacing: AppSpace.s6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      AppButton.secondary(onPressed: done || busy ? null : onDate, icon: const Icon(Symbols.event_rounded, size: 16), size: AppButtonSize.sm, color: row.date == null ? AppColors.error : null, child: Text(row.date == null ? 'strengthImport.indicarFecha'.tr : _day(row.date))),
                      if (done)
                        _Status(icon: Symbols.check_circle_rounded, text: 'av.guardadaCorto'.tr, color: AppColors.success)
                      else if (row.status == _RowStatus.guardando)
                        _Status(icon: Symbols.sync_rounded, text: 'availability.guardando'.tr, color: AppColors.textSecondary),
                    ],
                  ),
                ],
                if (s?.athleteName != null) ...[
                  const SizedBox(height: AppSpace.s6),
                  Text(
                    otherAthlete
                        ? 'strengthImport.archivoEsNoAtleta'.trParams({'a': '${s!.athleteName}'})
                        : 'strengthImport.atletaArchivo'.trParams({'a': '${s!.athleteName}'}),
                    style: TextStyle(
                        fontSize: AppType.label,
                        color: otherAthlete ? AppColors.warning : AppColors.textSecondary,
                        fontWeight: otherAthlete ? FontWeight.w600 : FontWeight.normal),
                  ),
                ],
                if (s != null && s.dateSource == 'datos' && !done && row.date == s.proposedDate) ...[
                  const SizedBox(height: AppSpace.s4),
                  Text('strengthImport.fechaTomadaHojaDatos'.tr,
                      style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                ],
                if (row.message != null) ...[
                  const SizedBox(height: AppSpace.s6),
                  Text(row.message!,
                      style: TextStyle(
                          fontSize: AppType.label,
                          color: row.status == _RowStatus.repetido ? AppColors.warning : AppColors.error)),
                ],
              ],
            ),
          ),
          if (!done)
            IconButton(
              tooltip: 'eq.quitar'.tr,
              onPressed: busy ? null : onRemove,
              icon: Icon(Symbols.close_rounded, size: 20, color: AppColors.iconMuted),
            ),
        ],
      ),
    );
  }
}

class _Status extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const _Status({required this.icon, required this.text, required this.color});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: AppSpace.s4),
          Text(text, style: TextStyle(fontSize: AppType.label, color: color, fontWeight: FontWeight.w600)),
        ],
      );
}
