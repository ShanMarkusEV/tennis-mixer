// The diary's rules, ported one-to-one from the web app (index.html, "diary helpers" and "playing").
// No widgets here: everything is plain Dart so it can be tested on its own.
import '../l10n.dart';
import 'models.dart';

/// Tag key -> its label when it went badly and when it went well, in the chosen language. The keys are stored in
/// the database and are the same in both languages.
Map<String, ({String bad, String good})> get tags => isId ? _tagsId : _tagsEn;

const _tagsId = <String, ({String bad, String good})>{
  'servis': (bad: 'Servis', good: 'Servis'),
  'return': (bad: 'Return', good: 'Return'),
  'forehand': (bad: 'Forehand', good: 'Forehand'),
  'backhand': (bad: 'Backhand', good: 'Backhand'),
  'volley': (bad: 'Volley/net', good: 'Volley/net'),
  'footwork': (bad: 'Footwork', good: 'Footwork'),
  'posisi': (bad: 'Telat balik posisi', good: 'Posisi'),
  'error': (bad: 'Error sendiri', good: 'Jarang error'),
  'mental': (bad: 'Fokus/mental', good: 'Fokus'),
  'fisik': (bad: 'Fisik/capek', good: 'Stamina'),
};

const _tagsEn = <String, ({String bad, String good})>{
  'servis': (bad: 'Serve', good: 'Serve'),
  'return': (bad: 'Return', good: 'Return'),
  'forehand': (bad: 'Forehand', good: 'Forehand'),
  'backhand': (bad: 'Backhand', good: 'Backhand'),
  'volley': (bad: 'Volley/net', good: 'Volley/net'),
  'footwork': (bad: 'Footwork', good: 'Footwork'),
  'posisi': (bad: 'Slow to recover', good: 'Positioning'),
  'error': (bad: 'Unforced errors', good: 'Few errors'),
  'mental': (bad: 'Focus/mental', good: 'Focus'),
  'fisik': (bad: 'Fitness/tired', good: 'Stamina'),
};

typedef WinLoss = ({int w, int l, int d});

WinLoss winLoss(List<Game> games) => (
      w: games.where((g) => g.res == 'W').length,
      l: games.where((g) => g.res == 'L').length,
      d: games.where((g) => g.res == 'D').length,
    );

/// "3 menang, 1 seri, 2 kalah" / "3 won, 1 drawn, 2 lost"; the draws only when there are some.
String wlText(WinLoss r) => t('${r.w} menang${r.d > 0 ? ', ${r.d} seri' : ''}, ${r.l} kalah',
    '${r.w} won${r.d > 0 ? ', ${r.d} drawn' : ''}, ${r.l} lost');

/// The result a score says: more games won = 'W', fewer = 'L', the same = 'D'.
String scoreRes(int me, int opp) => me > opp ? 'W' : me < opp ? 'L' : 'D';

/// How many of the latest games in a row had the same result, and which result.
({int n, String? res}) streakOf(List<Game> games) {
  if (games.isEmpty) return (n: 0, res: null);
  final last = games.last.res;
  var n = 0;
  for (var i = games.length - 1; i >= 0 && games[i].res == last; i--) {
    n++;
  }
  return (n: n, res: last);
}

enum ScoreCheck { none, ok, mismatch }

/// The score has to agree with the result picked: the winner has more games, a draw has the same. 0-0 = no score.
ScoreCheck scoreCheck(String res, int? me, int? opp) {
  final m = me ?? 0, o = opp ?? 0;
  if (m == 0 && o == 0) return ScoreCheck.none;
  return scoreRes(m, o) == res ? ScoreCheck.ok : ScoreCheck.mismatch;
}

/// Something that carries tags: a session's own note, or a game logged before tags moved to the session.
typedef TagItem = ({List<String> good, List<String> bad});

/// Where a session's tags live: on the session itself, and on each game for sessions from before web 0.10.
List<TagItem> tagItems(Play p) => [
      for (final g in p.games) (good: g.good, bad: g.bad),
      (good: p.good, bad: p.bad),
    ];

/// The most frequent tags of one kind over some items, most frequent first. Ties keep first-seen order.
List<({String t, int k})> topTags(Iterable<TagItem> items, {required bool bad, int n = 2}) {
  final count = <String, int>{};
  for (final it in items) {
    for (final t in bad ? it.bad : it.good) {
      if (_tagsId.containsKey(t)) count[t] = (count[t] ?? 0) + 1;
    }
  }
  final list = count.entries.toList();
  // A stable sort, like JavaScript's: Dart's List.sort is not guaranteed stable, so sort by (count, first seen).
  final order = {for (var i = 0; i < list.length; i++) list[i].key: i};
  list.sort((a, b) => b.value != a.value ? b.value - a.value : order[a.key]! - order[b.key]!);
  return [for (final e in list.take(n)) (t: e.key, k: e.value)];
}

/// The rating (around 800–1700) as the 1.0–10.0 level shown to players.
double toScore(num rating) => (1 + (rating - 800) / 100).clamp(1, 10).toDouble();

/// "+0.2", "−0.1" or "±0.0".
String fmtDelta(double d) => '${d > 0 ? '+' : d < 0 ? '−' : '±'}${d.abs().toStringAsFixed(1)}';

/// The summary headline and line, by how the session went. Same session, same headline: the choice comes from
/// the session id, so the page and the shared picture match.
({String h, String p}) praise(int w, int l, String id, [int d = 0]) {
  String pick(List<String> a) => a[(int.tryParse(id.length >= 4 ? id.substring(0, 4) : '', radix: 16) ?? 0) % a.length];
  if (w == 0 && l == 0 && d > 0) {
    return (
      h: t('Sama kuat! 🤝', 'Evenly matched! 🤝'),
      p: t('$d game, semuanya seri. Tipis banget, satu poin lagi bisa jadi menang.',
          '${d == 1 ? '1 game, a draw' : '$d games, all draws'}. So close, one more point could make it a win.')
    );
  }
  if (w == 0 && l == 0) {
    return (
      h: t('Sesi tercatat', 'Session logged'),
      p: t('Belum ada game di sesi ini. Lain kali tap + Catat game tiap habis main.', 'No games in this session yet. Next time, tap + Log a game after each game.')
    );
  }
  if (l == 0) {
    return (
      h: pick([t('Sempurna! 🏆', 'Perfect! 🏆'), t('Nggak terkalahkan hari ini! 🔥', 'Unbeaten today! 🔥')]),
      p: t('$w game, semua kamu menangkan. Ingat rasanya, dan lihat apa yang bikin kamu jalan.',
          '${w == 1 ? '1 game, and you won it' : '$w games, and you won them all'}. Remember how it felt, and look at what worked.')
    );
  }
  if (w == 0) {
    return (
      h: pick([t('Tetap semangat! 🙌', 'Keep going! 🙌'), t('Good game, jangan menyerah! 💪', 'Good game, do not give up! 💪')]),
      p: t('Semua orang pernah di hari kayak gini. Kamu tetap main dan mencatat, dan ini bahan buat naik level.',
          'Everyone has days like this. You still played and logged it, and that is what helps you level up.')
    );
  }
  if (w > l) {
    return (
      h: pick([t('Hari yang bagus! 💪', 'A good day! 💪'), t('Mantap, lebih banyak menang! 🔥', 'Nice, more wins than losses! 🔥')]),
      p: t('Menang $w, kalah $l. Pertahankan yang jalan, perbaiki satu hal di bawah.', 'Won $w, lost $l. Keep what worked, and fix one thing below.')
    );
  }
  if (w == l) {
    return (
      h: t('Seimbang! ⚖️', 'All even! ⚖️'),
      p: t('Menang $w, kalah $l. Tinggal sedikit lagi buat jadi hari yang menang.', 'Won $w, lost $l. Just a little more to make it a winning day.')
    );
  }
  return (
    h: pick(['Good game! 🎾', t('Tetap semangat! 🙌', 'Keep going! 🙌')]),
    p: t('Menang $w, kalah $l. Hari ini belum berpihak, tapi tiap game ngasih tahu apa yang perlu dilatih.',
        'Won $w, lost $l. Today did not go your way, but each game shows you what to practice.')
  );
}

/// The server's copy joins the phone's; unsaved local edits win. Returns the list newest first.
List<Play> mergeFromServer(List<Play> local, List<Play> server) {
  final out = [...local];
  for (final row in server) {
    final i = out.indexWhere((p) => p.id == row.id);
    if (i < 0) {
      out.add(row);
    } else if (!out[i].dirty) {
      out[i] = row;
    }
  }
  return trimForPhone(out);
}

/// Newest first, and small: the open session, anything not yet saved, and the 60 newest.
List<Play> trimForPhone(List<Play> diary) {
  final sorted = [...diary]..sort((a, b) => b.startedAt.compareTo(a.startedAt));
  return [
    for (var i = 0; i < sorted.length; i++)
      if (i < 60 || sorted[i].open || sorted[i].dirty) sorted[i]
  ];
}
