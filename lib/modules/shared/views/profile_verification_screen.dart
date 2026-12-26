import 'package:get/get.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/services/profile_verification_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/profile_verification.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/verified_badge.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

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
            leading: const Icon(Symbols.photo_camera_rounded),
            title: Text('profileImagePicker.tomarFoto'.tr),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Symbols.photo_library_rounded),
            title: Text('profileImagePicker.elegirGaleria'.tr),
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
        _snack('profileVerification.fotoPesaMas6'.tr, error: true);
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
      if (mounted) _snack('profileVerification.noPudoAbrirCamara'.tr, error: true);
    }
  }

  String? _missing(MyVerification v) {
    if (_name.text.trim().length < 5) return 'profileVerification.escribeTuNombreCompleto'.tr;
    if (_docNumber.text.trim().length < 4) return 'profileVerification.escribeNumeroTuDocumento'.tr;
    if (!v.isCoach && _category == null) return 'profileVerification.eligeTuCategoria'.tr;
    if (v.isCoach && _club.text.trim().isEmpty) return 'profileVerification.escribeClubLigaDonde'.tr;
    if (!_files.containsKey('doc_front')) return 'profileVerification.faltaFotoDocumentoFrente'.tr;
    if (!_files.containsKey('selfie')) return 'profileVerification.faltaSelfieConDocumento'.tr;
    if (_proof == null) return 'profileVerification.eligeComoDemuestrasTu'.tr;
    if (_proof == 'aval_entrenador' && _coachId == null) return 'profileVerification.eligeEntrenadorTeVa'.tr;
    if (_proof != 'aval_entrenador' && !_files.containsKey('proof')) return 'profileVerification.faltaFotoSoporteTu'.tr;
    if (!_consent) return 'profileVerification.debesAutorizarTratamientoTus'.tr;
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
    _snack('profileVerification.solicitudEnviadaTeAvisaremos'.tr);
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('profileVerification.cancelarSolicitud'.tr),
        content: Text('profileVerification.borranDocumentosEnviastePodras'.tr),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('comp.no'.tr)),
          AppButton.danger(onPressed: () => Navigator.pop(ctx, true), child: Text('profileVerification.cancelarSolicitud2'.tr)),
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
        elevation: AppElevation.none,
        title: Text('profileVerification.verificarPerfil'.tr, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.titleSm)),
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
                        AppButton.secondary(onPressed: _load, child: Text('ic.reintentar'.tr)),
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
          borderRadius: BorderRadius.circular(AppRadius.lg),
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
          Row(children: [
            VerifiedSeal(size: 26),
            SizedBox(width: AppSpace.s8),
            Text('profileVerification.tuPerfilEstaVerificado'.tr, style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: AppSpace.s8),
          Text(
            'pv.verificadoDesde'.trParams({
              'a': '${_date(v.verifiedAt!)}${v.summary == null ? '' : ' · ${v.summary}'}',
            }),
            style: const TextStyle(fontSize: AppType.bodySm, height: 1.4),
          ),
          const SizedBox(height: AppSpace.s8),
          Text(
            'profileVerification.siCambiasTuNombre'.tr,
            style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
          ),
          if (v.isCoach) ...[
            const SizedBox(height: AppSpace.s8),
            Text('profileVerification.yaPuedesAvalarAtletas'.tr,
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
            Icon(Symbols.hourglass_top_rounded, color: AppColors.warning),
            SizedBox(width: AppSpace.s8),
            Text('profileVerification.tuVerificacionEstaRevision'.tr, style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: AppSpace.s8),
          Text(
            'profileVerification.enviasteEquipoBocciaCoaching'.trParams({'a': '${_date(v.submittedAt!)}'}),
            style: const TextStyle(fontSize: AppType.bodySm, height: 1.4),
          ),
          if (v.endorserName != null) ...[
            const SizedBox(height: AppSpace.s8),
            Text(
              waitingCoach
                  ? 'profileVerification.esperandoConfirmeEresSu'.trParams({'a': '${v.endorserName}'})
                  : v.endorsementStatus == 'accepted'
                      ? 'profileVerification.confirmoEresSuAtleta'.trParams({'a': '${v.endorserName}'})
                      : 'profileVerification.noConfirmoAvalPuedes'.trParams({'a': '${v.endorserName}'}),
              style: TextStyle(
                fontSize: AppType.label,
                fontWeight: FontWeight.w700,
                color: v.endorsementStatus == 'declined' ? AppColors.error : kVerifiedBlue,
              ),
            ),
          ],
          const SizedBox(height: AppSpace.s8),
          Row(children: [
            TextButton(onPressed: _cancel, child: Text('profileVerification.cancelarSolicitud2'.tr)),
            const Spacer(),
            AppButton.secondary(onPressed: () => setState(() => _editing = true), child: Text('profileVerification.reenviarConCambios'.tr)),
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
              ? Icon(Symbols.info_rounded, color: AppColors.warning)
              : const VerifiedSeal(size: 24),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(
              rejected
                  ? 'profileVerification.noPudimosVerificarTu'.tr
                  : more
                      ? 'profileVerification.necesitamosOtroDocumento'.tr
                      : 'profileVerification.verificaTuPerfil'.tr,
              style: const TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w800),
            ),
          ),
        ]),
        const SizedBox(height: AppSpace.s8),
        Text(
          note != null
              ? 'profileVerification.motivo'.trParams({'a': '$note'})
              : 'profileVerification.demuestraEresQuienDices'.tr,
          style: const TextStyle(fontSize: AppType.bodySm, height: 1.4),
        ),
        if (rejected || more) ...[
          const SizedBox(height: AppSpace.s6),
          Text('profileVerification.corrigeLoIndicadoEnviala'.tr, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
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
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      );

  List<Widget> _form(MyVerification v) {
    final proofs = v.isCoach ? coachProofs : athleteProofs;
    return [
      _section('profileVerification.n1TusDatos'.tr, subtitle: 'profileVerification.comoAparecenTuDocumento'.tr),
      TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: _deco('pf.nombreCompleto'.tr)),
      const SizedBox(height: AppSpace.s8),
      Row(children: [
        Expanded(
          flex: 5,
          child: DropdownButtonFormField<String>(
            initialValue: _docType,
            isExpanded: true,
            decoration: _deco('pf.tipoDocumento'.tr),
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
            decoration: _deco('pf.numero'.tr, hint: 'profileVerification.soloGuardamosUltimos4'.tr),
          ),
        ),
      ]),
      const SizedBox(height: AppSpace.s8),
      Row(children: [
        Expanded(
          child: AppButton.secondary(onPressed: () async {
              final now = DateTime.now();
              final d = await showDatePicker(
                context: context,
                initialDate: _birth ?? DateTime(now.year - 20),
                firstDate: DateTime(1930),
                lastDate: now,
                helpText: 'editProfile.fechaNacimiento'.tr,
              );
              if (d != null) setState(() => _birth = d);
            }, icon: const Icon(Symbols.cake_rounded, size: 18), child: Text(_birth == null ? 'editProfile.fechaNacimiento'.tr : _date(_birth!))),
        ),
        if (!v.isCoach) ...[
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: _deco('editProfile.categoria'.tr),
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
        decoration: _deco(v.isCoach ? 'profileVerification.clubLigaDondeEntrenas'.tr : 'profileVerification.clubLigaOpcional'.tr),
      ),
      const SizedBox(height: AppSpace.s12),
      _section('profileVerification.n2TuIdentidad'.tr, subtitle: 'profileVerification.fotosNitidasSinReflejos'.tr),
      _slot('doc_front', 'Documento · frente', 'profileVerification.cedulaTarjetaIdentidadPasaporte'.tr, Symbols.badge_rounded),
      _slot('doc_back', 'Documento · reverso (opcional)', 'profileVerification.noHaceFaltaSi'.tr, Symbols.badge_rounded),
      _slot('selfie', 'profileVerification.selfieConDocumento'.tr, 'profileVerification.tuRostroDocumentoVisibles'.tr, Symbols.face_retouching_natural_rounded),
      const SizedBox(height: AppSpace.s12),
      _section(v.isCoach ? 'profileVerification.n3TuRolComo'.tr : 'profileVerification.n3TuRolDeportivo'.tr,
          subtitle: v.isCoach ? 'profileVerification.eligeSoporteVasSubir'.tr : 'profileVerification.eligeComoDemuestrasEres'.tr),
      for (final e in proofs.entries) _proofOption(v, e.key, e.value.$1, e.value.$2),
      if (_proof == 'aval_entrenador') ...[
        const SizedBox(height: AppSpace.s4),
        if (v.eligibleCoaches.isEmpty)
          Text(
            'profileVerification.ningunoTusEntrenadoresEsta'.tr,
            style: TextStyle(fontSize: AppType.label, color: AppColors.warning, fontWeight: FontWeight.w600),
          )
        else
          DropdownButtonFormField<String>(
            initialValue: _coachId,
            isExpanded: true,
            decoration: _deco('profileVerification.entrenadorTeAvala'.tr),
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
        _slot('proof', 'profileVerification.fotoSoporte'.tr, proofs[_proof]?.$1 ?? 'Soporte', Symbols.description_rounded),
      const SizedBox(height: AppSpace.s12),
      InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: () => setState(() => _consent = !_consent),
        child: Container(
          padding: const EdgeInsets.all(AppSpace.s8),
          decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.md)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Checkbox(value: _consent, onChanged: (x) => setState(() => _consent = x ?? false)),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: AppSpace.s8),
                child: Text(
                  'profileVerification.autorizoTratamientoMisDatos'.tr,
                  style: TextStyle(fontSize: AppType.label, height: 1.35),
                ),
              ),
            ),
          ]),
        ),
      ),
      const SizedBox(height: AppSpace.s12),
      AppButton.primary(onPressed: _sending ? null : () => _submit(v), color: kVerifiedBlue, child: _sending
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : Text('profileVerification.enviarRevision'.tr, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.body))),
      if (_editing)
        TextButton(onPressed: () => setState(() => _editing = false), child: Text('profileVerification.noReenviar'.tr)),
    ];
  }

  Widget _slot(String kind, String title, String hint, IconData icon) {
    final picked = _files[kind];
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s8),
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: picked != null ? AppColors.success : AppColors.borderStrong, width: 1.4),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _pick(kind),
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.s8),
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: Container(
                  width: 64,
                  height: 46,
                  color: AppColors.primaryContainer,
                  child: picked == null
                      ? Icon(icon, color: AppColors.primary)
                      : Image.memory(picked.bytes, fit: BoxFit.cover, semanticLabel: 'profileVerification.archivoElegido'.tr),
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
                  ? Text('profileVerification.listo'.tr, style: TextStyle(color: AppColors.success, fontWeight: FontWeight.w800, fontSize: AppType.label))
                  : Text('profileVerification.subir'.tr, style: TextStyle(color: kVerifiedBlue, fontWeight: FontWeight.w800, fontSize: AppType.label)),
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
          borderRadius: BorderRadius.circular(AppRadius.md),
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
                      disabled ? 'profileVerification.ningunoTusEntrenadoresEsta2'.tr : subtitle,
                      style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
                    ),
                  ]),
                ),
                Icon(on ? Symbols.radio_button_checked_rounded : Symbols.radio_button_unchecked_rounded, fill: on ? 1 : 0,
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
          Icon(Symbols.lock_outline_rounded, size: 18, color: AppColors.textSecondary),
          SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(
              'profileVerification.tusDocumentosSoloVe'.tr,
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, height: 1.35),
            ),
          ),
        ]),
      );
}
