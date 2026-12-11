import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/services/profile_verification_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/profile_verification.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/verified_badge.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';

const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
String _date(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// Foto elegida para un espacio (documento, selfie o soporte).
class _Picked {
  final Uint8List bytes;
  final String mime;
  const _Picked(this.bytes, this.mime);
  String get dataUrl => 'data:$mime;base64,${base64Encode(bytes)}';
}

/// Verificación del perfil: el usuario demuestra su identidad (documento y
/// selfie) y su rol deportivo. La revisa el equipo de Boccia Coaching; los
/// documentos se borran al terminar la revisión.
class ProfileVerificationScreen extends StatefulWidget {
  const ProfileVerificationScreen({super.key});

  @override
  State<ProfileVerificationScreen> createState() => _ProfileVerificationScreenState();
}

class _ProfileVerificationScreenState extends State<ProfileVerificationScreen> {
  final _service = ProfileVerificationService.instance;
  final _picker = ImagePicker();

  MyVerification? _v;
  String? _error;
  bool _sending = false;

  /// Formulario visible aunque haya una solicitud en revisión (para reenviar).
  bool _editing = false;

  final _name = TextEditingController();
  final _docNumber = TextEditingController();
  final _club = TextEditingController();
  String _docType = 'CC';
  DateTime? _birth;
  String? _category;
  String? _proof;
  String? _coachId;
  bool _consent = false;
  final Map<String, _Picked> _files = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _docNumber.dispose();
    _club.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final r = await _service.mine();
    if (!mounted) return;
    setState(() {
      if (r.ok) {
        _v = r.data;
        _error = null;
        final v = r.data!;
        if (_name.text.isEmpty) _name.text = v.fullName ?? '';
        if (_club.text.isEmpty) _club.text = v.club ?? '';
        _birth ??= v.birthDate;
        _category ??= _validCategory(v.category);
      } else {
        _error = r.error;
      }
    });
  }

  static String? _validCategory(String? c) {
    final up = (c ?? '').toUpperCase();
    for (final k in const ['BC1', 'BC2', 'BC3', 'BC4']) {
      if (up.contains(k)) return k;
    }
    return null;
  }

  void _snack(String msg, {bool error = false}) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: error ? AppColors.error : null),
      );

  Future<void> _pick(String kind) async {
    var source = ImageSource.gallery;
    if (!kIsWeb) {
      final chosen = await showAppModal<ImageSource>(
        context: context,
        useSafeArea: true,
        builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Tomar foto'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Elegir de la galería'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
        ]),
      );
      if (chosen == null) return;
      source = chosen;
    }
    try {
      final x = await _picker.pickImage(
        source: source,
        maxWidth: 1800,
        maxHeight: 1800,
        imageQuality: 82,
        preferredCameraDevice: kind == 'selfie' ? CameraDevice.front : CameraDevice.rear,
      );
      if (x == null) return;
      final bytes = await x.readAsBytes();
      if (!mounted) return;
      if (bytes.length > 6 * 1024 * 1024) {
        _snack('La foto pesa más de 6 MB. Toma otra o elige una más liviana.', error: true);
        return;
      }
      final name = x.name.toLowerCase();
      final mime = x.mimeType ??
          (name.endsWith('.png')
              ? 'image/png'
              : name.endsWith('.webp')
                  ? 'image/webp'
                  : 'image/jpeg');
      setState(() => _files[kind] = _Picked(bytes, mime));
    } catch (_) {
      if (mounted) _snack('No se pudo abrir la cámara o la galería.', error: true);
    }
  }

  String? _missing(MyVerification v) {
    if (_name.text.trim().length < 5) return 'Escribe tu nombre completo como aparece en el documento.';
    if (_docNumber.text.trim().length < 4) return 'Escribe el número de tu documento.';
    if (!v.isCoach && _category == null) return 'Elige tu categoría.';
    if (v.isCoach && _club.text.trim().isEmpty) return 'Escribe el club o la liga donde entrenas.';
    if (!_files.containsKey('doc_front')) return 'Falta la foto del documento (frente).';
    if (!_files.containsKey('selfie')) return 'Falta la selfie con el documento.';
    if (_proof == null) return 'Elige cómo demuestras tu rol deportivo.';
    if (_proof == 'aval_entrenador' && _coachId == null) return 'Elige el entrenador que te va a avalar.';
    if (_proof != 'aval_entrenador' && !_files.containsKey('proof')) return 'Falta la foto del soporte de tu rol.';
    if (!_consent) return 'Debes autorizar el tratamiento de tus datos.';
    return null;
  }

  Future<void> _submit(MyVerification v) async {
    final missing = _missing(v);
    if (missing != null) {
      _snack(missing, error: true);
      return;
    }
    setState(() => _sending = true);
    final r = await _service.submit(
      fullName: _name.text.trim(),
      birthDate: _birth,
      documentType: _docType,
      documentNumber: _docNumber.text.trim(),
      category: v.isCoach ? null : _category,
      club: _club.text.trim().isEmpty ? null : _club.text.trim(),
      proofKind: _proof!,
      endorserCoachId: _proof == 'aval_entrenador' ? _coachId : null,
      files: [
        for (final e in _files.entries)
          if (e.key != 'proof' || _proof != 'aval_entrenador') VerificationUpload(e.key, e.value.dataUrl),
      ],
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (!r.ok) {
      _snack(r.error!, error: true);
      return;
    }
    setState(() {
      _v = r.data;
      _editing = false;
      _files.clear();
      _consent = false;
    });
    _snack('Solicitud enviada. Te avisaremos cuando la revisemos.');
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Cancelar la solicitud?'),
        content: const Text('Se borran los documentos que enviaste. Podrás enviarla de nuevo cuando quieras.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.errorFill),
            child: const Text('Cancelar solicitud'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final r = await _service.cancel();
    if (!mounted) return;
    if (r.ok) setState(() => _v = r.data);
    if (!r.ok) _snack(r.error!, error: true);
  }

  // ── UI ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final v = _v;
    return AppScaffold(
      maxContentWidth: AppContentWidth.compact,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: const Text('Verificar perfil', style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.titleSm)),
        centerTitle: true,
      ),
      body: v == null
          ? Center(
              child: _error == null
                  ? CircularProgressIndicator(color: AppColors.primary)
                  : Padding(
                      padding: const EdgeInsets.all(AppSpace.s24),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
                        const SizedBox(height: AppSpace.s8),
                        OutlinedButton(onPressed: _load, child: const Text('Reintentar')),
                      ]),
                    ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s32),
                children: [
                  _statusCard(v),
                  if (v.canSubmit || _editing) ...[const SizedBox(height: AppSpace.s12), ..._form(v)],
                  const SizedBox(height: AppSpace.s12),
                  _privacyNote(),
                ],
              ),
            ),
    );
  }

  Widget _box({required Widget child, Color? color, Color? border}) => Container(
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(
          color: color ?? AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border ?? AppColors.border),
        ),
        child: child,
      );

  Widget _statusCard(MyVerification v) {
    if (v.isVerified && !_editing) {
      return _box(
        color: AppColors.primaryContainer,
        border: AppColors.border,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            VerifiedSeal(size: 26),
            SizedBox(width: AppSpace.s8),
            Text('Tu perfil está verificado', style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: AppSpace.s8),
          Text(
            'Desde el ${_date(v.verifiedAt!)}${v.summary == null ? '' : ' · ${v.summary}'}. '
            'Tu entrenador, tu equipo y otros clubes ven la insignia junto a tu nombre.',
            style: const TextStyle(fontSize: AppType.bodySm, height: 1.4),
          ),
          const SizedBox(height: AppSpace.s8),
          Text(
            'Si cambias tu nombre, tu documento o tu categoría, tendrás que verificarte de nuevo.',
            style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
          ),
          if (v.isCoach) ...[
            const SizedBox(height: AppSpace.s8),
            const Text('Ya puedes avalar a los atletas de tus equipos que te lo pidan.',
                style: TextStyle(fontSize: AppType.label, color: kVerifiedBlue, fontWeight: FontWeight.w700)),
          ],
        ]),
      );
    }
    if (v.inReview && !_editing) {
      final waitingCoach = v.endorsementStatus == 'pending';
      return _box(
        color: AppColors.warningContainer,
        border: AppColors.border,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.hourglass_top_rounded, color: AppColors.warning),
            SizedBox(width: AppSpace.s8),
            Text('Tu verificación está en revisión', style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: AppSpace.s8),
          Text(
            'La enviaste el ${_date(v.submittedAt!)}. El equipo de Boccia Coaching la revisa en 1 a 2 días hábiles '
            'y te avisaremos con una notificación.',
            style: const TextStyle(fontSize: AppType.bodySm, height: 1.4),
          ),
          if (v.endorserName != null) ...[
            const SizedBox(height: AppSpace.s8),
            Text(
              waitingCoach
                  ? 'Esperando que ${v.endorserName} confirme que eres su atleta.'
                  : v.endorsementStatus == 'accepted'
                      ? '${v.endorserName} confirmó que eres su atleta.'
                      : '${v.endorserName} no confirmó el aval: puedes reenviar con otro soporte.',
              style: TextStyle(
                fontSize: AppType.label,
                fontWeight: FontWeight.w700,
                color: v.endorsementStatus == 'declined' ? AppColors.error : kVerifiedBlue,
              ),
            ),
          ],
          const SizedBox(height: AppSpace.s8),
          Row(children: [
            TextButton(onPressed: _cancel, child: const Text('Cancelar solicitud')),
            const Spacer(),
            OutlinedButton(
              onPressed: () => setState(() => _editing = true),
              child: const Text('Reenviar con cambios'),
            ),
          ]),
        ]),
      );
    }
    final note = v.reviewNote;
    final rejected = v.status == 'rejected';
    final more = v.status == 'more_info';
    return _box(
      color: rejected || more ? AppColors.warningContainer : AppColors.primaryContainer,
      border: AppColors.border,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          rejected || more
              ? Icon(Icons.info_outline_rounded, color: AppColors.warning)
              : const VerifiedSeal(size: 24),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(
              rejected
                  ? 'No pudimos verificar tu perfil'
                  : more
                      ? 'Necesitamos otro documento'
                      : 'Verifica tu perfil',
              style: const TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w800),
            ),
          ),
        ]),
        const SizedBox(height: AppSpace.s8),
        Text(
          note != null
              ? 'Motivo: $note'
              : 'Demuestra que eres quien dices ser. Tu entrenador, tu equipo y otros clubes verán la insignia de '
                  'verificado junto a tu nombre. Es opcional y la revisión tarda 1 a 2 días hábiles.',
          style: const TextStyle(fontSize: AppType.bodySm, height: 1.4),
        ),
        if (rejected || more) ...[
          const SizedBox(height: AppSpace.s6),
          Text('Corrige lo indicado y envíala de nuevo.', style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ],
      ]),
    );
  }

  Widget _section(String title, {String? subtitle}) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.s6, bottom: AppSpace.s8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w900)),
          if (subtitle != null)
            Text(subtitle, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ]),
      );

  InputDecoration _deco(String label, {String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        isDense: true,
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      );

  List<Widget> _form(MyVerification v) {
    final proofs = v.isCoach ? coachProofs : athleteProofs;
    return [
      _section('1. Tus datos', subtitle: 'Como aparecen en tu documento.'),
      TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: _deco('Nombre completo')),
      const SizedBox(height: AppSpace.s8),
      Row(children: [
        Expanded(
          flex: 5,
          child: DropdownButtonFormField<String>(
            initialValue: _docType,
            isExpanded: true,
            decoration: _deco('Tipo de documento'),
            items: [
              for (final e in documentTypes.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (x) => setState(() => _docType = x ?? 'CC'),
          ),
        ),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          flex: 4,
          child: TextField(
            controller: _docNumber,
            keyboardType: TextInputType.text,
            decoration: _deco('Número', hint: 'Solo guardamos los últimos 4'),
          ),
        ),
      ]),
      const SizedBox(height: AppSpace.s8),
      Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () async {
              final now = DateTime.now();
              final d = await showDatePicker(
                context: context,
                initialDate: _birth ?? DateTime(now.year - 20),
                firstDate: DateTime(1930),
                lastDate: now,
                helpText: 'Fecha de nacimiento',
              );
              if (d != null) setState(() => _birth = d);
            },
            icon: const Icon(Icons.cake_outlined, size: 18),
            label: Text(_birth == null ? 'Fecha de nacimiento' : _date(_birth!)),
          ),
        ),
        if (!v.isCoach) ...[
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: _deco('Categoría'),
              items: const [
                DropdownMenuItem(value: 'BC1', child: Text('BC1')),
                DropdownMenuItem(value: 'BC2', child: Text('BC2')),
                DropdownMenuItem(value: 'BC3', child: Text('BC3')),
                DropdownMenuItem(value: 'BC4', child: Text('BC4')),
              ],
              onChanged: (x) => setState(() => _category = x),
            ),
          ),
        ],
      ]),
      const SizedBox(height: AppSpace.s8),
      TextField(
        controller: _club,
        textCapitalization: TextCapitalization.words,
        decoration: _deco(v.isCoach ? 'Club o liga donde entrenas' : 'Club o liga (opcional)'),
      ),
      const SizedBox(height: AppSpace.s12),
      _section('2. Tu identidad', subtitle: 'Fotos nítidas, sin reflejos y con el documento completo.'),
      _slot('doc_front', 'Documento · frente', 'Cédula, tarjeta de identidad o pasaporte', Icons.badge_outlined),
      _slot('doc_back', 'Documento · reverso (opcional)', 'No hace falta si es pasaporte', Icons.badge_outlined),
      _slot('selfie', 'Selfie con el documento', 'Tu rostro y el documento visibles', Icons.face_retouching_natural),
      const SizedBox(height: AppSpace.s12),
      _section(v.isCoach ? '3. Tu rol como entrenador' : '3. Tu rol deportivo',
          subtitle: v.isCoach ? 'Elige el soporte que vas a subir.' : 'Elige cómo demuestras que eres atleta de boccia.'),
      for (final e in proofs.entries) _proofOption(v, e.key, e.value.$1, e.value.$2),
      if (_proof == 'aval_entrenador') ...[
        const SizedBox(height: AppSpace.s4),
        if (v.eligibleCoaches.isEmpty)
          Text(
            'Ninguno de tus entrenadores está verificado todavía. Elige otro soporte o pídele que se verifique.',
            style: TextStyle(fontSize: AppType.label, color: AppColors.warning, fontWeight: FontWeight.w600),
          )
        else
          DropdownButtonFormField<String>(
            initialValue: _coachId,
            isExpanded: true,
            decoration: _deco('Entrenador que te avala'),
            items: [
              for (final c in v.eligibleCoaches)
                DropdownMenuItem(
                  value: c.userId,
                  child: Text('${c.name}${c.teamName == null ? '' : ' · ${c.teamName}'}', overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (x) => setState(() => _coachId = x),
          ),
      ] else if (_proof != null)
        _slot('proof', 'Foto del soporte', proofs[_proof]?.$1 ?? 'Soporte', Icons.description_outlined),
      const SizedBox(height: AppSpace.s12),
      InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _consent = !_consent),
        child: Container(
          padding: const EdgeInsets.all(AppSpace.s8),
          decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(10)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Checkbox(value: _consent, onChanged: (x) => setState(() => _consent = x ?? false)),
            const Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: AppSpace.s8),
                child: Text(
                  'Autorizo el tratamiento de mis datos para verificar mi identidad (Ley 1581 de 2012). '
                  'Mis documentos solo los ve el equipo de revisión y se eliminan al terminar.',
                  style: TextStyle(fontSize: AppType.label, height: 1.35),
                ),
              ),
            ),
          ]),
        ),
      ),
      const SizedBox(height: AppSpace.s12),
      FilledButton(
        onPressed: _sending ? null : () => _submit(v),
        style: FilledButton.styleFrom(
          backgroundColor: kVerifiedBlue,
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: _sending
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : const Text('Enviar a revisión', style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.body)),
      ),
      if (_editing)
        TextButton(onPressed: () => setState(() => _editing = false), child: const Text('No reenviar')),
    ];
  }

  Widget _slot(String kind, String title, String hint, IconData icon) {
    final picked = _files[kind];
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s8),
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: picked != null ? AppColors.success : AppColors.borderStrong, width: 1.4),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _pick(kind),
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.s8),
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 64,
                  height: 46,
                  color: AppColors.primaryContainer,
                  child: picked == null
                      ? Icon(icon, color: AppColors.primary)
                      : Image.memory(picked.bytes, fit: BoxFit.cover, semanticLabel: 'Archivo elegido'),
                ),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700)),
                  Text(hint, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                ]),
              ),
              picked != null
                  ? Text('✓ Listo', style: TextStyle(color: AppColors.success, fontWeight: FontWeight.w800, fontSize: AppType.label))
                  : const Text('Subir', style: TextStyle(color: kVerifiedBlue, fontWeight: FontWeight.w800, fontSize: AppType.label)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _proofOption(MyVerification v, String key, String title, String subtitle) {
    final on = _proof == key;
    final disabled = key == 'aval_entrenador' && v.eligibleCoaches.isEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s8),
      child: Material(
        color: on ? AppColors.primaryContainer : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: on ? kVerifiedBlue : AppColors.border, width: on ? 2 : 1.2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() {
            _proof = key;
            if (key == 'aval_entrenador' && v.eligibleCoaches.length == 1) _coachId = v.eligibleCoaches.first.userId;
          }),
          child: Opacity(
            opacity: disabled ? 0.55 : 1,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s6, AppSpace.s8),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: const TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700)),
                    Text(
                      disabled ? 'Ninguno de tus entrenadores está verificado todavía' : subtitle,
                      style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
                    ),
                  ]),
                ),
                Icon(on ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                    color: on ? kVerifiedBlue : AppColors.iconMuted),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _privacyNote() => _box(
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.lock_outline_rounded, size: 18, color: AppColors.textSecondary),
          SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(
              'Tus documentos solo los ve el equipo de revisión y se eliminan cuando termina. '
              'De tu documento solo guardamos los últimos 4 dígitos. Los demás solo ven la insignia.',
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, height: 1.35),
            ),
          ),
        ]),
      );
}
