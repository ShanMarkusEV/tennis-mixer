// "Catatan coaching" rules, ported from the web app (index.html, "coaching journal"). A coaching note is kept as
// a plain map with the same keys as the `coach_sessions` table, so both apps read and write the same rows:
// {id, held_on, coach, place, topics, cues, homework, target, feel, note, pr_tries, created_at, dirty}.
// Plain Dart, no Flutter. No duration or timer: only the day.
import '../diary/content.dart';
import '../diary/logic.dart';
import '../diary/models.dart' show idsOf;
import '../l10n.dart';

typedef Coaching = Map<String, dynamic>;

const _feelTextId = {1: '😕 Masih bingung', 2: '🙂 Lumayan', 3: '🔥 Mantap'};
const _feelTextEn = {1: '😕 Still unsure', 2: '🙂 Not bad', 3: '🔥 Great'};

/// How the session felt, by its stored number, in the chosen language.
Map<int, String> get feelText => isId ? _feelTextId : _feelTextEn;

List<String> _strings(Object? v) => [if (v is List) for (final x in v) '$x'];
List<String> topicsOf(Coaching l) => _strings(l['topics']);
List<String> cuesOf(Coaching l) => _strings(l['cues']);

final _isoDay = RegExp(r'^\d{4}-\d{2}-\d{2}$');
String _today(DateTime now) =>
    '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

/// A coaching day (YYYY-MM-DD) at midday, so it shows the same day in any time zone.
DateTime coachingNoon(Coaching l) => DateTime.tryParse('${l['held_on']}T12:00:00') ?? DateTime(2000);

/// Newest first; only the 60 newest and anything not yet saved stay on the phone.
List<Coaching> sortCoachings(List<Coaching> list) {
  final s = [...list]..sort((a, b) {
      final d = '${b['held_on']}'.compareTo('${a['held_on']}');
      return d != 0 ? d : '${b['created_at'] ?? ''}'.compareTo('${a['created_at'] ?? ''}');
    });
  return [for (final (i, l) in s.indexed) if (i < 60 || l['dirty'] == true) l];
}

List<Coaching> recentCoachings(List<Coaching> list, int days, [DateTime? now]) =>
    list.where((l) => (now ?? DateTime.now()).difference(coachingNoon(l)) < Duration(days: days)).toList();

/// The coach's own words for a topic, from a session in the last 14 days.
String? coachCue(List<Coaching> list, String topic, [DateTime? now]) =>
    recentCoachings(list, 14, now).where((l) => topicsOf(l).contains(topic) && cuesOf(l).isNotEmpty).firstOrNull?['cues'][0] as String?;

/// What the coach worked on in the last 14 days: it comes first as the week's focus.
String? coachingFocus(List<Coaching> list, [DateTime? now]) {
  for (final l in recentCoachings(list, 14, now)) {
    final t = topicsOf(l).where(coach.containsKey).firstOrNull;
    if (t != null) return t;
  }
  return null;
}

/// The latest session of the last 3 weeks that has something to show on Beranda.
Coaching? fromCoach(List<Coaching> list, [DateTime? now]) => recentCoachings(list, 21, now)
    .where((l) => cuesOf(l).isNotEmpty || l['homework'] != null || l['target'] != null)
    .firstOrNull;

/// Topics guessed from a Kuyy or Reclub activity title.
final _topicWords = <String, RegExp>{
  'servis': RegExp(r'\bserv(e|es|is|ice|ing)\b'),
  'return': RegExp(r'\breturns?\b'),
  'forehand': RegExp(r'\bforehand|\bfh\b'),
  'backhand': RegExp(r'\bbackhand|\bbh\b'),
  'volley': RegExp(r'\bvolley|\bvoli\b|\bnet ?play\b'),
  'footwork': RegExp(r'\bfootwork|\bkaki\b|\bagility\b'),
  'posisi': RegExp(r'\bposisi|\bpositioning\b'),
  'mental': RegExp(r'\bmental\b'),
  'fisik': RegExp(r'\bfisik\b|\bfitness\b|\bstamina\b|\bconditioning\b'),
};
List<String> topicsFromTitle(Object? title) {
  final s = '${title ?? ''}'.toLowerCase();
  return [for (final e in _topicWords.entries) if (e.value.hasMatch(s)) e.key];
}

/// Fill the form from what /api/import read out of a Kuyy or Reclub link: the day, the venue, the host (usually
/// the coach), topics guessed from the title, and the title as the note. Returns what was filled, in words.
List<String> fillFromImport(Map<String, dynamic> f, Map<String, dynamic> d) {
  String cut(Object v, int n) => '$v'.substring(0, '$v'.length.clamp(0, n));
  final got = <String>[], act = d['activity'];
  if (act is Map && _isoDay.hasMatch('${act['date'] ?? ''}')) {
    f['held_on'] = act['date'];
    got.add(t('tanggal', 'date'));
  }
  if (d['venue'] != null && '${d['venue']}'.isNotEmpty) {
    f['place'] = cut(d['venue'], 120);
    got.add(t('tempat', 'place'));
  }
  if (d['host'] != null && '${d['host']}'.isNotEmpty) {
    f['coach'] = cut(d['host'], 80);
    got.add(t('pelatih', 'coach'));
  }
  final topics = topicsFromTitle(d['title']);
  if (topics.isNotEmpty) {
    f['topics'] = {..._strings(f['topics']), ...topics}.take(3).toList();
    got.add(t('yang dilatih', 'topics'));
  }
  if ('${d['title'] ?? ''}'.isNotEmpty && '${f['note'] ?? ''}'.trim().isEmpty) {
    f['note'] = cut(d['title'], 500);
    got.add(t('catatan', 'notes'));
  }
  return got;
}

/// What the note becomes when the form is saved, or null when nothing worth keeping was written.
/// [f]: held_on, coach, place, topics, cues (two fields), homework, target, feel, note.
Coaching? applyCoachingForm(Map<String, dynamic> f, Coaching? old, {DateTime? now}) {
  String? clip(Object? v, int n) {
    final s = '${v ?? ''}'.trim();
    return s.isEmpty ? null : s.substring(0, s.length.clamp(0, n));
  }

  final topics = _strings(f['topics']).where(tags.containsKey).toList();
  final cues = [for (final c in _strings(f['cues'])) ?clip(c, 120)];
  final homework = clip(f['homework'], 280), note = clip(f['note'], 500);
  if (topics.isEmpty && cues.isEmpty && homework == null && note == null) return null;
  final at = now ?? DateTime.now(), on = '${f['held_on'] ?? ''}';
  return {
    'id': f['id'],
    'held_on': _isoDay.hasMatch(on) ? on : _today(at),
    'coach': clip(f['coach'], 80),
    'place': clip(f['place'], 120),
    'topics': topics,
    'cues': cues,
    'homework': homework,
    'target': clip(f['target'], 280),
    'feel': feelText.containsKey(f['feel']) ? f['feel'] : null,
    'note': note,
    'pr_tries': (old?['pr_tries'] as num?)?.toInt() ?? 0,
    // Only when known: a note saved by an older app version has no list and must not wipe the web's.
    if (f.containsKey('racket_ids')) 'racket_ids': idsOf(f['racket_ids']).take(5).toList(),
    'created_at': old?['created_at'] ?? at.toUtc().toIso8601String(),
    'dirty': true,
  };
}

/// The row sent to `coach_sessions` (empty lists and texts as null, like the web app).
Map<String, dynamic> coachingRow(Coaching l) {
  final topics = topicsOf(l), cues = cuesOf(l);
  Object? orNull(Object? v) => v == null || v == '' ? null : v;
  return {
    'id': l['id'],
    'held_on': l['held_on'],
    'coach': orNull(l['coach']),
    'place': orNull(l['place']),
    'topics': topics.isEmpty ? null : topics,
    'cues': cues.isEmpty ? null : cues,
    'homework': orNull(l['homework']),
    'target': orNull(l['target']),
    'feel': orNull(l['feel']),
    'note': orNull(l['note']),
    'pr_tries': (l['pr_tries'] as num?)?.toInt() ?? 0,
    if (l.containsKey('racket_ids')) 'racket_ids': idsOf(l['racket_ids']).isEmpty ? null : idsOf(l['racket_ids']),
  };
}
