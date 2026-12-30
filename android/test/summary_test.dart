import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tennis10/app_state.dart';
import 'package:tennis10/diary/models.dart';
import 'package:tennis10/gear/gear_state.dart';
import 'package:tennis10/l10n.dart';
import 'package:tennis10/screens/summary.dart';
import 'package:tennis10/theme.dart';

void main() {
  setUpAll(() => lang.value = 'id');
  drawsAndRackets();

  testWidgets('summary shows the session', (t) async {
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('id_ID');
    final s = AppState(await SharedPreferences.getInstance());
    s.diary = [
      Play(id: '4cea0000-0000', startedAt: '2026-12-02T05:00:00.000Z', endedAt: '2026-12-02T06:00:00.000Z', good: ['servis'], bad: ['backhand'],
          games: [Game(at: 'x', res: 'W', me: 6, opp: 4)])
    ];
    s.playRatings = {'4cea0000-0000': (before: 1150, after: 1160)};
    await t.pumpWidget(MaterialApp(theme: appTheme(Brightness.dark), home: SummaryScreen(state: s, playId: '4cea0000-0000', showShare: false)));
    await t.pump();
    expect(find.text('Sempurna! 🏆'), findsOneWidget);
    expect(find.text('Game 1 · 6-4'), findsOneWidget);
    expect(find.text('Tambah game'), findsOneWidget);
  });

  testWidgets('summary in English', (t) async {
    lang.value = 'en';
    addTearDown(() => lang.value = 'id');
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('en_US');
    final s = AppState(await SharedPreferences.getInstance());
    s.diary = [
      Play(id: '4cea0000-0000', startedAt: '2026-12-02T05:00:00.000Z', endedAt: '2026-12-02T06:00:00.000Z', games: [Game(at: 'x', res: 'W', me: 6, opp: 4)])
    ];
    s.playRatings = {'4cea0000-0000': (before: 1150, after: 1160)}; // set, so the page does not ask the server
    await t.pumpWidget(MaterialApp(theme: appTheme(Brightness.dark), home: SummaryScreen(state: s, playId: '4cea0000-0000', showShare: false)));
    await t.pump();
    expect(find.text('Perfect! 🏆'), findsOneWidget);
    expect(find.text('Add a game'), findsOneWidget);
  });
}

void drawsAndRackets() {
  testWidgets('summary: a draw, the rackets card, and logging a 3-3 draw', (t) async {
    lang.value = 'id';
    SharedPreferences.setMockInitialValues({
      '10nis-gear': '[{"id":"r1","name":"Babolat Pure Aero"},{"id":"r2","name":"Yonex Ezone","nickname":"Ezone"}]',
    });
    await initializeDateFormatting('id_ID');
    final prefs = await SharedPreferences.getInstance();
    final s = AppState(prefs)..noServer = true;
    final gear = GearState(s, prefs);
    expect(s.gear, gear);
    s.diary = [
      Play(id: '4cea0000-0000', startedAt: '2026-12-02T05:00:00.000Z', endedAt: '2026-12-02T06:00:00.000Z', racketIds: ['r1'],
          games: [Game(at: 'x', res: 'W', me: 6, opp: 4), Game(at: 'y', res: 'D', me: 3, opp: 3)])
    ];
    s.playRatings = {'4cea0000-0000': (before: 1150, after: 1160)};
    t.view.physicalSize = const Size(1080, 4000);
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: appTheme(Brightness.dark), home: SummaryScreen(state: s, playId: '4cea0000-0000', showShare: false)));
    await t.pump();
    expect(find.text('='), findsOneWidget); // the draw's pill
    expect(find.text('seri'), findsOneWidget); // its own count
    expect(find.text('🎾 RAKET YANG DIPAKAI'), findsOneWidget);

    // One tap on a chip adds that racket to the session and remembers the pick.
    await t.tap(find.text('Ezone'));
    await t.pump();
    expect(s.diary.first.racketIds, ['r1', 'r2']);
    expect(s.diary.first.dirty, true);
    expect(gear.lastRackets, ['r1', 'r2']);

    // Add a game: Seri, then 3-3 is accepted.
    await t.tap(find.text('Tambah game'));
    await t.pumpAndSettle();
    await t.tap(find.text('Seri'));
    await t.pumpAndSettle();
    final plus = find.descendant(of: find.byType(BottomSheet), matching: find.byIcon(Icons.add));
    expect(plus, findsNWidgets(2)); // you, opponent
    for (var i = 0; i < 3; i++) {
      await t.tap(plus.at(0));
      await t.pump();
      await t.tap(plus.at(1));
      await t.pump();
    }
    await t.pump();
    expect(find.text('✓ Seri 3-3'), findsOneWidget);
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();
    expect(s.diary.first.games.last.res, 'D');
    expect(s.diary.first.games.length, 3);
  });
}
