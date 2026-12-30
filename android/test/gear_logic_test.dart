import 'package:flutter_test/flutter_test.dart';
import 'package:tennis10/gear/gear_logic.dart';
import 'package:tennis10/l10n.dart';

void main() {
  final now = DateTime(2026, 12, 2, 12);
  setUpAll(() => lang.value = 'id');

  test('texts: gauge, tension, string, numbers', () {
    expect(gaugeText('1.25'), '16L / 1.25 mm');
    expect(gaugeText('1.28'), '1.28 mm');
    expect(gaugeText(null), '');
    expect(fmtNum(23), '23');
    expect(fmtNum(23.5), '23,5');
    expect(tensionText({'tension_main': 23.5, 'tension_cross': 22, 'tension_unit': 'kg'}), '23,5/22 kg');
    expect(tensionText({'tension_main': 52, 'tension_cross': 52, 'tension_unit': 'lbs'}), '52 lbs');
    expect(tensionText({}), '');
    expect(stringText({'string_name': 'ALU Power', 'cross_name': 'NXT'}), 'ALU Power / NXT');
    expect(agoText(0), 'hari ini');
    expect(agoText(20), '2 minggu lalu');
    expect(agoText(90), '3 bulan lalu');
  });

  test('English: a decimal point, English words, the same stored values', () {
    lang.value = 'en';
    addTearDown(() => lang.value = 'id');
    expect(fmtNum(23.5), '23.5');
    expect(tensionText({'tension_main': 23.5, 'tension_cross': 22, 'tension_unit': 'kg'}), '23.5/22 kg');
    expect(agoText(0), 'today');
    expect(agoText(1), '1 day ago');
    expect(agoText(20), '2 weeks ago');
    expect(stringType['multi'], 'Multifilament');
    expect(wearMessage('ok'), 'Strings are still fresh');
    expect(convertTension('51', 'kg'), '23');
    expect(parseTension('23,4'), 23.5);
  });

  test('life and type: a poly with another string is a hybrid', () {
    expect(lifeOf({'string_type': 'poly'}), (h: 20, w: 6));
    expect(lifeOf({'string_type': 'poly', 'cross_name': 'NXT', 'cross_type': 'multi'}), (h: 25, w: 8));
    expect(lifeOf({'string_type': 'gut'}), (h: 40, w: 12));
    expect(typeLabel({'string_type': 'poly', 'cross_name': 'NXT', 'cross_type': 'multi'}), 'Hybrid (Poly / Multifilamen)');
    expect(typeLabel({'string_type': 'syn'}), 'Synthetic gut');
  });

  test('wear: hours from weeks × hours per week, or the weeks alone, whichever is further', () {
    expect(wearOf({}, 4, now: now), null);
    // 14 days, 4 h/week -> 8 h of 20 (40%); 2 of 6 weeks (33%) -> ok
    var w = wearOf({'string_type': 'poly', 'strung_on': '2026-11-18'}, 4, now: now)!;
    expect((w.hrs, w.days, w.level), (8, 14, 'ok'));
    // 35 days, 2 h/week -> 10 h (50%); 5 of 6 weeks (83%) -> amber
    w = wearOf({'string_type': 'poly', 'strung_on': '2026-10-28'}, 2, now: now)!;
    expect(w.level, 'amber');
    // 28 days, 8 h/week -> 32 h of 20 -> red
    w = wearOf({'string_type': 'poly', 'strung_on': '2026-11-04'}, 8, now: now)!;
    expect((w.hrs, w.level), (32, 'red'));
  });

  test('racket share: sessions that name rackets since stringing, split between their rackets', () {
    final r = {'id': 'a', 'strung_on': '2026-11-18'};
    // Nothing names a racket yet: all of the play counts.
    expect(racketShare(r, []), (share: 1.0, sessions: 0));
    expect(racketShare(r, [(ids: <String>[], day: '2026-11-20')]), (share: 1.0, sessions: 0));
    // A two-racket session counts half; one without this racket counts nothing; before stringing is ignored.
    final sh = racketShare(r, [
      (ids: ['a', 'b'], day: '2026-11-20'),
      (ids: ['a'], day: '2026-11-21'),
      (ids: ['b'], day: '2026-11-22'),
      (ids: ['a'], day: '2026-11-10'),
    ]);
    expect(sh.sessions, 3);
    expect(sh.share, closeTo(0.5, 1e-9));
    // Hours are shared out the same way: 14 days × 4 h/week = 8 h, half of it here.
    final w = wearOf({...r, 'string_type': 'poly'}, 4, now: now, uses: [(ids: ['a', 'b'], day: '2026-11-20')])!;
    expect((w.hrs, w.share, w.sessions), (4, 0.5, 1));
  });

  test('catalog search: words in any order, exact numbers, unit words ignored', () {
    final list = [
      {'id': 'a', 'brand': 'Wilson', 'model': 'Blade 98 v9', 'year': 2024, 'head': 98, 'weight': 305, 'pattern': '16x19'},
      {'id': 'b', 'brand': 'Wilson', 'model': 'Blade 100 v9', 'year': 2024, 'head': 100, 'weight': 300, 'pattern': '16x19'},
      {'id': 'c', 'brand': 'Head', 'model': 'Speed Pro', 'year': 2024, 'head': 100, 'weight': 310, 'pattern': '18x20'},
    ];
    expect(catSearch(list, 'blade 98').map((x) => x['id']), ['a']);
    expect(catSearch(list, 'raket BLADE').map((x) => x['id']), ['a', 'b']);
    expect(catSearch(list, 'speed pro 310 g').map((x) => x['id']), ['c']);
    expect(catSearch(list, '100 inch').map((x) => x['id']), ['b', 'c']);
    expect(catSearch(list, '18x20').map((x) => x['id']), ['c']);
    expect(catSearch(list, '  '), isEmpty);
  });

  test('tension: parse, round to the half, convert', () {
    expect(parseTension('23,4'), 23.5);
    expect(parseTension('2'), null);
    expect(parseTension(''), null);
    expect(convertTension('23', 'lbs'), '51');
    expect(convertTension('51', 'kg'), '23');
    expect(convertTension('', 'kg'), '');
  });

  test('saving a new racket', () {
    final r = applyGearForm({
      'id': 'x', 'mode': 'new', 'model_id': 'wilson-blade', 'name': 'Wilson Blade 98 (2024)', 'nickname': '  Utama ',
      'string_id': null, 'string_name': 'ALU Power', 'string_type': null, 'cross_id': 'zzz', 'cross_name': 'NXT', 'cross_type': 'multi',
      'hybrid': false, 'gauge': '1.25', 'tension_unit': 'kg', 'tension_main': '23', 'tension_cross': '', 'strung_on': '2026-11-30',
    }, null, now: now);
    expect(r['name'], 'Wilson Blade 98 (2024)');
    expect(r['nickname'], 'Utama');
    expect(r['string_type'], 'poly'); // typed string defaults to poly
    expect(r['cross_name'], null); // not hybrid: the cross is dropped
    expect(r['tension_main'], 23.0);
    expect(r['tension_cross'], 23.0); // empty cross = same as main
    expect(r['strung_on'], '2026-11-30');
    expect(r['restrings'], isEmpty);
    expect(r['dirty'], true);
  });

  test('a new string moves the old one to the history and keeps the racket', () {
    final old = <String, dynamic>{
      'id': 'x', 'name': 'Blade', 'nickname': null, 'model_id': 'm', 'string_name': 'ALU Power', 'string_type': 'poly',
      'tension_main': 23, 'tension_cross': 23, 'tension_unit': 'kg', 'strung_on': '2026-10-01', 'restrings': [], 'created_at': 'c',
    };
    final r = applyGearForm({
      'id': 'x', 'mode': 'string', 'name': 'ignored', 'string_id': 'rpm', 'string_name': 'RPM Blast', 'string_type': 'poly',
      'hybrid': false, 'gauge': null, 'tension_unit': 'kg', 'tension_main': '24', 'tension_cross': '', 'strung_on': '2026-12-02',
    }, old, now: now);
    expect(r['name'], 'Blade');
    expect(r['string_name'], 'RPM Blast');
    final h = (r['restrings'] as List).single as Map;
    expect((h['string_name'], h['strung_on'], h['until']), ('ALU Power', '2026-10-01', '2026-12-02'));
    expect(old['restrings'], isEmpty); // the stored racket is not changed until saved
  });
}
