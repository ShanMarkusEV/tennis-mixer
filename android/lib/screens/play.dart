// The Main tab (the web app's /catat): start a session, then log each game while playing, until "Selesai main".
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../coaching/coaching_logic.dart';
import '../coaching/coaching_screens.dart';
import '../coaching/coaching_state.dart';
import '../diary/content.dart';
import '../diary/logic.dart';
import '../diary/models.dart';
import '../gear/racket_chips.dart';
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
  List<String>? rackets; // null: the ones picked last time
  // Mulai main from a Kuyy/Reclub link: what was pasted, and what /api/import read from it.
  final link = TextEditingController();
  Map<String, dynamic>? linkData;
  bool checking = false;

  @override
  void dispose() {
    place.dispose();
    link.dispose();
    super.dispose();
  }

  Map<String, Object?> _guessProps(Map<String, dynamic> d) {
    final g = d['kind'];
    return {'source': d['source'], 'guess': g is Map ? g['kind'] : null, 'sure': g is Map && g['sure'] == true};
  }

  Future<void> _checkLink() async {
    FocusScope.of(context).unfocus();
    setState(() {
      linkData = null;
      checking = true;
    });
    try {
      final d = await widget.coaching.readLink(link.text, trackAs: null);
      widget.state.track('import', {..._guessProps(d), 'kind': 'start_check'});
      if (mounted) setState(() => linkData = d);
    } catch (e) {
      if (mounted) toast(context, '$e');
    } finally {
      if (mounted) setState(() => checking = false);
    }
  }

  // The player chose: a mabar starts a diary session at that venue, coaching opens the coaching form filled in.
  void _startFromLink(String kind) {
    final d = linkData, state = widget.state;
    if (d == null) return;
    state.track('import', {..._guessProps(d), 'kind': 'start_$kind'});
    setState(() {
      linkData = null;
      link.clear();
    });
    if (kind == 'coaching') {
      openCoachingForm(context, widget.coaching, null, d);
      return;
    }
    // Doubles or singles from the title, else the last choice.
    final title = '${d['title'] ?? ''}'.toLowerCase();
    final fmt = RegExp(r'\b(doubles?|ganda)\b').hasMatch(title)
        ? 'double'
        : RegExp(r'\b(singles?|tunggal)\b').hasMatch(title)
            ? 'single'
            : state.lastFormat;
    state.setLastFormat(fmt);
    final venue = '${d['venue'] ?? ''}';
    place.text = venue.substring(0, venue.length.clamp(0, 120));
    final gear = state.gear, ids = gear?.inBag(rackets ?? gear.lastRackets) ?? const <String>[];
    gear?.rememberRackets(ids);
    state.startPlay(place: place.text, format: fmt, rackets: ids);
    rackets = null;
  }

  Widget _linkCard(BuildContext context) {
    final c = context.c, d = linkData, g = d?['kind'] is Map ? d!['kind'] as Map : null;
    final first = g?['kind'] == 'coaching' ? 'coaching' : 'mabar', other = first == 'mabar' ? 'coaching' : 'mabar', sure = g?['sure'] == true;
    final date = d?['activity'] is Map ? '${(d!['activity'] as Map)['date'] ?? ''}' : '';
    final day = DateTime.tryParse(date);
    final dayText = day == null ? null : DateFormat('EEE, d MMM', dateLocale).format(day);
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    String kindName(String k, {bool emoji = false}) => k == 'mabar' ? 'mabar${emoji ? ' 🎾' : ''}' : 'coaching${emoji ? ' 🧑‍🏫' : ''}';
    Widget btn(String kind, bool main) {
      final label = kind == 'mabar' ? t('🎾 Mulai mabar', '🎾 Start mabar') : t('🧑‍🏫 Catat coaching', '🧑‍🏫 Log coaching');
      return main ? PrimaryButton(label: label, onPressed: () => _startFromLink(kind)) : SoftButton(label: label, onPressed: () => _startFromLink(kind));
    }

    final b = OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.edge, width: 2));
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Label(t('Dari Kuyy / Reclub?', 'From Kuyy / Reclub?')),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: TextField(
              controller: link,
              keyboardType: TextInputType.url,
              autocorrect: false,
              textInputAction: TextInputAction.go,
              onSubmitted: (_) => _checkLink(),
              onChanged: (_) {
                if (linkData != null) setState(() => linkData = null);
              },
              decoration: InputDecoration(
                  hintText: t('Tempel link kuyy.id atau reclub.co', 'Paste a kuyy.id or reclub.co link'),
                  hintStyle: TextStyle(color: c.faint),
                  filled: true,
                  fillColor: c.surface2,
                  border: b,
                  enabledBorder: b,
                  isDense: true),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: checking ? null : _checkLink,
            style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
            child: Text(checking ? t('Membaca…', 'Reading…') : t('Cek', 'Check')),
          ),
        ]),
        const SizedBox(height: 8),
        if (d == null)
          Muted(t('Tempel link aktivitasnya. 10nis cek itu mabar atau coaching, lalu isi tempatnya.', 'Paste the activity link. 10nis checks whether it is a mabar or coaching, then fills in the place.'),
              size: 12.5)
        else ...[
          Text('${d['title'] ?? t('Aktivitas ${d['source']}', '${d['source']} activity')}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          Muted([d['source'], dayText, d['venue']].where((x) => x != null && '$x'.isNotEmpty).join(' · '), size: 12.5),
          if (d['partial'] == true)
            Muted(t('Link ini cuma memuat judulnya. Tempat dan tanggal isi sendiri, ya.', 'This link only has the title. Fill in the place and date yourself.'), size: 12.5),
          const SizedBox(height: 8),
          Text(
              sure
                  ? t('Kelihatannya ${kindName(first, emoji: true)}.', 'Looks like ${kindName(first, emoji: true)}.')
                  : g != null
                      ? t('Mungkin ${kindName(first)}, tapi kurang yakin. Yang mana?', 'Maybe ${kindName(first)}, but not sure. Which one?')
                      : t('Ini mabar atau coaching?', 'Is this a mabar or coaching?'),
              style: const TextStyle(fontWeight: FontWeight.w700)),
          if (date.isNotEmpty && dayText != null && date != today)
            Muted(
                t('Aktivitas ini tanggal $dayText.${first == 'mabar' ? ' Sesi main dicatat mulai sekarang.' : ''}',
                    'This activity is on $dayText.${first == 'mabar' ? ' The session is logged from now.' : ''}'),
                size: 12.5),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [btn(first, sure), btn(other, false)]),
        ],
      ]),
    );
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
    final state = widget.state, c = context.c, double_ = state.lastFormat == 'double', gear = state.gear;
    return AppPage(children: [
      Kicker(t('Main sendiri', 'Solo play')),
      TitleText(t('Mulai main', 'Start playing')),
      Muted(t('Catat tiap game waktu main. Skor dan lawan nggak wajib.', 'Log each game as you play. Score and opponent are optional.'), size: 15),
      const SizedBox(height: 14),
      _linkCard(context),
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
          if (gear != null && gear.rackets.isNotEmpty) ...[
            const SizedBox(height: 14),
            Label(t('Raket yang dipakai', 'Rackets used')),
            const SizedBox(height: 8),
            RacketChips(
                gear: gear,
                selected: rackets ?? gear.lastRackets,
                onToggle: (id) => setState(() => toggleId(rackets ??= gear.lastRackets, id))),
            const SizedBox(height: 8),
            Muted(t('Boleh lebih dari satu. Dipakai buat hitung umur senar di Gear.', 'You can pick more than one. Used to work out string wear in Gear.'), size: 12.5),
          ],
        ]),
      ),
      PrimaryButton(label: t('Mulai main', 'Start playing'), icon: Icons.sports_tennis, onPressed: () {
        final ids = gear?.inBag(rackets ?? gear.lastRackets) ?? const <String>[];
        gear?.rememberRackets(ids);
        state.startPlay(place: place.text, format: state.lastFormat, rackets: ids);
        rackets = null;
      }),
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
      final next = g == null, color = next ? Palette.lime : (g.won ? c.green : g.drawn ? c.court : c.warn);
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
                      child: next || !g.drawn
                          ? Icon(next ? Icons.add : (g.won ? Icons.check : Icons.close), color: next ? Palette.limeInk : Colors.white, size: 28)
                          : const Center(child: Text('=', style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900))),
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
                        child: Text(next ? 'Game ${i + 1}' : '${g.won ? t('Menang', 'Won') : g.drawn ? t('Seri', 'Draw') : t('Kalah', 'Lost')}${g.scoreText.isEmpty ? '' : ' ${g.scoreText}'}',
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
        for (final (v, label, color) in [(r.w, t('menang', 'won'), c.green), (r.l, t('kalah', 'lost'), c.warn), if (r.d > 0) (r.d, t('seri', 'drawn'), c.court)])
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
      PlayRacketCard(state: state, play: op),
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
