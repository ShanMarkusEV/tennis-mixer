// The opening animation, played once over Home when the app starts: the "1" rises, the ball drops in and
// bounces into place as the "0", "nis" slides out from behind it, then the tagline. About 1.9 seconds; a tap
// skips it, and phones set to reduce motion do not get it at all.
import 'dart:math' as math;

import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'theme.dart';

class IntroOverlay extends StatefulWidget {
  const IntroOverlay({super.key, required this.child});
  final Widget child;
  @override
  State<IntroOverlay> createState() => _IntroOverlayState();
}

class _IntroOverlayState extends State<IntroOverlay> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1950));
  bool _done = false, _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.of(context).disableAnimations) {
      _done = true;
    } else {
      _c.forward().whenComplete(() {
        if (mounted) setState(() => _done = true);
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  // Skip: jump to the fade-out.
  void _skip() {
    if (_c.value < _fadeFrom) _c.forward(from: _fadeFrom);
  }

  static const _fadeFrom = .87;

  @override
  Widget build(BuildContext context) {
    if (_done) return widget.child;
    final c = context.c;
    double part(double from, double to, [Curve curve = Curves.easeOutCubic]) =>
        curve.transform(((_c.value - from) / (to - from)).clamp(0, 1).toDouble());
    return Stack(children: [
      widget.child,
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _skip,
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final tag = part(.50, .66);
              return Opacity(
                opacity: 1 - part(_fadeFrom, 1, Curves.easeIn),
                child: ColoredBox(
                  color: c.bg,
                  child: Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox(
                        width: 260,
                        height: 110,
                        child: CustomPaint(
                          painter: _Wordmark(
                            one: part(0, .2),
                            ball: part(.08, .46, Curves.bounceOut),
                            nis: part(.38, .58),
                            ink: c.text,
                            seam: c.bg,
                            font: GoogleFonts.archivo(fontWeight: FontWeight.w900, height: 1).fontFamily,
                          ),
                        ),
                      ),
                      Opacity(
                        opacity: tag,
                        child: Transform.translate(
                          offset: Offset(0, 8 * (1 - tag)),
                          child: Text(
                            t('Catat main. Naik level.', 'Log your play. Level up.'),
                            style: GoogleFonts.archivo(color: c.muted, fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: .2, decoration: TextDecoration.none),
                          ),
                        ),
                      ),
                    ]),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ]);
  }
}

/// "10nis" with the ball as the 0, drawn in a box 50 units tall (the digit height), like the app icon.
class _Wordmark extends CustomPainter {
  _Wordmark({required this.one, required this.ball, required this.nis, required this.ink, required this.seam, required this.font});
  final double one, ball, nis; // each 0 → 1
  final Color ink, seam;
  final String? font;

  @override
  void paint(Canvas canvas, Size size) {
    final text = TextPainter(
      text: TextSpan(text: 'nis', style: TextStyle(fontFamily: font, fontWeight: FontWeight.w900, fontSize: 70, height: 1, color: ink, letterSpacing: -1.5)),
      textDirection: TextDirection.ltr,
    )..layout();
    const oneW = 23.0, r = 25.0, ballX = oneW + 5 + r, textX = ballX + r + 5;
    final total = textX + text.width, s = math.min(size.width / total, size.height / 70);
    canvas.translate((size.width - total * s) / 2, (size.height - 50 * s) / 2);
    canvas.scale(s);

    // "nis" slides out from behind the ball.
    if (nis > 0) {
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(ballX, -20, total + 4, 80));
      final baseline = text.computeDistanceToActualBaseline(TextBaseline.alphabetic);
      canvas.saveLayer(null, Paint()..color = Colors.white.withValues(alpha: nis));
      text.paint(canvas, Offset(textX - (1 - nis) * 40, 50 - baseline));
      canvas.restore();
      canvas.restore();
    }

    // The "1" rises into place.
    if (one > 0) {
      final p = Path()
        ..moveTo(9, 50)
        ..lineTo(9, 16)
        ..lineTo(0, 21)
        ..lineTo(0, 9)
        ..lineTo(14, 0)
        ..lineTo(23, 0)
        ..lineTo(23, 50)
        ..close();
      canvas.save();
      canvas.translate(0, 18 * (1 - one));
      canvas.drawPath(p, Paint()..color = ink.withValues(alpha: one));
      canvas.restore();
    }

    // The ball drops from above, bounces, and stops turning as it settles.
    if (ball > 0) {
      canvas.save();
      canvas.translate(ballX, 25 - 190 * (1 - ball));
      canvas.rotate(-2.4 * (1 - ball));
      final circle = Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: r));
      canvas.drawPath(circle, Paint()..color = Palette.lime);
      canvas.clipPath(circle);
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
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Wordmark o) => o.one != one || o.ball != ball || o.nis != nis || o.ink != ink;
}
