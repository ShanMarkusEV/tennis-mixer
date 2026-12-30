// The share picture of a played session, ported from the web app's playCard: a 1080×1350 (4:5) card for any
// app's feed, story or chat. Three frames (Skor, Polaroid, Catatan), each dark or light, with the player's own
// photo if they picked one (kept on this phone only, never uploaded), else a drawn court.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../diary/logic.dart';
import '../diary/models.dart';
import '../l10n.dart' as l10n; // with a prefix: the painter has a field called t

/// Frame key (kept in the phone's settings) -> its name in the chosen language.
Map<String, String> get cardFrames => {'skor': l10n.t('Skor', 'Score'), 'polaroid': 'Polaroid', 'catatan': l10n.t('Catatan', 'Notes')};

String _games(int n) => n == 1 ? 'game' : 'games';
const appUrl = 'https://10nis.win';

typedef _Theme = ({Color bg, Color ink, Color muted, Color line, Color accent, Color accentInk, Color paper});
const _Theme _dark = (
  bg: Color(0xFF0B1220),
  ink: Color(0xFFF2F5FA),
  muted: Color(0xFF8D97AB),
  line: Color(0x24FFFFFF),
  accent: Color(0xFFC6EF3A),
  accentInk: Color(0xFF0B1220),
  paper: Color(0xFF151D2B),
);
const _Theme _light = (
  bg: Color(0xFFF3F0E8),
  ink: Color(0xFF111A2B),
  muted: Color(0xFF6B6F78),
  line: Color(0x24111A2B),
  accent: Color(0xFF3E7B10),
  accentInk: Color(0xFFFFFFFF),
  paper: Color(0xFFE6E0D3),
);

const double _w = 1080, _h = 1350, _m = 88;

/// Draws the card and returns it as an image.
Future<ui.Image> renderPlayCard(Play p, {required String frame, required bool dark, ui.Image? photo}) async {
  // Make sure Archivo is ready, or the first card would be drawn in the fallback typeface.
  for (final w in [FontWeight.w500, FontWeight.w600, FontWeight.w700, FontWeight.w800]) {
    GoogleFonts.archivo(fontWeight: w);
  }
  try {
    await GoogleFonts.pendingFonts();
  } catch (_) {}
  final rec = ui.PictureRecorder();
  _CardPainter(p, frame, dark ? _dark : _light, photo).paint(Canvas(rec, const Rect.fromLTWH(0, 0, _w, _h)));
  return rec.endRecording().toImage(_w.toInt(), _h.toInt());
}

/// The text version of the summary. *bold* is WhatsApp/Telegram formatting; other apps show the stars as typed.
String playShareText(Play p) {
  final r = winLoss(p.games), good = topTags(tagItems(p), bad: false), bad = topTags(tagItems(p), bad: true, n: 1).firstOrNull;
  return [
    '🎾 *${l10n.t('Diary tenis', 'Tennis diary')}* · ${DateFormat('EEE, d MMM', l10n.dateLocale).format(DateTime.parse(p.startedAt).toLocal())}${p.place != null ? ' · ${p.place}' : ''}',
    l10n.t('*${r.w} menang · ${r.d > 0 ? '${r.d} seri · ' : ''}${r.l} kalah*', '*${r.w} won · ${r.d > 0 ? '${r.d} drawn · ' : ''}${r.l} lost*'),
    p.games.map((g) => '${g.won ? '✅' : g.drawn ? '🤝' : '❌'}${g.scoreText.isEmpty ? '' : ' ${g.scoreText}'}').join('  '),
    if (good.isNotEmpty) '👍 ${l10n.t('Jalan', 'Worked')}: ${good.map((x) => tags[x.t]!.good.toLowerCase()).join(', ')}',
    if (bad != null) '🎯 ${l10n.t('Fokus berikutnya', 'Next focus')}: ${tags[bad.t]!.bad.toLowerCase()}',
    if (p.lesson != null) '💡 ${p.lesson}',
    l10n.t('Catat main kamu juga 👉 $appUrl', 'Log your tennis too 👉 $appUrl'),
  ].where((s) => s.isNotEmpty).join('\n');
}

class _CardPainter {
  _CardPainter(this.p, this.frame, this.t, this.photo);
  final Play p;
  final String frame;
  final _Theme t;
  final ui.Image? photo;
  late Canvas x;

  TextPainter _tp(String s, double size, FontWeight w, Color color, double spacing) => TextPainter(
        text: TextSpan(text: s, style: GoogleFonts.archivo(fontSize: size, fontWeight: w, color: color, letterSpacing: spacing, height: 1)),
        textDirection: ui.TextDirection.ltr,
        maxLines: 1,
      )..layout();

  double _measure(String s, double size, FontWeight w) => _tp(s, size, w, t.ink, 0).width;

  /// Draws one line with its baseline at [y]; [align] -1 left, 0 centre, 1 right of [dx]. Returns its width.
  double _text(String s, double dx, double y, double size, FontWeight w, Color color, {int align = -1, double spacing = 0}) {
    final tp = _tp(s, size, w, color, spacing);
    final left = align < 0 ? dx : align == 0 ? dx - tp.width / 2 : dx - tp.width;
    tp.paint(x, Offset(left, y - tp.computeDistanceToActualBaseline(TextBaseline.alphabetic)));
    return tp.width;
  }

  void _rect(double l, double top, double w, double h, Color c) => x.drawRect(Rect.fromLTWH(l, top, w, h), Paint()..color = c);

  /// The photo, cropped to fill the box.
  void _cover(ui.Image img, Rect box) {
    final sc = math.max(box.width / img.width, box.height / img.height), sw = box.width / sc, sh = box.height / sc;
    x.drawImageRect(img, Rect.fromLTWH((img.width - sw) / 2, (img.height - sh) / 2, sw, sh), box, Paint()..filterQuality = FilterQuality.high);
  }

  /// A top-down hard court, for frames without a photo.
  void _court(Rect b) {
    x.drawRect(b, Paint()..color = const Color(0xFF2F6F4E));
    final ix = b.left + b.width * .12, iy = b.top + b.height * .08, iw = b.width * .76, ih = b.height * .84;
    x.drawRect(Rect.fromLTWH(ix, iy, iw, ih), Paint()..color = const Color(0xFF3B7FB8));
    final line = Paint()
      ..color = const Color(0xEBFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(3, b.width / 160);
    x.drawRect(Rect.fromLTWH(ix, iy, iw, ih), line);
    final sx = iw * .125, s1 = iy + ih * .23, s2 = iy + ih * .77;
    x.drawLine(Offset(ix + sx, iy), Offset(ix + sx, iy + ih), line);
    x.drawLine(Offset(ix + iw - sx, iy), Offset(ix + iw - sx, iy + ih), line);
    x.drawLine(Offset(ix + sx, s1), Offset(ix + iw - sx, s1), line);
    x.drawLine(Offset(ix + sx, s2), Offset(ix + iw - sx, s2), line);
    x.drawLine(Offset(ix + iw / 2, s1), Offset(ix + iw / 2, s2), line);
    x.drawLine(Offset(b.left + b.width * .06, iy + ih / 2), Offset(b.left + b.width * .94, iy + ih / 2), line..strokeWidth = line.strokeWidth * 1.8);
    x.drawCircle(Offset(ix + iw * .7, iy + ih * .32), b.width / 38, Paint()..color = const Color(0xFFD9F24A));
  }

  /// Results as tiles: filled for a win, outlined for a loss. Returns the height used.
  double _tiles(double y, double size, double maxW) {
    final gap = size * .18, per = math.max(1, ((maxW + gap) / (size + gap)).floor());
    final games = p.games.take(per * 2).toList(), rows = (games.length / per).ceil();
    for (final (i, g) in games.indexed) {
      final left = _m + (i % per) * (size + gap), top = y + (i ~/ per) * (size + gap);
      final rr = RRect.fromRectAndRadius(Rect.fromLTWH(left, top, size, size), Radius.circular(size * .22));
      x.drawRRect(
          rr,
          g.won
              ? (Paint()..color = t.accent)
              : (Paint()
                ..color = t.line
                ..style = PaintingStyle.stroke
                ..strokeWidth = 3));
      final lbl = g.scoreText.isEmpty ? (g.won ? '✓' : g.drawn ? '=' : '✕') : g.scoreText;
      _text(lbl, left + size / 2, top + size * .62, lbl.length > 3 ? size * .3 : size * .36, FontWeight.w800, g.won ? t.accentInk : t.muted, align: 0);
    }
    return rows * (size + gap);
  }

  List<String> _wrap(String s, double maxW, double size, FontWeight w) {
    final out = [''];
    for (final word in s.split(RegExp(r'\s+'))) {
      final tt = '${out.last} $word'.trim();
      if (_measure(tt, size, w) > maxW && out.last.isNotEmpty) {
        out.add(word);
      } else {
        out[out.length - 1] = tt;
      }
    }
    return out;
  }

  void paint(Canvas canvas) {
    x = canvas;
    final r = winLoss(p.games), n = p.games.length;
    final head = praise(r.w, r.l, p.id, r.d).h.replaceAll(RegExp(r"[^\p{L}\p{N}\s,.!?'-]", unicode: true), '').trim();
    final day = DateFormat('EEEE, d MMMM', l10n.dateLocale).format(DateTime.parse(p.startedAt).toLocal());
    final where = p.place != null ? ' · ${p.place}' : '';
    _rect(0, 0, _w, _h, t.bg);

    if (frame == 'polaroid') {
      _rect(0, 0, _w, _h, t.paper);
      x.save();
      x.translate(_w / 2, 600);
      x.rotate(-0.035);
      const fw = 820.0, fh = 960.0, pw = fw - 80, ph = 700.0, px = -fw / 2 + 40, py = -fh / 2 + 40;
      x.drawRect(
          const Rect.fromLTWH(-fw / 2, -fh / 2 + 18, fw, fh),
          Paint()
            ..color = const Color(0x47000000)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 25));
      _rect(-fw / 2, -fh / 2, fw, fh, const Color(0xFFFBFAF6));
      const box = Rect.fromLTWH(px, py, pw, ph);
      photo != null ? _cover(photo!, box) : _court(box);
      _text(
          r.w > 0
              ? l10n.t('Menang ${r.w} dari $n game', 'Won ${r.w} of $n ${_games(n)}')
              : l10n.t('$n game, tetap semangat', '$n ${_games(n)}, keep going'),
          px, py + ph + 96, 56, FontWeight.w800, const Color(0xFF111A2B));
      _text('$day$where', px, py + ph + 150, 30, FontWeight.w500, const Color(0xFF6B6F78));
      x.restore();
      _text('10nis.win', _w / 2, _h - 72, 28, FontWeight.w700, t.muted, align: 0, spacing: 2);
      return;
    }

    if (frame == 'catatan') {
      _text(l10n.t('DIARY TENIS', 'TENNIS DIARY'), _m, 140, 24, FontWeight.w700, t.muted, spacing: 4);
      _text('$day$where', _m, 192, 36, FontWeight.w600, t.ink);
      var y = 250.0;
      if (photo != null) {
        final box = Rect.fromLTWH(_m, y, _w - 2 * _m, 300);
        x.save();
        x.clipRRect(RRect.fromRectAndRadius(box, const Radius.circular(28)));
        _cover(photo!, box);
        x.restore();
        y += 310;
      } else {
        y += 40;
      }
      final bs = photo != null ? 230.0 : 340.0, k = bs / 340;
      final bw = _text('${r.w}', _m - 8, y + 300 * k, bs, FontWeight.w800, t.accent);
      final side = 56 * math.max<double>(k, .8);
      _text(l10n.t('game', _games(r.w)), _m + bw + 28, y + 200 * k, side, FontWeight.w600, t.ink);
      _text(l10n.t('menang', 'won'), _m + bw + 28, y + 266 * k, side, FontWeight.w600, t.ink);
      _text(l10n.t('dari $n game', 'of $n ${_games(n)}'), _m + bw + 28, y + 310 * k, 28, FontWeight.w500, t.muted);
      y += 370 * k;
      _rect(_m, y, _w - 2 * _m, 2, t.line);
      y += 22;
      final rows = math.max(1, ((_h - 170 - y) / 58).floor());
      for (final (i, g) in p.games.take(rows).indexed) {
        final yy = y + 42 + i * 58;
        _text('Game ${i + 1}', _m, yy, 32, FontWeight.w500, t.muted);
        _text(g.won ? l10n.t('Menang', 'Won') : g.drawn ? l10n.t('Seri', 'Draw') : l10n.t('Kalah', 'Lost'), _m + 260, yy, 32, FontWeight.w700, g.won ? t.accent : t.ink);
        _text(g.scoreText, _w - _m, yy, 34, FontWeight.w700, t.ink, align: 1);
      }
      if (n > rows) _text(l10n.t('+ ${n - rows} game lagi', '+ ${n - rows} more ${_games(n - rows)}'), _m, y + 42 + rows * 58, 28, FontWeight.w500, t.muted);
      _rect(_m, _h - 130, _w - 2 * _m, 2, t.line);
      _text('10nis.win', _m, _h - 76, 30, FontWeight.w800, t.ink);
      _text(head, _w - _m, _h - 76, 28, FontWeight.w500, t.muted, align: 1);
      return;
    }

    // Skor: a scoreboard
    double y;
    if (photo != null) {
      _cover(photo!, const Rect.fromLTWH(0, 0, _w, 560));
      x.drawRect(
          const Rect.fromLTWH(0, 0, _w, 200),
          Paint()
            ..shader = ui.Gradient.linear(Offset.zero, const Offset(0, 200), const [Color(0x73000000), Color(0x00000000)]));
      _text('10nis', _m, 110, 40, FontWeight.w800, Colors.white);
      _text(day, _w - _m, 108, 28, FontWeight.w600, const Color(0xE6FFFFFF), align: 1);
      y = 560;
    } else {
      _text('10nis', _m, 130, 40, FontWeight.w800, t.ink);
      _text(day, _w - _m, 128, 28, FontWeight.w600, t.muted, align: 1);
      _rect(_m, 170, _w - 2 * _m, 2, t.line);
      y = 190;
    }
    final top = y + (photo != null ? 90 : 140);
    final kicker = '${l10n.t('HASIL MAIN', 'RESULTS')}${p.place != null ? ' · ${p.place!.toUpperCase()}' : ''}';
    _text(kicker.substring(0, math.min(40, kicker.length)), _m, top, 24, FontWeight.w700, t.muted, spacing: 4);
    final bs = photo != null ? 230.0 : 320.0, by = top + bs * .88;
    final w1 = _text('${r.w}', _m - 6, by, bs, FontWeight.w800, t.accent);
    final dash = _text('–', _m - 6 + w1 + bs * .04, by, bs, FontWeight.w800, t.muted);
    _text('${r.l}', _m - 6 + w1 + dash + bs * .08, by, bs, FontWeight.w800, t.ink);
    _text(l10n.t('menang', 'won'), _m, by + 52, 30, FontWeight.w600, t.accent);
    _text(l10n.t('kalah', 'lost'), _m + w1 + dash + bs * .08, by + 52, 30, FontWeight.w600, t.muted);
    final ty = by + 110, th = _tiles(ty, photo != null ? 84 : 104, _w - 2 * _m);
    final lines = _wrap(head, _w - 2 * _m, 54, FontWeight.w600).take(2).toList(), hy = ty + th + 100;
    if (hy + (lines.length - 1) * 64 < _h - 160) {
      for (final (i, l) in lines.indexed) {
        _text(l, _m, hy + i * 64, 54, FontWeight.w600, t.ink);
      }
    }
    _rect(_m, _h - 120, _w - 2 * _m, 2, t.line);
    _text(l10n.t('Catat diary tenismu di 10nis.win', 'Log your tennis diary at 10nis.win'), _m, _h - 66, 28, FontWeight.w500, t.muted);
  }
}
