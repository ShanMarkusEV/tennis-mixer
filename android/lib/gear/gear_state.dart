// The player's rackets: on this phone first, then the `rackets` table, like the diary. Also the catalog
// (gear.json on 10nis.win, so new rackets and strings need no app update) and the hours-per-week setting.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app_state.dart';
import '../diary/models.dart' show idsOf;
import 'gear_logic.dart';

const _gearKey = '10nis-gear', _wkKey = '10nis-gear-wk', _unitKey = '10nis-tension-unit', _catKey = '10nis-gear-cat';
const _lastRacketsKey = '10nis-last-rackets'; // same key as the web
const siteUrl = 'https://10nis.win';

class GearState extends ChangeNotifier {
  GearState(this.app, this._prefs) {
    try {
      rackets = (jsonDecode(_prefs.getString(_gearKey) ?? '[]') as List).map((r) => Racket.from(r as Map)).toList();
    } catch (_) {}
    try {
      final c = _prefs.getString(_catKey);
      if (c != null) _setCat(jsonDecode(c) as Map<String, dynamic>);
    } catch (_) {}
    app.onAccountDrop.add(_dropSynced);
    if (app.accountDropped) _dropSynced();
    app.gear = this;
  }

  /// The coaching notes, for string wear (set at start-up in main.dart).
  List<Map<String, dynamic>> Function() coachings = () => const [];

  /// The rackets a session or a note names that are still in the bag, in the order picked.
  List<String> inBag(List<String> ids) => [for (final id in ids) if (byId(id) != null) id];

  /// The rackets picked last time, still in the bag; with only one racket, that one.
  List<String> get lastRackets {
    var ids = <String>[];
    try {
      ids = inBag(((jsonDecode(_prefs.getString(_lastRacketsKey) ?? '[]') as List).whereType<String>()).toList());
    } catch (_) {}
    return ids.isNotEmpty ? ids : rackets.length == 1 ? [rackets.first['id'] as String] : <String>[];
  }

  void rememberRackets(List<String> ids) {
    if (ids.isNotEmpty) _prefs.setString(_lastRacketsKey, jsonEncode(ids));
  }

  /// "🎾 Pure Aero · Ezone", or '' when no racket in the bag was picked.
  String racketLine(List<String> ids) {
    final names = [for (final id in inBag(ids)) racketName(byId(id)!)];
    return names.isEmpty ? '' : '🎾 ${names.join(' · ')}';
  }

  /// String wear for one racket, shared out by the sessions and coaching notes that name it.
  Wear? wear(Racket r) {
    String day(String iso) {
      final d = DateTime.tryParse(iso)?.toLocal();
      return d == null ? '' : todayIso(d);
    }

    final uses = <RacketUse>[
      for (final p in app.diary)
        if (!p.open) (ids: inBag(p.racketIds), day: day(p.startedAt)),
      for (final l in coachings()) (ids: inBag(idsOf(l['racket_ids'])), day: '${l['held_on'] ?? ''}'),
    ];
    return wearOf(r, hoursPerWeek, uses: uses);
  }

  /// After a sign-out: only rackets with unsaved edits stay on this phone.
  void _dropSynced() {
    rackets = rackets.where((r) => r['dirty'] == true).toList();
    _store();
    notifyListeners();
  }

  final AppState app;
  final SharedPreferences _prefs;
  List<Racket> rackets = [];
  List<Map<String, dynamic>> catRackets = [], catStrings = [];
  bool _syncing = false, _catAsked = false;
  Timer? _timer;

  SupabaseClient get _sb => Supabase.instance.client;

  static Future<GearState> load(AppState app) async => GearState(app, await SharedPreferences.getInstance());

  int get hoursPerWeek {
    final v = _prefs.getInt(_wkKey) ?? 4;
    return gearWeekHours.contains(v) ? v : 4;
  }

  void setHoursPerWeek(int v) {
    _prefs.setInt(_wkKey, v);
    notifyListeners();
  }

  String get tensionUnit => _prefs.getString(_unitKey) == 'lbs' ? 'lbs' : 'kg';
  void setTensionUnit(String u) => _prefs.setString(_unitKey, u);

  Racket? byId(String? id) => id == null ? null : rackets.where((r) => r['id'] == id).firstOrNull;

  // ---------- catalog ----------
  void _setCat(Map<String, dynamic> j) {
    catRackets = [for (final x in j['rackets'] as List) Map<String, dynamic>.from(x as Map)];
    catStrings = [for (final x in j['strings'] as List) Map<String, dynamic>.from(x as Map)];
  }

  /// Fetch the catalog once per app start; the last copy stays on the phone for offline use.
  Future<void> loadCatalog() async {
    if (_catAsked) return;
    _catAsked = true;
    try {
      final r = await http.get(Uri.parse('$siteUrl/gear.json')).timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) throw 'HTTP ${r.statusCode}';
      final body = utf8.decode(r.bodyBytes);
      _setCat(jsonDecode(body) as Map<String, dynamic>);
      _prefs.setString(_catKey, body);
      notifyListeners();
    } catch (_) {
      _catAsked = false; // try again next time a gear page opens
    }
  }

  Map<String, dynamic>? catItem(bool racket, String? id) =>
      id == null ? null : (racket ? catRackets : catStrings).where((x) => x['id'] == id).firstOrNull;

  /// The product picture of a catalog item, or null when it was typed or has none.
  String? catImage(bool racket, String? id) => catItem(racket, id)?['img'] == true ? '$siteUrl/img/gear/$id.webp' : null;

  // ---------- saving ----------
  void _store() => _prefs.setString(_gearKey, jsonEncode(rackets));

  void save(Racket r) {
    final i = rackets.indexWhere((x) => x['id'] == r['id']);
    i >= 0 ? rackets[i] = r : rackets.insert(0, r);
    _store();
    notifyListeners();
    queueSync();
  }

  Future<void> delete(String id) async {
    rackets.removeWhere((r) => r['id'] == id);
    _store();
    notifyListeners();
    if (app.user != null) {
      try {
        await _sb.from('rackets').delete().eq('id', id);
      } catch (_) {}
    }
  }

  Map<String, dynamic> _row(Racket r) => {
        'id': r['id'],
        'model_id': r['model_id'],
        'name': r['name'],
        'nickname': r['nickname'],
        for (final k in strKeys) k: r[k],
        'tension_unit': r['tension_unit'] == 'lbs' ? 'lbs' : 'kg',
        'restrings': r['restrings'] ?? const [],
        'created_at': r['created_at'],
      };

  void queueSync() {
    if (!rackets.any((r) => r['dirty'] == true)) return;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 800), _sync);
  }

  Future<void> _sync() async {
    if (_syncing) return;
    _syncing = true;
    var stop = false;
    try {
      if (!await app.ensureUser()) return;
      final dirty = rackets.where((r) => r['dirty'] == true).toList();
      if (dirty.isEmpty) return;
      final rows = dirty.map(_row).toList(), sent = rows.map(jsonEncode).toList();
      await _sb.from('rackets').upsert(rows);
      for (var i = 0; i < dirty.length; i++) {
        if (jsonEncode(_row(dirty[i])) == sent[i]) dirty[i].remove('dirty');
      }
      _store();
    } catch (e) {
      app.report('rackets', e);
      stop = AppState.refused(e);
    } finally {
      _syncing = false;
      if (!stop && rackets.any((r) => r['dirty'] == true)) {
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
          .from('rackets')
          .select('id, model_id, name, nickname, ${strKeys.join(', ')}, tension_unit, restrings, created_at')
          .order('created_at', ascending: false)
          .limit(100);
      for (final row in data) {
        final i = rackets.indexWhere((r) => r['id'] == row['id']);
        if (i < 0) {
          rackets.add(Racket.from(row));
        } else if (rackets[i]['dirty'] != true) {
          rackets[i] = Racket.from(row);
        }
      }
      _store();
      notifyListeners();
    } catch (e) {
      app.report('rackets', e);
    }
  }
}
