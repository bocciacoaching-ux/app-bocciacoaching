import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/services/feed_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/feed.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../widgets/feed_rich_text.dart';
import '../widgets/feed_widgets.dart';
import '../widgets/youtube_embed.dart';
import '../../../core/theme/app_dimens.dart';

class _Picked {
  final Uint8List bytes;
  final String mime;
  const _Picked(this.bytes, this.mime);
  String get dataUrl => 'data:$mime;base64,${base64Encode(bytes)}';
}

/// Crear o editar una publicación: texto, hasta 4 imágenes y quién puede verla.
class PostComposeScreen extends StatefulWidget {
  final FeedComposeOptions? options;

  /// Publicación a editar (texto y alcance; las imágenes no cambian).
  final FeedPost? editing;

  /// Texto con el que empieza una publicación nueva (por ejemplo "#BC3 ").
  final String? initialText;
  const PostComposeScreen({super.key, this.options, this.editing, this.initialText});

  @override
  State<PostComposeScreen> createState() => _PostComposeScreenState();
}

class _PostComposeScreenState extends State<PostComposeScreen> {
  static const _maxImages = 4;
  static const _maxBytes = 3 * 1024 * 1024;

  final _svc = FeedService.instance;
  final _picker = ImagePicker();
  late final FeedTextController _text =
      FeedTextController(text: widget.editing?.text ?? widget.initialText ?? '');
  final _textFocus = FocusNode();
  late final MentionAutocomplete _mentions = MentionAutocomplete(_text, focusNode: _textFocus);
  final List<_Picked> _images = [];
  FeedComposeOptions? _options;
  FeedAudience? _audience;
  String? _teamId;
  bool _sending = false;

  bool get _editing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    _options = widget.options;
    _audience = widget.editing?.audience;
    _teamId = widget.editing?.teamId;
    // Al editar, las menciones que ya tenía siguen enlazadas.
    for (final m in widget.editing?.mentions ?? const <FeedMention>[]) {
      if (m.name.isNotEmpty) _text.mentions[m.name] = m.userId;
    }
    if (widget.editing == null && (widget.initialText ?? '').isNotEmpty) {
      _text.selection = TextSelection.collapsed(offset: _text.text.length);
    }
    _text.addListener(() => setState(() {}));
    if (_options == null) {
      _svc.composeOptions().then((r) {
        if (!mounted || !r.ok) return;
        setState(() {
          _options = r.data;
          _pickDefault();
        });
      });
    } else {
      _pickDefault();
    }
  }

  void _pickDefault() {
    if (_audience != null) return;
    final o = _options;
    _audience = o?.subdivisionCode != null
        ? FeedAudience.regional
        : o?.countryCode != null
            ? FeedAudience.national
            : FeedAudience.global;
  }

  @override
  void dispose() {
    _mentions.dispose();
    _text.dispose();
    _textFocus.dispose();
    super.dispose();
  }

  bool _available(FeedAudience a) => switch (a) {
        FeedAudience.national => _options?.countryCode != null,
        FeedAudience.regional => _options?.subdivisionCode != null,
        FeedAudience.team => (_options?.teams.isNotEmpty ?? false),
        _ => true,
      };

  String _title(FeedAudience a) => switch (a) {
        FeedAudience.national => 'Nacional${_options?.countryName != null ? ' · ${_options!.countryName}' : ''}',
        FeedAudience.regional => 'Regional${_options?.subdivisionName != null ? ' · ${_options!.subdivisionName}' : ''}',
        _ => a.label,
      };

  String _hint(FeedAudience a) {
    final o = _options;
    return switch (a) {
      FeedAudience.national => o?.countryCode == null ? 'Agrega tu país en tu perfil' : 'Usuarios de tu país',
      FeedAudience.regional => o?.subdivisionCode == null ? 'Agrega tu departamento o estado en tu perfil' : 'Usuarios de tu departamento o estado',
      FeedAudience.team => (o?.teams.isEmpty ?? true) ? 'No perteneces a ningún equipo' : 'Solo los miembros del equipo que elijas',
      FeedAudience.followers => '${o?.followers ?? 0} ${(o?.followers ?? 0) == 1 ? 'persona te sigue' : 'personas te siguen'}',
      FeedAudience.global => 'Toda la comunidad de Boccia Coaching',
    };
  }

  Future<void> _add(ImageSource source) async {
    final room = _maxImages - _images.length;
    if (room <= 0) return;
    try {
      final files = source == ImageSource.camera
          ? [await _picker.pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 80)].whereType<XFile>().toList()
          : await _picker.pickMultiImage(maxWidth: 1600, maxHeight: 1600, imageQuality: 80, limit: room > 1 ? room : null);
      var skipped = 0;
      for (final x in files.take(room)) {
        final bytes = await x.readAsBytes();
        if (bytes.length > _maxBytes) {
          skipped++;
          continue;
        }
        final name = x.name.toLowerCase();
        final mime = x.mimeType ??
            (name.endsWith('.png')
                ? 'image/png'
                : name.endsWith('.webp')
                    ? 'image/webp'
                    : 'image/jpeg');
        _images.add(_Picked(bytes, mime));
      }
      if (!mounted) return;
      setState(() {});
      if (files.length > room) feedSnack(context, 'Puedes subir máximo $_maxImages imágenes.');
      if (skipped > 0) feedSnack(context, 'Algunas imágenes pesan más de 3 MB y no se agregaron.', error: true);
    } catch (_) {
      if (mounted) feedSnack(context, 'No se pudo abrir la cámara o la galería.', error: true);
    }
  }

  Future<void> _submit() async {
    final text = _text.text.trim();
    if (text.isEmpty && _images.isEmpty && !_editing) return feedSnack(context, 'Escribe algo o agrega una imagen.');
    final audience = _audience ?? FeedAudience.global;
    if (audience == FeedAudience.team && _teamId == null) {
      if (_options?.teams.length == 1) {
        _teamId = _options!.teams.first.id;
      } else {
        return feedSnack(context, 'Elige el equipo.');
      }
    }
    setState(() => _sending = true);
    final mentioned = _text.mentionIds();
    final r = _editing
        ? await _svc.update(widget.editing!.id, text: text, audience: audience, teamId: _teamId, mentions: mentioned)
        : await _svc.create(
            text: text,
            audience: audience,
            teamId: _teamId,
            images: _images.map((i) => i.dataUrl).toList(),
            mentions: mentioned,
          );
    if (!mounted) return;
    setState(() => _sending = false);
    if (!r.ok) return feedSnack(context, r.error!, error: true);
    Navigator.of(context).pop(r.data);
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionProvider>().session;
    final name = session == null ? 'Yo' : '${session.firstName} ${session.lastName}'.trim();
    final canSend = !_sending && (_text.text.trim().isNotEmpty || _images.isNotEmpty || _editing);
    return AppScaffold(
      maxContentWidth: AppContentWidth.compact,
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        leadingWidth: 96,
        leading: TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        title: Text(_editing ? 'Editar publicación' : 'Nueva publicación',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodyLg)),
        centerTitle: true,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpace.s12),
            child: FilledButton(
              onPressed: canSend ? _submit : null,
              style: FilledButton.styleFrom(backgroundColor: AppColors.primaryFill),
              child: _sending
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(_editing ? 'Guardar' : 'Publicar'),
            ),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s32), children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          UserAvatar(image: session?.image, name: name, radius: 20),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: TextField(
              controller: _text,
              focusNode: _textFocus,
              autofocus: !_editing,
              minLines: 4,
              maxLines: 14,
              maxLength: 4000,
              textCapitalization: TextCapitalization.sentences,
              style: const TextStyle(fontSize: AppType.body, height: 1.45),
              decoration: const InputDecoration(
                hintText: '¿Qué quieres compartir? Un logro, un ejercicio, una convocatoria o un enlace de YouTube…',
                border: InputBorder.none,
                counterText: '',
              ),
            ),
          ),
        ]),
        // Personas para mencionar mientras se escribe "@".
        MentionSuggestions(_mentions, margin: const EdgeInsets.only(left: AppSpace.s48, bottom: AppSpace.s8)),
        TextFieldTapRegion(
          child: Wrap(spacing: AppSpace.s4, children: [
            TextButton.icon(
              onPressed: () => _mentions.insertSymbol('@'),
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              icon: const Icon(Icons.alternate_email_rounded, size: 17),
              label: const Text('Mencionar'),
            ),
            TextButton.icon(
              onPressed: () => _mentions.insertSymbol('#'),
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              icon: const Icon(Icons.tag_rounded, size: 17),
              label: const Text('Etiqueta'),
            ),
          ]),
        ),
        Padding(
          padding: EdgeInsets.only(bottom: AppSpace.s8),
          child: Text(
            'Escribe @ para mencionar a alguien (recibe una notificación) y # para añadir una etiqueta.',
            style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary, height: 1.4),
          ),
        ),
        if (youTubeIdsIn(_text.text) case final videos when videos.isNotEmpty) ...[
          YouTubeComposePreview(videos.first, extra: videos.length > 3 ? 2 : videos.length - 1),
          const SizedBox(height: AppSpace.s8),
        ],
        if (_editing && widget.editing!.images.isNotEmpty) ...[
          FeedGallery(widget.editing!.images, maxHeight: 260),
          Padding(
            padding: EdgeInsets.only(top: AppSpace.s6),
            child: Text('Las imágenes no se pueden cambiar al editar.',
                style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
          ),
        ],
        if (!_editing) ...[
          if (_images.isNotEmpty)
            GridView.count(
              crossAxisCount: _images.length == 1 ? 1 : 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: AppSpace.s6,
              crossAxisSpacing: AppSpace.s6,
              childAspectRatio: _images.length == 1 ? 16 / 10 : 1.25,
              children: [
                for (var i = 0; i < _images.length; i++)
                  Stack(fit: StackFit.expand, children: [
                    ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(_images[i].bytes, fit: BoxFit.cover, semanticLabel: 'Imagen ${i + 1} adjunta')),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Material(
                        color: Colors.black54,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => setState(() => _images.removeAt(i)),
                          child: const Padding(
                            padding: EdgeInsets.all(AppSpace.s4),
                            child: Icon(Icons.close_rounded, size: 18, color: Colors.white, semanticLabel: 'Quitar imagen'),
                          ),
                        ),
                      ),
                    ),
                  ]),
              ],
            ),
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s6),
            child: Text(
              '${_images.length} de $_maxImages imágenes · sin videos por ahora',
              style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(height: AppSpace.s4),
          Row(children: [
            TextButton.icon(
              onPressed: _images.length >= _maxImages ? null : () => _add(ImageSource.gallery),
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Galería'),
            ),
            if (!kIsWeb)
              TextButton.icon(
                onPressed: _images.length >= _maxImages ? null : () => _add(ImageSource.camera),
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Cámara'),
              ),
          ]),
        ],
        const Divider(height: 24),
        const Text('¿Quién puede verla?', style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w800)),
        const SizedBox(height: AppSpace.s4),
        for (final a in FeedAudience.values) _audienceTile(a),
        if (_audience == FeedAudience.team && (_options?.teams.length ?? 0) > 1)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s8),
            child: DropdownButtonFormField<String>(
              initialValue: _teamId,
              decoration: InputDecoration(
                labelText: 'Equipo',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              items: [
                for (final t in _options!.teams)
                  DropdownMenuItem(value: t.id, child: Text('${t.name} (${t.members} personas)')),
              ],
              onChanged: (v) => setState(() => _teamId = v),
            ),
          ),
        const SizedBox(height: AppSpace.s8),
        Text(
          'Tus seguidores ven lo que publicas en Regional, Nacional y Global aunque vivan en otro lugar. '
          'Lo de "Mi equipo" solo lo ve el equipo.',
          style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary, height: 1.4),
        ),
      ]),
    );
  }

  Widget _audienceTile(FeedAudience a) {
    final enabled = _available(a);
    final selected = _audience == a;
    final (icon, _, fg) = AudienceChip.style(a);
    final team = a == FeedAudience.team && (_options?.teams.length ?? 0) == 1 ? _options!.teams.first : null;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.s8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: enabled
            ? () => setState(() {
                  _audience = a;
                  if (team != null) _teamId = team.id;
                })
            : null,
        child: Opacity(
          opacity: enabled ? 1 : 0.5,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
            decoration: BoxDecoration(
              color: selected ? AppColors.primaryContainer : AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: selected ? AppColors.primary : AppColors.border, width: selected ? 2 : 1.5),
            ),
            child: Row(children: [
              Icon(icon, color: fg, size: 22),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(team != null ? 'Mi equipo · ${team.name}' : _title(a),
                      style: const TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w800)),
                  Text(team != null ? '${team.members} personas' : _hint(a),
                      style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                ]),
              ),
              Icon(selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                  color: selected ? AppColors.primary : AppColors.iconMuted),
            ]),
          ),
        ),
      ),
    );
  }
}
