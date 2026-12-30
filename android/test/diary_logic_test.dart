import 'package:flutter_test/flutter_test.dart';
import 'package:tennis10/diary/logic.dart';
import 'package:tennis10/diary/models.dart';
import 'package:tennis10/l10n.dart';

Game g(String res, [int? me, int? opp]) => Game(at: '2026-12-02T00:00:00.000Z', res: res, me: me, opp: opp);
Play play(String id, String started, {String? ended, bool dirty = false, List<Game>? games}) =>
    Play(id: id, startedAt: started, endedAt: ended, dirty: dirty, games: games);

void main() {
  setUpAll(() => lang.value = 'id');

  test('winLoss counts wins, losses and draws', () {
    expect(winLoss([g('W'), g('L'), g('W')]), (w: 2, l: 1, d: 0));
    expect(winLoss([g('W'), g('D'), g('L'), g('D')]), (w: 1, l: 1, d: 2));
    expect(winLoss([]), (w: 0, l: 0, d: 0));
  });

  test('wlText names draws only when there are some', () {
    expect(wlText((w: 3, l: 2, d: 0)), '3 menang, 2 kalah');
    expect(wlText((w: 3, l: 2, d: 1)), '3 menang, 1 seri, 2 kalah');
  });

  test('streakOf counts the latest run', () {
    expect(streakOf([]), (n: 0, res: null));
    expect(streakOf([g('L'), g('W'), g('W')]), (n: 2, res: 'W'));
    expect(streakOf([g('W'), g('L')]), (n: 1, res: 'L'));
    expect(streakOf([g('W'), g('W'), g('D')]), (n: 1, res: 'D')); // a draw ends a run of wins
  });

  test('scoreCheck: the winner has more games, a draw the same', () {
    expect(scoreCheck('W', null, null), ScoreCheck.none);
    expect(scoreCheck('W', 0, 0), ScoreCheck.none);
    expect(scoreCheck('W', 4, 4), ScoreCheck.mismatch);
    expect(scoreCheck('D', 3, 3), ScoreCheck.ok);
    expect(scoreCheck('D', 6, 4), ScoreCheck.mismatch);
    expect(scoreRes(3, 3), 'D');
    expect(scoreRes(6, 4), 'W');
    expect(scoreRes(2, 6), 'L');
    expect(scoreCheck('W', 6, 4), ScoreCheck.ok);
    expect(scoreCheck('L', 4, 6), ScoreCheck.ok);
    expect(scoreCheck('W', 4, 6), ScoreCheck.mismatch);
    expect(scoreCheck('L', 6, 4), ScoreCheck.mismatch);
  });

  test('topTags: most frequent first, ties keep first-seen order, unknown tags ignored', () {
    final items = <TagItem>[
      (good: ['servis'], bad: ['backhand', 'volley']),
      (good: ['servis', 'bogus'], bad: ['volley']),
      (good: [], bad: ['return']),
    ];
    expect(topTags(items, bad: true), [(t: 'volley', k: 2), (t: 'backhand', k: 1)]);
    expect(topTags(items, bad: true, n: 3).last, (t: 'return', k: 1));
    expect(topTags(items, bad: false), [(t: 'servis', k: 2)]);
  });

  test('tagItems reads the session note and tags on old games', () {
    final p = Play(id: 'a', startedAt: 'x', bad: ['backhand'], games: [
      Game(at: 'x', res: 'L', bad: ['backhand'], good: ['servis'])
    ]);
    expect(topTags(tagItems(p), bad: true), [(t: 'backhand', k: 2)]);
  });

  test('toScore maps the rating to 1.0–10.0', () {
    expect(toScore(800), 1.0);
    expect(toScore(1250), 5.5);
    expect(toScore(100), 1.0);
    expect(toScore(5000), 10.0);
  });

  test('fmtDelta', () {
    expect(fmtDelta(0.24), '+0.2');
    expect(fmtDelta(-0.1), '−0.1');
    expect(fmtDelta(0), '±0.0');
  });

  test('praise picks the same headline as the web app for a session id', () {
    // parseInt('4cea', 16) = 19690, even -> first choice; '4ceb' is odd -> second.
    expect(praise(4, 0, '4cea0821-0000').h, 'Sempurna! 🏆');
    expect(praise(4, 0, '4ceb0821-0000').h, 'Nggak terkalahkan hari ini! 🔥');
    expect(praise(0, 0, 'abcd').h, 'Sesi tercatat');
    expect(praise(0, 0, 'abcd', 2).h, 'Sama kuat! 🤝');
    expect(praise(2, 2, 'abcd').h, 'Seimbang! ⚖️');
    expect(praise(3, 1, '4cea').p, 'Menang 3, kalah 1. Pertahankan yang jalan, perbaiki satu hal di bawah.');
  });

  test('praise and tags follow the language, with the same keys', () {
    expect(tags['posisi']!.bad, 'Telat balik posisi');
    lang.value = 'en';
    addTearDown(() => lang.value = 'id');
    expect(praise(4, 0, '4cea0821-0000').h, 'Perfect! 🏆');
    expect(praise(3, 1, '4cea').p, 'Won 3, lost 1. Keep what worked, and fix one thing below.');
    expect(tags['posisi']!.bad, 'Slow to recover');
    expect(tags.keys, containsAll(['servis', 'posisi', 'fisik']));
  });

  test('mergeFromServer: unsaved local edits win, new server rows join, newest first', () {
    final local = [
      play('a', '2026-12-01', ended: '2026-12-01', dirty: true, games: [g('W')]),
      play('b', '2026-11-30', ended: '2026-11-30', games: [g('L')]),
    ];
    final server = [
      play('a', '2026-12-01', ended: '2026-12-01', games: []),
      play('b', '2026-11-30', ended: '2026-11-30', games: [g('W'), g('W')]),
      play('c', '2026-12-02', ended: '2026-12-02'),
    ];
    final out = mergeFromServer(local, server);
    expect(out.map((p) => p.id), ['c', 'a', 'b']);
    expect(out[1].games.length, 1); // local dirty copy kept
    expect(out[2].games.length, 2); // clean copy replaced by the server's
  });

  test('trimForPhone keeps 60 newest plus open and unsaved sessions', () {
    final many = [
      for (var i = 0; i < 70; i++) play('p$i', '2026-01-${(i + 10).toString().padLeft(3, '0')}', ended: 'x'),
      play('old-open', '2025-01-01'),
      play('old-dirty', '2025-01-02', ended: 'x', dirty: true),
    ];
    final out = trimForPhone(many);
    expect(out.length, 62);
    expect(out.map((p) => p.id), containsAll(['old-open', 'old-dirty']));
  });

  test('rackets: racket_ids, else the older racket_id; both written back', () {
    expect(Play.fromJson({'id': 'a', 'started_at': 's', 'racket_id': 'x'}).racketIds, ['x']);
    final p = Play.fromJson({'id': 'a', 'started_at': 's', 'racket_id': 'x', 'racket_ids': ['y', 'x']});
    expect(p.racketIds, ['y', 'x']);
    expect(p.toRow()['racket_id'], 'y');
    expect(p.toRow()['racket_ids'], ['y', 'x']);
    final ids = <String>[];
    for (final id in ['1', '2', '3', '4', '5', '6']) {
      toggleId(ids, id);
    }
    expect(ids, ['1', '2', '3', '4', '5']); // at most 5
    toggleId(ids, '2');
    expect(ids, ['1', '3', '4', '5']);
  });

  test('a copy saved before racket_ids never sends a racket list, so the web picks stay', () {
    final old = Play.fromJson({'id': 'a', 'started_at': 's', 'racket_id': 'x', 'dirty': true});
    expect(old.racketsKnown, false);
    expect(old.toRow().containsKey('racket_ids'), false);
    expect(old.toRow()['racket_id'], 'x'); // the same as the older app sent
    // After a round trip through the phone's storage it is still unknown.
    expect(Play.fromJson(old.toLocal()).toRow().containsKey('racket_ids'), false);
    // Read from the server (racket_ids selected, even when null): known.
    final server = Play.fromJson({'id': 'a', 'started_at': 's', 'racket_id': null, 'racket_ids': null});
    expect(server.toRow()['racket_ids'], null);
    expect(server.toRow().containsKey('racket_ids'), true);
    // A new session started on this phone: known.
    expect(Play(id: 'b', startedAt: 's').toRow().containsKey('racket_ids'), true);
  });

  test('Play row matches what the web app sends', () {
    final p = Play.fromJson({
      'id': 'a', 'started_at': 's', 'ended_at': null, 'place': '', 'format': 'weird', 'lesson': '',
      'games': [
        {'at': 't', 'res': 'W', 'me': 6, 'opp': 4, 'note': 'old note', 'good': ['servis']},
        {'at': 't', 'res': 'L', 'me': null, 'opp': null},
        {'at': 't', 'res': 'D', 'me': 3, 'opp': 3},
        {'at': 't', 'res': '?', 'me': null, 'opp': null},
      ],
      'good': null, 'bad': ['backhand'], 'dirty': true,
    });
    expect(p.dirty, true);
    expect(p.games[0].scoreText, '6-4');
    expect(p.games[1].scoreText, '');
    expect(p.toRow(), {
      'id': 'a', 'started_at': 's', 'ended_at': null, 'place': null,
      'games': [
        {'at': 't', 'res': 'W', 'me': 6, 'opp': 4, 'good': ['servis'], 'note': 'old note'},
        {'at': 't', 'res': 'L', 'me': null, 'opp': null},
        {'at': 't', 'res': 'D', 'me': 3, 'opp': 3},
        {'at': 't', 'res': 'L', 'me': null, 'opp': null},
      ],
      'lesson': null, 'format': 'single', 'good': null, 'bad': ['backhand'], 'racket_id': null,
    });
    expect(p.toRow().containsKey('dirty'), false);
    expect(p.toLocal()['dirty'], true);
  });
}
