import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:tennis10/l10n.dart';
import 'package:tennis10/mabar/logic.dart';
import 'package:tennis10/mabar/model.dart';

MSession session(int n, {int courts = 1, String format = 'doubles', String mode = 'americano'}) => MSession(
    players: [for (var i = 0; i < n; i++) MPlayer(id: 'p$i', name: 'Player $i')])
  ..courts = courts
  ..format = format
  ..mode = mode;

MRound round(List<(List<String>, List<String>, int?, int?)> ms, {List<String> sitting = const [], String mode = 'americano'}) => MRound(
    mode: mode, matches: [for (final (a, b, sa, sb) in ms) MMatch(a: a, b: b, sa: sa, sb: sb)], sitting: [...sitting]);

/// Plays [n] generated rounds, giving team a the win 6-3 each time.
void play(MSession s, int n, Random rnd, {bool score = true}) {
  for (var i = 0; i < n; i++) {
    final plan = planRound(s, rnd)!;
    s.rounds.add(makeRound(s, plan.pairs, plan.sitting));
    if (score) {
      for (final m in s.rounds.last.matches) {
        m
          ..sa = 6
          ..sb = 3;
      }
    }
  }
}

void main() {
  test('pairKey is the same both ways', () {
    expect(pairKey('b', 'a'), pairKey('a', 'b'));
    expect(pairKey('a', 'b'), 'a|b');
  });

  test('plural and labels', () {
    expect(plural(1, 'court'), '1 court');
    expect(plural(2, 'match'), '2 matches');
    expect(plural(0, 'round'), '0 rounds');
    expect(roundLabel(round([(['a'], ['b'], null, null)], mode: 'mexicano')), 'Competitive singles');
    expect(roundLabel(round([(['a', 'b'], ['c', 'd'], null, null)])..manual = true), 'Social · picked');
    expect(pinText('123456'), '123 456');
  });

  test('computeStats counts games, results, partners, opponents and sitting out', () {
    final s = session(5);
    s.rounds = [
      round([(['p0', 'p1'], ['p2', 'p3'], 6, 2)], sitting: ['p4']),
      round([(['p0', 'p4'], ['p1', 'p2'], 3, 3)], sitting: ['p3']),
      round([(['p0', 'p1'], ['p3', 'p4'], null, null)], sitting: ['p2']),
    ];
    final st = computeStats(s.players, s.rounds);
    final p0 = st.of('p0');
    expect([p0.pts, p0.played, p0.scored, p0.w, p0.d, p0.l, p0.diff, p0.sat, p0.last], [9, 3, 2, 1, 1, 0, 4, 0, 2]);
    expect(p0.avg, 4.5);
    final p3 = st.of('p3');
    expect([p3.pts, p3.played, p3.scored, p3.l, p3.diff, p3.sat], [2, 2, 1, 1, -4, 1]);
    expect(st.partners[pairKey('p0', 'p1')], 2);
    expect(st.opps[pairKey('p0', 'p2')], 2);
    expect(st.of('nobody').avg, 0);
  });

  test('social doubles: 8 players on 2 courts all get a new partner each round for 7 rounds', () {
    final s = session(8, courts: 2), rnd = Random(1);
    play(s, 7, rnd);
    final st = computeStats(s.players, s.rounds);
    expect(st.partners.length, 28); // every possible pair partnered exactly once
    expect(st.partners.values.every((v) => v == 1), true);
    expect(s.rounds.every((r) => r.sitting.isEmpty && r.matches.length == 2), true);
  });

  test('sitting out rotates: fewest games play first, then whoever waited longest', () {
    final s = session(5), rnd = Random(2);
    play(s, 5, rnd);
    final st = computeStats(s.players, s.rounds);
    for (final p in s.players) {
      expect(st.of(p.id).sat, 1, reason: '${p.name} sits out exactly once in 5 rounds');
      expect(st.of(p.id).played, 4);
    }
    // Every round has 4 different players on court and the fifth sitting.
    for (final r in s.rounds) {
      expect({...r.matches.first.a, ...r.matches.first.b, ...r.sitting}.length, 5);
    }
  });

  test('switched-off players are never drawn, and too few players gives no round', () {
    final s = session(6), rnd = Random(3);
    s.players[5].active = false;
    play(s, 4, rnd);
    expect(playedIds(s.rounds).contains('p5'), false);
    for (final p in s.players.skip(2)) {
      p.active = false;
    }
    expect(planRound(s, rnd), isNull);
    expect(courtsFor(session(9, courts: 3)), 2);
    expect(courtsFor(session(9, courts: 3, format: 'singles')), 3);
  });

  test('social singles spreads opponents: 4 players meet everyone in 3 rounds', () {
    final s = session(4, courts: 2, format: 'singles'), rnd = Random(4);
    play(s, 3, rnd);
    final st = computeStats(s.players, s.rounds);
    expect(st.opps.length, 6);
    expect(st.opps.values.every((v) => v == 1), true);
    expect(s.rounds.first.format, 'singles');
  });

  test('competitive doubles seeds by standings: 1st & 4th against 2nd & 3rd', () {
    final s = session(4, mode: 'mexicano'), rnd = Random(5);
    // Averages after these rounds: p0 6, p1 4.5, p2 3.5, p3 1.
    s.rounds = [
      round([(['p0', 'p1'], ['p2', 'p3'], 6, 1)]),
      round([(['p0', 'p2'], ['p1', 'p3'], 6, 1)]),
      round([(['p1', 'p2'], ['p0', 'p3'], 6, 6)]),
    ];
    // p0&p3 have partnered once, p1&p2 once: option 1&4 v 2&3 costs 0 + 2*2 = 4; 1&3 v 2&4 costs 1 + 2*2; so 1&4.
    final plan = planRound(s, rnd)!;
    final teams = [plan.pairs.single.a.toSet(), plan.pairs.single.b.toSet()];
    expect(teams, containsAll([{'p0', 'p3'}, {'p1', 'p2'}]));
  });

  test('competitive falls back to social while there are no scores', () {
    final s = session(8, courts: 2, mode: 'mexicano'), rnd = Random(6);
    play(s, 3, rnd, score: false);
    final st = computeStats(s.players, s.rounds);
    expect(st.partners.values.every((v) => v == 1), true);
  });

  test('competitive singles: top two meet, unless they have met much more than the next pairing', () {
    final s = session(4, courts: 2, format: 'singles', mode: 'mexicano'), rnd = Random(7);
    s.rounds = [
      round([(['p0'], ['p3'], 6, 0), (['p1'], ['p2'], 6, 4)])
    ];
    var plan = planRound(s, rnd)!;
    expect({...plan.pairs[0].a, ...plan.pairs[0].b}, {'p0', 'p1'});
    // p0 and p1 have now met three times and p0 has never met p2: p0 plays p2 instead.
    s.rounds.addAll([
      for (var i = 0; i < 3; i++) round([(['p0'], ['p1'], 6, 5), (['p2'], ['p3'], 6, 5)])
    ]);
    plan = planRound(s, rnd)!;
    expect({...plan.pairs[0].a, ...plan.pairs[0].b}, {'p0', 'p2'});
  });

  test('picking by hand: fill, validate and build the round', () {
    final s = session(6), rnd = Random(8), slots = newSlots(s)!;
    expect(slots, [
      [null, null, null, null]
    ]);
    expect(manualRound(s, slots).error, 'Put players on a court first');
    expect(manualPick(slots, 'p4'), true);
    expect(manualRound(s, slots).error, startsWith('Fill every spot'));
    manualFill(s, slots, rnd);
    expect(slots.single.contains(null), false);
    expect(slots.single.first, 'p4');
    expect(manualPick(slots, 'p5'), false);
    final r = manualRound(s, slots);
    expect(r.error, isNull);
    expect(r.pairs!.single.a.length, 2);
    expect(r.sitting.length, 2);
    final rd = makeRound(s, r.pairs!, r.sitting, manual: true);
    expect(rd.manual, true);
    expect(rd.toJson()['manual'], true);
  });

  test('swap: with the bench, with another court, and switching off', () {
    final s = session(9, courts: 2);
    s.rounds = [
      round([(['p0', 'p1'], ['p2', 'p3'], null, null), (['p4', 'p5'], ['p6', 'p7'], null, null)], sitting: ['p8'])
    ];
    expect(swapPlayers(s, 0, 0, 'a', 0, 'p8'), 'Player 8 in, Player 0 sits this round');
    expect(s.rounds[0].matches[0].a, ['p8', 'p1']);
    expect(s.rounds[0].sitting, ['p0']);
    expect(swapPlayers(s, 0, 0, 'b', 1, 'p4'), 'Player 3 and Player 4 swapped');
    expect(s.rounds[0].matches[0].b, ['p2', 'p4']);
    expect(s.rounds[0].matches[1].a, ['p3', 'p5']);
    swapPlayers(s, 0, 1, 'b', 0, 'p0', off: true);
    expect(s.byId('p6')!.active, false);
    expect(s.rounds[0].sitting, ['p6']);
  });

  test('parseList cleans a WhatsApp list', () {
    expect(parseList('1. Andi ✅\n2) Budi ✅\n- Citra\n\n• andi\n  3.  Dewi   Sari '), ['Andi', 'Budi', 'Citra', 'Dewi Sari']);
    expect(parseList('Andi, Budi,Citra'), ['Andi', 'Budi', 'Citra']);
    expect(parseList('   '), isEmpty);
  });

  test('applyNames: listed play, missing are dropped unless they played, new names join', () {
    final s = session(4), rnd = Random(9);
    s.rounds = [
      round([(['p0', 'p1'], ['p2', 'p3'], 6, 2)])
    ];
    s.players.add(MPlayer(id: 'x', name: 'Never Played'));
    applyNames(s, ['player 0', 'Player 1', 'Eko'], rnd);
    expect(s.players.map((p) => p.name), ['Player 0', 'Player 1', 'Player 2', 'Player 3', 'Eko']);
    expect(s.players.map((p) => p.active), [true, true, false, false, true]);
  });

  test('nameTaken matches names and former names, ignoring case', () {
    final s = session(2);
    s.players[1].aka = ['Bud'];
    expect(nameTaken(s, ' player 0 ')!.id, 'p0');
    expect(nameTaken(s, 'bud')!.id, 'p1');
    expect(nameTaken(s, 'Player 0', except: 'p0'), isNull);
  });

  test('dedupeRoster merges copies that never played and renames ones that did', () {
    final s = MSession(players: [
      MPlayer(id: 'a', name: 'Andi', active: false),
      MPlayer(id: 'b', name: 'andi'),
      MPlayer(id: 'c', name: 'Budi'),
    ]);
    expect(dedupeRoster(s), true);
    expect(s.players.map((p) => p.id), ['a', 'c']);
    expect(s.players.first.active, true);
    expect(dedupeRoster(s), false);

    final t = MSession(players: [MPlayer(id: 'a', name: 'Andi'), MPlayer(id: 'b', name: 'Andi'), MPlayer(id: 'c', name: 'C'), MPlayer(id: 'd', name: 'D')]);
    t.rounds = [
      round([(['a', 'b'], ['c', 'd'], 1, 2)])
    ];
    dedupeRoster(t);
    expect(t.players.map((p) => p.name), ['Andi', 'Andi (2)', 'C', 'D']);
  });

  test('standings: by total games or by average, ties by difference then wins', () {
    final s = session(5);
    s.rounds = [
      round([(['p0', 'p1'], ['p2', 'p3'], 6, 2)], sitting: ['p4']),
      round([(['p0', 'p4'], ['p1', 'p2'], 6, 5)], sitting: ['p3']),
    ];
    // Totals: p0 12, p1 11, p2 7, p4 6, p3 2. Averages: p0 6, p4 6, p1 5.5, p2 3.5, p3 2.
    expect(standingsRows(s.players, s.rounds).map((r) => r.id), ['p0', 'p1', 'p2', 'p4', 'p3']);
    expect(standingsRows(s.players, s.rounds, sort: 'avg').map((r) => r.id), ['p0', 'p4', 'p1', 'p2', 'p3']);
    // Someone switched off who never played is left out; someone switched off who played stays.
    s.players.add(MPlayer(id: 'new', name: 'New', active: false));
    s.players[4].active = false;
    expect(standingsRows(s.players, s.rounds).map((r) => r.id), isNot(contains('new')));
    expect(standingsRows(s.players, s.rounds).map((r) => r.id), contains('p4'));
  });

  test('finishing drops unscored matches and empty rounds', () {
    final rounds = [
      round([(['p0', 'p1'], ['p2', 'p3'], 6, 2), (['p4', 'p5'], ['p6', 'p7'], null, null)]),
      round([(['p0', 'p2'], ['p1', 'p3'], 4, null)]),
    ];
    expect(unscoredCount(rounds), 2);
    final kept = scoredOnly(rounds);
    expect(kept.length, 1);
    expect(kept.single.matches.length, 1);
  });

  test('texts to copy', () {
    final s = session(5)..title = 'Friday Open';
    s.rounds = [
      round([(['p0', 'p1'], ['p2', 'p3'], 6, 2)], sitting: ['p4'])
    ];
    expect(roundText(s, 0), '🎾 Friday Open · Round 1 (Social)\nCourt 1: Player 0 & Player 1 vs Player 2 & Player 3  6-2\nSitting out: Player 4');
    final lines = standingsText(s.title, s.players, s.rounds, finalResult: true).split('\n');
    expect(lines.first, '🏆 Friday Open · Final standings after 1 round');
    expect(lines[1], '1. Player 0: 6 games, avg 6.0 (1W 0L, 1 played)');
  });

  test('session JSON keeps the web app shape and survives a round trip', () {
    final web = {
      'players': [
        {'id': 'abc1234', 'name': 'Andi', 'active': true, 'pid': '11111111-1111-1111-1111-111111111111', 'linked': true, 'aka': ['Andy'], 'photo': 'https://x/y.jpg'},
        {'id': 'def5678', 'name': 'Budi', 'active': false},
      ],
      'courts': 2, 'mode': 'mexicano', 'format': 'singles', 'total': 0, 'tab': 'rounds', 'sort': 'avg',
      'rounds': [
        {'mode': 'mexicano', 'manual': true, 'matches': [{'a': ['abc1234'], 'b': ['def5678'], 'sa': 6, 'sb': null}], 'sitting': []}
      ],
      'title': 'Open', 'sessionId': 'sid', 'owner': 'uid', 'playedOn': '2026-12-02', 'finishedAt': null, 'pin': '123456',
      'venue': 'Senayan', 'startsAt': null, 'notified': null, 'changedAt': '2026-12-02T01:00:00.000Z', 'activity': null,
    };
    final s = MSession.fromJson(jsonDecode(jsonEncode(web)) as Map<String, dynamic>);
    expect(s.players.first.aka, ['Andy']);
    expect(s.rounds.single.matches.single.hasScore, false);
    expect(s.rounds.single.format, 'singles');
    expect(jsonDecode(jsonEncode(s.toJson())), web);
    // Bad scores from another host's data become "no score".
    expect(MMatch.fromJson({'a': [1], 'b': ['x'], 'sa': -1, 'sb': 2.5}).toJson(), {'a': ['1'], 'b': ['x'], 'sa': null, 'sb': null});
  });

  test('default session: four different fun players', () {
    final s = defaultSession(Random(10));
    expect(s.players.length, 4);
    expect(s.players.map((p) => p.name).toSet().length, 4);
    expect(s.players.every((p) => funPlayers.contains(p.name) && p.active), true);
    expect(funPlayer(funPlayers, Random(1)), 'Player 29');
    expect(funName(Random(11)), isNotEmpty);
  });

  test("following a game: the player's spot each round", () {
    Game g(List<Map<String, dynamic>> rounds, {bool finished = false}) => Game.fromJson({
          'pin': '123456', 'title': 'Open', 'mode': 'americano', 'finished': finished, 'updated_at': 't',
          'players': [
            for (final id in ['a', 'b', 'c', 'd', 'e']) {'id': id, 'name': id.toUpperCase(), 'photo': 'http://insecure', 'mine': id == 'a', 'claimable': id == 'b'}
          ],
          'rounds': rounds,
        });
    final r1 = {
      'mode': 'americano',
      'matches': [{'a': ['a', 'b'], 'b': ['c', 'd'], 'sa': 4, 'sb': 2}],
      'sitting': ['e']
    };
    expect(spotOf(g([]), 'a').kind, 'waiting');
    final playing = spotOf(g([r1]), 'c');
    expect([playing.kind, playing.court, playing.mine, playing.theirs, playing.my, playing.their], ['playing', 1, ['c', 'd'], ['a', 'b'], 2, 4]);
    expect(spotOf(g([r1]), 'e').kind, 'sitting');
    expect(spotOf(g([r1]), 'zzz').kind, 'out');
    expect(spotOf(g([r1], finished: true), 'a').kind, 'finished');
    expect(spotTitle(g([r1]), playing), "Round 1 · Court 1: you're on!");
    // A new score alone is not a change of spot; a new court is.
    final r1b = {...r1, 'matches': [{'a': ['a', 'b'], 'b': ['c', 'd'], 'sa': 6, 'sb': 2}]};
    expect(spotSig(g([r1b]), 'a'), spotSig(g([r1]), 'a'));
    expect(spotSig(g([r1, r1]), 'a'), isNot(spotSig(g([r1]), 'a')));
    final game = g([r1]);
    expect(game.flags['a']!.mine, true);
    expect(game.flags['b']!.claimable, true);
    expect(game.photo('a'), isNull); // only https photos are shown
    expect(game.name('nobody'), '?');
  });

  test('Indonesian: the texts from logic follow the chosen language', () {
    lang.value = 'id';
    addTearDown(() => lang.value = 'en');
    final s = session(5)..title = 'Minggu Pagi';
    expect(manualRound(s, newSlots(s)!).error, 'Taruh pemain di lapangan dulu');
    s.rounds.add(round([(['p0', 'p1'], ['p2', 'p3'], 6, 3)], sitting: ['p4']));
    expect(roundText(s, 0), '🎾 Minggu Pagi · Ronde 1 (Social)\nLapangan 1: Player 0 & Player 1 vs Player 2 & Player 3  6-3\nIstirahat: Player 4');
    final lines = standingsText(null, s.players, s.rounds, finalResult: true).split('\n');
    expect(lines.first, '🏆 Klasemen akhir setelah 1 ronde');
    expect(lines[1], '1. Player 0: 6 game, rata-rata 6.0 (1M 0K, 1 match)');
    expect(count(2, 'ronde', 'round'), '2 ronde');
    lang.value = 'en';
    expect(count(2, 'ronde', 'round'), '2 rounds');
    expect(roundText(s, 0).split('\n').last, 'Sitting out: Player 4');
  });

  test('today is the local date', () {
    expect(today(DateTime(2026, 3, 5, 23, 59)), '2026-03-05');
  });
}
