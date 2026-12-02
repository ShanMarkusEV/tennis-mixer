// The mixer's rules, ported one-to-one from the web app (index.html: "stats", "round generation", "pick matches
// by hand", "players", standings, and the player side of the game PIN). Plain Dart, no Flutter, so it is tested
// on its own. Anything random takes a `Random`, so tests can fix the seed.
import 'dart:math';

import '../l10n.dart';
import 'model.dart';

String pairKey(String a, String b) => a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';

/// Doubles puts 4 players on a court, singles 2.
int perCourt(String format) => format == 'singles' ? 2 : 4;

String plural(int n, String w) => '$n $w${n == 1 ? '' : (w.endsWith('ch') ? 'es' : 's')}';

/// A number with its noun in the chosen language: "3 rounds" / "3 ronde" (Indonesian has no plural form).
String count(int n, String id, String en) => isId ? '$n $id' : plural(n, en);

/// Stored as 'americano' / 'mexicano' (the classic names); shown as what they mean.
String modeName(String m) => m == 'mexicano' ? 'Competitive' : 'Social';
String roundLabel(MRound rd) =>
    modeName(rd.mode) + (rd.format == 'singles' ? t(' single', ' singles') : '') + (rd.manual ? t(' · dipilih', ' · picked') : '');

String newId(Random rnd) => List.generate(7, (_) => 'abcdefghijklmnopqrstuvwxyz0123456789'[rnd.nextInt(36)]).join();

List<T> shuffled<T>(Iterable<T> src, Random rnd) => src.toList()..shuffle(rnd);

/// A stable sort, like JavaScript's (Dart's List.sort is not guaranteed stable).
List<T> stableSort<T>(Iterable<T> src, int Function(T a, T b) cmp) {
  final list = src.toList(), idx = List.generate(list.length, (i) => i);
  idx.sort((x, y) {
    final c = cmp(list[x], list[y]);
    return c != 0 ? c : x - y;
  });
  return [for (final i in idx) list[i]];
}

// ---------- stats ----------
class PStat {
  int pts = 0, played = 0, last = -1, scored = 0, w = 0, d = 0, l = 0, diff = 0, sat = 0;
  double get avg => scored > 0 ? pts / scored : 0;
}

class Stats {
  final Map<String, PStat> st = {};
  final Map<String, int> partners = {}, opps = {};
  PStat of(String id) => st.putIfAbsent(id, PStat.new);
}

Stats computeStats(List<MPlayer> players, List<MRound> rounds) {
  final s = Stats();
  for (final p in players) {
    s.of(p.id);
  }
  for (final (ri, r) in rounds.indexed) {
    for (final id in r.sitting) {
      s.of(id).sat++;
    }
    for (final m in r.matches) {
      for (final id in [...m.a, ...m.b]) {
        s.of(id)
          ..played += 1
          ..last = ri;
      }
      for (final t in [m.a, m.b]) {
        if (t.length == 2) s.partners.update(pairKey(t[0], t[1]), (v) => v + 1, ifAbsent: () => 1);
      }
      for (final x in m.a) {
        for (final y in m.b) {
          s.opps.update(pairKey(x, y), (v) => v + 1, ifAbsent: () => 1);
        }
      }
      if (!m.hasScore) continue;
      void side(List<String> ids, int own, int other) {
        for (final id in ids) {
          final st = s.of(id);
          st
            ..pts += own
            ..scored += 1
            ..diff += own - other;
          if (own > other) {
            st.w++;
          } else if (own < other) {
            st.l++;
          } else {
            st.d++;
          }
        }
      }

      side(m.a, m.sa!, m.sb!);
      side(m.b, m.sb!, m.sa!);
    }
  }
  return s;
}

// ---------- round generation ----------
typedef Pair = ({List<String> a, List<String> b});

/// Social doubles: partners who already played together cost most, repeated opponents a little.
List<Pair> americanoPairs(List<String> ids, int courts, Stats s, Random rnd) {
  List<String>? best;
  var bestCost = double.infinity;
  for (var it = 0; it < 4000 && bestCost > 0; it++) {
    final t = shuffled(ids, rnd);
    var cost = 0.0;
    for (var c = 0; c < courts; c++) {
      final a = t[c * 4], b = t[c * 4 + 1], x = t[c * 4 + 2], y = t[c * 4 + 3];
      cost += ((s.partners[pairKey(a, b)] ?? 0) + (s.partners[pairKey(x, y)] ?? 0)) * 100;
      for (final (p, q) in [(a, x), (a, y), (b, x), (b, y)]) {
        final n = s.opps[pairKey(p, q)] ?? 0;
        cost += n * n * 5;
      }
    }
    if (cost < bestCost) {
      bestCost = cost;
      best = t;
    }
  }
  return [for (var c = 0; c < courts; c++) (a: [best![c * 4], best[c * 4 + 1]], b: [best[c * 4 + 2], best[c * 4 + 3]])];
}

/// Social singles: spread opponents so everyone meets as many different people as possible.
List<Pair> americanoSingles(List<String> ids, int courts, Stats s, Random rnd) {
  List<String>? best;
  var bestCost = double.infinity;
  for (var it = 0; it < 4000 && bestCost > 0; it++) {
    final t = shuffled(ids, rnd);
    var cost = 0.0;
    for (var c = 0; c < courts; c++) {
      final n = s.opps[pairKey(t[c * 2], t[c * 2 + 1])] ?? 0;
      cost += n * n;
    }
    if (cost < bestCost) {
      bestCost = cost;
      best = t;
    }
  }
  return [for (var c = 0; c < courts; c++) (a: [best![c * 2]], b: [best[c * 2 + 1]])];
}

// Seed by average games per match, so players who sat out or skipped aren't punished.
List<String> _ranked(List<String> ids, Stats s, Random rnd) => stableSort(shuffled(ids, rnd), (x, y) {
      final c = s.of(y).avg.compareTo(s.of(x).avg);
      return c != 0 ? c : s.of(y).diff - s.of(x).diff;
    });

/// Competitive singles: 1st vs 2nd, 3rd vs 4th... swapping neighbours if they just met.
List<Pair> mexicanoSingles(List<String> ids, int courts, Stats s, bool anyScores, Random rnd) {
  if (!anyScores) return americanoSingles(ids, courts, s, rnd);
  final r = _ranked(ids, s, rnd);
  for (var i = 0; i + 3 < r.length; i += 2) {
    final p1 = r[i], p2 = r[i + 1], p3 = r[i + 2];
    if ((s.opps[pairKey(p1, p2)] ?? 0) > (s.opps[pairKey(p1, p3)] ?? 0) + 1) {
      r[i + 1] = p3;
      r[i + 2] = p2;
    }
  }
  return [for (var c = 0; c < courts; c++) (a: [r[c * 2]], b: [r[c * 2 + 1]])];
}

/// Competitive doubles: prefer 1&4 vs 2&3 (balanced); fall back if those partners just played together a lot.
List<Pair> mexicanoPairs(List<String> ids, int courts, Stats s, bool anyScores, Random rnd) {
  if (!anyScores) return americanoPairs(ids, courts, s, rnd);
  final r = _ranked(ids, s, rnd), out = <Pair>[];
  for (var c = 0; c < courts; c++) {
    final p1 = r[c * 4], p2 = r[c * 4 + 1], p3 = r[c * 4 + 2], p4 = r[c * 4 + 3];
    final opts = [([p1, p4], [p2, p3], 0), ([p1, p3], [p2, p4], 1), ([p1, p2], [p3, p4], 3)];
    Pair? best;
    var bestCost = 1 << 30;
    for (final (a, b, base) in opts) {
      final cost = base + ((s.partners[pairKey(a[0], a[1])] ?? 0) + (s.partners[pairKey(b[0], b[1])] ?? 0)) * 2;
      if (cost < bestCost) {
        bestCost = cost;
        best = (a: a, b: b);
      }
    }
    out.add(best!);
  }
  return out;
}

bool anyScores(List<MRound> rounds) => rounds.any((r) => r.matches.any((m) => m.hasScore));

/// How many courts the next round can fill.
int courtsFor(MSession s) => min(s.courts, s.players.where((p) => p.active).length ~/ perCourt(s.format));

// Fewest matches played go first; ties go to whoever has waited longest since their last match.
List<String> _turnOrder(Iterable<String> ids, Stats st, Random rnd) => stableSort(shuffled(ids, rnd), (x, y) {
      final c = st.of(x).played - st.of(y).played;
      return c != 0 ? c : st.of(x).last - st.of(y).last;
    });

/// Who plays whom next and who sits out, or null when there are not enough available players.
({List<Pair> pairs, List<String> sitting})? planRound(MSession s, Random rnd) {
  final per = perCourt(s.format), courts = courtsFor(s);
  if (courts < 1) return null;
  final st = computeStats(s.players, s.rounds);
  final order = _turnOrder(s.players.where((p) => p.active).map((p) => p.id), st, rnd);
  final playing = order.sublist(0, courts * per), sitting = order.sublist(courts * per), any = anyScores(s.rounds);
  final pairs = s.format == 'singles'
      ? (s.mode == 'mexicano' ? mexicanoSingles(playing, courts, st, any, rnd) : americanoSingles(playing, courts, st, rnd))
      : (s.mode == 'mexicano' ? mexicanoPairs(playing, courts, st, any, rnd) : americanoPairs(playing, courts, st, rnd));
  return (pairs: pairs, sitting: sitting);
}

MRound makeRound(MSession s, List<Pair> pairs, List<String> sitting, {bool manual = false}) => MRound(
    mode: s.mode, manual: manual, matches: [for (final p in pairs) MMatch(a: [...p.a], b: [...p.b])], sitting: [...sitting]);

// ---------- pick matches by hand ----------
/// The courts being filled by hand: one list of spots per court, null = empty.
typedef Slots = List<List<String?>>;

Slots? newSlots(MSession s) {
  final courts = courtsFor(s);
  return courts < 1 ? null : List.generate(courts, (_) => List<String?>.filled(perCourt(s.format), null));
}

/// Puts a player on the first empty spot; false when every court is full.
bool manualPick(Slots slots, String id) {
  for (final c in slots) {
    final i = c.indexOf(null);
    if (i >= 0) {
      c[i] = id;
      return true;
    }
  }
  return false;
}

/// Fill the empty spots like Generate would: fewest games first, then whoever has waited longest.
void manualFill(MSession s, Slots slots, Random rnd) {
  final st = computeStats(s.players, s.rounds), placed = slots.expand((c) => c).toSet();
  final order = _turnOrder(s.players.where((p) => p.active && !placed.contains(p.id)).map((p) => p.id), st, rnd);
  for (final c in slots) {
    for (var i = 0; i < c.length; i++) {
      if (c[i] == null && order.isNotEmpty) c[i] = order.removeAt(0);
    }
  }
}

/// The round built by hand, or the reason it can't start yet.
({List<Pair>? pairs, List<String> sitting, String? error}) manualRound(MSession s, Slots slots) {
  final used = slots.where((c) => c.any((x) => x != null)).toList();
  if (used.isEmpty) return (pairs: null, sitting: const [], error: t('Taruh pemain di lapangan dulu', 'Put players on a court first'));
  if (used.any((c) => c.contains(null))) {
    return (pairs: null, sitting: const [], error: t('Isi semua slot di lapangan yang dipakai, atau kosongkan lapangannya', 'Fill every spot on the courts you use, or clear that court'));
  }
  final half = perCourt(s.format) ~/ 2, placed = used.expand((c) => c).toSet();
  return (
    pairs: [for (final c in used) (a: c.sublist(0, half).cast<String>(), b: c.sublist(half).cast<String>())],
    sitting: [for (final p in s.players) if (p.active && !placed.contains(p.id)) p.id],
    error: null,
  );
}

/// Swap a player in a round for anyone else: someone on the bench or switched off takes their place (they sit this
/// round), or a player on another court trades places with them. Returns the line to show.
String swapPlayers(MSession s, int r, int m, String side, int idx, String sub, {bool off = false}) {
  final rd = s.rounds[r], team = side == 'a' ? rd.matches[m].a : rd.matches[m].b, out = team[idx];
  MMatch? other;
  for (final x in rd.matches) {
    if (x.a.contains(sub) || x.b.contains(sub)) other = x;
  }
  if (other != null) {
    final team2 = other.a.contains(sub) ? other.a : other.b;
    team2[team2.indexOf(sub)] = out;
    team[idx] = sub;
  } else {
    team[idx] = sub;
    rd.sitting = [...rd.sitting.where((id) => id != sub), out];
    s.byId(sub)?.active = true;
  }
  if (off) s.byId(out)?.active = false;
  return other != null
      ? t('${s.nm(out)} dan ${s.nm(sub)} tukar posisi', '${s.nm(out)} and ${s.nm(sub)} swapped')
      : t('${s.nm(sub)} masuk, ${s.nm(out)} ${off ? 'selesai hari ini' : 'istirahat ronde ini'}',
          '${s.nm(sub)} in, ${s.nm(out)} ${off ? 'off for today' : 'sits this round'}');
}

// ---------- players ----------
const funPlayers = [
  'Rafa Nadull', 'Roger Federup', 'Novak Djokesovic', 'Serena Spinliams', 'Andy Hurray', 'Venus Volleyams',
  'Carlos Alcarazzle', 'Coco Goof', 'Daniil Medvedeuce', 'Jannik Spinner', 'Iga Smashtek', 'Stan Wawrinkle', 'Nick Kyrgossip',
  'Pete Slampras', 'Andre Ace-assi', 'John McEnrage', 'Bjorn Lob', 'Boris Backhander', 'Steffi Gaffe', 'Martina Netratilova',
  'Billie Jean Kingpin', 'Ash Party', 'Gael Monfun', 'Holger Ruin', 'Sascha Swervev', 'Arthur Smash', 'Rod Lobber', 'Taylor Glitz',
];

/// A starter name for a new roster spot: tennis legends with a twist. Hosts rename them.
String funPlayer(List<String> taken, Random rnd) {
  final free = funPlayers.where((n) => !taken.contains(n)).toList();
  return free.isNotEmpty ? free[rnd.nextInt(free.length)] : 'Player ${taken.length + 1}';
}

MSession defaultSession(Random rnd) {
  final names = <String>[];
  for (var i = 0; i < 4; i++) {
    names.add(funPlayer(names, rnd));
  }
  return MSession(players: [for (final n in names) MPlayer(id: newId(rnd), name: n)]);
}

const _funNames = [
  'Deuce Bigalow Open', 'Lob Story Classic', 'The Fault in Our Stars Cup', 'Ace Ventura Invitational',
  'Break Point Brunch', 'Volley Llamas Cup', 'Grand Slam Jam', 'Backhand Bandits Open', 'Drop Shot Disco', 'Love All Social',
  'Net Gains Classic', 'Smash Bros Invitational', 'Advantage You Open', 'Game, Set, Snacks', 'Tiebreak Tea Party',
  'Unforced Errors Cup', 'Let It Be Open', 'Racket Science Series', 'Baseline Buddies Cup', 'Topspin Tango',
];
const _funAdj = ['Sweaty', 'Spicy', 'Lucky', 'Fearless', 'Cheeky', 'Golden', 'Chaotic', 'Legendary', 'Sneaky', 'Mighty'];
const _funNoun = ['Lobsters', 'Aces', 'Volleyers', 'Slicers', 'Smashers', 'Net Ninjas', 'Baseliners', 'Racketeers', 'Drop Shotters', 'Deuce Crew'];
const _funSuffix = ['Open', 'Cup', 'Classic', 'Invitational', 'Slam', 'Showdown'];
const _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

/// A fun default name for a session; organizers can rename it.
String funName(Random rnd, {DateTime? now}) {
  T pick<T>(List<T> a) => a[rnd.nextInt(a.length)];
  if (rnd.nextDouble() < .5) return pick(_funNames);
  return '${pick([..._funAdj, _weekdays[(now ?? DateTime.now()).weekday - 1]])} ${pick(_funNoun)} ${pick(_funSuffix)}';
}

/// Names from a pasted list (WhatsApp style): numbers, bullets and ticks are removed, repeats dropped.
List<String> parseList(String text) {
  var lines = text.split(RegExp(r'\r?\n'));
  if (lines.where((l) => l.trim().isNotEmpty).length == 1 && lines.join().contains(',')) lines = lines.join().split(',');
  final seen = <String>{}, out = <String>[];
  for (final l in lines) {
    final name = l
        .replaceAll(RegExp('[✅☑✔❌❎️]'), '')
        .replaceFirst(RegExp(r'^[\s\d.)\-*•·:]+'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (name.isNotEmpty && seen.add(name.toLowerCase())) out.add(name);
  }
  return out;
}

Set<String> playedIds(List<MRound> rounds) => {
      for (final r in rounds) ...[...r.sitting, for (final m in r.matches) ...[...m.a, ...m.b]]
    };

bool sameName(String a, String b) => a.trim().toLowerCase() == b.trim().toLowerCase();

/// Names are unique on a roster (the server keys players by name), so a rename can't copy another player's name.
MPlayer? nameTaken(MSession s, String name, {String? except}) {
  for (final p in s.players) {
    if (p.id != except && [p.name, ...p.aka].any((n) => sameName(n, name))) return p;
  }
  return null;
}

/// Everyone named plays, anyone missing is skipped (kept if they already played), new names are added.
void applyNames(MSession s, List<String> names, Random rnd) {
  bool listed(MPlayer p) => names.any((n) => [p.name, ...p.aka].any((x) => sameName(x, n)));
  final used = playedIds(s.rounds), keep = <MPlayer>[];
  for (final p in s.players) {
    if (listed(p)) {
      p.active = true;
      keep.add(p);
    } else if (used.contains(p.id)) {
      p.active = false; // keep history, mark as skipped
      keep.add(p);
    }
  }
  for (final n in names) {
    if (!keep.any((p) => [p.name, ...p.aka].any((x) => sameName(x, n)))) keep.add(MPlayer(id: newId(rnd), name: n));
  }
  s.players = keep;
  dedupeRoster(s);
}

/// The same name twice is one person. Copies that never played are dropped (the one kept is playing if any copy
/// was); copies that did play stay, renamed "Name (2)", to keep scores. Returns whether anything changed.
bool dedupeRoster(MSession s) {
  final used = {for (final r in s.rounds) for (final m in r.matches) ...[...m.a, ...m.b]};
  final groups = <List<MPlayer>>[];
  for (final p in s.players) {
    final g = groups.where((g) => sameName(g.first.name, p.name)).firstOrNull;
    g != null ? g.add(p) : groups.add([p]);
  }
  if (groups.every((g) => g.length == 1)) return false;
  s.players = [
    for (final g in groups)
      if (g.length == 1) ...g else ...(() {
        final keep = g.where((p) => used.contains(p.id)).toList();
        if (keep.isEmpty) keep.add(g.first);
        keep.first.active = g.any((p) => p.active);
        for (var i = 1; i < keep.length; i++) {
          keep[i].name = '${keep[i].name} (${i + 1})';
        }
        return keep;
      })()
  ];
  final ids = s.players.map((p) => p.id).toSet();
  for (final r in s.rounds) {
    r.sitting = r.sitting.where(ids.contains).toList();
  }
  return true;
}

// ---------- standings ----------
typedef StandRow = ({String id, String name, String? photo, PStat s});

List<StandRow> standingsRows(List<MPlayer> players, List<MRound> rounds, {String sort = 'pts'}) {
  final st = computeStats(players, rounds);
  final rows = <StandRow>[
    for (final p in players)
      if (st.of(p.id).played > 0 || p.active) (id: p.id, name: p.name, photo: p.photo, s: st.of(p.id))
  ];
  return stableSort(rows, (a, b) {
    final c = sort == 'avg' ? b.s.avg.compareTo(a.s.avg) : b.s.pts - a.s.pts;
    if (c != 0) return c;
    return b.s.diff != a.s.diff ? b.s.diff - a.s.diff : b.s.w - a.s.w;
  });
}

/// Matches never played (no score on both sides) are dropped, with any round left empty.
List<MRound> scoredOnly(List<MRound> rounds) => [
      for (final rd in rounds)
        if (rd.matches.any((m) => m.hasScore))
          MRound(mode: rd.mode, manual: rd.manual, matches: rd.matches.where((m) => m.hasScore).toList(), sitting: rd.sitting)
    ];

int unscoredCount(List<MRound> rounds) => rounds.fold(0, (n, rd) => n + rd.matches.where((m) => !m.hasScore).length);

// ---------- text to copy ----------
String roundText(MSession s, int r) {
  final rd = s.rounds[r];
  String team(List<String> ids) => ids.map(s.nm).join(' & ');
  return [
    '🎾 ${s.title != null ? '${s.title} · ' : ''}${t('Ronde', 'Round')} ${r + 1} (${roundLabel(rd)})',
    for (final (i, m) in rd.matches.indexed)
      '${t('Lapangan', 'Court')} ${i + 1}: ${team(m.a)} vs ${team(m.b)}${m.hasScore ? '  ${m.sa}-${m.sb}' : ''}',
    if (rd.sitting.isNotEmpty) '${t('Istirahat', 'Sitting out')}: ${rd.sitting.map(s.nm).join(', ')}',
  ].join('\n');
}

String standingsText(String? title, List<MPlayer> players, List<MRound> rounds, {bool finalResult = false}) => [
      '🏆 ${title != null ? '$title · ' : ''}${t('${finalResult ? 'Klasemen akhir' : 'Klasemen'} setelah ${rounds.length} ronde', '${finalResult ? 'Final standings' : 'Standings'} after ${plural(rounds.length, 'round')}')}',
      for (final (i, r) in standingsRows(players, rounds).indexed)
        t('${i + 1}. ${r.name}: ${r.s.pts} game, rata-rata ${r.s.avg.toStringAsFixed(1)} (${r.s.w}M ${r.s.l}K, ${r.s.scored} match)',
            '${i + 1}. ${r.name}: ${r.s.pts} games, avg ${r.s.avg.toStringAsFixed(1)} (${r.s.w}W ${r.s.l}L, ${r.s.scored} played)'),
    ].join('\n');

String pinText(String? p) => p == null || p.length < 4 ? (p ?? '') : '${p.substring(0, 3)} ${p.substring(3)}';

// ---------- following a game by PIN (player side) ----------
/// Another host's game as the server returns it, cleaned: ids are strings, scores whole numbers or nothing.
class Game {
  Game.fromJson(Map<String, dynamic> j)
      : pin = '${j['pin'] ?? ''}',
        title = j['title'] as String?,
        playedOn = j['played_on'] as String?,
        venue = j['venue'] as String?,
        startsAt = j['starts_at'] as String?,
        host = j['host'] as String?,
        mode = j['mode'] == 'mexicano' ? 'mexicano' : 'americano',
        finished = j['finished'] == true,
        updatedAt = j['updated_at'] as String?,
        players = [
          for (final p in (j['players'] is List ? j['players'] as List : const []))
            if (p is Map) MPlayer.fromJson(Map<String, dynamic>.from(p))..photo = _https(p['photo'])
        ],
        flags = {
          for (final p in (j['players'] is List ? j['players'] as List : const []))
            if (p is Map) '${p['id'] ?? ''}': (mine: p['mine'] == true, claimable: p['claimable'] == true)
        },
        rounds = [
          for (final r in (j['rounds'] is List ? j['rounds'] as List : const []))
            if (r is Map) MRound.fromJson(Map<String, dynamic>.from(r))
        ];

  final String pin, mode;
  final String? title, playedOn, venue, startsAt, host, updatedAt;
  final bool finished;
  final List<MPlayer> players;
  final Map<String, ({bool mine, bool claimable})> flags; // per roster id: linked to me, or free to claim
  final List<MRound> rounds;

  String name(String id) => players.where((p) => p.id == id).firstOrNull?.name ?? '?';
  String? photo(String id) => players.where((p) => p.id == id).firstOrNull?.photo;
}

String? _https(Object? v) => v is String && v.startsWith('https://') ? v : null;

/// Where a player is right now: waiting, playing (court, team, opponents, score), sitting out, out, or done.
typedef Spot = ({String kind, int n, int? court, List<String> mine, List<String> theirs, int? my, int? their});

Spot spotOf(Game g, String? me) {
  final n = g.rounds.length;
  Spot s(String kind) => (kind: kind, n: n, court: null, mine: const [], theirs: const [], my: null, their: null);
  if (g.finished) return s('finished');
  if (n == 0) return s('waiting');
  final rd = g.rounds.last, ci = rd.matches.indexWhere((m) => m.a.contains(me) || m.b.contains(me));
  if (ci < 0) return s(rd.sitting.contains(me) ? 'sitting' : 'out');
  final m = rd.matches[ci], a = m.a.contains(me);
  return (kind: 'playing', n: n, court: ci + 1, mine: a ? m.a : m.b, theirs: a ? m.b : m.a, my: a ? m.sa : m.sb, their: a ? m.sb : m.sa);
}

/// Changes when the player's court, team or opponents change (not when only a score does).
String spotSig(Game g, String? me) {
  final s = spotOf(g, me);
  return [s.kind, s.n, s.court, s.mine.join(','), s.theirs.join(',')].join('|');
}

/// The one-line announcement for a spot.
String spotTitle(Game g, Spot s) => switch (s.kind) {
      'playing' => t('Ronde ${s.n} · Lapangan ${s.court}: giliran kamu!', "Round ${s.n} · Court ${s.court}: you're on!"),
      'sitting' => t('Ronde ${s.n}: kamu istirahat', 'Round ${s.n}: you sit out'),
      'finished' => t('${g.title ?? 'Game-nya'} sudah selesai', '${g.title ?? 'The game'} is finished'),
      _ => g.title ?? t('Game 10nis', '10nis game'),
    };

/// The local date as YYYY-MM-DD.
String today([DateTime? now]) {
  final d = now ?? DateTime.now();
  return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
