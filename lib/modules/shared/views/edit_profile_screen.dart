import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/services/user_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../data/models/user_session.dart';
import '../../../data/models/geo.dart';
import '../../../shared/widgets/location_picker.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/profile_image_picker.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/user_avatar.dart';

import '../../../shared/widgets/app_notice.dart';
/// Pantalla para editar la información personal del usuario
/// (incluida la foto de perfil).
///
/// La foto se envía al backend como string Base64 en el campo `image`
/// del endpoint `PUT /api/User/UpdateUserInfo`.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _dniCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _countryCtrl = TextEditingController();

  /// Ubicación con el catálogo geográfico (ISO 3166 + DIVIPOLA).
  GeoLocation _location = GeoLocation.empty;
  final _categoryCtrl = TextEditingController();

  /// Imagen seleccionada localmente pendiente de subir.
  XFile? _pickedImage;

  /// Bytes de [_pickedImage] (se leen con XFile para que funcione también en web).
  Uint8List? _pickedBytes;

  /// URL/Base64 actual mostrado en el avatar (puede provenir de la API).
  String? _currentImage;

  bool _loading = false;
  bool _hydrated = false;
  String? _errorMessage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_hydrated) return;
    final session = context.read<SessionProvider>().session;
    if (session != null) {
      _firstNameCtrl.text = session.firstName;
      _lastNameCtrl.text = session.lastName;
      _emailCtrl.text = session.email;
      _dniCtrl.text = session.dni;
      _addressCtrl.text = session.address ?? '';
      _countryCtrl.text = session.country ?? '';
      _location = session.location;
      _categoryCtrl.text = session.category ?? '';
      _currentImage = session.image;
    }
    _hydrated = true;
  }

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _emailCtrl.dispose();
    _dniCtrl.dispose();
    _addressCtrl.dispose();
    _countryCtrl.dispose();
    _categoryCtrl.dispose();
    super.dispose();
  }

  // ── Selección de imagen ──────────────────────────────────────────
  Future<void> _onPickImage() async {
    final file = await ProfileImagePicker.pick(context);
    if (file == null) return;

    // Validación de tamaño (~5 MB tras compresión)
    final size = await ProfileImagePicker.sizeInBytes(file);
    if (size > 5 * 1024 * 1024) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar('La imagen es demasiado grande (máx. 5 MB).', type: NoticeType.error),
      );
      return;
    }

    final Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar('No se pudo leer la imagen seleccionada.', type: NoticeType.error),
      );
      return;
    }

    if (!mounted) return;
    setState(() {
      _pickedImage = file;
      _pickedBytes = bytes;
    });
  }

  void _removePickedImage() {
    setState(() {
      _pickedImage = null;
      _pickedBytes = null;
    });
  }

  // ── Guardar cambios ──────────────────────────────────────────────
  Future<void> _submit() async {
    setState(() => _errorMessage = null);
    if (!_formKey.currentState!.validate()) return;

    final sessionProvider = context.read<SessionProvider>();
    final session = sessionProvider.session;
    if (session == null) {
      setState(() =>
          _errorMessage = 'Sesión no encontrada. Inicia sesión de nuevo.');
      return;
    }

    String? imageBase64;
    if (_pickedImage != null) {
      try {
        final bytes = _pickedBytes ?? await _pickedImage!.readAsBytes();
        imageBase64 = base64Encode(bytes);
      } catch (_) {
        setState(() =>
            _errorMessage = 'No se pudo procesar la imagen seleccionada.');
        return;
      }
    }

    setState(() => _loading = true);

    final result = await UserService().updateUserInfo(
      userId: session.userId,
      firstName: _firstNameCtrl.text.trim(),
      lastName: _lastNameCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      dni: _dniCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      location: _location,
      // Compatibilidad: país en texto solo si no se eligió del catálogo.
      country: _location.isEmpty && _countryCtrl.text.trim().isNotEmpty ? _countryCtrl.text.trim() : null,
      category:
          _categoryCtrl.text.trim().isEmpty ? null : _categoryCtrl.text.trim(),
      image: imageBase64,
    );

    if (!mounted) return;
    setState(() => _loading = false);

    if (result['success'] == true) {
      // Actualizamos la sesión localmente para reflejar los cambios sin
      // necesidad de volver a hacer login.
      final data = result['data'];
      String? newImage = _currentImage;
      if (data is Map<String, dynamic>) {
        final apiImage = data['image'];
        if (apiImage is String && apiImage.isNotEmpty) {
          newImage = apiImage;
        } else if (imageBase64 != null) {
          newImage = imageBase64; // fallback al base64 que enviamos
        }
      } else if (imageBase64 != null) {
        newImage = imageBase64;
      }

      await sessionProvider.patchSession(
        firstName: _firstNameCtrl.text.trim(),
        lastName: _lastNameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        dni: _dniCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
        location: _location.isEmpty ? null : _location,
        category: _categoryCtrl.text.trim().isEmpty
            ? null
            : _categoryCtrl.text.trim(),
        image: newImage,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar('Perfil actualizado correctamente', type: NoticeType.success),
      );
      Navigator.of(context).pop(true);
    } else {
      setState(() => _errorMessage =
          result['message'] as String? ?? 'No se pudo actualizar el perfil.');
    }
  }

  // ── UI helpers ───────────────────────────────────────────────────
  InputDecoration _decoration({
    required String hint,
    required IconData prefixIcon,
  }) {
    return InputDecoration(
      prefixIcon: Icon(prefixIcon, color: AppColors.neutral5, size: 20),
      hintText: hint,
      hintStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 14),
      filled: true,
      fillColor: AppColors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.inputBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.inputBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.error, width: 1.5),
      ),
    );
  }

  Widget _label(String text, {bool required = true}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text.rich(
        TextSpan(children: [
          TextSpan(
            text: text,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          if (required)
            const TextSpan(
              text: ' *',
              style: TextStyle(
                color: AppColors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
        ]),
      ),
    );
  }

  Widget _errorBanner(String message) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.errorBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.error.withAlpha((0.35 * 255).round()),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline_rounded,
              color: AppColors.error, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.error,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Avatar con cámara ────────────────────────────────────────────
  Widget _buildAvatar(UserSession? session) {
    ImageProvider? bgImage;
    if (_pickedBytes != null) {
      bgImage = MemoryImage(_pickedBytes!);
    } else if (_currentImage != null && _currentImage!.isNotEmpty) {
      bgImage = _imageProviderFromString(_currentImage!);
    }

    final initials = session != null ? _initials(session) : '?';

    return Center(
      child: SizedBox(
        width: 124,
        height: 124,
        child: Stack(
          children: [
            // Avatar
            Container(
              width: 124,
              height: 124,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.secondary,
                border: Border.all(color: AppColors.white.withValues(alpha: 0.9), width: 3),
                boxShadow: [
                  BoxShadow(
                    color: const Color.fromRGBO(0, 0, 0, 0.08),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
                image: bgImage != null
                    ? DecorationImage(image: bgImage, fit: BoxFit.cover, onError: (_, __) {})
                    : null,
              ),
              alignment: Alignment.center,
              child: bgImage == null
                  ? Text(
                      initials,
                      style: const TextStyle(
                        color: AppColors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 38,
                      ),
                    )
                  : null,
            ),
            // Botón quitar imagen pendiente (solo si se ha seleccionado una)
            if (_pickedImage != null)
              Positioned(
                top: 0,
                right: 0,
                child: GestureDetector(
                  onTap: _removePickedImage,
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: AppColors.error,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.white, width: 2),
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AppColors.white,
                    ),
                  ),
                ),
              ),
            // Botón cámara
            Positioned(
              bottom: 0,
              right: 0,
              child: Material(
                color: AppColors.primary,
                shape: const CircleBorder(
                  side: BorderSide(color: AppColors.white, width: 3),
                ),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _onPickImage,
                  child: const SizedBox(
                    width: 38,
                    height: 38,
                    child: Icon(
                      Icons.photo_camera_rounded,
                      size: 20,
                      color: AppColors.white,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// URL, base64 o data URL (ver [AppImages]).
  static ImageProvider? _imageProviderFromString(String value) => AppImages.provider(value);

  static String _initials(UserSession s) {
    final parts = s.fullName.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return parts.first
        .substring(0, parts.first.length.clamp(0, 2))
        .toUpperCase();
  }

  /// Tarjeta de sección del formulario.
  Widget _section({required String title, required IconData icon, required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.neutral8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(9)),
              child: Icon(icon, size: 17, color: AppColors.primary),
            ),
            const SizedBox(width: 10),
            Text(title,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
          ]),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _header(UserSession? session) {
    final name = '${_firstNameCtrl.text} ${_lastNameCtrl.text}'.trim();
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.headerGradientTop, AppColors.headerGradientBottom],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.headerGradientTop.withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildAvatar(session),
          const SizedBox(height: 12),
          Text(
            name.isEmpty ? 'Tu perfil' : name,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.white, fontSize: 19, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _loading ? null : _onPickImage,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.white,
              backgroundColor: AppColors.white.withValues(alpha: 0.14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            icon: const Icon(Icons.image_outlined, size: 18),
            label: Text(_pickedImage == null ? 'Cambiar foto de perfil' : 'Elegir otra imagen'),
          ),
          if (_pickedImage != null) ...[
            const SizedBox(height: 6),
            const Text('La nueva foto se guarda al tocar "Guardar cambios".',
                style: TextStyle(color: AppColors.accent1, fontSize: 12)),
          ],
        ],
      ),
    );
  }

  Widget _saveBar() {
    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.of(context).padding.bottom),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        boxShadow: [BoxShadow(color: Color.fromRGBO(0, 0, 0, 0.08), blurRadius: 10, offset: Offset(0, -2))],
      ),
      child: ResponsiveUtils.constrainedContainer(
        maxWidth: AppContentWidth.medium,
        child: Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 48,
                child: OutlinedButton(
                  onPressed: _loading ? null : () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary30, width: 1.2),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  child: const Text('Cancelar'),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 48,
                child: FilledButton.icon(
                  onPressed: _loading ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.actionPrimaryDefault,
                    disabledBackgroundColor: AppColors.actionPrimaryDisabled,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  icon: _loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.white),
                        )
                      : const Icon(Icons.check_rounded, size: 20),
                  label: Text(_loading ? 'Guardando...' : 'Guardar cambios'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionProvider>().session;
    final isAthlete = session?.isAthlete ?? false;

    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: true,
        title: const Text(
          'Editar perfil',
          style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 18),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.neutral3, size: 18),
          onPressed: _loading ? null : () => Navigator.of(context).pop(),
        ),
      ),
      body: Column(
        children: [
          if (_loading) const LinearProgressIndicator(minHeight: 2, color: AppColors.primary),
          Expanded(
            child: SafeArea(
              top: false,
              bottom: false,
              child: ResponsiveUtils.constrainedContainer(
                maxWidth: AppContentWidth.medium,
                child: LayoutBuilder(builder: (context, c) {
                  // Tablet y computador: foto a la izquierda y formulario a la derecha,
                  // con los campos cortos de a dos por fila.
                  final wide = c.maxWidth >= 860;
                  Widget pair(List<Widget> a, List<Widget> b) => wide
                      ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: a)),
                          const SizedBox(width: 16),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: b)),
                        ])
                      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...a, const SizedBox(height: 16), ...b]);
                  final sections = <Widget>[
                        // ── Datos personales ──
                        _section(
                          title: 'Datos personales',
                          icon: Icons.person_outline_rounded,
                          children: [
                            pair([
                            _label('Nombre'),
                            TextFormField(
                              controller: _firstNameCtrl,
                              textInputAction: TextInputAction.next,
                              textCapitalization: TextCapitalization.words,
                              onChanged: (_) => setState(() {}),
                              decoration: _decoration(hint: 'Tu nombre', prefixIcon: Icons.person_outline_rounded),
                              validator: (v) => v == null || v.trim().isEmpty ? 'Introduce tu nombre' : null,
                            ),
                            ], [
                            _label('Apellidos'),
                            TextFormField(
                              controller: _lastNameCtrl,
                              textInputAction: TextInputAction.next,
                              textCapitalization: TextCapitalization.words,
                              onChanged: (_) => setState(() {}),
                              decoration: _decoration(hint: 'Tus apellidos', prefixIcon: Icons.badge_outlined),
                              validator: (v) => v == null || v.trim().isEmpty ? 'Introduce tus apellidos' : null,
                            ),
                            ]),
                            const SizedBox(height: 16),
                            _label('Documento (DNI)'),
                            TextFormField(
                              controller: _dniCtrl,
                              textInputAction: TextInputAction.next,
                              keyboardType: TextInputType.text,
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9\-]')),
                                LengthLimitingTextInputFormatter(20),
                              ],
                              decoration:
                                  _decoration(hint: 'Número de documento', prefixIcon: Icons.credit_card_outlined),
                              validator: (v) => v == null || v.trim().isEmpty ? 'Introduce tu documento' : null,
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // ── Contacto y ubicación ──
                        _section(
                          title: 'Contacto y ubicación',
                          icon: Icons.contact_mail_outlined,
                          children: [
                            _label('Correo electrónico'),
                            TextFormField(
                              controller: _emailCtrl,
                              textInputAction: TextInputAction.next,
                              keyboardType: TextInputType.emailAddress,
                              decoration:
                                  _decoration(hint: 'nombre@correo.com', prefixIcon: Icons.mail_outline_rounded),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) return 'Introduce tu correo';
                                final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim());
                                return ok ? null : 'Correo no válido';
                              },
                            ),
                            const SizedBox(height: 16),
                            _label('Ubicación', required: false),
                            // País (ISO 3166-1) → departamento (ISO 3166-2) → municipio (DIVIPOLA).
                            LocationPicker(
                              initial: _location.isEmpty && _countryCtrl.text.trim().isNotEmpty
                                  ? GeoLocation(countryName: _countryCtrl.text.trim())
                                  : _location,
                              rowBreakpoint: 560,
                              decoration: (label, icon, {hint}) =>
                                  _decoration(hint: hint ?? label, prefixIcon: icon).copyWith(labelText: label),
                              onChanged: (v) => setState(() => _location = v),
                            ),
                            if (_location.isEmpty && _countryCtrl.text.trim().isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  'Tenías "${_countryCtrl.text.trim()}". Elige el país de la lista para completarlo.',
                                  style: const TextStyle(fontSize: 12, color: AppColors.neutral4),
                                ),
                              ),
                            const SizedBox(height: 16),
                            _label('Dirección', required: false),
                            TextFormField(
                              controller: _addressCtrl,
                              textInputAction: isAthlete ? TextInputAction.next : TextInputAction.done,
                              textCapitalization: TextCapitalization.sentences,
                              decoration:
                                  _decoration(hint: 'Calle, número y barrio', prefixIcon: Icons.location_on_outlined),
                            ),
                          ],
                        ),

                        // ── Perfil deportivo (deportista) ──
                        if (isAthlete) ...[
                          const SizedBox(height: 16),
                          _section(
                            title: 'Perfil deportivo',
                            icon: Icons.emoji_events_outlined,
                            children: [
                              _label('Categoría', required: false),
                              TextFormField(
                                controller: _categoryCtrl,
                                textInputAction: TextInputAction.done,
                                textCapitalization: TextCapitalization.characters,
                                decoration: _decoration(
                                  hint: 'Ej. BC1, BC2, BC3, BC4',
                                  prefixIcon: Icons.sports_kabaddi_outlined,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Tu entrenador usa la categoría para organizar evaluaciones y estadísticas.',
                                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ],

                        if (_errorMessage != null) ...[
                          const SizedBox(height: 16),
                          _errorBanner(_errorMessage!),
                        ],
                        const SizedBox(height: 16),
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.shield_outlined, size: 14, color: AppColors.neutral5),
                            SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Tu información viaja cifrada de forma segura.',
                                style: TextStyle(fontSize: 11.5, color: AppColors.neutral5),
                              ),
                            ),
                          ],
                        ),
                  ];
                  final pad = wide ? 24.0 : 16.0;
                  return SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(pad, pad, pad, 24),
                    child: Form(
                      key: _formKey,
                      child: wide
                          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              SizedBox(width: 300, child: _header(session)),
                              const SizedBox(width: 24),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: sections),
                              ),
                            ])
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [_header(session), const SizedBox(height: 20), ...sections],
                            ),
                    ),
                  );
                }),
              ),
            ),
          ),
          _saveBar(),
        ],
      ),
    );
  }
}
