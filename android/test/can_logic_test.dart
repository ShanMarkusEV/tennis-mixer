import 'package:flutter_test/flutter_test.dart';
import 'package:tennis10/cans/can_logic.dart';
import 'package:tennis10/diary/models.dart';

void main() {
  test('weeks run Monday to Sunday', () {
    expect(weekOf(DateTime(2026, 11, 30)), weekOf(DateTime(2026, 12, 6, 23, 59))); // Mon … Sun
    expect(weekOf(DateTime(2026, 12, 7)), weekOf(DateTime(2026, 11, 30)) + 1);
  });

  test('every finished session and coaching note is a ball in its week; an open session is not', () {
    final w = weekOf(DateTime(2026, 12, 2));
    expect(
        checkinWeeks([
          Play(id: 'a', startedAt: DateTime(2026, 12, 2, 10).toUtc().toIso8601String(), endedAt: 'x'),
          Play(id: 'c', startedAt: DateTime(2026, 12, 4, 10).toUtc().toIso8601String(), endedAt: 'x'),
          Play(id: 'b', startedAt: DateTime(2026, 12, 9, 10).toUtc().toIso8601String()),
        ], [
          {'held_on': '2026-11-25'},
          {'held_on': '2026-12-01'}
        ]),
        {w: 3, w - 1: 1});
  });

  test('one ball a session; this week counts as soon as it has one', () {
    var s = cansNow({10: 1, 11: 1}, 12).now;
    expect((s.balls, s.cans, s.thisWeek), (2, 0, false));
    s = cansNow({10: 1, 11: 1, 12: 1}, 12).now;
    expect((s.balls, s.cans, s.thisWeek), (3, 0, true));
    s = cansNow({10: 2, 11: 1}, 11).now;
    expect((s.balls, s.cans, s.thisWeek), (3, 0, true));
  });

  test('four balls fill a can: it goes on the shelf with a lid', () {
    var s = cansNow({10: 1, 11: 1, 12: 1, 13: 1}, 13).now;
    expect((s.balls, s.cans, s.lids, s.justFilled), (0, 1, 1, true));
    // Several sessions in a week can fill a can and start the next one.
    s = cansNow({10: 3, 11: 3}, 11).now;
    expect((s.balls, s.cans, s.lids, s.justFilled), (2, 1, 1, false));
    s = cansNow({10: 9}, 10).now;
    expect((s.balls, s.cans, s.lids), (1, 2, 1));
  });

  test('a missed week tips the open can over, the shelf stays', () {
    // 1–4 fill can 1 (+lid); 5, 6; the lid covers 7; 8, 9 fill can 2 (+lid); that lid covers 10; 11 has nothing to spill.
    final s = cansNow({1: 1, 2: 1, 3: 1, 4: 1, 5: 1, 6: 1, 8: 1, 9: 1}, 12).now;
    expect((s.balls, s.cans, s.lids), (0, 2, 0));
    final after7 = cansNow({1: 1, 2: 1, 3: 1, 4: 1, 5: 1, 6: 1}, 8).now;
    expect((after7.balls, after7.cans, after7.lids, after7.last), (2, 1, 0, LastWeek.lidUsed));
    final spilled = cansNow({1: 2, 2: 1}, 4).now;
    expect((spilled.balls, spilled.last), (0, LastWeek.spilled));
    // Many sessions in one week do not protect the next week.
    final busy = cansNow({1: 3}, 3).now;
    expect((busy.balls, busy.cans, busy.last), (0, 0, LastWeek.spilled));
  });

  test('the running week never spills the can', () {
    final s = cansNow({10: 1, 11: 1}, 12).now;
    expect(s.balls, 2);
  });

  test('a remembered state keeps old cans when the phone no longer has the old sessions', () {
    // The phone remembered 5 cans + 2 balls as of week 40; only weeks 41–43 are still in the diary.
    final r = cansNow({41: 1, 42: 1, 43: 1}, 43, saved: const CanState(balls: 2, cans: 5, lids: 1), savedThrough: 40);
    expect((r.now.balls, r.now.cans, r.now.thisWeek), (1, 6, true));
    expect((r.base.balls, r.base.cans), (0, 6));
    // A fuller history from the server beats a remembered empty state.
    final g = cansNow({36: 1, 37: 1, 38: 1, 39: 1, 40: 1, 41: 1, 42: 1}, 43, saved: const CanState(), savedThrough: 42);
    expect((g.now.balls, g.now.cans), (3, 1));
  });
}
