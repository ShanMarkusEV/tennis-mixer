import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tennis10/app_state.dart';
import 'package:tennis10/diary/models.dart';
import 'package:tennis10/l10n.dart';
import 'package:tennis10/screens/summary.dart';
import 'package:tennis10/theme.dart';

void main() {
  setUpAll(() => lang.value = 'id');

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
