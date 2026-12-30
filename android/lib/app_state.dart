// Everything the app remembers: the diary and onboarding on this phone first, then the server, the same way
// the web app does it (index.html: "diary storage", ensureUser, syncPlays, loadPlays, loadMe).
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import 'diary/logic.dart';
import 'gear/gear_state.dart';
import 'diary/models.dart';

const supabaseUrl = 'https://tuaomjxnhlwhddiucigb.supabase.co';
// The publishable key, the same one the web app ships. Row-level security protects the data, not this key.
const supabaseAnonKey = 'sb_publishable_iYVtpH-Yb_ysG9liQ-NINw_h2DRDdNq';
const appVersion = '0.2.0';

const _diaryKey = '10nis-diary', _onboardKey = '10nis-onboard', _formatKey = '10nis-last-format', _placeKey = '10nis-last-place';

/// What the player said in onboarding, and whether the server has it yet.
class Onboard {
  Onboard({this.level, this.done = false, this.synced = false});
  int? level;
  bool done, synced;
  factory Onboard.fromJson(Map<String, dynamic> j) =>
      Onboard(level: (j['level'] as num?)?.toInt(), done: j['done'] == true, synced: j['synced'] == true);
  Map<String, dynamic> toJson() => {'level': level, 'weak': const [], 'done': done, 'synced': synced};
}

/// The player's own record and game rating, from the server.
class Me {
  Me({this.name, this.score, this.matches = 0, this.wins, this.label, this.selfLevel, this.photo, this.code});
  final String? name;
  final double? score; // the game rating as a 1.0–10.0 level
  final int matches;
  final int? wins;
  final String? label; // the game rating's band name
  final int? selfLevel; // the level the player chose for themselves
  final String? photo;
  final String? code; // the player code an organizer scans or types (signed-in accounts only)
}

class AppState extends ChangeNotifier {
  AppState(this._prefs);
  final SharedPreferences _prefs;

  List<Play> diary = [];
  Onboard? onboard;
  Me? me;
  Map<String, ({double before, double after})>? playRatings; // play id -> rating before and after
  /// My level change over the last 7 days and how many of the players of the week before it beats (counts only).
  ({double gain, int beat, int others})? levelWeek;
  bool _syncing = false, _loading = false;
  Timer? _syncTimer;
  StreamSubscription<AuthState>? _authSub;

  SupabaseClient get _sb => Supabase.instance.client;
  User? get user => _sb.auth.currentUser;
  bool get isAnon => user?.isAnonymous ?? false;

  // The "save to Google" card for guests: closing it hides it for two weeks.
  static const _nudgeKey = '10nis-save-nudge-until';
  bool get saveNudgeSnoozed => DateTime.now().millisecondsSinceEpoch < (_prefs.getInt(_nudgeKey) ?? 0);
  void snoozeSaveNudge() {
    _prefs.setInt(_nudgeKey, DateTime.now().add(const Duration(days: 14)).millisecondsSinceEpoch);
    notifyListeners();
  }

  Play? get openPlay => diary.where((p) => p.open).firstOrNull;
  Play? playById(String id) => diary.where((p) => p.id == id).firstOrNull;
  List<Play> get finished => diary.where((p) => !p.open).toList();
  String get lastFormat => _prefs.getString(_formatKey) == 'double' ? 'double' : 'single';
  String get lastPlace => _prefs.getString(_placeKey) ?? '';

  static Future<AppState> load() async {
    final s = AppState(await SharedPreferences.getInstance());
    try {
      s.diary = (jsonDecode(s._prefs.getString(_diaryKey) ?? '[]') as List)
          .map((j) => Play.fromJson(Map<String, dynamic>.from(j as Map)))
          .toList();
    } catch (_) {}
    try {
      final o = s._prefs.getString(_onboardKey);
      if (o != null) s.onboard = Onboard.fromJson(Map<String, dynamic>.from(jsonDecode(o) as Map));
    } catch (_) {}
    return s;
  }

  // After a sign-out (also one the server forced) the account's sessions, notes and rackets leave this phone:
  // they are on the server and come back on sign-in. Left here, an edit would be sent under a new guest
  // account and refused. Unsaved edits stay.
  static const _ownerKey = '10nis-owner';
  final onAccountDrop = <VoidCallback>[];

  /// The rackets, for the screens that let a session name them (set by GearState when it loads).
  GearState? gear;
  bool accountDropped = false;

  void _followOwner() {
    final u = user;
    if (u != null) {
      if (!u.isAnonymous) _prefs.setString(_ownerKey, u.id);
      return;
    }
    if (_prefs.getString(_ownerKey) == null) return;
    _prefs.remove(_ownerKey);
    diary = diary.where((p) => p.dirty).toList();
    _prefs.setString(_diaryKey, jsonEncode(diary.map((p) => p.toLocal()).toList()));
    accountDropped = true;
    for (final f in onAccountDrop) {
      f();
    }
  }

  /// The server refuses the rows (42501: they belong to another account, or there is no sign-in). Trying
  /// again every few seconds cannot help; the next change or sign-in tries again.
  static bool refused(Object e) => e is PostgrestException && e.code == '42501';

  /// Call once Supabase is ready: follow sign-in changes and fetch the server's copy.
  void start() {
    _followOwner();
    _authSub = _sb.auth.onAuthStateChange.listen((_) {
      _followOwner();
      me = null;
      playRatings = null;
      levelWeek = null;
      notifyListeners();
      if (user != null) {
        queueSync();
        refresh();
      }
    });
    if (user != null) {
      queueSync();
      refresh();
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _syncTimer?.cancel();
    super.dispose();
  }

  // ---------- on this phone ----------
  void saveDiary() {
    diary = trimForPhone(diary);
    _prefs.setString(_diaryKey, jsonEncode(diary.map((p) => p.toLocal()).toList()));
    notifyListeners();
    queueSync();
  }

  /// The level chosen in Saya: kept with onboarding so Beranda's checklist and the next sync agree.
  void rememberLevel(int level) {
    onboard = Onboard(level: level, done: true, synced: true);
    _saveOnboard();
    notifyListeners();
  }

  void _saveOnboard() => _prefs.setString(_onboardKey, jsonEncode(onboard!.toJson()));

  void setLastFormat(String f) {
    _prefs.setString(_formatKey, f);
    notifyListeners();
  }

  void finishOnboard({int? level, bool skip = false}) {
    onboard = Onboard(level: skip ? onboard?.level : level, done: true);
    _saveOnboard();
    notifyListeners();
    track('onboard', {'skip': skip, 'level': onboard!.level});
    if (onboard!.level != null) queueSync();
  }

  // ---------- the diary ----------
  Play startPlay({String place = '', required String format, List<String> rackets = const []}) {
    final open = openPlay;
    if (open != null) return open;
    final p = Play(
      id: const Uuid().v4(),
      startedAt: DateTime.now().toUtc().toIso8601String(),
      place: place.trim().isEmpty ? null : place.trim().substring(0, place.trim().length.clamp(0, 120)),
      format: format,
      racketIds: [...rackets],
      dirty: true,
    );
    diary.insert(0, p);
    saveDiary();
    track('play_start', {'format': format});
    return p;
  }

  /// A change to a session made on this phone: mark it for the server and save.
  void touch(Play p) {
    p.dirty = true;
    saveDiary();
  }

  void finishPlay(Play p) {
    p.endedAt = DateTime.now().toUtc().toIso8601String();
    if (p.place != null) _prefs.setString(_placeKey, p.place!);
    touch(p);
    final r = winLoss(p.games);
    track('play_end', {'games': p.games.length, 'format': p.format, 'w': r.w, 'l': r.l, 'd': r.d});
  }

  Future<void> deletePlay(Play p) async {
    diary.remove(p);
    saveDiary();
    if (user != null) {
      try {
        await _sb.from('plays').delete().eq('id', p.id);
      } catch (_) {}
    }
  }

  // ---------- the server ----------
  /// Guests get an anonymous account the first time they have something to keep.
  Future<bool> ensureUser() async {
    if (user != null) return true;
    try {
      await _sb.auth.signInAnonymously();
      track('guest');
      return user != null;
    } catch (e) {
      report('anon', e);
      return false;
    }
  }

  bool get _hasUnsaved => diary.any((p) => p.dirty) || (onboard != null && onboard!.done && !onboard!.synced && onboard!.level != null);

  /// Widget tests: no server calls (there is no Supabase in a test).
  @visibleForTesting
  bool noServer = false;

  void queueSync() {
    if (!_hasUnsaved || noServer) return;
    _syncTimer?.cancel();
    _syncTimer = Timer(const Duration(milliseconds: 800), _sync);
  }

  Future<void> _sync() async {
    if (_syncing) return;
    _syncing = true;
    var stop = false;
    try {
      if (!await ensureUser()) return;
      final dirty = diary.where((p) => p.dirty).toList();
      if (dirty.isNotEmpty) {
        final rows = dirty.map((p) => p.toRow()).toList(), sent = rows.map(jsonEncode).toList();
        await _sb.from('plays').upsert(rows);
        // Only clear what was sent; a game added meanwhile stays dirty.
        for (var i = 0; i < dirty.length; i++) {
          if (jsonEncode(dirty[i].toRow()) == sent[i]) dirty[i].dirty = false;
        }
        _prefs.setString(_diaryKey, jsonEncode(diary.map((p) => p.toLocal()).toList()));
        // A finished session moves the game rating: fetch it once the server has worked it out.
        if (rows.any((r) => r['ended_at'] != null)) Timer(const Duration(milliseconds: 600), loadMe);
      }
      final o = onboard;
      if (o != null && o.done && !o.synced && o.level != null) {
        await _sb.rpc('set_my_level', params: {'level': o.level});
        o.synced = true;
        _saveOnboard();
        loadMe();
      }
    } catch (e) {
      report('sync', e);
      stop = refused(e);
    } finally {
      _syncing = false;
      if (_hasUnsaved && !stop) {
        _syncTimer?.cancel();
        _syncTimer = Timer(const Duration(seconds: 5), _sync);
      }
    }
  }

  /// The server's copy (e.g. sessions logged on the web) joins the phone's; unsaved local edits win.
  Future<void> refresh() async {
    if (user == null || _loading) return;
    _loading = true;
    try {
      final data = await _sb
          .from('plays')
          .select('id, started_at, ended_at, place, games, lesson, format, good, bad, racket_id, racket_ids')
          .order('started_at', ascending: false)
          .limit(60);
      diary = mergeFromServer(diary, [for (final r in data) Play.fromJson(r)]);
      _prefs.setString(_diaryKey, jsonEncode(diary.map((p) => p.toLocal()).toList()));
      notifyListeners();
    } catch (e) {
      report('plays', e);
    } finally {
      _loading = false;
    }
    await loadMe();
  }

  Future<void> loadMe() async {
    final u = user;
    if (u == null) return;
    try {
      final p = await _sb.from('players').select('id, name, self_level, photo').eq('user_id', u.id).isFilter('merged_into', null).maybeSingle();
      Map<String, dynamic>? r;
      if (p != null) {
        r = await _sb.from('ratings').select('score, label, matches, wins').eq('player_id', p['id'] as String).maybeSingle();
      }
      String? code;
      if (!isAnon) {
        try {
          code = await _sb.rpc('my_player_code') as String?;
        } catch (_) {}
      }
      me = Me(
        name: p?['name'] as String?,
        score: (r?['score'] as num?)?.toDouble(),
        matches: (r?['matches'] as num?)?.toInt() ?? 0,
        wins: (r?['wins'] as num?)?.toInt(),
        label: r?['label'] as String?,
        selfLevel: (p?['self_level'] as num?)?.round(),
        photo: p?['photo'] as String?,
        code: code,
      );
      final pr = await _sb.from('play_ratings').select('play_id, before, after');
      playRatings = {
        for (final x in pr) x['play_id'] as String: (before: (x['before'] as num).toDouble(), after: (x['after'] as num).toDouble())
      };
      notifyListeners();
      // Extra: without it the card just has no comparison line.
      try {
        final w = await _sb.rpc('my_level_week') as Map<String, dynamic>?;
        final g = (w?['gain'] as num?)?.toDouble();
        levelWeek = g == null ? null : (gain: g, beat: (w?['beat'] as num?)?.toInt() ?? 0, others: (w?['others'] as num?)?.toInt() ?? 0);
        notifyListeners();
      } catch (_) {}
    } catch (e) {
      report('rating', e);
    }
  }

  // ---------- anonymous usage counts (the web app's `track`) ----------
  String get device {
    var d = _prefs.getString('10nis-device');
    if (d == null) {
      d = const Uuid().v4().replaceAll('-', '').substring(0, 16);
      _prefs.setString('10nis-device', d);
    }
    return d;
  }

  void track(String event, [Map<String, dynamic> props = const {}]) {
    if (noServer) return;
    _sb.rpc('track', params: {
      'device': device,
      'event': event,
      'props': {...props, 'v': appVersion, 'br': 'Android app'},
      'signed_in': user != null && !isAnon,
    }).then((_) {}, onError: (_) {});
  }

  void report(String where, Object e) {
    debugPrint('10nis $where: $e');
    track('error', {'where': where, 'msg': e.toString().substring(0, e.toString().length.clamp(0, 200))});
  }
}
