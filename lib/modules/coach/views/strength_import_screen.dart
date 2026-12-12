import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/services/assess_strength_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/team_member.dart';
import '../../../data/providers/team_provider.dart';
import '../../../shared/widgets/app_notice.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/info_card.dart';
import '../services/strength_sheet_import.dart';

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
      if (mounted) AppNotice.error(context, 'No se pudieron abrir los archivos.');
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
        r.message = 'Igual a $first (misma fecha y calificaciones).';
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
      helpText: 'Fecha de la evaluación',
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
          ok == 1 ? 'Se importó 1 evaluación.' : 'Se importaron $ok evaluaciones.');
    } else {
      AppNotice.warning(context,
          'Se importaron $ok de ${pending.length}. Revisa los archivos marcados en rojo.');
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
        elevation: 0,
        scrolledUnderElevation: 1,
        shadowColor: AppColors.neutral8,
        title: const Text('Importar evaluaciones de fuerza',
            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 17)),
      ),
      bottomNavigationBar: _rows.isEmpty
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  border: Border(top: BorderSide(color: AppColors.neutral8)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _athleteId == null
                            ? 'Elige el atleta para importar.'
                            : missingDate > 0
                                ? 'Falta la fecha en $missingDate archivo${missingDate == 1 ? '' : 's'}.'
                                : '$ready listo${ready == 1 ? '' : 's'} para importar',
                        style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: _saving || _athleteId == null || ready == 0 ? null : _import,
                      icon: _saving
                          ? const SizedBox(
                              width: 16, height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white))
                          : const Icon(Icons.cloud_upload_outlined, size: 18),
                      label: Text(ready <= 1 ? 'Importar' : 'Importar $ready'),
                    ),
                  ],
                ),
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          const InfoCard.info(
            title: 'Pruebas hechas a mano',
            message: 'Sube los Excel de control de fuerza (hoja "CONTROL FUERZA"). '
                'Cada archivo se guarda como una evaluación terminada del atleta, en la '
                'fecha que indiques, y suma a sus estadísticas. La planilla no tiene la '
                'posición de la bola, así que esas evaluaciones no aparecen en el mapa de la cancha.',
            margin: EdgeInsets.zero,
          ),
          const SizedBox(height: 16),
          _Section(
            title: '1. Atleta',
            child: team == null
                ? const Text('Selecciona un equipo primero.',
                    style: TextStyle(color: AppColors.textSecondary))
                : teams.isMembersLoading && athletes.isEmpty
                    ? const LinearProgressIndicator()
                    : athletes.isEmpty
                        ? const Text('Este equipo no tiene atletas.',
                            style: TextStyle(color: AppColors.textSecondary))
                        : Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 360),
                                child: DropdownButtonFormField<String>(
                                  initialValue: _athleteId,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                      labelText: 'Atleta', border: OutlineInputBorder()),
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
                                  decoration: const InputDecoration(
                                      labelText: 'Mano', border: OutlineInputBorder()),
                                  items: const [
                                    DropdownMenuItem(value: null, child: Text('Sin especificar')),
                                    DropdownMenuItem(value: 'derecha', child: Text('Derecha')),
                                    DropdownMenuItem(value: 'izquierda', child: Text('Izquierda')),
                                  ],
                                  onChanged: _saving ? null : (v) => setState(() => _hand = v),
                                ),
                              ),
                            ],
                          ),
          ),
          const SizedBox(height: 14),
          _Section(
            title: '2. Archivos',
            trailing: OutlinedButton.icon(
              onPressed: _picking || _saving ? null : _pickFiles,
              icon: _picking
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.upload_file_rounded, size: 18),
              label: Text(_rows.isEmpty ? 'Elegir archivos' : 'Agregar más'),
            ),
            child: _rows.isEmpty
                ? const Text(
                    'Puedes elegir varios a la vez, del formato actual (36 lanzamientos) o del '
                    'anterior (34). La fecha se toma del nombre del archivo (31_07_26 → '
                    '31/07/2026) o de la hoja DATOS, y puedes cambiarla.',
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.35))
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.neutral8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textPrimary)),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 12),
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
                : AppColors.neutral8;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(4, 8, 8, 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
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
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(row.fileName,
                      style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                      overflow: TextOverflow.ellipsis),
                ),
                if (s != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${s.hits} aciertos de ${s.count} (${s.accuracy.toStringAsFixed(1)} %) · '
                    '${s.points} de ${s.maxPoints} puntos (${s.effectiveness.toStringAsFixed(1)} %)'
                    '${s.hasDeviation ? ' · con desviación' : ''}'
                    '${s.isPreviousFormat ? ' · formato anterior' : ''}',
                    style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: done || busy ? null : onDate,
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: row.date == null ? AppColors.error : null,
                        ),
                        icon: const Icon(Icons.event_rounded, size: 16),
                        label: Text(row.date == null ? 'Indicar fecha' : _day(row.date)),
                      ),
                      if (done)
                        const _Status(icon: Icons.check_circle_rounded, text: 'Guardada', color: AppColors.success)
                      else if (row.status == _RowStatus.guardando)
                        const _Status(icon: Icons.sync_rounded, text: 'Guardando…', color: AppColors.textSecondary),
                    ],
                  ),
                ],
                if (s?.athleteName != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    otherAthlete
                        ? 'El archivo es de ${s!.athleteName}, no del atleta elegido.'
                        : 'Atleta en el archivo: ${s!.athleteName}',
                    style: TextStyle(
                        fontSize: 12.5,
                        color: otherAthlete ? AppColors.warning : AppColors.textSecondary,
                        fontWeight: otherAthlete ? FontWeight.w600 : FontWeight.normal),
                  ),
                ],
                if (s != null && s.dateSource == 'datos' && !done && row.date == s.proposedDate) ...[
                  const SizedBox(height: 4),
                  const Text('Fecha tomada de la hoja DATOS: revísala.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                ],
                if (row.message != null) ...[
                  const SizedBox(height: 6),
                  Text(row.message!,
                      style: TextStyle(
                          fontSize: 12.5,
                          color: row.status == _RowStatus.repetido ? AppColors.warning : AppColors.error)),
                ],
              ],
            ),
          ),
          if (!done)
            IconButton(
              tooltip: 'Quitar',
              onPressed: busy ? null : onRemove,
              icon: const Icon(Icons.close_rounded, size: 20, color: AppColors.neutral5),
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
          const SizedBox(width: 4),
          Text(text, style: TextStyle(fontSize: 12.5, color: color, fontWeight: FontWeight.w600)),
        ],
      );
}
