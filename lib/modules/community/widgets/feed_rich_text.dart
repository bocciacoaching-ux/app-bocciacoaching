import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../core/services/feed_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/feed_text.dart';
import '../../../data/models/feed.dart';
import '../views/tag_screen.dart';
import 'feed_widgets.dart';
import '../../../core/theme/app_dimens.dart';

/// Color de las menciones (@) y etiquetas (#).
const Color feedLinkColor = Color(0xFF1D6FC2);
const TextStyle _linkStyle = TextStyle(color: feedLinkColor, fontWeight: FontWeight.w700);

/// Texto de una publicación o comentario: las menciones abren el perfil y
/// las etiquetas, sus publicaciones.
class FeedRichText extends StatefulWidget {
  final String text;
  final List<FeedMention> mentions;
  final TextStyle style;

  /// Permite seleccionar y copiar (detalle de la publicación y comentarios).
  final bool selectable;

  /// Va antes del texto (por ejemplo "@Nombre " al responder).
  final InlineSpan? leading;

  const FeedRichText(
    this.text, {
    super.key,
    this.mentions = const [],
    required this.style,
    this.selectable = false,
    this.leading,
  });

  @override
  State<FeedRichText> createState() => _FeedRichTextState();
}

class _FeedRichTextState extends State<FeedRichText> {
  final List<TapGestureRecognizer> _recognizers = [];
  List<InlineSpan> _spans = const [];

  @override
  void initState() {
    super.initState();
    _rebuild();
  }

  @override
  void didUpdateWidget(covariant FeedRichText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.mentions.length != widget.mentions.length) _rebuild();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  void _clear() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  TapGestureRecognizer _tap(VoidCallback onTap) {
    final r = TapGestureRecognizer()..onTap = onTap;
    _recognizers.add(r);
    return r;
  }

  void _rebuild() {
    _clear();
    final spans = <InlineSpan>[];
    for (final s in parseFeedText(widget.text, mentions: mentionMap(widget.mentions))) {
      switch (s.kind) {
        case FeedSegmentKind.text:
          spans.add(TextSpan(text: s.text));
        case FeedSegmentKind.mention:
          final userId = s.userId!;
          spans.add(TextSpan(
            text: s.text,
            style: _linkStyle,
            recognizer: _tap(() => openFeedProfile(context, userId)),
          ));
        case FeedSegmentKind.tag:
          final tag = s.tag!;
          spans.add(TextSpan(
            text: s.text,
            style: _linkStyle,
            recognizer: _tap(() => openFeedTag(context, tag)),
          ));
      }
    }
    _spans = spans;
  }

  @override
  Widget build(BuildContext context) {
    final span = TextSpan(
      style: widget.style,
      children: [if (widget.leading != null) widget.leading!, ..._spans],
    );
    return widget.selectable ? SelectableText.rich(span) : Text.rich(span);
  }
}

/// Campo de texto que pinta de azul las etiquetas y las menciones elegidas.
class FeedTextController extends TextEditingController {
  FeedTextController({super.text});

  /// Nombre escrito → usuario, de las personas mencionadas.
  final Map<String, String> mentions = {};

  /// Usuarios cuyo "@Nombre" sigue en el texto.
  List<String> mentionIds() => {
        for (final e in mentions.entries)
          if (feedHasMention(text, e.key)) e.value,
      }.toList();

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    final segments = parseFeedText(text, mentions: mentions);
    final plain = segments.every((s) => s.kind == FeedSegmentKind.text);
    if (plain) return super.buildTextSpan(context: context, style: style, withComposing: withComposing);
    return TextSpan(style: style, children: [
      for (final s in segments) TextSpan(text: s.text, style: s.kind == FeedSegmentKind.text ? null : _linkStyle),
    ]);
  }
}

int _bound(int value, int low, int high) => value < low ? low : (value > high ? high : value);

/// Sugerencias de personas mientras se escribe "@" en un [FeedTextController].
class MentionAutocomplete extends ChangeNotifier {
  final FeedTextController controller;
  final FocusNode? focusNode;

  MentionAutocomplete(this.controller, {this.focusNode}) {
    controller.addListener(_onChanged);
  }

  List<FeedPerson> suggestions = const [];
  ({int start, String query})? _active;
  String _lastKey = '';
  Timer? _debounce;
  int _request = 0;
  bool _disposed = false;

  void _onChanged() {
    final sel = controller.selection;
    final token = sel.isValid && sel.isCollapsed ? feedMentionQueryAt(controller.text, sel.start) : null;
    final query = token?.query.trim() ?? '';
    // Ya se eligió a esa persona: no se vuelve a sugerir.
    final chosen = controller.mentions.keys.any((n) => n.toLowerCase() == query.toLowerCase());
    if (token == null || chosen) {
      _close();
      return;
    }
    _active = token;
    final key = '${token.start}:$query';
    if (key == _lastKey) return;
    _lastKey = key;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 220), () => _search(query));
  }

  void _close() {
    _active = null;
    _lastKey = '';
    _debounce?.cancel();
    _request++;
    if (suggestions.isNotEmpty) {
      suggestions = const [];
      notifyListeners();
    }
  }

  Future<void> _search(String query) async {
    final id = ++_request;
    final r = await FeedService.instance.mentionSuggestions(query);
    if (_disposed || id != _request) return;
    suggestions = r.ok ? r.data!.take(5).toList() : const [];
    notifyListeners();
  }

  /// Reemplaza lo escrito después del "@" por el nombre completo.
  void pick(FeedPerson person) {
    final token = _active;
    final name = person.person.name.trim();
    if (token == null || name.isEmpty) return;
    final text = controller.text;
    final start = _bound(token.start, 0, text.length);
    final end = _bound(controller.selection.isValid ? controller.selection.end : text.length, start, text.length);
    final insert = '@$name ';
    controller.mentions[name] = person.person.userId;
    controller.value = TextEditingValue(
      text: text.replaceRange(start, end, insert),
      selection: TextSelection.collapsed(offset: start + insert.length),
    );
    _close();
    focusNode?.requestFocus();
  }

  /// Escribe "@" o "#" donde está el cursor (botones Mencionar y Etiqueta).
  void insertSymbol(String symbol) {
    final text = controller.text;
    final sel = controller.selection;
    final start = sel.isValid ? _bound(sel.start, 0, text.length) : text.length;
    final end = sel.isValid ? _bound(sel.end, start, text.length) : text.length;
    final needsSpace = start > 0 && text[start - 1].trim().isNotEmpty;
    final insert = '${needsSpace ? ' ' : ''}$symbol';
    controller.value = TextEditingValue(
      text: text.replaceRange(start, end, insert),
      selection: TextSelection.collapsed(offset: start + insert.length),
    );
    focusNode?.requestFocus();
  }

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    controller.removeListener(_onChanged);
    super.dispose();
  }
}

/// Lista de personas sugeridas para mencionar. No ocupa espacio si no hay.
class MentionSuggestions extends StatelessWidget {
  final MentionAutocomplete autocomplete;
  final EdgeInsetsGeometry margin;
  const MentionSuggestions(this.autocomplete, {super.key, this.margin = EdgeInsets.zero});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: autocomplete,
        builder: (context, _) {
          final list = autocomplete.suggestions;
          if (list.isEmpty) return const SizedBox.shrink();
          // Tocar una sugerencia no le quita el foco al campo de texto.
          return TextFieldTapRegion(
            child: Container(
              margin: margin,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
                boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 14, offset: Offset(0, 4))],
              ),
              child: Material(
                color: Colors.transparent,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  for (var i = 0; i < list.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    InkWell(
                      onTap: () => autocomplete.pick(list[i]),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
                        child: Row(children: [
                          FeedAvatar(list[i].person, radius: 16),
                          const SizedBox(width: AppSpace.s8),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(list[i].person.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w800)),
                              Text(
                                [
                                  list[i].person.subtitle,
                                  if (list[i].isFollowing) 'Siguiendo',
                                ].join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
                              ),
                            ]),
                          ),
                        ]),
                      ),
                    ),
                  ],
                ]),
              ),
            ),
          );
        },
      );
}
