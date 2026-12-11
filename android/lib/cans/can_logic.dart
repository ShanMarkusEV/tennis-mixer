// "Kaleng bola": the weekly habit, as a can of tennis balls. Plain Dart, no Flutter.
//
// Every finished diary session and every coaching note puts one ball in the can; 4 balls fill it and the can
// goes on the shelf for good. A week runs Monday to Sunday and is checked in when it has at least one ball.
// A missed week tips the open can over (its balls are lost, the shelf stays), unless there is a lid: a full
// can comes with one lid (one held at most), and the lid is used up to cover one missed week.
import '../diary/models.dart';

const ballsPerCan = 4;

/// What happened in the last finished week.
enum LastWeek { none, ball, spilled, lidUsed }

class CanState {
  const CanState({this.balls = 0, this.cans = 0, this.lids = 0, this.thisWeek = false, this.last = LastWeek.none, this.justFilled = false});
  final int balls; // in the open can, 0–3
  final int cans; // full cans on the shelf
  final int lids; // 0 or 1
  final bool thisWeek; // this week has a ball
  final LastWeek last;
  final bool justFilled; // this week's last ball filled a can

  int get total => cans * ballsPerCan + balls;

  Map<String, dynamic> toJson() => {'balls': balls, 'cans': cans, 'lids': lids};
  factory CanState.fromJson(Map<String, dynamic> j) => CanState(
        balls: ((j['balls'] as num?)?.toInt() ?? 0).clamp(0, ballsPerCan - 1),
        cans: ((j['cans'] as num?)?.toInt() ?? 0).clamp(0, 9999),
        lids: ((j['lids'] as num?)?.toInt() ?? 0).clamp(0, 1),
      );
}

/// Weeks counted from a fixed Monday, in this phone's time zone.
int weekOf(DateTime d) {
  final day = DateTime.utc(d.year, d.month, d.day);
  return day.difference(DateTime.utc(2024, 1, 1)).inDays ~/ 7; // 1 Jan 2024 was a Monday
}

/// Week → how many balls it earned: its finished diary sessions plus its coaching notes.
Map<int, int> checkinWeeks(Iterable<Play> diary, Iterable<Map<String, dynamic>> coachings) {
  final weeks = <int, int>{};
  void add(int w) => weeks[w] = (weeks[w] ?? 0) + 1;
  for (final p in diary) {
    if (!p.open) add(weekOf(DateTime.parse(p.startedAt).toLocal()));
  }
  for (final l in coachings) {
    if (DateTime.tryParse('${l['held_on']}') case final d?) add(weekOf(d));
  }
  return weeks;
}

/// One week on, with [n] balls earned in it.
CanState _step(CanState s, int n) {
  if (n > 0) {
    final all = s.balls + n, filled = all ~/ ballsPerCan, balls = all % ballsPerCan;
    return CanState(balls: balls, cans: s.cans + filled, lids: filled > 0 ? 1 : s.lids, last: LastWeek.ball, justFilled: filled > 0 && balls == 0);
  }
  if (s.lids > 0) return CanState(balls: s.balls, cans: s.cans, last: LastWeek.lidUsed);
  return CanState(cans: s.cans, last: s.balls > 0 ? LastWeek.spilled : LastWeek.none);
}

/// The can as of the end of week [through], from [weeks] alone, or continuing from a saved state that was
/// right at the end of week [savedThrough].
CanState _through(Map<int, int> weeks, int through, {CanState? saved, int? savedThrough}) {
  var s = saved ?? const CanState();
  final first = saved != null && savedThrough != null ? savedThrough + 1 : (weeks.isEmpty ? through + 1 : weeks.keys.reduce((a, b) => a < b ? a : b));
  for (var w = first; w <= through; w++) {
    s = _step(s, weeks[w] ?? 0);
  }
  return s;
}

/// The can now. [saved] is the state the phone remembered as of the end of week [savedThrough]: the phone
/// keeps only the newest sessions, so the count from the diary alone can come out short for a long history.
/// The better of the two wins. Returns the state to show and the one to remember (as of last week's end).
({CanState now, CanState base}) cansNow(Map<int, int> weeks, int current, {CanState? saved, int? savedThrough}) {
  final a = _through(weeks, current - 1);
  var base = a;
  if (saved != null && savedThrough != null && savedThrough < current) {
    final b = _through(weeks, current - 1, saved: saved, savedThrough: savedThrough);
    if (b.total > a.total) base = b;
  }
  if (!weeks.containsKey(current)) return (now: CanState(balls: base.balls, cans: base.cans, lids: base.lids, last: base.last), base: base);
  final n = _step(base, weeks[current]!);
  return (now: CanState(balls: n.balls, cans: n.cans, lids: n.lids, thisWeek: true, last: base.last, justFilled: n.justFilled), base: base);
}
