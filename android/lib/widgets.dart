// Shared building blocks in the web app's style: hard-edged cards, lime primary buttons, small caps labels.
import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'diary/content.dart';
import 'diary/logic.dart';
import 'l10n.dart';
import 'latihan/latihan.dart';
import 'theme.dart';

class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: c.edge, width: 2)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: SizedBox(width: double.infinity, child: child))),
      ),
    );
  }
}

/// The lime main action.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, this.icon, this.onPressed});
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: onPressed,
          icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: 20),
          label: Text(label),
          style: FilledButton.styleFrom(
            backgroundColor: Palette.lime,
            foregroundColor: Palette.limeInk,
            disabledBackgroundColor: context.c.surface2,
            padding: const EdgeInsets.symmetric(vertical: 16),
            textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: context.c.edge, width: 2)),
          ),
        ),
      );
}

class Label extends StatelessWidget {
  const Label(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Text(text.toUpperCase(),
      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, letterSpacing: 1.2, color: context.c.court));
}

class SectionHead extends StatelessWidget {
  const SectionHead(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
        child: Row(children: [Expanded(child: Label(text)), ?trailing]),
      );
}

class Muted extends StatelessWidget {
  const Muted(this.text, {super.key, this.size = 13.5, this.align});
  final String text;
  final double size;
  final TextAlign? align;
  @override
  Widget build(BuildContext context) =>
      Text(text, textAlign: align, style: TextStyle(color: context.c.muted, fontSize: size, height: 1.4));
}

/// A row that opens something: a coloured pill or icon, a title, a line under it, an arrow.
class PinBar extends StatelessWidget {
  const PinBar({super.key, required this.leading, required this.title, this.subtitle, this.extra, this.onTap, this.filled = false});
  final Widget leading;
  final String title;
  final String? subtitle;
  final String? extra; // one more line in the text colour, e.g. the rackets used ('' or null: none)
  final VoidCallback? onTap;
  final bool filled; // the court-blue version, for the session being played

  @override
  Widget build(BuildContext context) {
    final c = context.c, fg = filled ? Colors.white : c.text;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: filled ? c.court : c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: c.edge, width: 2)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              leading,
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: fg)),
                  if (subtitle != null)
                    Text(subtitle!, style: TextStyle(fontSize: 12.5, height: 1.35, color: filled ? Colors.white70 : c.muted)),
                  if (extra != null && extra!.isNotEmpty)
                    Text(extra!, style: TextStyle(fontSize: 12.5, height: 1.35, fontWeight: FontWeight.w600, color: fg)),
                ]),
              ),
              Icon(Icons.arrow_forward, size: 20, color: filled ? Palette.lime : fg),
            ]),
          ),
        ),
      ),
    );
  }
}

/// "3–1" on green when the session was won overall, on orange when not; a drawn game is court blue.
class ResultPill extends StatelessWidget {
  const ResultPill(this.text, {super.key, required this.won, this.drawn = false});
  final String text;
  final bool won, drawn;
  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 38),
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: drawn ? context.c.court : won ? context.c.green : context.c.warn, borderRadius: BorderRadius.circular(9)),
        child: Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14)),
      );
}

/// Coaching for one weakness: why it happens, the cue to remember, one drill.
class CoachCard extends StatelessWidget {
  const CoachCard(this.tag, {super.key, this.times = 0, this.app});
  final String tag;
  final int times;
  final AppState? app; // given: a button opens the technique in Latihan

  @override
  Widget build(BuildContext context) {
    final co = coach[tag]!;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Label('${tags[tag]!.bad}${times > 0 ? ' · $times×' : ''}'),
        const SizedBox(height: 6),
        Text(co.why, style: const TextStyle(height: 1.4)),
        const SizedBox(height: 10),
        Text('“${co.cue}”', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, height: 1.3)),
        const SizedBox(height: 10),
        Text.rich(TextSpan(children: [
          const TextSpan(text: 'Drill: ', style: TextStyle(fontWeight: FontWeight.w800)),
          TextSpan(text: co.drill),
        ]), style: const TextStyle(height: 1.4)),
        if (app != null && co.slug != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: SoftButton(label: t('Pelajari tekniknya', 'Learn the technique'), icon: Icons.sports_tennis, onPressed: () => openLatihan(context, app!, co.slug)),
          ),
      ]),
    );
  }
}

/// The page frame: scrolls, keeps to a phone-width column, 16px side gutters.
class AppPage extends StatelessWidget {
  const AppPage({super.key, required this.children, this.onRefresh});
  final List<Widget> children;
  final Future<void> Function()? onRefresh; // pull down to reload from the server
  @override
  Widget build(BuildContext context) {
    final list = ListView(
        physics: onRefresh == null ? null : const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: children);
    return SafeArea(
      child: onRefresh == null
          ? list
          : RefreshIndicator(onRefresh: onRefresh!, color: Palette.limeInk, backgroundColor: Palette.lime, child: list),
    );
  }
}

class Kicker extends StatelessWidget {
  const Kicker(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 4), child: Label(text));
}

class TitleText extends StatelessWidget {
  const TitleText(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, height: 1.1, letterSpacing: -.5)),
      );
}

/// Two or more choices side by side, one picked (the web app's `.seg`).
class Seg extends StatelessWidget {
  const Seg({super.key, required this.options, required this.value, required this.onChanged});
  final Map<String, String> options; // value -> label
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.edge, width: 2)),
      child: Row(children: [
        for (final e in options.entries)
          Expanded(
            child: Material(
              color: e.key == value ? Palette.lime : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onChanged(e.key),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(e.value,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: e.key == value ? Palette.limeInk : c.text)),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// A smaller, quieter button (the web app's `.btn.sm.soft`).
class SoftButton extends StatelessWidget {
  const SoftButton({super.key, required this.label, this.icon, this.onPressed, this.danger = false});
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: 16),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: danger ? c.warn : c.text,
        backgroundColor: c.surface2,
        side: BorderSide(color: c.edge, width: 2),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}

void toast(BuildContext context, String msg) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 2), behavior: SnackBarBehavior.floating));
