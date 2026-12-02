// The mixer's state on this phone: the open session (saved on the phone first, then synced to the server like the
// web app), the game followed by PIN, and the session log. Ported from index.html: save/queueSync/syncSession,
// finishing, auto-close, the game PIN on both sides, and the log.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../app_state.dart';
import '../l10n.dart';
import 'logic.dart';
import 'model.dart';

const mabarKey = 'tennis-mixer-v1'; // same key as the web app's localStorage
const followKey = '10nis-follow';
const _site = 'https://10nis.win';
const idleClose = Duration(days: 3);

/// A player's level as the server knows it: from logged games, and the level they gave themselves.
typedef Rating = ({double? score, int matches, num? self});

/// One card in the session log: a session this account hosted (`own`), played in (`mm`), or both.
class LogItem {
  LogItem({this.own, this.mm});
  final Map<String, dynamic>? own, mm;
  String get id => '${own?['id'] ?? mm?['session_id']}';
  String get playedOn => '${(own ?? mm)!['played_on'] ?? ''}';
  String? get title => (own ?? mm)!['title'] as String?;
  List<MRound> get rounds => [
        for (final r in (own?['rounds'] is List ? own!['rounds'] as List : const []))
          if (r is Map) MRound.fromJson(Map<String, dynamic>.from(r))
      ];
  List<Map<String, dynamic>> get matches => [
        for (final m in (mm?['matches'] is List ? mm!['matches'] as List : const []))
          if (m is Map) Map<String, dynamic>.from(m)
      ];
}

class MabarState extends ChangeNotifier {
  MabarState(this.app, {Random? rnd}) : rnd = rnd ?? Random() {
    s = defaultSession(this.rnd);
  }

  final AppState app;
  final Random rnd;
  late MSession s;
  bool loaded = false;
  SharedPreferences? _prefs;

  /// The courts being filled by hand, when "Pick matches yourself" is open.
  Slots? manual;

  // Following someone else's game.
  String? followPin, followMe;
  int followAt = 0;
  Game? game;
  String? gameErr; // 'expired', 'offline' or 'unreachable'

  /// The followed game's error as a line to show, in the chosen language.
  String? get gameErrText => switch (gameErr) {
        null => null,
        'offline' => t('Kamu lagi offline', "You're offline"),
        'unreachable' => t('Nggak bisa terhubung ke 10nis', "Couldn't reach 10nis"),
        final e => e,
      };
  Timer? _poll;
  bool _gameBusy = false;

  // The log.
  List<Map<String, dynamic>>? sessionLog, myMatches;
  Map<String, Rating> ratings = {};

  String _sig = '';
  String? _syncedSig, _rosterSig;
  Timer? _debounce;
  Future<void> _chain = Future.value();
  bool _closing = false, _uploading = false;

  SupabaseClient? get _sb {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null; // not started (tests)
    }
  }

  User? get user => _sb?.auth.currentUser;
  bool get signedIn => user != null && !(user!.isAnonymous);

  void track(String event, [Map<String, dynamic> props = const {}]) {
    try {
      app.track(event, props);
    } catch (_) {}
  }

  String get _mabarSig => s.rounds.isEmpty ? '' : jsonEncode([s.rounds.map((r) => r.toJson()).toList(), s.title, s.venue, s.startsAt]);
  static String _now() => DateTime.now().toUtc().toIso8601String();

  // ---------- load and save ----------
  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    try {
      final raw = _prefs!.getString(mabarKey);
      if (raw != null) {
        final j = jsonDecode(raw);
        if (j is Map && j['players'] is List) s = MSession.fromJson(Map<String, dynamic>.from(j));
      }
    } catch (_) {}
    try {
      final f = jsonDecode(_prefs!.getString(followKey) ?? 'null');
      if (f is Map && f['pin'] is String) {
        followPin = f['pin'] as String;
        followMe = f['me'] as String?;
        followAt = (f['at'] as num?)?.toInt() ?? 0;
      }
    } catch (_) {}
    if (s.rounds.isNotEmpty && s.changedAt == null) s.changedAt = _now();
    _sig = _mabarSig;
    if (dedupeRoster(s)) _persist();
    // Someone who joined a game in the last 6 hours lands on it.
    if (followPin != null && DateTime.now().millisecondsSinceEpoch - followAt < 6 * 3600 * 1000 && s.rounds.isEmpty) s.tab = 'join';
    loaded = true;
    notifyListeners();
    await autoCloseIdle();
    queueSync();
    loadRatings();
  }

  void _persist() {
    try {
      _prefs?.setString(mabarKey, jsonEncode(s.toJson()));
    } catch (_) {}
  }

  /// Saves to the phone, redraws, and queues the upload.
  void save() {
    final sig = _mabarSig;
    if (sig != _sig) {
      _sig = sig;
      s.changedAt = _now();
    }
    _persist();
    notifyListeners();
    queueSync();
  }

  void goTab(String tab) {
    s.tab = tab;
    if (tab != 'rounds') manual = null;
    _persist();
    notifyListeners();
  }

  // ---------- account ----------
  Future<bool> ensureUser() async {
    final sb = _sb;
    if (sb == null) return false;
    if (user != null) return true;
    try {
      await sb.auth.signInAnonymously();
    } catch (_) {}
    return user != null;
  }

  // ---------- sync ----------
  bool get _lastPending => s.last != null && s.last!.id == null && !s.last!.readonly && s.last!.rounds.isNotEmpty;

  void queueSync() {
    if (_sb == null) return;
    if (user != null) uploadLast();
    if (s.rounds.isEmpty && s.pin == null) {
      if (user == null && _lastPending) ensureUser().then((ok) => ok ? uploadLast() : null);
      return;
    }
    if (user == null) {
      ensureUser().then((ok) => ok ? queueSync() : null);
      return;
    }
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), syncSession);
  }

  /// Uploads the open session. One upload at a time, in order.
  Future<bool> syncSession([bool force = false]) {
    final done = _chain.then((_) => _syncSession(force));
    _chain = done.then((_) {}, onError: (_) {});
    return done.catchError((_) => false);
  }

  Future<bool> _syncSession(bool force) async {
    final sb = _sb, u = user;
    if (sb == null || u == null || (s.rounds.isEmpty && s.pin == null && !force)) return false;
    if (s.sessionId == null || s.owner != u.id) {
      s
        ..sessionId = const Uuid().v4()
        ..owner = u.id
        ..playedOn = today()
        ..pin = null
        ..notified = null;
      _persist();
    }
    await _syncRoster();
    final row = {
      'id': s.sessionId,
      'mode': s.mode,
      'courts': s.courts,
      'total': s.total,
      'title': s.title,
      'finished_at': s.finishedAt,
      'players': s.players.map((p) => p.toJson()).toList(),
      'rounds': s.rounds.map((r) => r.toJson()).toList(),
      'played_on': s.playedOn ?? today(),
      'venue': s.venue,
      'starts_at': s.startsAt,
    };
    final sig = jsonEncode(row);
    if (sig != _syncedSig) {
      try {
        await sb.from('sessions').upsert(row);
      } catch (e) {
        lastError = _msg(e);
        return false;
      }
      _syncedSig = sig;
      sessionLog = null;
      loadRatings();
    }
    _notifyFollowers();
    return true;
  }

  String? lastError;
  static String _msg(Object e) => e is PostgrestException ? e.message : (e is SocketException ? t('Kamu lagi offline', "You're offline") : '$e');

  /// Gives roster players their server ids, and takes back who is linked to an account (name and photo are theirs).
  Future<void> _syncRoster() async {
    final sb = _sb, u = user;
    if (sb == null || u == null || s.players.isEmpty) return;
    final entries = [
      for (final p in s.players) {'local': p.id, 'pid': p.pid, 'name': p.name, 'photo': p.photo, 'att': p.active, 'ext': p.ext}
    ];
    final sig = jsonEncode([u.id, entries, s.activity]);
    if (sig == _rosterSig) return;
    try {
      final data = await sb.rpc('upsert_roster', params: {'entries': entries, 'activity': s.activity});
      if (data is! Map) return;
      _rosterSig = sig;
      var changed = false;
      for (final p in s.players) {
        final r = data[p.id];
        if (r is! Map) continue;
        final pid = r['pid'] as String?, linked = r['linked'] == true, name = r['name'] as String?, photo = r['photo'] as String?;
        if (pid != null && pid != p.pid) {
          p.pid = pid;
          changed = true;
        }
        if (linked != p.linked) {
          p.linked = linked;
          changed = true;
        }
        if (linked && name != null && name.isNotEmpty && name != p.name) {
          if (!p.aka.any((n) => sameName(n, p.name))) p.aka.add(p.name);
          p.name = name;
          changed = true;
        }
        if (linked && photo != p.photo) {
          p.photo = photo;
          changed = true;
        }
      }
      if (changed) {
        _persist();
        notifyListeners();
      }
    } catch (_) {}
  }

  /// Results finished before this phone had an account are uploaded once it does.
  Future<void> uploadLast() async {
    final sb = _sb;
    if (sb == null || user == null || !_lastPending || _uploading) return;
    _uploading = true;
    try {
      final last = s.last!;
      await _syncRoster();
      final id = const Uuid().v4();
      await sb.from('sessions').insert({
        'id': id,
        'mode': last.rounds.first.mode,
        'courts': s.courts,
        'total': s.total,
        'title': last.title,
        'finished_at': _now(),
        'played_on': last.playedOn.isEmpty ? today() : last.playedOn,
        'rounds': last.rounds.map((r) => r.toJson()).toList(),
        'players': [
          for (final p in last.players) (p.copy()..pid = p.pid ?? s.byId(p.id)?.pid).toJson()
        ],
      });
      if (identical(s.last, last)) {
        last.id = id;
        _persist();
      }
      sessionLog = null;
    } catch (_) {
    } finally {
      _uploading = false;
    }
  }

  Future<void> loadRatings() async {
    final sb = _sb, pids = [for (final p in s.players) if (p.pid != null) p.pid!];
    if (sb == null || user == null || pids.isEmpty) return;
    try {
      final data = await sb.from('ratings').select('player_id, score, label, confidence, matches').inFilter('player_id', pids);
      final selves = await sb.from('players').select('id, self_level').inFilter('id', pids);
      final self = {for (final x in selves) x['id']: x['self_level']};
      ratings = {
        for (final id in pids)
          id: (() {
            final r = data.where((r) => r['player_id'] == id).firstOrNull;
            return (score: (r?['score'] as num?)?.toDouble(), matches: (r?['matches'] as num?)?.toInt() ?? 0, self: self[id] as num?);
          })()
      };
      notifyListeners();
    } catch (_) {}
  }

  // ---------- rounds ----------
  /// Generates the next round, or says why not.
  String? nextRound() {
    final plan = planRound(s, rnd);
    if (plan == null) return t('Butuh minimal ${perCourt(s.format)} pemain yang siap main.', 'Need at least ${perCourt(s.format)} available players.');
    _addRound(makeRound(s, plan.pairs, plan.sitting));
    return null;
  }

  void _addRound(MRound rd) {
    if (s.rounds.isEmpty && s.title == null) s.title = funName(rnd);
    s.rounds.add(rd);
    manual = null;
    s.tab = 'rounds';
    track('round', {'n': s.rounds.length, 'format': s.format, 'mode': s.mode, 'courts': rd.matches.length, if (rd.manual) 'manual': true});
    save();
  }

  /// The last round again with a different draw (only while it has no scores).
  String? reshuffle() {
    if (s.rounds.isEmpty || s.rounds.last.matches.any((m) => m.sa != null || m.sb != null)) return null;
    final rd = s.rounds.removeLast(), plan = planRound(s, rnd);
    if (plan == null) {
      s.rounds.add(rd);
      return t('Butuh minimal ${perCourt(s.format)} pemain yang siap main.', 'Need at least ${perCourt(s.format)} available players.');
    }
    s.rounds.add(makeRound(s, plan.pairs, plan.sitting));
    save();
    return null;
  }

  void undoRound() {
    if (s.rounds.isEmpty) return;
    s.rounds.removeLast();
    save();
  }

  String? startManual() {
    final slots = newSlots(s);
    if (slots == null) return t('Butuh minimal ${perCourt(s.format)} pemain yang siap main.', 'Need at least ${perCourt(s.format)} available players.');
    manual = slots;
    s.tab = 'rounds';
    notifyListeners();
    return null;
  }

  /// Redraw after the hand-picked courts changed.
  void touch() => notifyListeners();

  void cancelManual() {
    manual = null;
    notifyListeners();
  }

  /// Starts the round picked by hand, or says what is missing.
  String? startManualRound() {
    final r = manualRound(s, manual!);
    if (r.error != null) return r.error;
    _addRound(makeRound(s, r.pairs!, r.sitting, manual: true));
    return null;
  }

  // ---------- finishing ----------
  void closeSession([String tab = 'players']) {
    s
      ..rounds = []
      ..sessionId = null
      ..activity = null
      ..title = null
      ..finishedAt = null
      ..pin = null
      ..venue = null
      ..startsAt = null
      ..notified = null
      ..tab = tab;
    for (final p in s.players) {
      p.active = true;
    }
    manual = null;
    _syncedSig = null;
    save();
  }

  /// Finishes the open session: unscored matches are dropped, it is saved to the log, the courts are cleared.
  /// Returns the line to show.
  Future<String> finish() async {
    final rounds = s.rounds, name = s.title ?? t('Sesi', 'Session');
    s.rounds = scoredOnly(rounds);
    final n = s.rounds.length;
    if (user != null) {
      s.finishedAt = _now();
      if (!await syncSession(true)) {
        s
          ..rounds = rounds
          ..finishedAt = null;
        notifyListeners();
        return _saveFailed;
      }
    }
    track('finish', {'rounds': n});
    if (n > 0) s.last = _lastOf();
    closeSession(n > 0 ? 'results' : 'players');
    return user != null ? t('$name selesai · tersimpan di riwayatmu', '$name finished · saved to your log') : t('$name selesai', '$name finished');
  }

  String get _saveFailed => t('Gagal menyimpan (${lastError ?? 'nggak ada koneksi'}). Coba lagi.', "Couldn't save (${lastError ?? 'no connection'}). Try again.");

  LastResult _lastOf() => LastResult(
      id: user != null ? s.sessionId : null,
      title: s.title,
      playedOn: s.playedOn ?? today(),
      players: [for (final p in s.players) p.copy()],
      rounds: s.rounds);

  /// After editing a finished session's scores.
  Future<void> doneEditing() async {
    await syncSession();
    if (s.rounds.isNotEmpty) s.last = _lastOf();
    closeSession('results');
  }

  /// A session left open for 3 days closes itself, like Finish: results to the log, PIN off.
  Future<void> autoCloseIdle() async {
    final at = DateTime.tryParse(s.changedAt ?? '');
    if (s.rounds.isEmpty || _closing || at == null || DateTime.now().difference(at) < idleClose) return;
    _closing = true;
    try {
      if (user == null) await ensureUser();
      final rounds = s.rounds, finished = s.finishedAt, title = s.title, sid = s.sessionId, pin = s.pin;
      s.rounds = scoredOnly(rounds);
      final n = s.rounds.length;
      if (user != null && (n > 0 || sid != null)) {
        s.finishedAt = finished ?? _now();
        if (!await syncSession(true)) {
          s
            ..rounds = rounds
            ..finishedAt = finished; // offline: try next time
          return;
        }
      }
      if (user != null && pin != null && sid != null) _sb!.rpc('drop_pin', params: {'sid': sid}).then((_) {}, onError: (_) {});
      track('finish', {'rounds': n, 'auto': true});
      if (n > 0) s.last = _lastOf();
      s.autoClosed = {'title': title, 'rounds': n, 'on': today()};
      closeSession();
    } finally {
      _closing = false;
    }
  }

  void dismissClosed() {
    s.autoClosed = null;
    _persist();
    notifyListeners();
  }

  // ---------- game PIN: host side ----------
  Future<String?> openPin() async {
    if (s.pin != null) return null;
    if (!await ensureUser()) return t('Nggak bisa terhubung ke 10nis. Cek koneksimu.', "Couldn't reach 10nis. Check your connection.");
    if (!await syncSession(true)) return _saveFailed;
    try {
      final pin = await _sb!.rpc('create_pin', params: {'sid': s.sessionId});
      if (pin == null) return t('Gagal membuat PIN. Coba lagi.', "Couldn't get a PIN. Try again.");
      s
        ..pin = '$pin'
        ..notified = _notifySig;
      save();
      return null;
    } catch (e) {
      return _msg(e);
    }
  }

  Future<String?> dropPin() async {
    try {
      await _sb!.rpc('drop_pin', params: {'sid': s.sessionId});
      s
        ..pin = null
        ..notified = null;
      save();
      return null;
    } catch (e) {
      return _msg(e);
    }
  }

  String get inviteText => t(
      '🎾 ${s.title ?? 'Tenis'}${s.venue != null ? ' di ${s.venue}' : ''}: lihat lapanganmu dan dapat notifikasi pas giliranmu. '
          'Buka $_site/j/${s.pin} (atau masukkan PIN ${pinText(s.pin)} di Gabung di 10nis.win)',
      '🎾 ${s.title ?? 'Tennis'}${s.venue != null ? ' at ${s.venue}' : ''}: see your court and get pinged when it\'s your turn. '
          'Open $_site/j/${s.pin} (or enter PIN ${pinText(s.pin)} under Join on 10nis.win)');

  // What followers are told about: the round, who is on which court, who sits out, and the end.
  String get _notifySig {
    final rd = s.rounds.lastOrNull;
    return jsonEncode([
      s.rounds.length,
      rd?.matches.map((m) => [m.a, m.b]).toList(),
      rd?.sitting,
      s.finishedAt != null
    ]);
  }

  /// After the session is saved: ping phones following by PIN if their court may have changed.
  Future<void> _notifyFollowers() async {
    final sid = s.sessionId, sig = _notifySig, token = _sb?.auth.currentSession?.accessToken;
    if (s.pin == null || sid == null || sig == s.notified) return;
    s.notified = sig;
    _persist();
    if (token == null) return;
    final http = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      int? from = 0;
      for (var i = 0; from != null && i < 10; i++) {
        final req = await http.postUrl(Uri.parse('$_site/api/notify'));
        req.headers
          ..set('content-type', 'application/json')
          ..set('authorization', 'Bearer $token');
        req.write(jsonEncode({'sid': sid, 'from': from}));
        final res = await req.close(), body = await res.transform(utf8.decoder).join();
        if (res.statusCode != 200) return;
        final d = jsonDecode(body);
        from = d is Map ? (d['next'] as num?)?.toInt() : null;
      }
    } catch (_) {
    } finally {
      http.close();
    }
  }

  // ---------- game PIN: player side ----------
  void _saveFollow() {
    try {
      followPin == null
          ? _prefs?.remove(followKey)
          : _prefs?.setString(followKey, jsonEncode({'pin': followPin, 'me': followMe, 'at': followAt}));
    } catch (_) {}
  }

  /// Follows the game with this PIN; false when it isn't a PIN.
  bool join(String text) {
    final pin = text.replaceAll(RegExp(r'\D'), '');
    if (!RegExp(r'^[1-9]\d{5}$').hasMatch(pin)) return false;
    followPin = pin;
    followMe = null;
    followAt = DateTime.now().millisecondsSinceEpoch;
    game = null;
    gameErr = null;
    _saveFollow();
    track('join', {'via': 'pin'});
    notifyListeners();
    loadGame();
    return true;
  }

  Future<void> loadGame() async {
    final sb = _sb, pin = followPin;
    if (pin == null || sb == null || _gameBusy) return;
    _gameBusy = true;
    try {
      final data = await sb.rpc('pin_session', params: {'p': pin});
      if (pin != followPin) return;
      if (data is! Map) {
        gameErr = 'expired';
        game = null;
      } else {
        gameErr = null;
        game = Game.fromJson(Map<String, dynamic>.from(data));
        // Someone who claimed their name in this game is picked automatically.
        if (followMe == null) {
          final mine = game!.flags.entries.where((e) => e.value.mine).firstOrNull;
          if (mine != null) {
            followMe = mine.key;
            _saveFollow();
          }
        }
      }
    } catch (e) {
      gameErr = e is SocketException || '$e'.contains('SocketException') ? 'offline' : 'unreachable';
    } finally {
      _gameBusy = false;
    }
    notifyListeners();
  }

  /// Checks the followed game every 8 seconds while its screen is showing.
  void startFollowing() {
    _poll?.cancel();
    if (followPin == null) return;
    loadGame();
    _poll = Timer.periodic(const Duration(seconds: 8), (_) => loadGame());
  }

  void stopFollowing() {
    _poll?.cancel();
    _poll = null;
  }

  void pickMe(String? id) {
    followMe = id;
    _saveFollow();
    notifyListeners();
  }

  void leaveGame() {
    followPin = followMe = null;
    game = null;
    gameErr = null;
    stopFollowing();
    _saveFollow();
    notifyListeners();
  }

  /// Links the picked name to this account, so the games count for its level.
  Future<String?> claim() async {
    if (!await ensureUser()) return t('10nis nggak merespons. Coba lagi.', 'No reply from 10nis. Try again.');
    try {
      await _sb!.rpc('claim_by_pin', params: {'p': followPin, 'local_id': followMe});
      await loadGame();
      return null;
    } catch (e) {
      return _msg(e);
    }
  }

  // ---------- session log ----------
  Future<String?> loadLog() async {
    final sb = _sb;
    if (sb == null || user == null) {
      sessionLog = [];
      myMatches = [];
      notifyListeners();
      return null;
    }
    try {
      final rows = await sb
          .from('sessions')
          .select('id, mode, played_on, players, rounds, title, finished_at, pin, venue, starts_at')
          .order('played_on', ascending: false)
          .order('created_at', ascending: false)
          .limit(50);
      sessionLog = [for (final r in rows) Map<String, dynamic>.from(r)];
      try {
        final mm = await sb.rpc('my_matches', params: {'max_sessions': 30});
        myMatches = [
          for (final m in (mm is List ? mm : const []))
            if (m is Map) Map<String, dynamic>.from(m)
        ];
      } catch (_) {
        myMatches = [];
      }
      notifyListeners();
      return null;
    } catch (e) {
      return _msg(e);
    }
  }

  List<LogItem> get logItems {
    final log = sessionLog ?? const [], mm = myMatches ?? const [];
    final played = {for (final m in mm) m['session_id']: m};
    final list = [
      for (final h in log) LogItem(own: h, mm: played[h['id']]),
      for (final m in mm)
        if (m['host'] != null && !log.any((h) => h['id'] == m['session_id'])) LogItem(mm: m),
    ];
    return stableSort(list, (x, y) => y.playedOn.compareTo(x.playedOn));
  }

  /// Opens a logged session on the courts again (to continue it, or to edit a finished one's scores).
  Future<bool> openSession(String id) async {
    if (id == s.sessionId) {
      goTab('rounds');
      return true;
    }
    final u = user;
    var row = (sessionLog ?? const []).where((h) => h['id'] == id).firstOrNull;
    final last = s.last;
    if (row == null && last != null && last.id == id && !last.readonly) {
      row = {
        'id': id,
        'played_on': last.playedOn,
        'mode': last.rounds.firstOrNull?.mode ?? s.mode,
        'title': last.title,
        'finished_at': _now(),
        'players': last.players.map((p) => p.toJson()).toList(),
        'rounds': last.rounds.map((r) => r.toJson()).toList(),
      };
    }
    if (row == null || u == null) return false;
    await syncSession();
    final opened = MSession.fromJson({'players': row['players'], 'rounds': row['rounds'], 'mode': row['mode']});
    s
      ..sessionId = id
      ..owner = u.id
      ..playedOn = row['played_on'] as String?
      ..mode = opened.mode
      ..title = row['title'] as String?
      ..finishedAt = row['finished_at'] as String?
      ..players = opened.players
      ..rounds = opened.rounds
      ..format = opened.rounds.isNotEmpty ? opened.rounds.last.format : s.format
      ..pin = row['pin'] as String?
      ..venue = row['venue'] as String?
      ..startsAt = row['starts_at'] as String?
      ..activity = null;
    s.notified = _notifySig;
    dedupeRoster(s);
    manual = null;
    _syncedSig = null;
    s.tab = s.rounds.isNotEmpty ? 'rounds' : 'players';
    _sig = _mabarSig;
    s.changedAt = _now(); // opening counts as a change, so it isn't closed as idle straight away
    save();
    loadRatings();
    return true;
  }

  Future<String?> deleteSession(String id) async {
    try {
      await _sb!.from('sessions').delete().eq('id', id);
    } catch (e) {
      return _msg(e);
    }
    sessionLog?.removeWhere((h) => h['id'] == id);
    // Deleting the open session clears it here too, otherwise the next score would log it again.
    if (id == s.sessionId) {
      s
        ..sessionId = null
        ..rounds = []
        ..title = null
        ..finishedAt = null
        ..pin = null
        ..venue = null
        ..startsAt = null
        ..notified = null;
      save();
    }
    if (s.last?.id == id) {
      s.last = null;
      _persist();
    }
    notifyListeners();
    return null;
  }

  /// Shows a logged session's results; one hosted by someone else is view only.
  Future<String?> showResults(String id) async {
    Map<String, dynamic>? h = (sessionLog ?? const []).where((x) => x['id'] == id).firstOrNull;
    var readonly = false;
    if (h == null) {
      try {
        final data = await _sb!.rpc('session_results', params: {'sid': id});
        if (data is! Map) return t('Gagal memuat sesi itu', "Couldn't load that session");
        h = Map<String, dynamic>.from(data);
        readonly = true;
      } catch (e) {
        return _msg(e);
      }
    }
    s.last = LastResult.fromJson({...h, 'id': id, 'readonly': readonly});
    goTab('results');
    return null;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _poll?.cancel();
    super.dispose();
  }
}
