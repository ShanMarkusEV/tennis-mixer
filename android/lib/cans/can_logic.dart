// "Kaleng bola": the weekly habit, as a can of tennis balls. Plain Dart, no Flutter.
//
// A week runs Monday to Sunday. It is checked in when it has a finished diary session or a coaching note.
// Each checked-in week puts one ball in the can; 4 balls fill it and the can goes on the shelf for good.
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
  final bool thisWeek; // this week's ball is in
  final LastWeek last;
  final bool justFilled; // this week's ball filled a can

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

/// The weeks that have a finished diary session or a coaching note.
Set<int> checkinWeeks(Iterable<Play> diary, Iterable<Map<String, dynamic>> coachings) => {
      for (final p in diary)
        if (!p.open) weekOf(DateTime.parse(p.startedAt).toLocal()),
      for (final l in coachings)
        if (DateTime.tryParse('${l['held_on']}') case final d?) weekOf(d),
    };

CanState _step(CanState s, bool checked) {
  if (checked) {
    final full = s.balls + 1 == ballsPerCan;
    return CanState(balls: full ? 0 : s.balls + 1, cans: s.cans + (full ? 1 : 0), lids: full ? 1 : s.lids, last: LastWeek.ball, justFilled: full);
  }
  if (s.lids > 0) return CanState(balls: s.balls, cans: s.cans, last: LastWeek.lidUsed);
  return CanState(cans: s.cans, last: s.balls > 0 ? LastWeek.spilled : LastWeek.none);
}

/// The can as of the end of week [through], from [weeks] alone, or continuing from a saved state that was
/// right at the end of week [savedThrough].
CanState _through(Set<int> weeks, int through, {CanState? saved, int? savedThrough}) {
  var s = saved ?? const CanState();
  final first = saved != null && savedThrough != null ? savedThrough + 1 : (weeks.isEmpty ? through + 1 : weeks.reduce((a, b) => a < b ? a : b));
  for (var w = first; w <= through; w++) {
    s = _step(s, weeks.contains(w));
  }
  return s;
}

/// The can now. [saved] is the state the phone remembered as of the end of week [savedThrough]: the phone
/// keeps only the newest sessions, so the count from the diary alone can come out short for a long history.
/// The better of the two wins. Returns the state to show and the one to remember (as of last week's end).
({CanState now, CanState base}) cansNow(Set<int> weeks, int current, {CanState? saved, int? savedThrough}) {
  final a = _through(weeks, current - 1);
  var base = a;
  if (saved != null && savedThrough != null && savedThrough < current) {
    final b = _through(weeks, current - 1, saved: saved, savedThrough: savedThrough);
    if (b.total > a.total) base = b;
  }
  if (!weeks.contains(current)) return (now: CanState(balls: base.balls, cans: base.cans, lids: base.lids, last: base.last), base: base);
  final n = _step(base, true);
  return (now: CanState(balls: n.balls, cans: n.cans, lids: n.lids, thisWeek: true, last: base.last, justFilled: n.justFilled), base: base);
}
