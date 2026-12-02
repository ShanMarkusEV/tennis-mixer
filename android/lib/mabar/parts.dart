// Small pieces the mixer screens share: avatar, level pill, tag, score box, and the confirm / type-a-line dialogs.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n.dart';
import '../theme.dart';
import 'mabar_state.dart';

/// A player's photo, or their initial.
class Avatar extends StatelessWidget {
  const Avatar(this.name, {super.key, this.photo, this.size = 34});
  final String name;
  final String? photo;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.c, url = photo != null && photo!.startsWith('https://') ? photo : null;
    final letter = name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: c.surface2, shape: BoxShape.circle, border: Border.all(color: c.edge, width: 1.5)),
      child: url == null
          ? Text(letter, style: TextStyle(fontWeight: FontWeight.w900, fontSize: size * .42, color: c.text))
          : Image.network(url,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Text(letter, style: TextStyle(fontWeight: FontWeight.w900, fontSize: size * .42, color: c.text))),
    );
  }
}

// Level colour band (1–6) for a 1–10 score, matching the six labels.
int band(num score) => score < 2.5 ? 1 : score < 4 ? 2 : score < 5.5 ? 3 : score < 6.5 ? 4 : score < 8 ? 5 : 6;

/// The level from logged games, else the level the player gave themselves, else a dash.
class LevelPill extends StatelessWidget {
  const LevelPill(this.rating, {super.key});
  final Rating? rating;

  @override
  Widget build(BuildContext context) {
    final r = rating, c = context.c;
    final num? v = r != null && r.matches > 0 && r.score != null ? r.score : r?.self;
    final text = v == null ? '–' : (r!.matches > 0 && r.score != null ? v.toStringAsFixed(1) : '$v');
    return Container(
      constraints: const BoxConstraints(minWidth: 34),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      alignment: Alignment.center,
      decoration: BoxDecoration(
          color: v == null ? c.surface2 : Palette.levelColors[band(v) - 1], borderRadius: BorderRadius.circular(8)),
      child: Text(text, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5, color: v == null ? c.muted : Palette.limeInk)),
    );
  }
}

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: context.c.surface2, borderRadius: BorderRadius.circular(8), border: Border.all(color: context.c.line)),
        child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: context.c.muted)),
      );
}

/// Games won by one side: digits only, empty means not played yet.
class ScoreBox extends StatefulWidget {
  const ScoreBox({super.key, required this.value, required this.onChanged, this.enabled = true});
  final int? value;
  final ValueChanged<int?> onChanged;
  final bool enabled;
  @override
  State<ScoreBox> createState() => _ScoreBoxState();
}

class _ScoreBoxState extends State<ScoreBox> {
  late final _ctl = TextEditingController(text: widget.value?.toString() ?? '');
  final _focus = FocusNode();

  @override
  void didUpdateWidget(ScoreBox old) {
    super.didUpdateWidget(old);
    final want = widget.value?.toString() ?? '';
    if (!_focus.hasFocus && _ctl.text != want) _ctl.text = want;
  }

  @override
  void dispose() {
    _ctl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SizedBox(
      width: 58,
      child: TextField(
        controller: _ctl,
        focusNode: _focus,
        enabled: widget.enabled,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.next,
        textAlign: TextAlign.center,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
        decoration: InputDecoration(
          hintText: '–',
          isDense: true,
          filled: true,
          fillColor: c.surface2,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.edge, width: 2)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.court, width: 2.5)),
          disabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.line, width: 2)),
        ),
        onChanged: (v) => widget.onChanged(int.tryParse(v)),
      ),
    );
  }
}

Future<bool> confirm(BuildContext context, String text, {String ok = 'OK', bool danger = false}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(text, style: const TextStyle(height: 1.4)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Batal', 'Cancel'))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(ok, style: TextStyle(fontWeight: FontWeight.w800, color: danger ? ctx.c.warn : null))),
        ],
      ),
    ) ??
    false;

/// Asks for one line (or a few). Null when cancelled.
Future<String?> askText(BuildContext context, String title,
    {String initial = '', String? hint, String? ok, int lines = 1, int max = 60, TextInputType? keyboard}) {
  final ctl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      content: TextField(
        controller: ctl,
        autofocus: true,
        minLines: lines,
        maxLines: lines == 1 ? 1 : 10,
        maxLength: lines == 1 ? max : null,
        keyboardType: keyboard ?? (lines == 1 ? TextInputType.text : TextInputType.multiline),
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(hintText: hint, counterText: ''),
        onSubmitted: lines == 1 ? (v) => Navigator.pop(ctx, v) : null,
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('Batal', 'Cancel'))),
        TextButton(
            onPressed: () => Navigator.pop(ctx, ctl.text),
            child: Text(ok ?? t('Simpan', 'Save'), style: const TextStyle(fontWeight: FontWeight.w800))),
      ],
    ),
  );
}

Future<void> copyText(String text) => Clipboard.setData(ClipboardData(text: text));

/// "Sat 5 Dec" ("Sab 5 Des" in Indonesian) for a YYYY-MM-DD date.
String dayLabel(String ymd) {
  final d = DateTime.tryParse(ymd);
  if (d == null) return ymd;
  const wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'], wdId = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
  const mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  const moId = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
  return '${(isId ? wdId : wd)[d.weekday - 1]} ${d.day} ${(isId ? moId : mo)[d.month - 1]}';
}

/// One letter for a result: W / L / D, in Indonesian M (menang) / K (kalah) / S (seri).
String resultLetter(num my, num their) => my > their ? t('M', 'W') : my < their ? t('K', 'L') : t('S', 'D');
