// Gear rules, ported from the web app (index.html, "gear: rackets and strings"). A racket is kept as a plain map
// with the same keys as the `rackets` table, so both apps read and write the same rows. Plain Dart, no Flutter.
import '../l10n.dart';

typedef Racket = Map<String, dynamic>;

const strKeys = [
  'string_id', 'string_name', 'string_type', 'cross_id', 'cross_name', 'cross_type', 'gauge',
  'tension_main', 'tension_cross', 'tension_unit', 'strung_on',
];
const _stringTypeId = {'poly': 'Poly', 'multi': 'Multifilamen', 'syn': 'Synthetic gut', 'gut': 'Natural gut'};
const _stringTypeEn = {'poly': 'Poly', 'multi': 'Multifilament', 'syn': 'Synthetic gut', 'gut': 'Natural gut'};

/// The string types by their stored key, named in the chosen language.
Map<String, String> get stringType => isId ? _stringTypeId : _stringTypeEn;

/// Recommended life per string type: hours of play, or weeks after stringing even if unused.
const stringLife = <String, ({int h, int w})>{
  'poly': (h: 20, w: 6),
  'hybrid': (h: 25, w: 8),
  'multi': (h: 30, w: 10),
  'syn': (h: 30, w: 10),
  'gut': (h: 40, w: 12),
};

/// Gauge: stored in mm, shown with the US number printed on most packs.
const gauges = [('1.10', '18'), ('1.15', '17L'), ('1.20', '17'), ('1.25', '16L'), ('1.30', '16'), ('1.35', '15L'), ('1.40', '15')];
const gearWeekHours = [2, 4, 6, 8, 12];

String gaugeText(Object? g) {
  if (g == null || '$g'.isEmpty) return '';
  final us = gauges.where((x) => x.$1 == '$g').firstOrNull;
  return us != null ? '${us.$2} / $g mm' : '$g mm';
}

({int h, int w}) lifeOf(Racket r) {
  final a = (r['string_type'] as String?) ?? 'poly';
  final b = r['cross_name'] != null ? (r['cross_type'] as String?) ?? a : a;
  return stringLife[a != b && (a == 'poly' || b == 'poly') ? 'hybrid' : a] ?? stringLife['poly']!;
}

String typeLabel(Racket r) {
  final a = r['string_type'] as String?, b = r['cross_name'] != null ? r['cross_type'] as String? : null;
  return a != null && b != null && a != b ? 'Hybrid (${stringType[a]} / ${stringType[b]})' : stringType[a] ?? '';
}

String racketName(Racket r) => (r['nickname'] as String?) ?? (r['name'] as String? ?? '');

/// One decimal at most: 23, then 23,5 in Indonesian (a comma) or 23.5 in English.
String fmtNum(num n) {
  final v = (n * 10).round() / 10;
  final s = v == v.roundToDouble() ? v.toInt().toString() : v.toString();
  return isId ? s.replaceAll('.', ',') : s;
}

num? _num(Object? v) => v is num ? v : num.tryParse('${v ?? ''}'.replaceAll(',', '.'));

String stringText(Racket r) {
  final s = r['string_name'] as String?, c = r['cross_name'] as String?;
  return s == null ? '' : s + (c != null && c != s ? ' / $c' : '');
}

String tensionText(Racket r) {
  final m = _num(r['tension_main']), c = _num(r['tension_cross']);
  if (m == null || m == 0) return '';
  return '${fmtNum(m)}${c != null && c != 0 && c != m ? '/${fmtNum(c)}' : ''} ${r['tension_unit'] ?? 'kg'}';
}

String todayIso([DateTime? now]) {
  final d = now ?? DateTime.now();
  return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

String agoText(int days) {
  String en(int n, String unit) => '$n $unit${n == 1 ? '' : 's'} ago';
  return days < 1
      ? t('hari ini', 'today')
      : days < 7
          ? t('$days hari lalu', en(days, 'day'))
          : days < 60
              ? t('${days ~/ 7} minggu lalu', en(days ~/ 7, 'week'))
              : t('${days ~/ 30} bulan lalu', en(days ~/ 30, 'month'));
}

typedef Wear = ({int hrs, int days, ({int h, int w}) life, double pct, String level, double share, int sessions});

/// One finished session or coaching note: the rackets it names and its day (YYYY-MM-DD, this phone's day).
typedef RacketUse = ({List<String> ids, String day});

/// This racket's share of the play since it was strung (same as the web's racketShare): each session or
/// coaching note that names rackets counts once, split evenly between its rackets. Ones without rackets are
/// left out. Nothing named yet: all of it.
({double share, int sessions}) racketShare(Racket r, Iterable<RacketUse> uses) {
  final on = '${r['strung_on'] ?? ''}', id = r['id'];
  var mine = 0.0, all = 0;
  for (final u in uses) {
    if (u.ids.isEmpty || u.day.compareTo(on) < 0) continue;
    all++;
    if (u.ids.contains(id)) mine += 1 / u.ids.length;
  }
  return (share: all > 0 ? mine / all : 1.0, sessions: all);
}

/// String wear is estimated, never timed: weeks since stringing × the hours played in a usual week × this
/// racket's share of the sessions, or the weeks alone (strings go dead in the bag too), whichever is further along.
Wear? wearOf(Racket r, int hoursPerWeek, {DateTime? now, Iterable<RacketUse> uses = const []}) {
  final on = r['strung_on'] as String?;
  final since = on == null ? null : DateTime.tryParse('${on}T00:00:00');
  if (since == null) return null;
  final sh = racketShare(r, uses);
  final ms = (now ?? DateTime.now()).difference(since).inMilliseconds;
  final days = ms <= 0 ? 0 : ms ~/ 864e5, life = lifeOf(r), hrs = (days / 7 * hoursPerWeek * sh.share).round();
  final a = hrs / life.h, b = days / 7 / life.w, pct = a > b ? a : b;
  return (hrs: hrs, days: days, life: life, pct: pct, level: pct >= 1 ? 'red' : pct >= .8 ? 'amber' : 'ok', share: sh.share, sessions: sh.sessions);
}

String wearMessage(String level) => level == 'red'
    ? t('Senar kemungkinan sudah mati', 'Strings are probably dead')
    : level == 'amber'
        ? t('Tension senar mulai turun', 'String tension is starting to drop')
        : t('Senar masih segar', 'Strings are still fresh');
String wearTip(String level) => level == 'red'
    ? t('Bola terasa liar atau spin berkurang? Itu tanda senar perlu diganti.', 'Is the ball hard to control, or is there less spin? That is a sign the strings need replacing.')
    : level == 'amber'
        ? t('Mulai rencanakan pasang senar baru.', 'Start planning new strings.')
        : '';

// ---------- the catalog (gear.json) ----------
String _norm(Object? s) {
  // Accents stripped for the common Latin letters, lower case, everything else to single spaces.
  const from = 'àáâãäåçèéêëìíîïñòóôõöùúûüýÿ', to = 'aaaaaaceeeeiiiinooooouuuuyy';
  final sb = StringBuffer();
  for (final ch in '${s ?? ''}'.toLowerCase().split('')) {
    final i = from.indexOf(ch);
    sb.write(i >= 0 ? to[i] : ch);
  }
  return sb.toString().replaceAll(RegExp(r'[^a-z0-9+]+'), ' ').trim();
}

String catLabel(Map<String, dynamic> x, {bool year = false}) =>
    '${x['brand']} ${x['model']}${year && x['year'] != null ? ' (${x['year']})' : ''}';

/// Search rackets or strings. Specs count too ("speed pro 310", "100 inch", "18x20"); unit words are ignored.
List<Map<String, dynamic>> catSearch(List<Map<String, dynamic>> list, String q) {
  final cleaned = q.replaceAllMapped(RegExp(r'(\d)\s*(g|gr|gram|inch|in|sq)\b', caseSensitive: false), (m) => m[1]!);
  final skip = RegExp(r'^(g|gr|gram|grams|inch|in|sq|raket|racket|racquet|senar|string)$');
  final words = _norm(cleaned).split(' ').where((w) => w.isNotEmpty && !skip.hasMatch(w)).toList();
  if (words.isEmpty) return [];
  final digits = RegExp(r'^\d+$');
  return list
      .where((x) {
        final h = ' ${_norm('${x['brand']} ${x['model']} ${x['year'] ?? ''} ${x['head'] ?? ''} ${x['weight'] ?? ''} ${x['pattern'] ?? ''}')} ';
        return words.every((w) => digits.hasMatch(w) ? h.contains(' $w ') : h.contains(w));
      })
      .take(8)
      .toList();
}

/// A tension typed by the player, rounded to the half; null when it is not a sensible number.
double? parseTension(Object? v) {
  final n = _num(v);
  return n != null && n >= 5 && n <= 90 ? (n * 2).round() / 2 : null;
}

/// kg ↔ lbs for the number in a tension field ('' when empty).
String convertTension(Object? v, String toUnit) {
  final n = _num(v);
  if (n == null || n == 0) return '';
  return toUnit == 'lbs' ? '${(n * 2.2046).round()}' : fmtNum((n / 2.2046 * 2).round() / 2).replaceAll(',', '.');
}

/// What the racket becomes when the form is saved. [f] is the form: the racket's fields plus `mode`
/// ('new' | 'edit' | 'string') and `hybrid`. A new string moves the old one to the history (30 at most).
Racket applyGearForm(Map<String, dynamic> f, Racket? old, {DateTime? now}) {
  final mode = f['mode'] as String, main = parseTension(f['tension_main']);
  final hasString = (f['string_name'] as String? ?? '').isNotEmpty;
  final hy = f['hybrid'] == true && (f['cross_name'] as String? ?? '').isNotEmpty;
  final on = f['strung_on'] as String? ?? '';
  final str = <String, dynamic>{
    'string_id': f['string_id'],
    'string_name': hasString ? f['string_name'] : null,
    'string_type': hasString ? f['string_type'] ?? 'poly' : null,
    'cross_id': hy ? f['cross_id'] : null,
    'cross_name': hy ? f['cross_name'] : null,
    'cross_type': hy ? f['cross_type'] ?? 'poly' : null,
    'gauge': f['gauge'],
    'tension_main': main,
    'tension_cross': main != null ? parseTension(f['tension_cross']) ?? main : null,
    'tension_unit': f['tension_unit'] == 'lbs' ? 'lbs' : 'kg',
    'strung_on': RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(on) ? on : (hasString ? todayIso(now) : null),
  };
  final r = old != null
      ? Racket.from(old)
      : <String, dynamic>{'id': f['id'], 'created_at': (now ?? DateTime.now()).toUtc().toIso8601String(), 'restrings': <dynamic>[]};
  if (mode == 'string' && old != null && (old['string_name'] != null || old['strung_on'] != null)) {
    r['restrings'] = [
      {for (final k in strKeys) k: old[k], 'until': str['strung_on']},
      ...((old['restrings'] as List?) ?? const []),
    ].take(30).toList();
  }
  r.addAll(str);
  if (mode != 'string') {
    final name = f['name'] as String, nick = (f['nickname'] as String? ?? '').trim();
    r['model_id'] = f['model_id'];
    r['name'] = name.substring(0, name.length.clamp(0, 80));
    r['nickname'] = nick.isEmpty ? null : nick.substring(0, nick.length.clamp(0, 40));
  }
  r['dirty'] = true;
  return r;
}
