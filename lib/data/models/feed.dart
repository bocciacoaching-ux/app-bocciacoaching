/// Comunidad (`/api/v1/feed`): publicaciones, reacciones, comentarios y seguidores.
library;

import '../../core/constants/app_config.dart';

String _s(Object? v) => v?.toString() ?? '';
String? _sn(Object? v) => _s(v).trim().isEmpty ? null : _s(v).trim();
DateTime? _dt(Object? v) => _sn(v) == null ? null : DateTime.tryParse(_s(v))?.toLocal();
int _i(Object? v) => v is num ? v.toInt() : int.tryParse(_s(v)) ?? 0;
List<Map<String, dynamic>> _maps(Object? v) =>
    (v is List ? v : const []).whereType<Map<String, dynamic>>().toList();

/// Alcance de una publicación.
enum FeedAudience {
  global('global', 'Global', 'Toda la comunidad de Boccia Coaching'),
  national('national', 'Nacional', 'Usuarios de tu país'),
  regional('regional', 'Regional', 'Usuarios de tu departamento o estado'),
  team('team', 'Mi equipo', 'Solo los miembros del equipo'),
  followers('followers', 'Solo seguidores', 'Las personas que te siguen');

  final String key;
  final String label;
  final String hint;
  const FeedAudience(this.key, this.label, this.hint);

  static FeedAudience parse(String? v) =>
      FeedAudience.values.firstWhere((a) => a.key == v, orElse: () => FeedAudience.followers);
}

/// Reacciones disponibles.
enum FeedReaction {
  like('like', '❤️', 'Me gusta'),
  clap('clap', '👏', 'Aplausos'),
  strength('strength', '💪', 'Fuerza'),
  precision('precision', '🎯', 'Precisión'),
  fire('fire', '🔥', 'Fuego');

  final String key;
  final String emoji;
  final String label;
  const FeedReaction(this.key, this.emoji, this.label);

  static FeedReaction? parse(String? v) {
    for (final r in FeedReaction.values) {
      if (r.key == v) return r;
    }
    return null;
  }
}

/// Filtros del feed.
enum FeedFilter {
  all('all', 'Para ti'),
  following('following', 'Siguiendo'),
  team('team', 'Mi equipo'),
  regional('regional', 'Regional'),
  national('national', 'Nacional'),
  global('global', 'Global');

  final String key;
  final String label;
  const FeedFilter(this.key, this.label);
}

class FeedAuthor {
  final String userId;
  final String name;
  final String? image;
  final bool verified;

  /// coach | athlete | admin.
  final String role;
  final String? category;
  final String? teamName;
  final String? teamLevel;

  FeedAuthor.fromJson(Map<String, dynamic> j)
      : userId = _s(j['userId']),
        name = _sn(j['name']) ?? 'Usuario',
        image = _sn(j['image']),
        verified = j['verified'] == true,
        role = _sn(j['role']) ?? 'athlete',
        category = _sn(j['category']),
        teamName = _sn(j['teamName']),
        teamLevel = _sn(j['teamLevel']);

  String get roleLabel => switch (role) {
        'coach' => 'Entrenador',
        'admin' => 'Boccia Coaching',
        _ => 'Atleta',
      };

  /// "Atleta · BC2 · Club Paraboccia Córdoba".
  String get subtitle => [roleLabel, if (category != null) category!, if (teamName != null) teamName!].join(' · ');
}

class FeedImage {
  final String id;
  final String url;

  FeedImage.fromJson(Map<String, dynamic> j)
      : id = _s(j['imageId']),
        url = _s(j['url']);

  /// URL completa (la API devuelve /api/v1/feed/images/{id}).
  String get fullUrl {
    if (url.startsWith('http')) return url;
    final base = AppConfig.baseUrl.replaceFirst(RegExp(r'/api/?$'), '');
    return '$base$url';
  }
}

class FeedPost {
  final String id;
  final FeedAuthor author;
  final String text;
  final FeedAudience audience;
  final String audienceLabel;
  final String? teamId;
  final List<FeedImage> images;
  final Map<String, int> reactions;
  final int reactionCount;
  final FeedReaction? myReaction;
  final int commentCount;
  final bool mine;
  final bool hidden;
  final String? hiddenReason;
  final bool followingAuthor;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const FeedPost._({
    required this.id,
    required this.author,
    required this.text,
    required this.audience,
    required this.audienceLabel,
    required this.teamId,
    required this.images,
    required this.reactions,
    required this.reactionCount,
    required this.myReaction,
    required this.commentCount,
    required this.mine,
    required this.hidden,
    required this.hiddenReason,
    required this.followingAuthor,
    required this.createdAt,
    required this.updatedAt,
  });

  factory FeedPost.fromJson(Map<String, dynamic> j) {
    final r = j['reactions'];
    return FeedPost._(
      id: _s(j['postId']),
      author: FeedAuthor.fromJson((j['author'] as Map?)?.cast<String, dynamic>() ?? const {}),
      text: _s(j['text']),
      audience: FeedAudience.parse(_sn(j['audience'])),
      audienceLabel: _sn(j['audienceLabel']) ?? '',
      teamId: _sn(j['teamId']),
      images: _maps(j['images']).map(FeedImage.fromJson).toList(),
      reactions: r is Map ? r.map((k, v) => MapEntry(k.toString(), _i(v))) : const {},
      reactionCount: _i(j['reactionCount']),
      myReaction: FeedReaction.parse(_sn(j['myReaction'])),
      commentCount: _i(j['commentCount']),
      mine: j['mine'] == true,
      hidden: j['hidden'] == true,
      hiddenReason: _sn(j['hiddenReason']),
      followingAuthor: j['followingAuthor'] == true,
      createdAt: _dt(j['createdAt']) ?? DateTime.now(),
      updatedAt: _dt(j['updatedAt']),
    );
  }

  FeedPost copyWith({
    Map<String, int>? reactions,
    int? reactionCount,
    FeedReaction? myReaction,
    bool clearMyReaction = false,
    int? commentCount,
    bool? followingAuthor,
    String? text,
    FeedAudience? audience,
    String? audienceLabel,
  }) =>
      FeedPost._(
        id: id,
        author: author,
        text: text ?? this.text,
        audience: audience ?? this.audience,
        audienceLabel: audienceLabel ?? this.audienceLabel,
        teamId: teamId,
        images: images,
        reactions: reactions ?? this.reactions,
        reactionCount: reactionCount ?? this.reactionCount,
        myReaction: clearMyReaction ? null : (myReaction ?? this.myReaction),
        commentCount: commentCount ?? this.commentCount,
        mine: mine,
        hidden: hidden,
        hiddenReason: hiddenReason,
        followingAuthor: followingAuthor ?? this.followingAuthor,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

  /// Las 3 reacciones más usadas (para los íconos del contador).
  List<FeedReaction> get topReactions {
    final entries = reactions.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value));
    return entries.map((e) => FeedReaction.parse(e.key)).whereType<FeedReaction>().take(3).toList();
  }
}

class FeedPage {
  final List<FeedPost> items;
  final DateTime? nextBefore;

  FeedPage.fromJson(Map<String, dynamic> j)
      : items = _maps(j['items']).map(FeedPost.fromJson).toList(),
        nextBefore = DateTime.tryParse(_s(j['nextBefore']));
}

class FeedComment {
  final String id;
  final FeedAuthor author;
  final String text;
  final DateTime createdAt;
  final bool mine;
  final bool canDelete;
  final Map<String, int> reactions;
  final int reactionCount;
  final FeedReaction? myReaction;

  /// Comentario principal del hilo (null si este es un comentario principal).
  final String? parentId;
  final String? replyToUserId;
  final String? replyToName;

  bool get isReply => parentId != null;

  const FeedComment._({
    required this.id,
    required this.author,
    required this.text,
    required this.createdAt,
    required this.mine,
    required this.canDelete,
    required this.reactions,
    required this.reactionCount,
    required this.myReaction,
    this.parentId,
    this.replyToUserId,
    this.replyToName,
  });

  factory FeedComment.fromJson(Map<String, dynamic> j) {
    final r = j['reactions'];
    return FeedComment._(
      id: _s(j['commentId']),
      author: FeedAuthor.fromJson((j['author'] as Map?)?.cast<String, dynamic>() ?? const {}),
      text: _s(j['text']),
      createdAt: _dt(j['createdAt']) ?? DateTime.now(),
      mine: j['mine'] == true,
      canDelete: j['canDelete'] == true,
      reactions: r is Map ? r.map((k, v) => MapEntry(k.toString(), _i(v))) : const {},
      reactionCount: _i(j['reactionCount']),
      myReaction: FeedReaction.parse(_sn(j['myReaction'])),
      parentId: _sn(j['parentCommentId']),
      replyToUserId: _sn(j['replyToUserId']),
      replyToName: _sn(j['replyToName']),
    );
  }

  FeedComment withReactions(Map<String, int> reactions, int count, FeedReaction? mine) => FeedComment._(
        id: id,
        author: author,
        text: text,
        createdAt: createdAt,
        mine: this.mine,
        canDelete: canDelete,
        reactions: reactions,
        reactionCount: count,
        myReaction: mine,
        parentId: parentId,
        replyToUserId: replyToUserId,
        replyToName: replyToName,
      );

  /// Las 3 reacciones más usadas.
  List<FeedReaction> get topReactions => topReactionsOf(reactions);
}

/// Las 3 reacciones más usadas de un conteo.
List<FeedReaction> topReactionsOf(Map<String, int> reactions) {
  final entries = reactions.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value));
  return entries.map((e) => FeedReaction.parse(e.key)).whereType<FeedReaction>().take(3).toList();
}

/// Conteo optimista al cambiar la reacción propia de [from] a [to].
(Map<String, int>, int) applyReaction(Map<String, int> counts, int total, FeedReaction? from, FeedReaction? to) {
  final next = Map<String, int>.from(counts);
  if (from != null) next[from.key] = (next[from.key] ?? 1) - 1;
  if (to != null) next[to.key] = (next[to.key] ?? 0) + 1;
  next.removeWhere((_, v) => v <= 0);
  return (next, total + (to != null ? 1 : 0) - (from != null ? 1 : 0));
}

class FeedReactResult {
  final FeedReaction? myReaction;
  final int reactionCount;
  final Map<String, int> reactions;

  FeedReactResult.fromJson(Map<String, dynamic> j)
      : myReaction = FeedReaction.parse(_sn(j['myReaction'])),
        reactionCount = _i(j['reactionCount']),
        reactions = (j['reactions'] is Map)
            ? (j['reactions'] as Map).map((k, v) => MapEntry(k.toString(), _i(v)))
            : const {};
}

class FeedProfile {
  final FeedAuthor author;
  final String? location;
  final int followers;
  final int following;
  final int posts;
  final bool isFollowing;
  final bool isMe;

  FeedProfile.fromJson(Map<String, dynamic> j)
      : author = FeedAuthor.fromJson((j['author'] as Map?)?.cast<String, dynamic>() ?? const {}),
        location = _sn(j['location']),
        followers = _i(j['followers']),
        following = _i(j['following']),
        posts = _i(j['posts']),
        isFollowing = j['isFollowing'] == true,
        isMe = j['isMe'] == true;
}

class FeedPerson {
  final FeedAuthor person;
  final int followers;
  final bool isFollowing;
  final bool followsMe;

  const FeedPerson._(this.person, this.followers, this.isFollowing, this.followsMe);

  FeedPerson.fromJson(Map<String, dynamic> j)
      : person = FeedAuthor.fromJson((j['person'] as Map?)?.cast<String, dynamic>() ?? const {}),
        followers = _i(j['followers']),
        isFollowing = j['isFollowing'] == true,
        followsMe = j['followsMe'] == true;

  FeedPerson withFollowing(bool value) =>
      FeedPerson._(person, followers + (value == isFollowing ? 0 : (value ? 1 : -1)), value, followsMe);
}

class FeedTeamOption {
  final String id;
  final String name;
  final String level;
  final int members;

  FeedTeamOption.fromJson(Map<String, dynamic> j)
      : id = _s(j['teamId']),
        name = _sn(j['name']) ?? 'Equipo',
        level = _sn(j['level']) ?? 'club',
        members = _i(j['members']);
}

class FeedComposeOptions {
  final String? countryCode;
  final String? countryName;
  final String? subdivisionCode;
  final String? subdivisionName;
  final int followers;
  final List<FeedTeamOption> teams;

  FeedComposeOptions.fromJson(Map<String, dynamic> j)
      : countryCode = _sn(j['countryCode']),
        countryName = _sn(j['countryName']),
        subdivisionCode = _sn(j['subdivisionCode']),
        subdivisionName = _sn(j['subdivisionName']),
        followers = _i(j['followers']),
        teams = _maps(j['teams']).map(FeedTeamOption.fromJson).toList();
}

/// "hace 5 min", "hace 2 h", "ayer", "3 dic".
String feedTimeAgo(DateTime d) {
  const months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'ahora';
  if (diff.inMinutes < 60) return 'hace ${diff.inMinutes} min';
  if (diff.inHours < 24) return 'hace ${diff.inHours} h';
  if (diff.inDays == 1) return 'ayer';
  if (diff.inDays < 7) return 'hace ${diff.inDays} días';
  final year = d.year == DateTime.now().year ? '' : ' ${d.year}';
  return '${d.day} ${months[d.month - 1]}$year';
}
