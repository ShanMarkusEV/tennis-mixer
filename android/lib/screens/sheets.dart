// The two bottom sheets of the diary (the web app's openGameSheet and openNotesSheet): log or edit one game, and
// the session's one note.
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../diary/content.dart';
import '../diary/logic.dart';
import '../diary/models.dart';
import '../gear/racket_chips.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets.dart';

final _rnd = Random();
T _pick<T>(List<T> a) => a[_rnd.nextInt(a.length)];

Future<T?> _sheet<T>(BuildContext context, Widget child) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.c.surface,
      shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)), side: BorderSide(color: context.c.edge, width: 2)),
      builder: (ctx) => Padding(padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom), child: child),
    );

/// Log a new game ([index] null) or edit one: the result, then the score (optional). In a session still being
/// played, a new game ends with a short celebration; in a finished session it just saves.
Future<void> showGameSheet(BuildContext context, AppState state, Play play, [int? index]) =>
    _sheet(context, _GameSheet(state: state, play: play, index: index, host: context));

class _GameSheet extends StatefulWidget {
  const _GameSheet({required this.state, required this.play, this.index, required this.host});
  final AppState state;
  final Play play;
  final int? index;
  final BuildContext host; // the page under the sheet, for the toast after it closes
  @override
  State<_GameSheet> createState() => _GameSheetState();
}

class _GameSheetState extends State<_GameSheet> {
  late final Game? old = widget.index == null ? null : widget.play.games[widget.index!];
  late final int num = (widget.index ?? widget.play.games.length) + 1;
  late String? res = old?.res;
  late int? me = old?.me, opp = old?.opp;
  int step = 0;
  ({String res, String head, String sub, String tip})? done;

  void _close([String? msg]) {
    Navigator.of(context).pop();
    if (msg != null && widget.host.mounted) toast(widget.host, msg);
  }

  void _save({bool noScore = false}) {
    var m = me, o = opp;
    if (noScore || ((m ?? 0) == 0 && (o ?? 0) == 0)) m = o = null; // 0-0 means no score
    final p = widget.play;
    if (old != null) {
      old!
        ..res = res!
        ..me = m
        ..opp = o;
    } else {
      p.games.add(Game(at: DateTime.now().toUtc().toIso8601String(), res: res!, me: m, opp: o));
    }
    widget.state.touch(p);
    if (old != null || !p.open) return _close(t('Tersimpan', 'Saved'));
    widget.state.track('play_game', {'res': res});
    final st = streakOf(p.games), r = winLoss(p.games), bad = p.bad.firstOrNull, won = res == 'W';
    final run = st.n >= 2 && st.res != 'D'; // a run of draws is not a streak worth naming
    setState(() => done = (
          res: res!,
          head: _pick(won ? winToast : res == 'D' ? drawToast : lossToast),
          sub: t('Game $num tercatat · ${wlText(r)}${run ? ' · ${st.n} ${st.res == 'W' ? 'menang' : 'kalah'} beruntun' : ''}',
              'Game $num logged · ${wlText(r)}${run ? ' · ${st.n} ${st.res == 'W' ? 'wins' : 'losses'} in a row' : ''}'),
          tip: bad != null ? '${tags[bad]!.bad}: ${coach[bad]!.cue}' : (won ? '' : _pick(tips)),
        ));
  }

  // 'Menang' / 'Win', 'Kalah' / 'Loss', 'Seri' / 'Draw'.
  String _resName(String r) => r == 'W' ? t('Menang', 'Win') : r == 'D' ? t('Seri', 'Draw') : t('Kalah', 'Loss');

  // One result button. The draw is the smaller, full-width one under Win and Loss, like the web.
  Widget _resButton(String r, String emoji, String label, Color color, {bool small = false}) {
    final c = context.c, on = res == r;
    return Material(
      color: on ? color.withValues(alpha: .25) : c.surface2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: on ? color : c.edge, width: 2)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => setState(() {
          res = r;
          step = 1;
        }),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: small ? 14 : 26),
          child: small
              ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(emoji, style: const TextStyle(fontSize: 24)),
                  const SizedBox(width: 8),
                  Text(label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                ])
              : Column(children: [
                  Text(emoji, style: const TextStyle(fontSize: 34)),
                  const SizedBox(height: 6),
                  Text(label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                ]),
        ),
      ),
    );
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(title: Text(t('Hapus game $num?', 'Delete game $num?')), actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(t('Batal', 'Cancel'))),
        TextButton(onPressed: () => Navigator.pop(d, true), child: Text(t('Hapus', 'Delete'))),
      ]),
    );
    if (ok != true || !mounted) return;
    widget.play.games.removeAt(widget.index!);
    widget.state.touch(widget.play);
    _close(t('Game dihapus', 'Game deleted'));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, d = done;
    Widget body;
    if (d != null) {
      body = Column(mainAxisSize: MainAxisSize.min, children: [
        Text(d.res == 'W' ? '🔥' : d.res == 'D' ? '🤝' : '💪', style: const TextStyle(fontSize: 56)),
        const SizedBox(height: 8),
        Text(d.head, textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Muted(d.sub, size: 15, align: TextAlign.center),
        if (d.tip.isNotEmpty) ...[
          const SizedBox(height: 16),
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Label(t('💡 Buat game berikutnya', '💡 For the next game')),
              const SizedBox(height: 6),
              Text(d.tip, style: const TextStyle(height: 1.4)),
            ]),
          ),
        ],
        const SizedBox(height: 14),
        PrimaryButton(label: t('Lanjut main', 'Keep playing'), onPressed: _close),
      ]);
    } else if (step == 0) {
      body = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t('Game $num: hasilnya?', 'Game $num: the result?'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: _resButton('W', '✅', t('Menang', 'Win'), c.green)),
          const SizedBox(width: 12),
          Expanded(child: _resButton('L', '❌', t('Kalah', 'Loss'), c.warn)),
        ]),
        const SizedBox(height: 12),
        _resButton('D', '🤝', t('Seri', 'Draw'), c.court, small: true),
      ]);
    } else {
      final chk = scoreCheck(res!, me, opp), lbl = _resName(res!);
      final blocked = chk == ScoreCheck.mismatch;
      Widget stepper(String who, int? v, void Function(int) set) => Expanded(
            child: Column(children: [
              Muted(who, size: 13),
              const SizedBox(height: 6),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                IconButton.outlined(onPressed: () => set(((v ?? 0) - 1).clamp(0, 99)), icon: const Icon(Icons.remove)),
                SizedBox(width: 56, child: Text('${v ?? 0}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900))),
                IconButton.outlined(onPressed: () => set(((v ?? 0) + 1).clamp(0, 99)), icon: const Icon(Icons.add)),
              ]),
            ]),
          );
      void setScore(bool mine, int v) => setState(() {
            me = mine ? v : (me ?? 0);
            opp = mine ? (opp ?? 0) : v;
          });
      body = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t('Skornya berapa?', 'What was the score?'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Muted(t('Kamu pilih $lbl. Skor opsional, lewati kalau nggak ingat.', 'You picked $lbl. The score is optional, skip it if you do not remember.'), size: 14),
        const SizedBox(height: 16),
        Row(children: [stepper(t('Kamu', 'You'), me, (v) => setScore(true, v)), stepper(t('Lawan', 'Opponent'), opp, (v) => setScore(false, v))]),
        const SizedBox(height: 12),
        if (chk == ScoreCheck.mismatch) ...[
          Text(t('Kamu pilih $lbl, tapi skornya $me-$opp.', 'You picked $lbl, but the score is $me-$opp.'), style: TextStyle(color: c.warn, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          SoftButton(
              label: t('Ganti jadi ${_resName(scoreRes(me ?? 0, opp ?? 0))}', 'Change to ${_resName(scoreRes(me ?? 0, opp ?? 0))}'),
              onPressed: () => setState(() => res = scoreRes(me ?? 0, opp ?? 0))),
        ] else if (chk == ScoreCheck.ok)
          Text('✓ $lbl $me-$opp', style: TextStyle(color: c.green, fontWeight: FontWeight.w800)),
        const SizedBox(height: 14),
        PrimaryButton(label: t('Simpan', 'Save'), onPressed: blocked ? null : _save),
        Center(child: TextButton(onPressed: () => _save(noScore: true), child: Text(t('Tanpa skor', 'No score')))),
      ]);
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (d == null)
          Row(children: [
            IconButton(
                onPressed: step == 0 ? _close : () => setState(() => step = 0),
                icon: Icon(step == 0 ? Icons.close : Icons.arrow_back),
                tooltip: step == 0 ? t('Tutup', 'Close') : t('Kembali', 'Back')),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(value: (step + 1) / 2, minHeight: 8, backgroundColor: c.surface2, color: Palette.lime),
              ),
            ),
            if (old != null) TextButton(onPressed: _delete, child: Text(t('Hapus', 'Delete'), style: TextStyle(color: c.warn))) else const SizedBox(width: 12),
          ]),
        const SizedBox(height: 8),
        body,
      ]),
    );
  }
}

/// The session's one note: singles or doubles, what went well, what didn't (up to 3 each) and a line of text.
/// Returns true when it was saved. With [finishing] it is the last step of "Selesai main".
Future<bool> showNotesSheet(BuildContext context, AppState state, Play play, {bool finishing = false}) async =>
    await _sheet<bool>(context, _NotesSheet(state: state, play: play, finishing: finishing)) ?? false;

class _NotesSheet extends StatefulWidget {
  const _NotesSheet({required this.state, required this.play, required this.finishing});
  final AppState state;
  final Play play;
  final bool finishing;
  @override
  State<_NotesSheet> createState() => _NotesSheetState();
}

class _NotesSheetState extends State<_NotesSheet> {
  late final good = [...widget.play.good], bad = [...widget.play.bad];
  late final rackets = widget.state.gear?.inBag(widget.play.racketIds) ?? [...widget.play.racketIds];
  bool racketsTouched = false; // untouched: the session's rackets stay exactly as they were
  late String format = widget.play.format;
  late final note = TextEditingController(text: widget.play.lesson ?? '');

  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  void _save() {
    final txt = note.text.trim();
    widget.play
      ..good = good
      ..bad = bad
      ..format = format
      ..lesson = txt.isEmpty ? null : txt.substring(0, txt.length.clamp(0, 280));
    if (racketsTouched) {
      widget.play
        ..racketIds = rackets
        ..racketsKnown = true;
      widget.state.gear?.rememberRackets(rackets);
    }
    if (!widget.finishing) widget.state.touch(widget.play); // finishing: the caller saves once, with the end time
    Navigator.of(context).pop(true);
  }

  Widget _chips(List<String> picked, bool isBad) {
    final c = context.c;
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final e in tags.entries)
        Material(
          color: picked.contains(e.key) ? (isBad ? c.warn : c.green).withValues(alpha: .25) : c.surface2,
          shape: StadiumBorder(side: BorderSide(color: picked.contains(e.key) ? (isBad ? c.warn : c.green) : c.edge, width: 2)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => setState(() {
              // Up to 3: a fourth pick drops the oldest.
              if (!picked.remove(e.key)) {
                picked.add(e.key);
                if (picked.length > 3) picked.removeAt(0);
              }
            }),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Text(isBad ? e.value.bad : e.value.good, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            ),
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.play, r = winLoss(p.games), c = context.c;
    const h = TextStyle(fontSize: 20, fontWeight: FontWeight.w900);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconButton(onPressed: () => Navigator.of(context).pop(false), icon: const Icon(Icons.close), tooltip: t('Tutup', 'Close')),
          Text(widget.finishing ? t('Selesai main', 'Finish playing') : t('Catatan sesi', 'Session notes'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        ]),
        if (widget.finishing) Muted(
              t('${p.games.length} game · ${wlText(r)}. Semuanya opsional.',
                  '${p.games.length} ${p.games.length == 1 ? 'game' : 'games'} · ${wlText(r)}. All of it is optional.'),
              size: 14),
        const SizedBox(height: 10),
        Seg(options: formatName, value: format, onChanged: (v) => setState(() => format = v)),
        const SizedBox(height: 18),
        Text(t('👍 Apa yang jalan bagus?', '👍 What went well?'), style: h),
        Muted(t('Pilih sampai 3.', 'Pick up to 3.')),
        const SizedBox(height: 8),
        _chips(good, false),
        const SizedBox(height: 18),
        Text(t('👎 Apa yang kurang?', '👎 What needs work?'), style: h),
        Muted(t('Pilih sampai 3. Ini bahan tips kamu.', 'Pick up to 3. Your tips come from these.')),
        const SizedBox(height: 8),
        _chips(bad, true),
        if (widget.state.gear case final gear? when gear.rackets.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(t('🎾 Raket', '🎾 Rackets'), style: h),
          Muted(t('Yang dipakai sesi ini. Boleh lebih dari satu.', 'The ones used in this session. You can pick more than one.')),
          const SizedBox(height: 8),
          RacketChips(gear: gear, selected: rackets, onToggle: (id) => setState(() {
                    toggleId(rackets, id);
                    racketsTouched = true;
                  })),
        ],
        const SizedBox(height: 18),
        Text(t('📝 Catatan', '📝 Notes'), style: h),
        Muted(t('Satu hal yang kamu pelajari, atau apa yang terjadi.', 'One thing you learned, or what happened.')),
        const SizedBox(height: 8),
        TextField(
          controller: note,
          maxLength: 280,
          minLines: 3,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: t('Contoh: servis kedua masuk terus, tapi backhand nyangkut', 'Example: second serves kept going in, but backhands hit the net'),
            filled: true,
            fillColor: c.surface2,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.edge, width: 2)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.edge, width: 2)),
          ),
        ),
        const SizedBox(height: 8),
        PrimaryButton(
            label: widget.finishing ? t('Selesai & lihat ringkasan', 'Finish & see summary') : t('Simpan', 'Save'), icon: widget.finishing ? Icons.emoji_events : null, onPressed: _save),
      ]),
    );
  }
}
