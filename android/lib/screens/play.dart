// The Main tab (the web app's /catat): start a session, then log each game while playing, until "Selesai main".
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../coaching/coaching_logic.dart';
import '../coaching/coaching_screens.dart';
import '../coaching/coaching_state.dart';
import '../diary/content.dart';
import '../diary/logic.dart';
import '../diary/models.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'sheets.dart';

class PlayScreen extends StatefulWidget {
  const PlayScreen({super.key, required this.state, required this.coaching, required this.onFinished, required this.onHome});
  final AppState state;
  final CoachingState coaching;
  final void Function(Play) onFinished; // opens the summary
  final VoidCallback onHome;
  @override
  State<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends State<PlayScreen> {
  late final place = TextEditingController(text: widget.state.lastPlace);

  @override
  void dispose() {
    place.dispose();
    super.dispose();
  }

  Future<void> _end(Play op) async {
    final state = widget.state;
    if (op.games.isEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(title: Text(t('Belum ada game yang dicatat', 'No games logged yet')), content: Text(t('Hapus sesi ini?', 'Delete this session?')), actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(t('Batal', 'Cancel'))),
          TextButton(onPressed: () => Navigator.pop(d, true), child: Text(t('Hapus', 'Delete'))),
        ]),
      );
      if (ok == true) {
        await state.deletePlay(op);
        widget.onHome();
      }
      return;
    }
    if (!await showNotesSheet(context, state, op, finishing: true)) return;
    state.finishPlay(op);
    HapticFeedback.heavyImpact(); // a firm buzz: the session is done
    widget.onFinished(op);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state, op = state.openPlay;
    return op == null ? _start(context) : _playing(context, op);
  }

  Widget _start(BuildContext context) {
    final state = widget.state, c = context.c, double_ = state.lastFormat == 'double';
    return AppPage(children: [
      Kicker(t('Main sendiri', 'Solo play')),
      TitleText(t('Mulai main', 'Start playing')),
      Muted(t('Catat tiap game waktu main. Skor dan lawan nggak wajib.', 'Log each game as you play. Score and opponent are optional.'), size: 15),
      const SizedBox(height: 14),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Label(t('Main apa?', 'What are you playing?')),
          const SizedBox(height: 8),
          Seg(options: formatName, value: state.lastFormat, onChanged: state.setLastFormat),
          const SizedBox(height: 8),
          Muted(
              double_
                  ? t('Double: menang dihitung penuh, kalah dihitung setengah ke level kamu.', 'Doubles: a win counts in full, a loss counts half toward your level.')
                  : t('Single: menang dan kalah dihitung penuh ke level kamu.', 'Singles: wins and losses count in full toward your level.'),
              size: 12.5),
          const SizedBox(height: 14),
          Label(t('Main di mana? (opsional)', 'Where are you playing? (optional)')),
          const SizedBox(height: 8),
          TextField(
            controller: place,
            maxLength: 120,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              hintText: t('Contoh: Senayan, lapangan komplek', 'Example: Senayan, the local court'),
              counterText: '',
              filled: true,
              fillColor: c.surface2,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.edge, width: 2)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.edge, width: 2)),
            ),
          ),
        ]),
      ),
      PrimaryButton(
          label: t('Mulai main', 'Start playing'), icon: Icons.sports_tennis, onPressed: () => state.startPlay(place: place.text, format: state.lastFormat)),
      const SizedBox(height: 10),
      // Not playing today but had a lesson: the coaching note starts here too.
      PinBar(
        leading: const CoachPill(),
        title: t('Habis coaching?', 'Just had coaching?'),
        subtitle: t('Catat yang diajarkan, kata kunci, dan PR-nya', 'Log what you were taught, the key words, and the homework'),
        onTap: () => openCoachingForm(context, widget.coaching),
      ),
      const SizedBox(height: 4),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Label('💡 Tips'),
          const SizedBox(height: 6),
          Text(tips[DateTime.now().day % tips.length], style: const TextStyle(height: 1.4)),
        ]),
      ),
    ]);
  }

  Widget _playing(BuildContext context, Play op) {
    final state = widget.state, c = context.c;
    final r = winLoss(op.games), st = streakOf(op.games), n = op.games.length;
    final quotes = [
      if (st.n >= 2 && st.res == 'W') t('${st.n} menang beruntun. Pertahankan!', '${st.n} wins in a row. Keep it up!'),
      if (st.n >= 2 && st.res == 'L') t('Satu game bagus bisa mengubah semuanya', 'One good game can change everything'),
      ...hype,
    ];
    // Tips for this session first: the cue for anything marked "kurang", then the general ones.
    // The coach's words from the last 14 days come before everything else.
    final sessionTips = {
      for (final l in recentCoachings(widget.coaching.list, 14))
        for (final cue in cuesOf(l)) t('Kata pelatih: $cue', 'Coach says: $cue'),
      for (final x in topTags(tagItems(op), bad: true, n: 3)) '${tags[x.t]!.bad}: ${coach[x.t]!.cue}',
      ...tips,
    }.toList();
    final hasNotes = op.good.isNotEmpty || op.bad.isNotEmpty || op.lesson != null;
    const offs = [0.0, 24, 40, 24, 0, -24, -40, -24]; // the zig-zag of the path

    Widget stepRow(int i, {Game? g}) {
      final next = g == null, color = next ? Palette.lime : (g.won ? c.green : c.warn);
      void open() => showGameSheet(context, state, op, next ? null : i);
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          SizedBox(
            width: 104,
            child: Transform.translate(
              offset: Offset(offs[i % offs.length] * .6, 0),
              child: Center(
                child: Material(
                  color: color,
                  shape: CircleBorder(side: BorderSide(color: c.edge, width: 2)),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: open,
                    child: SizedBox(
                      width: 52,
                      height: 52,
                      child: Icon(next ? Icons.add : (g.won ? Icons.check : Icons.close), color: next ? Palette.limeInk : Colors.white, size: 28),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: Material(
              color: c.surface,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: next ? Palette.lime : c.edge, width: 2)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: open,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(
                        child: Text(next ? 'Game ${i + 1}' : '${g.won ? t('Menang', 'Won') : t('Kalah', 'Lost')}${g.scoreText.isEmpty ? '' : ' ${g.scoreText}'}',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      ),
                      Muted(next ? t('berikutnya', 'next') : 'Game ${i + 1}', size: 12.5),
                    ]),
                    if (next)
                      Muted(
                          n > 0
                              ? t('Habis main, tap di sini. 5 detik.', 'After the game, tap here. 5 seconds.')
                              : t('Habis game pertama, tap di sini. Cuma 5 detik.', 'After your first game, tap here. Just 5 seconds.'),
                          size: 12.5),
                    if (g?.note != null) Muted('“${g!.note}”', size: 12.5),
                  ]),
                ),
              ),
            ),
          ),
        ]),
      );
    }

    return AppPage(children: [
      Kicker('${t('Lagi main', 'Playing')} · ${formatName[op.format]}${op.place != null ? ' · ${op.place}' : ''}'),
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final (v, label, color) in [(r.w, t('menang', 'won'), c.green), (r.l, t('kalah', 'lost'), c.warn)])
          Padding(
            padding: const EdgeInsets.only(right: 22),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('$v', style: TextStyle(fontSize: 56, fontWeight: FontWeight.w900, height: 1, color: color)),
              const SizedBox(width: 6),
              Padding(padding: const EdgeInsets.only(bottom: 8), child: Muted(label, size: 14)),
            ]),
          ),
        const Spacer(),
        if (st.n >= 2 && st.res == 'W')
          Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('🔥 ${st.n}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900))),
      ]),
      const SizedBox(height: 6),
      Muted('“${quotes[n % quotes.length]}”', size: 14),
      const SizedBox(height: 16),
      for (final (i, g) in op.games.indexed) stepRow(i, g: g),
      stepRow(n),
      const SizedBox(height: 6),
      AppCard(
        onTap: () => showNotesSheet(context, state, op),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Label(t('📝 Catatan sesi', '📝 Session notes')),
          const SizedBox(height: 6),
          if (!hasNotes)
            Muted(
                t('Yang jalan bagus & yang kurang, sekali aja buat sesi ini. Isi kapan pun, atau nanti waktu selesai.',
                    'What went well & what needs work, just once for this session. Fill it in any time, or when you finish.'),
                size: 13)
          else ...[
            if (op.good.isNotEmpty) Text('👍 ${op.good.map((k) => tags[k]?.good ?? k).join(', ')}', style: const TextStyle(fontSize: 13.5)),
            if (op.bad.isNotEmpty) Text('👎 ${op.bad.map((k) => tags[k]?.bad ?? k).join(', ')}', style: const TextStyle(fontSize: 13.5)),
            if (op.lesson != null) Text('“${op.lesson}”', style: const TextStyle(fontSize: 13.5, fontStyle: FontStyle.italic)),
            Muted(t('Tap untuk ubah', 'Tap to edit'), size: 12.5),
          ],
        ]),
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Label('💡 Tips'),
          const SizedBox(height: 6),
          Text(sessionTips[n % sessionTips.length], style: const TextStyle(height: 1.4)),
        ]),
      ),
      const SizedBox(height: 8),
      Center(child: SoftButton(label: t('Selesai main', 'Finish playing'), icon: Icons.emoji_events, onPressed: () => _end(op))),
      const SizedBox(height: 12),
      Muted(
          state.user != null
              ? t('Tersimpan di HP ini dan di akunmu.', 'Saved on this phone and in your account.')
              : t('Tersimpan di HP ini.', 'Saved on this phone.'),
          size: 12,
          align: TextAlign.center),
    ]);
  }
}
