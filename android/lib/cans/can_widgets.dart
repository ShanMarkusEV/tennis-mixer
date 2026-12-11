// "Kaleng bola" on screen: the can with its balls (they have faces and wobble a little), the card on Beranda,
// the shelf page, and the "plop" when a ball drops in. The rules are in can_logic.dart.
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_state.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'can_logic.dart';

/// Works out the can from the diary and coaching notes, and remembers it on the phone (per account) so a long
/// history is not lost when the phone only keeps the newest sessions.
class CanStore {
  static SharedPreferences? _prefs;
  static Future<void> init() async => _prefs = await SharedPreferences.getInstance();

  /// [withoutPlay] leaves one session out: "what was the can before this session?". Nothing is remembered then.
  static CanState now(AppState app, List<Map<String, dynamic>> coachings, {String? withoutPlay, String? withoutCoaching}) {
    final weeks = checkinWeeks(app.diary.where((p) => p.id != withoutPlay), coachings.where((l) => l['id'] != withoutCoaching));
    final current = weekOf(DateTime.now()), key = '10nis-cans-${app.user?.id ?? 'phone'}';
    CanState? saved;
    int? through;
    try {
      final j = jsonDecode(_prefs?.getString(key) ?? '') as Map<String, dynamic>;
      saved = CanState.fromJson(j);
      through = (j['through'] as num).toInt();
    } catch (_) {}
    final r = cansNow(weeks, current, saved: saved, savedThrough: through);
    if (withoutPlay == null && withoutCoaching == null) {
      final v = jsonEncode({...r.base.toJson(), 'through': current - 1});
      if (_prefs?.getString(key) != v) _prefs?.setString(key, v);
    }
    return r.now;
  }
}

/// Draws one can. [balls] 0–4; [ghost] shows the dashed place for the next ball (while this week has none); [t] 0–1 loops for the
/// wobble; [drop] 0–1 brings the top ball down from above the can.
class CanPainter extends CustomPainter {
  CanPainter({required this.balls, required this.lid, required this.ghost, required this.t, required this.drop, required this.c, this.faces = true});
  final int balls;
  final bool lid, ghost, faces;
  final double t, drop;
  final Palette c;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, capH = w * .2, baseH = w * .13, pad = w * .1;
    final r = (w - pad * 2) / 2, bottom = s.height - baseH;
    final tube = RRect.fromRectAndRadius(Rect.fromLTRB(1, capH * .6, w - 1, s.height - 1), Radius.circular(w * .2));

    // the tube: a soft see-through body with an edge and a shine
    canvas.drawRRect(tube, Paint()..color = c.surface2);
    canvas.drawRRect(
        tube,
        Paint()
          ..color = c.edge
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);

    for (var i = 0; i < ballsPerCan; i++) {
      final cy = bottom - r - i * (r * 2) - 1;
      final top = i == balls - 1;
      if (i < balls) {
        final dy = top ? -(1 - drop) * (s.height + r * 2) : 0.0;
        final a = math.sin((t + i * .27) * math.pi * 2) * .13;
        _ball(canvas, Offset(w / 2, cy + dy), r - 1, a);
      } else if (ghost && i == balls) {
        final pulse = .35 + .35 * (.5 + .5 * math.sin(t * math.pi * 2));
        final p = Paint()
          ..color = c.muted.withValues(alpha: pulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round;
        for (var k = 0; k < 10; k++) {
          canvas.drawArc(Rect.fromCircle(center: Offset(w / 2, cy), radius: r - 3), k * math.pi / 5, math.pi / 9, false, p);
        }
      }
    }

    // the shine on the tube, over the balls
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(w * .16, capH * .6 + w * .22, w * .09, s.height * .42), Radius.circular(w * .05)),
        Paint()..color = Colors.white.withValues(alpha: .16));

    // the base
    canvas.save();
    canvas.clipRRect(tube);
    canvas.drawRect(Rect.fromLTRB(0, bottom, w, s.height), Paint()..color = c.edge);
    canvas.restore();

    // the lid: on when there is one to protect the balls
    if (lid) {
      final cap = RRect.fromRectAndRadius(Rect.fromLTWH(-1, 0, w + 2, capH), Radius.circular(capH * .45));
      canvas.drawRRect(cap, Paint()..color = Palette.lime);
      canvas.drawRRect(
          cap,
          Paint()
            ..color = Palette.limeInk
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6);
      canvas.drawLine(Offset(w * .2, capH * .55), Offset(w * .8, capH * .55), Paint()
        ..color = Palette.limeInk.withValues(alpha: .35)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round);
    }
  }

  void _ball(Canvas canvas, Offset o, double r, double angle) {
    canvas.save();
    canvas.translate(o.dx, o.dy);
    canvas.rotate(angle);
    final circle = Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: r));
    canvas.drawPath(circle, Paint()..color = Palette.lime);
    canvas.save();
    canvas.clipPath(circle);
    final k = r / 25;
    canvas.scale(k);
    canvas.drawPath(
        Path()
          ..moveTo(-21, -21.5)
          ..relativeCubicTo(13, 11, 13, 32, 0, 43)
          ..moveTo(21, -21.5)
          ..relativeCubicTo(-13, 11, -13, 32, 0, 43),
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.4);
    canvas.restore();
    if (faces) {
      final ink = Paint()..color = Palette.limeInk;
      canvas.drawCircle(Offset(-r * .24, -r * .08), r * .09, ink);
      canvas.drawCircle(Offset(r * .24, -r * .08), r * .09, ink);
      canvas.drawArc(
          Rect.fromCenter(center: Offset(0, r * .12), width: r * .5, height: r * .42),
          .15 * math.pi,
          .7 * math.pi,
          false,
          ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.2, r * .09)
            ..strokeCap = StrokeCap.round);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(CanPainter o) => o.balls != balls || o.lid != lid || o.ghost != ghost || o.t != t || o.drop != drop || o.c != c;
}

/// A can that wobbles. [dropIn] plays the top ball falling in once.
class CanView extends StatefulWidget {
  const CanView({super.key, required this.balls, this.lid = false, this.ghost = false, this.width = 48, this.dropIn = false, this.still = false});
  final int balls;
  final bool lid, ghost, dropIn, still;
  final double width;
  @override
  State<CanView> createState() => _CanViewState();
}

class _CanViewState extends State<CanView> with TickerProviderStateMixin {
  late final _loop = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));
  late final _drop = AnimationController(vsync: this, duration: const Duration(milliseconds: 950), value: widget.dropIn ? 0 : 1);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final calm = MediaQuery.of(context).disableAnimations;
    if (!calm && !widget.still) _loop.repeat();
    if (widget.dropIn) calm ? _drop.value = 1 : Future.delayed(const Duration(milliseconds: 250), () => mounted ? _drop.forward() : null);
  }

  @override
  void dispose() {
    _loop.dispose();
    _drop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.width, h = w * .2 * .6 + (w * .8) * ballsPerCan + w * .13 + 4;
    return AnimatedBuilder(
      animation: Listenable.merge([_loop, _drop]),
      builder: (context, _) => ClipRect(
        clipper: _TallClip(),
        child: CustomPaint(
          size: Size(w, h),
          painter: CanPainter(
            balls: widget.balls,
            lid: widget.lid,
            ghost: widget.ghost,
            t: _loop.value,
            drop: Curves.bounceOut.transform(_drop.value),
            c: context.c,
          ),
        ),
      ),
    );
  }
}

/// Lets the falling ball be seen above the can, but not to its sides.
class _TallClip extends CustomClipper<Rect> {
  @override
  Rect getClip(Size s) => Rect.fromLTRB(-4, -s.height * 2, s.width + 4, s.height + 2);
  @override
  bool shouldReclip(_TallClip o) => false;
}

String _ballsWord(int n) => t('bola', n == 1 ? 'ball' : 'balls');
String _cansWord(int n) => t('kaleng', n == 1 ? 'can' : 'cans');

/// Beranda: the can being filled, what this week needs, and the way to the shelf.
class CanCard extends StatelessWidget {
  const CanCard({super.key, required this.app, required this.coachings});
  final AppState app;
  final List<Map<String, dynamic>> coachings;

  @override
  Widget build(BuildContext context) {
    final s = CanStore.now(app, coachings), c = context.c;
    final shown = s.justFilled ? ballsPerCan : s.balls;
    final status = s.justFilled
        ? t('Kaleng penuh! Naik ke rak 🎉', 'The can is full! Onto the shelf 🎉')
        : s.thisWeek
            ? t('Minggu ini aman ✨ Tiap main atau catat coaching, nambah 1 bola lagi.', 'This week is safe ✨ Every session or coaching note adds 1 more ball.')
            : s.last == LastWeek.spilled
                ? t('Yah, kalengnya tumpah minggu lalu 😅 Main atau catat coaching buat mulai isi lagi.',
                    'Oops, the can tipped over last week 😅 Play or log coaching to start filling it again.')
                : s.last == LastWeek.lidUsed
                    ? t('Minggu lalu absen, tapi tutup kaleng jagain bolamu 😌 Minggu ini main, ya!',
                        'You missed last week, but the lid kept your balls safe 😌 Play this week!')
                    : t('Main atau catat coaching minggu ini buat dapat bola ke-${s.balls + 1}.',
                        'Play or log coaching this week to get ball ${s.balls + 1}.');
    return AppCard(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ShelfScreen(app: app, coachings: coachings))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        CanView(balls: shown, lid: s.lids > 0, ghost: !s.thisWeek, width: 40),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Label(t('Kaleng bola', 'Ball can'))),
              Icon(Icons.arrow_forward, size: 18, color: c.muted),
            ]),
            const SizedBox(height: 4),
            Text.rich(TextSpan(children: [
              TextSpan(text: '$shown', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, height: 1.05)),
              TextSpan(text: ' / $ballsPerCan ${_ballsWord(ballsPerCan)}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: c.muted)),
            ])),
            const SizedBox(height: 6),
            Text(status, style: const TextStyle(fontSize: 13.5, height: 1.4, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 6, children: [
              _chip(context, '🗄️ ${t('Rak', 'Shelf')}: ${s.cans} ${_cansWord(s.cans)}'),
              if (s.lids > 0) _chip(context, '🧢 ${t('Tutup kaleng siap', 'Lid ready')}', lime: true),
            ]),
          ]),
        ),
      ]),
    );
  }

  Widget _chip(BuildContext context, String text, {bool lime = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: lime ? Palette.lime : context.c.surface2, borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: lime ? Palette.limeInk : context.c.text)),
      );
}

/// The shelf: every can filled so far, the one being filled, and how it works.
class ShelfScreen extends StatelessWidget {
  const ShelfScreen({super.key, required this.app, required this.coachings});
  final AppState app;
  final List<Map<String, dynamic>> coachings;

  @override
  Widget build(BuildContext context) {
    final s = CanStore.now(app, coachings), c = context.c;
    const perRow = 5;
    final rows = [for (var i = 0; i < s.cans; i += perRow) math.min(perRow, s.cans - i)];
    Widget plank(List<Widget> cans) => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(children: [
            SizedBox(
              height: 118,
              child: Row(mainAxisAlignment: MainAxisAlignment.start, crossAxisAlignment: CrossAxisAlignment.end, children: [
                const SizedBox(width: 10),
                for (final w in cans) Padding(padding: const EdgeInsets.only(right: 16), child: w),
              ]),
            ),
            Container(height: 10, decoration: BoxDecoration(color: const Color(0xFFB98A4A), borderRadius: BorderRadius.circular(4))),
            Container(height: 4, margin: const EdgeInsets.symmetric(horizontal: 6), color: const Color(0xFF7C5A2C)),
          ]),
        );
    final rules = [
      ('🎾', t('Tiap sesi main atau catatan coaching: dapat 1 bola.', 'Every session or coaching note: you get 1 ball.')),
      ('🥫', t('4 bola = 1 kaleng penuh. Kaleng penuh naik ke rak dan nggak bisa hilang.', '4 balls = 1 full can. A full can goes on the shelf and can never be lost.')),
      ('😅', t('Seminggu (Senin–Minggu) nggak main sama sekali? Kaleng yang lagi diisi tumpah, mulai dari bola pertama lagi.',
          'A whole week (Monday–Sunday) without playing? The can you are filling tips over and you start from the first ball.')),
      ('🧢', t('Tiap kaleng penuh dapat 1 tutup kaleng. Tutup jagain bolamu kalau kamu absen seminggu (cuma bisa simpan 1).', 'Every full can comes with 1 lid. The lid keeps your balls safe for one missed week (you can hold only 1).')),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(t('Rak bola', 'Ball shelf'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
      body: AppPage(children: [
        Kicker(t('Kaleng bola', 'Ball can')),
        TitleText('${s.cans} ${_cansWord(s.cans)} ${t('di rak', 'on the shelf')}'),
        Muted(
            s.cans == 0
                ? t('Rak masih kosong. Isi 4 bola buat kaleng pertamamu!', 'The shelf is empty. Collect 4 balls for your first can!')
                : t('${s.cans * ballsPerCan} bola yang udah kamu kumpulin. Keren! 💪', '${s.cans * ballsPerCan} balls collected. Nice! 💪'),
            size: 15),
        const SizedBox(height: 18),
        if (s.cans == 0) plank(const []),
        for (final n in rows) plank([for (var i = 0; i < n; i++) const CanView(balls: ballsPerCan, lid: true, width: 30, still: true)]),
        SectionHead(t('Lagi diisi', 'Being filled')),
        AppCard(
          child: Row(children: [
            CanView(balls: s.balls, lid: s.lids > 0, ghost: !s.thisWeek, width: 40),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${s.balls} / $ballsPerCan ${_ballsWord(ballsPerCan)}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Muted(
                    s.thisWeek
                        ? t('Minggu ini udah ada bola masuk ✨ Kalengmu aman.', 'A ball is in this week ✨ Your can is safe.')
                        : t('Minggu ini belum ada bola. Main atau catat coaching, ya!', 'No ball yet this week. Play or log coaching!'),
                    size: 14),
                const SizedBox(height: 6),
                Muted(
                    s.lids > 0
                        ? t('🧢 Tutup kaleng siap: aman kalau absen seminggu.', '🧢 Lid ready: you are safe for one missed week.')
                        : t('Belum punya tutup kaleng. Dapat 1 tiap kaleng penuh.', 'No lid yet. You get 1 with every full can.'),
                    size: 13),
              ]),
            ),
          ]),
        ),
        SectionHead(t('Cara mainnya', 'How it works')),
        AppCard(
          child: Column(children: [
            for (final (i, r) in rules.indexed)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(width: 30, child: Text(r.$1, style: const TextStyle(fontSize: 18))),
                  Expanded(child: Text(r.$2, style: TextStyle(height: 1.45, fontSize: 14.5, color: c.text))),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }
}

/// "Plop!": shown when a session or a coaching note puts a ball in the can.
void celebrateIfEarned(BuildContext context, {required CanState before, required CanState after}) {
  if (after.total <= before.total) return;
  final full = after.cans > before.cans, n = full ? ballsPerCan : after.balls;
  // A small tap when the ball lands in the can.
  if (!MediaQuery.of(context).disableAnimations) Future.delayed(const Duration(milliseconds: 620), HapticFeedback.mediumImpact);
  showDialog<void>(
    context: context,
    builder: (d) => Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: d.c.edge, width: 2)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 18),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CanView(balls: n, lid: false, width: 62, dropIn: true),
          const SizedBox(height: 18),
          Text(full ? t('Kaleng penuh! 🎉', 'The can is full! 🎉') : 'Plop! 🎾',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(
              full
                  ? t('Kaleng ke-${after.cans} naik ke rak. Kamu juga dapat 1 tutup kaleng buat jaga-jaga kalau minggu depan absen.',
                      'Can number ${after.cans} goes on the shelf. You also get 1 lid, in case you miss a week.')
                  : t('Bola masuk kaleng. $n dari $ballsPerCan, ${ballsPerCan - n} lagi buat kaleng penuh!',
                      "The ball is in the can. $n of $ballsPerCan, ${ballsPerCan - n} more for a full can!"),
              textAlign: TextAlign.center,
              style: TextStyle(color: d.c.muted, height: 1.45, fontSize: 14.5)),
          const SizedBox(height: 16),
          PrimaryButton(label: t('Asyik!', 'Nice!'), onPressed: () => Navigator.of(d).pop()),
        ]),
      ),
    ),
  );
}
