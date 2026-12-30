// The play diary's records, in the same shape as the web app (index.html) and the `plays` table, so both apps
// read and write the same rows.

/// One game of a session: won, lost or drawn, with an optional score.
class Game {
  Game({required this.at, required this.res, this.me, this.opp, List<String>? good, List<String>? bad, this.note})
      : good = good ?? [],
        bad = bad ?? [];

  final String at; // ISO time the game was logged
  String res; // 'W', 'L' or (since web 0.15) 'D' for a draw
  int? me, opp; // games won by the player and the opponent; both null = no score
  // Tags and a note on a game logged before web 0.10 (now kept per session). Read and written back untouched.
  final List<String> good, bad;
  final String? note;

  bool get won => res == 'W';
  bool get drawn => res == 'D';

  /// "6-4", or '' when no score was given.
  String get scoreText => me != null && opp != null ? '$me-$opp' : '';

  factory Game.fromJson(Map<String, dynamic> j) => Game(
        at: j['at'] as String? ?? '',
        res: const {'W', 'L', 'D'}.contains(j['res']) ? j['res'] as String : 'L',
        me: (j['me'] as num?)?.toInt(),
        opp: (j['opp'] as num?)?.toInt(),
        good: _tags(j['good']),
        bad: _tags(j['bad']),
        note: j['note'] as String?,
      );

  // Same keys as the web app: empty tags and an empty note are left out.
  Map<String, dynamic> toJson() => {
        'at': at,
        'res': res,
        'me': me,
        'opp': opp,
        if (good.isNotEmpty) 'good': good,
        if (bad.isNotEmpty) 'bad': bad,
        if (note != null && note!.isNotEmpty) 'note': note,
      };
}

/// One playing session: its games, the one note for the session, and whether it still has to reach the server.
class Play {
  Play({
    required this.id,
    required this.startedAt,
    this.endedAt,
    this.place,
    this.format = 'single',
    List<Game>? games,
    List<String>? good,
    List<String>? bad,
    this.lesson,
    List<String>? racketIds,
    this.racketsKnown = true,
    this.dirty = false,
  })  : racketIds = racketIds ?? [],
        games = games ?? [],
        good = good ?? [],
        bad = bad ?? [];

  final String id;
  String startedAt;
  String? endedAt; // null while the session is open
  String? place;
  String format; // 'single' or 'double'
  List<Game> games;
  List<String> good, bad; // up to 3 each
  String? lesson; // the session's note, up to 280 characters
  // The rackets used, up to 5 (web 0.15). Older rows have only `racket_id`, read as a list of one.
  List<String> racketIds;
  // False for a copy saved by an app version from before racket_ids: it may not know the rackets picked on the
  // web, so it must not send its list (that would wipe them). True once read from the server or picked here.
  bool racketsKnown;
  bool dirty; // changed on this phone and not yet saved to the server

  bool get open => endedAt == null;

  factory Play.fromJson(Map<String, dynamic> j) => Play(
        id: j['id'] as String,
        startedAt: j['started_at'] as String,
        endedAt: j['ended_at'] as String?,
        place: j['place'] as String?,
        format: j['format'] == 'double' ? 'double' : 'single',
        games: ((j['games'] as List?) ?? []).map((g) => Game.fromJson(Map<String, dynamic>.from(g as Map))).toList(),
        good: _tags(j['good']),
        bad: _tags(j['bad']),
        lesson: j['lesson'] as String?,
        racketIds: idsOf(j['racket_ids'], j['racket_id']),
        racketsKnown: j.containsKey('racket_ids'),
        dirty: j['dirty'] == true,
      );

  /// The row sent to the `plays` table (same as `row()` in the web app's syncPlays).
  Map<String, dynamic> toRow() => {
        'id': id,
        'started_at': startedAt,
        'ended_at': endedAt,
        'place': (place == null || place!.isEmpty) ? null : place,
        'games': games.map((g) => g.toJson()).toList(),
        'lesson': (lesson == null || lesson!.isEmpty) ? null : lesson,
        'format': format == 'double' ? 'double' : 'single',
        'good': good.isEmpty ? null : good,
        'bad': bad.isEmpty ? null : bad,
        // Both, like the web: racket_id stays the first one for older app versions. Not known: leave them alone.
        'racket_id': racketIds.firstOrNull,
        if (racketsKnown) 'racket_ids': racketIds.isEmpty ? null : racketIds,
      };

  /// The copy kept on the phone: the row plus the dirty flag.
  Map<String, dynamic> toLocal() => {...toRow(), if (dirty) 'dirty': true};
}

List<String> _tags(Object? v) => v is List ? v.whereType<String>().toList() : <String>[];

/// The rackets a session or a coaching note names: `racket_ids`, or else the older single `racket_id`.
List<String> idsOf(Object? ids, [Object? id]) {
  final list = ids is List ? ids.whereType<String>().toList() : <String>[];
  return list.isNotEmpty ? list : id is String ? [id] : <String>[];
}

/// Pick or unpick one racket; at most 5.
void toggleId(List<String> list, String id) {
  if (!list.remove(id) && list.length < 5) list.add(id);
}
