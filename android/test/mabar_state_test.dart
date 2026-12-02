// The mixer's state without a server: saving in the web app's shape, closing an idle session, the log's list,
// and the screen a player sees while following a game.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tennis10/app_state.dart';
import 'package:tennis10/mabar/join_view.dart';
import 'package:tennis10/mabar/logic.dart';
import 'package:tennis10/mabar/mabar_state.dart';
import 'package:tennis10/theme.dart';

Map<String, dynamic> open({required String changedAt, bool scored = true}) => {
      'players': [
        for (final n in ['a', 'b', 'c', 'd']) {'id': n, 'name': n.toUpperCase(), 'active': n != 'd'}
      ],
      'courts': 1, 'mode': 'americano', 'format': 'doubles', 'total': 0, 'tab': 'rounds', 'sort': 'pts', 'title': 'Old Open',
      'playedOn': '2026-11-20', 'changedAt': changedAt,
      'rounds': [
        {'mode': 'americano', 'matches': [{'a': ['a', 'b'], 'b': ['c', 'd'], 'sa': scored ? 6 : null, 'sb': scored ? 2 : null}], 'sitting': []}
      ],
    };

Future<MabarState> start(Map<String, Object> prefs) async {
  SharedPreferences.setMockInitialValues(prefs);
  final st = MabarState(AppState(await SharedPreferences.getInstance()));
  await st.load();
  return st;
}

void main() {
  test('a session idle for 3 days closes itself and keeps its results', () async {
    final old = DateTime.now().toUtc().subtract(const Duration(days: 3, hours: 1)).toIso8601String();
    final st = await start({mabarKey: jsonEncode(open(changedAt: old))});
    expect(st.s.rounds, isEmpty);
    expect(st.s.autoClosed, {'title': 'Old Open', 'rounds': 1, 'on': today()});
    expect(st.s.last!.title, 'Old Open');
    expect(st.s.last!.playedOn, '2026-11-20');
    expect(st.s.last!.rounds.length, 1);
    expect(st.s.players.every((p) => p.active), true);
    expect(st.s.tab, 'players');
    final saved = jsonDecode((await SharedPreferences.getInstance()).getString(mabarKey)!) as Map;
    expect(saved['autoClosed']['rounds'], 1);
    st.dismissClosed();
    expect(st.s.autoClosed, isNull);
  });

  test('an idle session with no scores closes with nothing saved; a fresh one stays open', () async {
    final old = DateTime.now().toUtc().subtract(const Duration(days: 4)).toIso8601String();
    var st = await start({mabarKey: jsonEncode(open(changedAt: old, scored: false))});
    expect(st.s.rounds, isEmpty);
    expect(st.s.autoClosed!['rounds'], 0);
    expect(st.s.last, isNull);

    final recent = DateTime.now().toUtc().subtract(const Duration(days: 2, hours: 23)).toIso8601String();
    st = await start({mabarKey: jsonEncode(open(changedAt: recent))});
    expect(st.s.rounds.length, 1);
    expect(st.s.autoClosed, isNull);
    expect(st.s.changedAt, recent);
    // A new score counts as a change; switching the tab does not.
    st.goTab('standings');
    expect(st.s.changedAt, recent);
    st.s.rounds.first.matches.first.sa = 5;
    st.save();
    expect(st.s.changedAt, isNot(recent));
  });

  test('rounds: generate, reshuffle only while unscored, undo, finish offline', () async {
    final st = await start({});
    expect(st.s.players.length, 4);
    expect(st.nextRound(), isNull);
    expect(st.s.title, isNotNull);
    expect(st.s.tab, 'rounds');
    st.s.players.first.active = false;
    expect(st.nextRound(), 'Need at least 4 available players.');
    expect(st.startManual(), 'Need at least 4 available players.');
    st.s.players.first.active = true;
    expect(st.reshuffle(), isNull);
    expect(st.s.rounds.length, 1);
    final m = st.s.rounds.first.matches.first
      ..sa = 6
      ..sb = 4;
    final before = [...m.a, ...m.b];
    st.reshuffle();
    expect([...st.s.rounds.first.matches.first.a, ...st.s.rounds.first.matches.first.b], before);
    st.nextRound();
    st.undoRound();
    expect(st.s.rounds.length, 1);
    expect(await st.finish(), endsWith('finished'));
    expect(st.s.rounds, isEmpty);
    expect(st.s.tab, 'results');
    expect(st.s.last!.id, isNull);
    expect(st.s.last!.rounds.single.matches.single.sa, 6);
  });

  test('join takes a 6-digit PIN, with or without the space', () async {
    final st = await start({});
    expect(st.join('12 345'), false);
    expect(st.join('012345'), false);
    expect(st.join('123 456'), true);
    expect(st.followPin, '123456');
    final saved = jsonDecode((await SharedPreferences.getInstance()).getString(followKey)!) as Map;
    expect(saved['pin'], '123456');
    st.leaveGame();
    expect((await SharedPreferences.getInstance()).getString(followKey), isNull);
  });

  test('the log lists hosted sessions with my games in them, then games hosted by others, newest first', () async {
    final st = await start({});
    st.sessionLog = [
      {'id': 's1', 'played_on': '2026-11-01', 'title': 'Mine', 'mode': 'americano', 'players': [], 'rounds': [], 'finished_at': 'x'},
      {'id': 's2', 'played_on': '2026-11-20', 'title': null, 'mode': 'mexicano', 'players': [], 'rounds': []},
    ];
    st.myMatches = [
      {'session_id': 's1', 'played_on': '2026-11-01', 'host': null, 'before': 4.0, 'after': 4.2, 'matches': [{'mine': 6, 'theirs': 2, 'partners': ['B'], 'opponents': ['C', 'D']}]},
      {'session_id': 'x9', 'played_on': '2026-11-10', 'host': 'Rina', 'title': 'Hers', 'mode': 'americano', 'matches': []},
      {'session_id': 'x8', 'played_on': '2026-11-11', 'host': null, 'matches': []}, // not hosted by anyone known: left out
    ];
    final items = st.logItems;
    expect(items.map((i) => i.id), ['s2', 'x9', 's1']);
    expect(items[1].own, isNull);
    expect(items[2].matches.single['opponents'], ['C', 'D']);
    expect(items[2].title, 'Mine');
  });

  testWidgets('following a game: pick your name, then see your court and standings', (t) async {
    await t.binding.setSurfaceSize(const Size(360, 1400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final st = MabarState(AppState(await SharedPreferences.getInstance()));
    await st.load();
    st.followPin = '123456';
    Game game({bool finished = false, bool claimable = true}) => Game.fromJson({
          'pin': '123456', 'title': 'Sunday Social', 'host': 'Rina', 'venue': 'Senayan', 'played_on': '2026-12-06', 'finished': finished,
          'players': [
            for (final n in ['Ana', 'Budi', 'Citra', 'Dewi', 'Eko']) {'id': n, 'name': n, 'claimable': claimable && n == 'Ana', 'mine': !claimable && n == 'Ana'}
          ],
          'rounds': [
            {'mode': 'americano', 'matches': [{'a': ['Ana', 'Budi'], 'b': ['Citra', 'Dewi'], 'sa': 6, 'sb': 3}], 'sitting': ['Eko']},
            {'mode': 'americano', 'matches': [{'a': ['Ana', 'Eko'], 'b': ['Budi', 'Citra'], 'sa': null, 'sb': null}], 'sitting': ['Dewi']},
          ],
        });
    st.game = game();
    await t.pumpWidget(MaterialApp(
        theme: appTheme(Brightness.light),
        home: Scaffold(body: ListenableBuilder(listenable: st, builder: (_, _) => ListView(padding: const EdgeInsets.all(16), children: [JoinView(st)])))));
    await t.pumpAndSettle();
    expect(find.text('Sunday Social'), findsOneWidget);
    expect(find.text('WHO ARE YOU?'), findsOneWidget);
    expect(find.text("That's me"), findsNWidgets(5));

    await t.tap(find.text("That's me").first);
    await t.pumpAndSettle();
    expect(find.text('Court 1'), findsOneWidget);
    expect(find.text('ROUND 2 · LIVE'), findsOneWidget);
    expect(find.text('You & Eko'), findsOneWidget);
    expect(find.text('Budi & Citra'), findsOneWidget);
    expect(find.text('W 6–3'), findsOneWidget);
    expect(find.text('with Budi vs Citra & Dewi'), findsOneWidget);
    expect(find.text('Ana (you)'), findsOneWidget);
    expect(find.text('Count these games for my level'), findsOneWidget);
    expect(find.text('Not Ana?'), findsOneWidget);

    // Sitting out, then the end.
    st.pickMe('Dewi');
    await t.pumpAndSettle();
    expect(find.text('Sit out'), findsOneWidget);
    st.game = game(finished: true, claimable: false);
    st.pickMe('Ana');
    await t.pumpAndSettle();
    expect(find.text('#1'), findsOneWidget);
    expect(find.text('You finished 1 of 5. Final standings are below.'), findsOneWidget);
    expect(find.text('These games count towards your 10nis level.'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);

    // A PIN nobody is hosting.
    st.game = null;
    st.gameErr = 'expired';
    st.pickMe(null);
    await t.pumpAndSettle();
    expect(find.text('No active game with PIN 123 456. Check the number with your host.'), findsOneWidget);
  });
}
