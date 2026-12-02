// The mixer's screens end to end on the phone alone (no server): roster, a round, scores, swap, standings,
// picking a round by hand, finish, results, the log and the join screen.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tennis10/app_state.dart';
import 'package:tennis10/mabar/mabar_screen.dart';
import 'package:tennis10/mabar/mabar_state.dart';
import 'package:tennis10/theme.dart';

void main() {
  testWidgets('host a session from roster to results', (t) async {
    await t.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => t.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({
      mabarKey: jsonEncode({
        'players': [
          for (final n in ['Ana', 'Budi', 'Citra', 'Dewi', 'Eko']) {'id': n.toLowerCase(), 'name': n, 'active': true}
        ],
        'courts': 1, 'mode': 'americano', 'format': 'doubles', 'total': 0, 'rounds': [], 'tab': 'players', 'sort': 'pts',
      })
    });
    final prefs = await SharedPreferences.getInstance();
    Map<String, dynamic> saved() => jsonDecode(prefs.getString(mabarKey)!) as Map<String, dynamic>;
    Future<void> tap(Finder f) async {
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await t.pumpWidget(MaterialApp(theme: appTheme(Brightness.light), home: Scaffold(body: MabarScreen(state: AppState(prefs)))));
    await t.pumpAndSettle();
    expect(find.text('Players'), findsNWidgets(2)); // the sub-tab and the title
    expect(find.text('ROSTER · 5'), findsOneWidget);
    expect(find.text('5 playing · 1 court · 1 sits out each round'), findsOneWidget);
    expect(find.text('Get a game PIN'), findsOneWidget);

    // The log opens (empty without an account) and comes back.
    await tap(find.text('Session log'));
    expect(find.textContaining('No sessions yet.'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();

    // Round 1.
    await tap(find.text('Start playing'));
    expect(find.text('Round 1'), findsOneWidget);
    expect(find.text('COURT 1'), findsOneWidget);
    expect(find.text('1 court · 4 playing · 1 sitting out'), findsOneWidget);
    var rd = (saved()['rounds'] as List).single as Map;
    expect((rd['matches'] as List).length, 1);
    expect(saved()['title'], isNotNull);

    // Swap the first player on court with whoever sits out.
    final first = ((rd['matches'] as List).first['a'] as List).first as String, bench = (rd['sitting'] as List).single as String;
    String name(String id) => id[0].toUpperCase() + id.substring(1);
    await tap(find.text(name(first)));
    expect(find.text('Swap ${name(first)}'), findsOneWidget);
    await tap(find.text(name(bench)).last);
    rd = (saved()['rounds'] as List).single as Map;
    expect(((rd['matches'] as List).first['a'] as List).first, bench);
    expect(rd['sitting'], [first]);

    // Scores.
    await t.enterText(find.byType(TextField).at(0), '6');
    await t.enterText(find.byType(TextField).at(1), '3');
    await t.pumpAndSettle();
    final m = ((saved()['rounds'] as List).single['matches'] as List).single as Map;
    expect([m['sa'], m['sb']], [6, 3]);
    expect(find.text('Reshuffle'), findsNothing); // a scored round can't be redrawn

    await tap(find.text('Standings'));
    expect(find.text('Standings'), findsNWidgets(2)); // the sub-tab and the title
    expect(find.text('After 1 round'), findsOneWidget);
    expect(find.text('👑'), findsOneWidget);
    await tap(find.text('Avg per match'));
    expect(saved()['sort'], 'avg');

    // Round 2 picked by hand.
    await tap(find.text('Rounds'));
    await tap(find.text('Pick next round'));
    expect(find.text('Pick matches'), findsOneWidget);
    expect(find.text('Empty spot'), findsNWidgets(4));
    await tap(find.text('Start round 2'));
    expect(find.text('Put players on a court first'), findsOneWidget);
    await t.pump(const Duration(seconds: 3)); // the message leaves
    await t.pumpAndSettle();
    await tap(find.text('Fill the rest'));
    expect(find.text('Empty spot'), findsNothing);
    await tap(find.text('Start round 2'));
    expect(find.text('Round 2'), findsOneWidget);
    expect((saved()['rounds'] as List).last['manual'], true);
    expect(find.text('EARLIER ROUNDS'), findsOneWidget);

    // Round 3, then undo it.
    await tap(find.text('Generate round 3'));
    expect(find.text('Round 3'), findsOneWidget);
    await tap(find.text('Undo'));
    expect(find.text('Round 2'), findsOneWidget);

    // Finish: the unscored round 2 is dropped, results show, the courts clear, the roster stays.
    await tap(find.widgetWithText(OutlinedButton, 'Finish'));
    expect(find.textContaining('1 match without a score is dropped.'), findsOneWidget);
    await tap(find.widgetWithText(TextButton, 'Finish'));
    expect(find.text('Results'), findsOneWidget);
    expect(find.text('WINNER'), findsOneWidget);
    final s = saved();
    expect(s['rounds'], isEmpty);
    expect((s['last']['rounds'] as List).length, 1);
    expect(s['last']['id'], isNull); // kept on the phone until there is an account
    expect((s['players'] as List).length, 5);
    expect(s['title'], isNull);

    await tap(find.text('Players'));
    expect(find.text('Last results'), findsOneWidget);
    expect(find.text('Start playing'), findsOneWidget);

    // Join.
    await tap(find.text('Join'));
    expect(find.text('Join a game'), findsOneWidget);
    await t.enterText(find.byType(TextField), '12');
    await tap(find.text('Join game'));
    expect(find.text('Game PINs have 6 digits'), findsOneWidget);
  });

  testWidgets('roster: add, duplicate names blocked, switch off, courts, format', (t) async {
    await t.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => t.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    Map<String, dynamic> saved() => jsonDecode(prefs.getString(mabarKey)!) as Map<String, dynamic>;
    Future<void> tap(Finder f) async {
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await t.pumpWidget(MaterialApp(theme: appTheme(Brightness.dark), home: Scaffold(body: MabarScreen(state: AppState(prefs)))));
    await t.pumpAndSettle();
    expect(find.text('ROSTER · 4'), findsOneWidget); // four fun starter players

    await tap(find.text('Add'));
    await t.enterText(find.byType(TextField), 'Sari');
    await tap(find.widgetWithText(TextButton, 'Add'));
    expect(find.text('ROSTER · 5'), findsOneWidget);
    expect(find.text('Sari'), findsOneWidget);

    await tap(find.text('Add'));
    await t.enterText(find.byType(TextField), 'sari');
    await tap(find.widgetWithText(TextButton, 'Add'));
    expect(find.textContaining('Sari is already on the roster.'), findsOneWidget);
    expect((saved()['players'] as List).length, 5);

    await tap(find.byType(Switch).first);
    expect((saved()['players'] as List).first['active'], false);
    expect(find.textContaining('4 playing'), findsOneWidget);

    await tap(find.widgetWithIcon(IconButton, Icons.add));
    expect(saved()['courts'], 2);
    await tap(find.text('Singles'));
    expect(saved()['format'], 'singles');
    expect(find.text('New opponent every round. Meet everyone.'), findsOneWidget);
    await tap(find.text('🔥 Competitive'));
    expect(saved()['mode'], 'mexicano');

    // Singles on 2 courts with 4 available: nobody sits out.
    await tap(find.text('Start playing'));
    expect(find.text('2 courts · 4 playing'), findsOneWidget);
    expect(find.text('Competitive singles'), findsOneWidget);
  });
}
