// The mixer's records, in the same JSON shape as the web app's `S` (index.html) and the `sessions` table, so a
// session hosted here reads the same on the web and for players following by PIN.

/// Someone on the roster. `pid` is their id in the shared player directory, `linked` means they have a 10nis
/// account, `aka` are names the organizer used for them before, `ext` is their id on Kuyy/Reclub.
class MPlayer {
  MPlayer({required this.id, required this.name, this.active = true, this.photo, this.pid, this.linked = false, List<String>? aka, this.ext})
      : aka = aka ?? [];
  String id, name;
  bool active, linked;
  String? photo, pid;
  List<String> aka;
  Object? ext;

  factory MPlayer.fromJson(Map<String, dynamic> j) => MPlayer(
        id: '${j['id'] ?? ''}',
        name: '${j['name'] ?? '?'}',
        active: j['active'] != false,
        photo: j['photo'] is String ? j['photo'] as String : null,
        pid: j['pid'] is String ? j['pid'] as String : null,
        linked: j['linked'] == true,
        aka: j['aka'] is List ? (j['aka'] as List).whereType<String>().toList() : null,
        ext: j['ext'],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'active': active,
        if (photo != null) 'photo': photo,
        if (pid != null) 'pid': pid,
        if (linked) 'linked': true,
        if (aka.isNotEmpty) 'aka': aka,
        if (ext != null) 'ext': ext,
      };

  MPlayer copy() => MPlayer.fromJson(toJson());
}

/// One court of a round: team a against team b (one player each in singles, two in doubles) and the games won.
class MMatch {
  MMatch({required this.a, required this.b, this.sa, this.sb});
  List<String> a, b;
  int? sa, sb;

  bool get hasScore => sa != null && sb != null;

  factory MMatch.fromJson(Map<String, dynamic> j) => MMatch(a: _ids(j['a']), b: _ids(j['b']), sa: _score(j['sa']), sb: _score(j['sb']));
  Map<String, dynamic> toJson() => {'a': a, 'b': b, 'sa': sa, 'sb': sb};
}

class MRound {
  MRound({required this.mode, this.manual = false, required this.matches, required this.sitting});
  String mode; // 'americano' (Social) or 'mexicano' (Competitive)
  bool manual; // picked by hand
  List<MMatch> matches;
  List<String> sitting;

  /// Rounds keep their own format, so a session can mix singles and doubles.
  String get format => matches.isNotEmpty && matches.first.a.length == 1 ? 'singles' : 'doubles';

  factory MRound.fromJson(Map<String, dynamic> j) => MRound(
        mode: j['mode'] == 'mexicano' ? 'mexicano' : 'americano',
        manual: j['manual'] == true,
        matches: [for (final m in _list(j['matches'])) MMatch.fromJson(_map(m))],
        sitting: _ids(j['sitting']),
      );
  Map<String, dynamic> toJson() =>
      {'mode': mode, if (manual) 'manual': true, 'matches': matches.map((m) => m.toJson()).toList(), 'sitting': sitting};
}

/// A finished session kept on the phone, so the winner and standings are still there after the courts clear.
class LastResult {
  LastResult({this.id, this.title, required this.playedOn, required this.players, required this.rounds, this.readonly = false});
  String? id, title;
  String playedOn;
  List<MPlayer> players;
  List<MRound> rounds;
  bool readonly; // hosted by someone else

  factory LastResult.fromJson(Map<String, dynamic> j) => LastResult(
        id: j['id'] as String?,
        title: j['title'] as String?,
        playedOn: '${j['playedOn'] ?? j['played_on'] ?? ''}',
        players: [for (final p in _list(j['players'])) MPlayer.fromJson(_map(p))],
        rounds: [for (final r in _list(j['rounds'])) MRound.fromJson(_map(r))],
        readonly: j['readonly'] == true,
      );
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'playedOn': playedOn,
        'players': players.map((p) => p.toJson()).toList(),
        'rounds': rounds.map((r) => r.toJson()).toList(),
        if (readonly) 'readonly': true,
      };
}

/// The open mixer session on this phone (the web app's `S`).
class MSession {
  MSession({required this.players});
  List<MPlayer> players;
  int courts = 1, total = 0;
  String mode = 'americano', format = 'doubles', tab = 'players', sort = 'pts';
  List<MRound> rounds = [];
  String? title, sessionId, owner, playedOn, finishedAt, pin, venue, startsAt, notified, changedAt;
  Object? activity; // the imported Kuyy/Reclub activity, kept as it came
  LastResult? last;
  Map<String, dynamic>? autoClosed; // {title, rounds, on}

  factory MSession.fromJson(Map<String, dynamic> j) {
    final s = MSession(players: [for (final p in _list(j['players'])) MPlayer.fromJson(_map(p))]);
    s
      ..courts = ((j['courts'] as num?)?.toInt() ?? 1).clamp(1, 10)
      ..mode = j['mode'] == 'mexicano' ? 'mexicano' : 'americano'
      ..format = j['format'] == 'singles' ? 'singles' : 'doubles'
      ..tab = const ['players', 'rounds', 'standings', 'results', 'join'].contains(j['tab']) ? j['tab'] as String : 'players'
      ..sort = j['sort'] == 'avg' ? 'avg' : 'pts'
      ..rounds = [for (final r in _list(j['rounds'])) MRound.fromJson(_map(r))]
      ..title = j['title'] as String?
      ..sessionId = j['sessionId'] as String?
      ..owner = j['owner'] as String?
      ..playedOn = j['playedOn'] as String?
      ..finishedAt = j['finishedAt'] as String?
      ..pin = j['pin'] as String?
      ..venue = j['venue'] as String?
      ..startsAt = j['startsAt'] as String?
      ..notified = j['notified'] as String?
      ..changedAt = j['changedAt'] as String?
      ..activity = j['activity']
      ..last = j['last'] is Map ? LastResult.fromJson(_map(j['last'])) : null
      ..autoClosed = j['autoClosed'] is Map ? _map(j['autoClosed']) : null;
    return s;
  }

  Map<String, dynamic> toJson() => {
        'players': players.map((p) => p.toJson()).toList(),
        'courts': courts,
        'mode': mode,
        'format': format,
        'total': total,
        'rounds': rounds.map((r) => r.toJson()).toList(),
        'tab': tab,
        'sort': sort,
        'title': title,
        'sessionId': sessionId,
        'owner': owner,
        'playedOn': playedOn,
        'finishedAt': finishedAt,
        'pin': pin,
        'venue': venue,
        'startsAt': startsAt,
        'notified': notified,
        'changedAt': changedAt,
        'activity': activity,
        if (last != null) 'last': last!.toJson(),
        if (autoClosed != null) 'autoClosed': autoClosed,
      };

  MPlayer? byId(String id) {
    for (final p in players) {
      if (p.id == id) return p;
    }
    return null;
  }

  String nm(String id) => byId(id)?.name ?? '?';
}

List<dynamic> _list(Object? v) => v is List ? v : const [];
Map<String, dynamic> _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<String> _ids(Object? v) => [for (final x in _list(v)) '${x ?? ''}'];
// Scores are whole numbers from 0 to 999, or nothing.
int? _score(Object? v) => v is num && v == v.roundToDouble() && v >= 0 && v < 1000 ? v.toInt() : null;
