// The player's coaching notes: on this phone first, then the `coach_sessions` table, like the diary and gear.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app_state.dart';
import '../gear/gear_state.dart' show siteUrl;
import '../l10n.dart';
import 'coaching_logic.dart';

const _key = '10nis-coaching', _coachKey = '10nis-last-coach';

class CoachingState extends ChangeNotifier {
  CoachingState(this.app, this._prefs) {
    try {
      list = (jsonDecode(_prefs.getString(_key) ?? '[]') as List).map((l) => Coaching.from(l as Map)).toList();
    } catch (_) {}
  }

  final AppState app;
  final SharedPreferences _prefs;
  List<Coaching> list = [];
  bool _syncing = false;
  Timer? _timer;
  String? _loadedFor;

  SupabaseClient get _sb => Supabase.instance.client;

  static Future<CoachingState> load(AppState app) async {
    final s = CoachingState(app, await SharedPreferences.getInstance());
    // Follow the account: a sign-in brings that account's notes, and anything unsent goes up.
    app.addListener(s._onApp);
    s._onApp();
    app.onAccountDrop.add(s._dropSynced);
    if (app.accountDropped) s._dropSynced();
    return s;
  }

  /// After a sign-out: only notes with unsaved edits stay on this phone.
  void _dropSynced() {
    list = list.where((l) => l['dirty'] == true).toList();
    _loadedFor = null;
    _store();
    notifyListeners();
  }

  void _onApp() {
    final id = app.user?.id;
    if (id == null || id == _loadedFor) return;
    _loadedFor = id;
    queueSync();
    refresh();
  }

  String get lastCoach => _prefs.getString(_coachKey) ?? '';
  Coaching? byId(String? id) => id == null ? null : list.where((l) => l['id'] == id).firstOrNull;

  void _store() {
    list = sortCoachings(list);
    _prefs.setString(_key, jsonEncode(list));
  }

  void save(Coaching l) {
    list = [l, ...list.where((x) => x['id'] != l['id'])];
    _store();
    final coach = l['coach'] as String?;
    if (coach != null) _prefs.setString(_coachKey, coach);
    notifyListeners();
    queueSync();
  }

  /// "Sudah coba PR": counts one more try. Returns the new count.
  int triedHomework(Coaching l) {
    final n = (((l['pr_tries'] as num?)?.toInt() ?? 0) + 1).clamp(0, 999);
    l['pr_tries'] = n;
    l['dirty'] = true;
    _store();
    notifyListeners();
    queueSync();
    app.track('les_pr', {'n': n});
    return n;
  }

  Future<void> delete(String id) async {
    list.removeWhere((l) => l['id'] == id);
    _store();
    notifyListeners();
    if (app.user != null) {
      try {
        await _sb.from('coach_sessions').delete().eq('id', id);
      } catch (_) {}
    }
  }

  void queueSync() {
    if (!list.any((l) => l['dirty'] == true)) return;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 800), _sync);
  }

  Future<void> _sync() async {
    if (_syncing) return;
    _syncing = true;
    var stop = false;
    try {
      if (!await app.ensureUser()) return;
      final dirty = list.where((l) => l['dirty'] == true).toList();
      if (dirty.isEmpty) return;
      final rows = dirty.map(coachingRow).toList(), sent = rows.map(jsonEncode).toList();
      await _sb.from('coach_sessions').upsert(rows);
      for (var i = 0; i < dirty.length; i++) {
        if (jsonEncode(coachingRow(dirty[i])) == sent[i]) dirty[i].remove('dirty');
      }
      _store();
    } catch (e) {
      app.report('coach_sessions', e);
      stop = AppState.refused(e);
    } finally {
      _syncing = false;
      if (!stop && list.any((l) => l['dirty'] == true)) {
        _timer?.cancel();
        _timer = Timer(const Duration(seconds: 5), _sync);
      }
    }
  }

  /// The server's copy joins the phone's; unsaved local edits win.
  Future<void> refresh() async {
    if (app.user == null) return;
    try {
      final data = await _sb
          .from('coach_sessions')
          .select('id, held_on, coach, place, topics, cues, homework, target, feel, note, pr_tries, racket_ids, created_at')
          .order('held_on', ascending: false)
          .limit(60);
      for (final row in data) {
        final i = list.indexWhere((l) => l['id'] == row['id']);
        if (i < 0) {
          list.add(Coaching.from(row));
        } else if (list[i]['dirty'] != true) {
          list[i] = Coaching.from(row);
        }
      }
      _store();
      notifyListeners();
    } catch (e) {
      app.report('coach_sessions', e);
    }
  }

  /// Read a Kuyy or Reclub activity link through the site's /api/import. Returns the activity, or throws a
  /// message to show. [text] may be a whole invite message: the first https:// link in it is used.
  /// [trackAs] null: the caller counts it.
  Future<Map<String, dynamic>> readLink(String text, {String? trackAs = 'coaching'}) async {
    final url = RegExp(r'https?://\S+').firstMatch(text)?[0];
    if (url == null) throw t('Tempel link lengkap, mulai dengan https://', 'Paste the full link, starting with https://');
    Map<String, dynamic>? d;
    try {
      final r = await http.get(Uri.parse('$siteUrl/api/import?url=${Uri.encodeQueryComponent(url)}')).timeout(const Duration(seconds: 20));
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      if (j is Map) d = Map<String, dynamic>.from(j);
    } catch (_) {
      throw t('Link nggak bisa dibaca. Cek sinyal, lalu coba lagi', 'Could not read the link. Check your signal, then try again');
    }
    if (d == null || d['error'] != null || d['source'] == null) {
      throw d?['error'] != null
          ? t('Link nggak bisa dibaca: ${d!['error']}', 'Could not read the link: ${d['error']}')
          : t('Link nggak bisa dibaca', 'Could not read the link');
    }
    if (trackAs != null) app.track('import', {'source': d['source'], 'kind': trackAs});
    return d;
  }
}
