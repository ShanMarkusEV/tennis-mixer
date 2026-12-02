// The livelier pieces of Beranda: the greeting card with this week's days, the win-rate ring, the two action
// tiles, and the small entrance animation. Everything is drawn from what is already in the diary.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../coaching/coaching_logic.dart';
import '../diary/models.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets.dart';

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// The greeting on a court-blue card: time of day, a line that reacts to how the week is going, a ball that
/// bobs, and Monday to Sunday with the days played.
class HeroCard extends StatefulWidget {
  const HeroCard({super.key, required this.name, required this.diary, required this.coachings, required this.playing});
  final String? name;
  final List<Play> diary;
  final List<Coaching> coachings;
  final bool playing;
  @override
  State<HeroCard> createState() => _HeroCardState();
}

class _HeroCardState extends State<HeroCard> with SingleTickerProviderStateMixin {
  late final _bob = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.of(context).disableAnimations ? _bob.stop() : _bob.repeat(reverse: true);
  }

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, now = DateTime.now(), today = _day(now);
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final played = {for (final p in widget.diary) _day(DateTime.parse(p.startedAt).toLocal())};
    final coached = {for (final l in widget.coachings) _day(coachingNoon(l))};
    // The week counts as one check-in; the days on court in it are the score.
    int daysFrom(DateTime start) => {...played, ...coached}.where((d) => !d.isBefore(start) && d.isBefore(start.add(const Duration(days: 7)))).length;
    final k = daysFrom(monday), lw = daysFrom(monday.subtract(const Duration(days: 7)));
    final last = played.isEmpty ? null : played.reduce((a, b) => a.isAfter(b) ? a : b);
    final ago = last == null ? null : today.difference(last).inDays;

    final h = now.hour;
    final (hi, emoji) = h < 11
        ? (t('Pagi', 'Good morning'), '☀️')
        : h < 15
            ? (t('Siang', 'Good afternoon'), '🌤️')
            : h < 19
                ? (t('Sore', 'Good evening'), '🌇')
                : (t('Malam', 'Good evening'), '🌙');
    final name = widget.name == null || widget.name!.isEmpty ? '' : ', ${widget.name}';
    final mood = widget.playing
        ? t('Kamu lagi main. Catat tiap game, ya.', 'You are playing. Log each game.')
        : ago == 0
            ? t('Udah main hari ini. Mantap! 🙌', 'You played today. Nice! 🙌')
            : ago != null && ago <= 60
                ? t('Terakhir main $ago hari lalu. Kangen lapangan? 🎾', 'Last played $ago day${ago == 1 ? '' : 's'} ago. Miss the court? 🎾')
                : t('Mau main hari ini? Catat biar tahu apa yang perlu dilatih.', 'Playing today? Log it to see what to practice.');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: c.edge, width: 2),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2459D8), Color(0xFF12307F)]),
        ),
        child: Stack(children: [
          Positioned.fill(child: CustomPaint(painter: _CourtLines())),
          Positioned(
            right: 14,
            top: 12,
            child: AnimatedBuilder(
              animation: _bob,
              builder: (_, _) {
                final v = Curves.easeInOut.transform(_bob.value);
                return Transform.translate(
                  offset: Offset(0, -7 * v),
                  child: Transform.rotate(angle: .5 * v - .25, child: const CustomPaint(size: Size(58, 58), painter: BallPainter())),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.only(right: 70),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$hi$name! $emoji', style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900, height: 1.1, letterSpacing: -.4)),
                  const SizedBox(height: 6),
                  Text(mood, style: const TextStyle(color: Color(0xD9FFFFFF), fontSize: 14.5, height: 1.35, fontWeight: FontWeight.w600)),
                ]),
              ),
              const SizedBox(height: 16),
              _weekScore(k, lw),
            ]),
          ),
        ]),
      ),
    );
  }

  // Days on court this week, scored like a tennis game: 15, 30, 40, Game.
  Widget _weekScore(int k, int lw) {
    const points = ['15', '30', '40'];
    final line = k == 0
        ? t('Love–all. Hari pertama minggu ini langsung 15 🎾', 'Love–all. Your first day this week scores 15 🎾')
        : k >= 4
            ? t('Game! $k hari minggu ini. Juara 🏆', 'Game! $k days this week. Champion 🏆')
            : lw > 0 && k > lw
                ? t('Lebih banyak dari minggu lalu ($lw hari) 🎉', 'More than last week ($lw day${lw == 1 ? '' : 's'}) 🎉')
                : lw > 0 && k == lw
                    ? t('Sama dengan minggu lalu. Satu hari lagi buat lewat!', 'Level with last week. One more day to beat it!')
                    : lw > k
                        ? t('${lw - k} hari lagi buat samain minggu lalu', '${lw - k} more day${lw - k == 1 ? '' : 's'} to match last week')
                        : t('Minggu ini sudah check-in ✅ Tiap hari main nambah poin.', 'This week is checked in ✅ Every day on court adds a point.');
    Widget pill(String label, bool lit, int i, {bool wide = false}) {
      final box = Container(
        height: 34,
        width: wide ? 62 : 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: lit ? Palette.lime : const Color(0x1FFFFFFF),
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: lit ? Palette.lime : const Color(0x33FFFFFF), width: 2),
        ),
        child: Text(label, style: TextStyle(color: lit ? Palette.limeInk : const Color(0x99FFFFFF), fontWeight: FontWeight.w900, fontSize: 13.5, letterSpacing: .2)),
      );
      if (!lit || MediaQuery.of(context).disableAnimations) return box;
      // Each point reached pops in, one after the other.
      return TweenAnimationBuilder<double>(
        key: ValueKey('$label-$k'),
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 500 + 180 * i),
        builder: (_, v, child) {
          final from = 180.0 * i / (500 + 180 * i);
          final x = ((v - from) / (1 - from)).clamp(0.0, 1.0);
          return Transform.scale(scale: .5 + .5 * Curves.elasticOut.transform(x), child: Opacity(opacity: x == 0 ? .25 : 1, child: child));
        },
        child: box,
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: const Color(0x33000A2E), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x26FFFFFF), width: 1.5)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('$k', style: TextStyle(color: k > 0 ? Palette.lime : Colors.white, fontSize: 40, fontWeight: FontWeight.w900, height: 1)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(t('hari di lapangan\nminggu ini', 'day${k == 1 ? '' : 's'} on court\nthis week'),
                style: const TextStyle(color: Color(0xD9FFFFFF), fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.25)),
          ),
          for (var i = 0; i < 3; i++) ...[pill(points[i], k > i, i), const SizedBox(width: 5)],
          pill(k > 4 ? 'GAME ×${k - 3}' : 'GAME', k >= 4, 3, wide: true),
        ]),
        const SizedBox(height: 10),
        Text(line, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700, height: 1.3)),
      ]),
    );
  }
}

/// Faint court lines behind the greeting.
class _CourtLines extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = const Color(0x1AFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final r = Rect.fromLTWH(s.width * .52, -s.height * .25, s.width * .7, s.height * 1.5);
    canvas.save();
    canvas.translate(r.center.dx, r.center.dy);
    canvas.rotate(-.22);
    canvas.translate(-r.center.dx, -r.center.dy);
    canvas.drawRect(r, p);
    canvas.drawLine(Offset(r.left, r.center.dy), Offset(r.right, r.center.dy), p);
    canvas.drawLine(Offset(r.left + r.width * .3, r.top), Offset(r.left + r.width * .3, r.bottom), p);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CourtLines o) => false;
}

/// The tennis ball of the 10nis mark.
class BallPainter extends CustomPainter {
  const BallPainter({this.seam = Colors.white});
  final Color seam;
  @override
  void paint(Canvas canvas, Size s) {
    final r = s.shortestSide / 2, k = r / 25;
    canvas.translate(s.width / 2, s.height / 2);
    final circle = Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: r));
    canvas.drawShadow(circle, const Color(0x66000000), 6, false);
    canvas.drawPath(circle, Paint()..color = Palette.lime);
    canvas.clipPath(circle);
    canvas.scale(k);
    final seams = Path()
      ..moveTo(-19.5, -21.5)
      ..relativeCubicTo(15, 11, 15, 32, 0, 43)
      ..moveTo(19.5, -21.5)
      ..relativeCubicTo(-15, 11, -15, 32, 0, 43);
    canvas.drawPath(
        seams,
        Paint()
          ..color = seam
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4);
  }

  @override
  bool shouldRepaint(BallPainter o) => o.seam != seam;
}

/// A square shortcut: a coloured badge, a title, one line under it.
class ActionTile extends StatelessWidget {
  const ActionTile({super.key, required this.badge, required this.tint, required this.title, required this.subtitle, required this.onTap});
  final Widget badge;
  final Color tint;
  final String title, subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: c.edge, width: 2)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(12)),
                child: badge,
              ),
              const Spacer(),
              Icon(Icons.arrow_forward, size: 18, color: c.muted),
            ]),
            const SizedBox(height: 10),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
            const SizedBox(height: 2),
            Muted(subtitle, size: 12.5),
          ]),
        ),
      ),
    );
  }
}

/// The win rate as a ring that fills when the page opens.
class WinRing extends StatelessWidget {
  const WinRing({super.key, required this.rate, this.size = 76});
  final double rate; // 0 → 1
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: rate),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _Ring(v, c.green, c.surface2),
          child: Center(child: Text('${(v * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19))),
        ),
      ),
    );
  }
}

class _Ring extends CustomPainter {
  _Ring(this.v, this.color, this.track);
  final double v;
  final Color color, track;
  @override
  void paint(Canvas canvas, Size s) {
    final r = Rect.fromLTWH(5, 5, s.width - 10, s.height - 10);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(r, 0, math.pi * 2, false, p..color = track);
    if (v > 0) canvas.drawArc(r, -math.pi / 2, math.pi * 2 * v, false, p..color = color);
  }

  @override
  bool shouldRepaint(_Ring o) => o.v != v || o.color != color;
}

/// A number that counts up to its value when the page opens.
class CountUp extends StatelessWidget {
  const CountUp(this.value, {super.key, required this.style, this.decimals = 1});
  final double value;
  final TextStyle style;
  final int decimals;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: math.max(0, value - 1.5), end: value),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (_, v, _) => Text(v.toStringAsFixed(decimals), style: style),
      );
}

/// A bar that fills to [value] (0 → 1) when the page opens.
class FillBar extends StatelessWidget {
  const FillBar({super.key, required this.value, required this.color});
  final double value;
  final Color color;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0, 1).toDouble()),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(value: v, minHeight: 8, color: color, backgroundColor: context.c.surface2),
        ),
      );
}

/// Each block of the page slides up and fades in, one after another, the first time it is shown.
class Enter extends StatefulWidget {
  const Enter(this.index, {super.key, required this.child});
  final int index;
  final Widget child;
  @override
  State<Enter> createState() => _EnterState();
}

class _EnterState extends State<Enter> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.of(context).disableAnimations) {
      _c.value = 1;
    } else {
      Future.delayed(Duration(milliseconds: 60 * widget.index), () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: a,
      child: SlideTransition(position: Tween(begin: const Offset(0, .08), end: Offset.zero).animate(a), child: widget.child),
    );
  }
}
