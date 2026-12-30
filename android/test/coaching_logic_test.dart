import 'package:flutter_test/flutter_test.dart';
import 'package:tennis10/coaching/coaching_logic.dart';
import 'package:tennis10/l10n.dart';

void main() {
  final now = DateTime(2026, 12, 2, 15);
  setUpAll(() => lang.value = 'id');

  test('an empty form is not saved; a filled one is trimmed and clipped', () {
    expect(applyCoachingForm({'id': 'a', 'held_on': '2026-12-01', 'coach': 'Budi', 'topics': [], 'cues': ['', ' ']}, null, now: now), isNull);
    final l = applyCoachingForm({
      'id': 'a',
      'held_on': 'bad',
      'coach': ' Budi ',
      'place': '',
      'topics': ['servis', 'nope'],
      'cues': [' lempar lebih depan ', ''],
      'homework': 'x' * 300,
      'feel': 2,
    }, null, now: now)!;
    expect(l['held_on'], '2026-12-02');
    expect(l['coach'], 'Budi');
    expect(l['place'], isNull);
    expect(l['topics'], ['servis']);
    expect(l['cues'], ['lempar lebih depan']);
    expect((l['homework'] as String).length, 280);
    expect(l['dirty'], true);
    expect(l['pr_tries'], 0);
  });

  test('editing keeps the homework count and the creation time', () {
    final old = {'id': 'a', 'held_on': '2026-12-01', 'pr_tries': 3, 'created_at': '2026-12-01T10:00:00.000Z'};
    final l = applyCoachingForm({'id': 'a', 'held_on': '2026-12-01', 'note': 'ok'}, old, now: now)!;
    expect(l['pr_tries'], 3);
    expect(l['created_at'], '2026-12-01T10:00:00.000Z');
  });

  test('the server row turns empty lists and texts into null and drops phone-only keys', () {
    final r = coachingRow({'id': 'a', 'held_on': '2026-12-01', 'topics': [], 'cues': ['x'], 'note': '', 'dirty': true, 'created_at': 'z'});
    expect(r['topics'], isNull);
    expect(r['cues'], ['x']);
    expect(r['note'], isNull);
    expect(r['pr_tries'], 0);
    expect(r.containsKey('dirty') || r.containsKey('created_at'), false);
  });

  test('focus, cue and the Beranda card come from recent sessions only', () {
    final list = sortCoachings([
      {'id': 'old', 'held_on': '2026-11-01', 'topics': ['servis'], 'cues': ['lama']},
      {'id': 'mid', 'held_on': '2026-11-15', 'topics': ['volley'], 'homework': 'shadow'},
      {'id': 'new', 'held_on': '2026-11-30', 'topics': ['error', 'backhand'], 'cues': ['putar bahu']},
    ]);
    expect(list.first['id'], 'new');
    expect(coachingFocus(list, now), 'error');
    expect(coachCue(list, 'backhand', now), 'putar bahu');
    expect(coachCue(list, 'servis', now), isNull);
    expect(fromCoach(list, now)!['id'], 'new');
    expect(fromCoach([list[1]], now)!['id'], 'mid');
    expect(fromCoach([list[2]], DateTime(2027, 1, 30)), isNull);
  });

  test('a Kuyy or Reclub activity fills the form', () {
    expect(topicsFromTitle('Serve & Volley clinic (FH/BH)'), ['servis', 'forehand', 'backhand', 'volley']);
    final f = <String, dynamic>{'topics': ['mental'], 'note': ''};
    final got = fillFromImport(f, {
      'source': 'Kuyy',
      'title': 'Backhand drill',
      'venue': 'Senayan',
      'host': 'Coach Budi',
      'activity': {'date': '2026-11-29'},
    });
    expect(got, ['tanggal', 'tempat', 'pelatih', 'yang dilatih', 'catatan']);
    expect(f['held_on'], '2026-11-29');
    expect(f['topics'], ['mental', 'backhand']);
    expect(f['note'], 'Backhand drill');
  });

  test('English: the filled fields and the feel are named in English, the keys stay', () {
    lang.value = 'en';
    addTearDown(() => lang.value = 'id');
    final f = <String, dynamic>{'topics': [], 'note': 'mine'};
    expect(fillFromImport(f, {'title': 'Backhand drill', 'venue': 'Senayan', 'activity': {'date': '2026-11-29'}}), ['date', 'place', 'topics']);
    expect(f['topics'], ['backhand']);
    expect(feelText.keys, [1, 2, 3]);
    expect(feelText[3], '🔥 Great');
  });

  test('coaching rackets: only sent when known', () {
    final known = applyCoachingForm({'id': 'n', 'held_on': '2026-12-01', 'topics': ['servis'], 'racket_ids': ['r1', 'r2']}, null)!;
    expect(coachingRow(known)['racket_ids'], ['r1', 'r2']);
    final none = applyCoachingForm({'id': 'n', 'held_on': '2026-12-01', 'topics': ['servis'], 'racket_ids': <String>[]}, null)!;
    expect(coachingRow(none).containsKey('racket_ids'), true);
    expect(coachingRow(none)['racket_ids'], null);
    // An older note edited without touching rackets: no racket_ids in the row, so the server keeps its list.
    final oldNote = applyCoachingForm({'id': 'o', 'held_on': '2026-12-01', 'topics': ['servis']}, {'id': 'o', 'pr_tries': 1})!;
    expect(coachingRow(oldNote).containsKey('racket_ids'), false);
  });
}
