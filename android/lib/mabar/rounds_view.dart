// Ronde: the round on court (scores, swap a player), earlier rounds, picking a round by hand, and the bar under
// it (generate, undo, done).
import 'package:material_ui/material_ui.dart';

import '../l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'logic.dart';
import 'mabar_state.dart';
import 'model.dart';
import 'parts.dart';
import 'players_view.dart';

class RoundsView extends StatefulWidget {
  const RoundsView(this.st, {super.key});
  final MabarState st;
  @override
  State<RoundsView> createState() => _RoundsViewState();
}

class _RoundsViewState extends State<RoundsView> {
  bool _earlier = false;

  MabarState get st => widget.st;
  MSession get s => st.s;

  Future<void> _rename() async {
    final v = await askText(context, t('Nama sesi', 'Session name'),
        initial: s.title ?? '', hint: t('Kosongkan untuk nama acak baru', 'Leave empty for a new random one'));
    if (v == null) return;
    s.title = v.trim().isEmpty ? funName(st.rnd) : v.trim();
    st.save();
  }

  Future<void> _copy(int r) async {
    await copyText(roundText(s, r));
    if (mounted) toast(context, t('Ronde ${r + 1} disalin', 'Round ${r + 1} copied'));
  }

  void _say(String? line) {
    if (line != null && mounted) toast(context, line);
  }

  @override
  Widget build(BuildContext context) {
    if (st.manual != null) return _ManualView(st);
    final c = context.c;
    if (s.rounds.isEmpty) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 40),
        Icon(Icons.sports_tennis, size: 44, color: c.faint),
        const SizedBox(height: 10),
        Text(t('Belum ada ronde', 'No rounds yet'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Muted(t('Pilih siapa yang main, lalu buat ronde 1.', "Choose who's playing, then generate round 1."), align: TextAlign.center),
        const SizedBox(height: 14),
        Center(child: SoftButton(label: t('Pilih match sendiri', 'Pick matches yourself'), icon: Icons.touch_app_outlined, onPressed: () => _say(st.startManual()))),
      ]);
    }
    final r = s.rounds.length - 1, rd = s.rounds[r], done = s.finishedAt != null;
    final playing = rd.matches.fold(0, (n, m) => n + m.a.length + m.b.length);
    final clean = rd.matches.every((m) => m.sa == null && m.sb == null);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      InkWell(
        onTap: _rename,
        child: Row(children: [
          Flexible(child: Text(s.title ?? t('Sesi', 'Session'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, color: c.court))),
          const SizedBox(width: 6),
          Icon(Icons.edit_outlined, size: 15, color: c.court),
        ]),
      ),
      if (done)
        Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Muted(t('Sesi selesai: perbaiki skor, lalu ketuk Selesai. Level otomatis diperbarui.',
                'Finished session: fix any score, then tap Done. Levels update automatically.'))),
      const SizedBox(height: 6),
      Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text('${t('Ronde', 'Round')} ${r + 1}', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, height: 1.1, letterSpacing: -.5)),
        Tag(roundLabel(rd)),
      ]),
      const SizedBox(height: 4),
      Muted(t('${rd.matches.length} lapangan · $playing main${rd.sitting.isNotEmpty ? ' · ${rd.sitting.length} istirahat' : ''}',
          '${plural(rd.matches.length, 'court')} · $playing playing${rd.sitting.isNotEmpty ? ' · ${rd.sitting.length} sitting out' : ''}')),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 2, children: [
        if (clean && !done) SoftButton(label: t('Acak ulang', 'Reshuffle'), icon: Icons.shuffle, onPressed: () => _say(st.reshuffle())),
        if (!done)
          SoftButton(label: t('Pilih ronde berikutnya', 'Pick next round'), icon: Icons.touch_app_outlined, onPressed: () => _say(st.startManual())),
        SoftButton(label: t('Salin untuk WhatsApp', 'Copy for WhatsApp'), icon: Icons.copy, onPressed: () => _copy(r)),
        if (!done)
          SoftButton(
              label: t('PIN game', 'Game PIN'),
              icon: Icons.wifi_tethering,
              onPressed: () async {
                final err = await st.openPin();
                if (!context.mounted) return;
                err != null ? toast(context, err) : showPinSheet(context, st);
              }),
        if (!done) SoftButton(label: t('Selesai', 'Finish'), icon: Icons.flag_outlined, onPressed: () => finishSession(context, st)),
      ]),
      const SizedBox(height: 8),
      if (!done)
        Muted(
            t('Ada yang nggak bisa main, atau mau ubah match? Ketuk nama untuk tukar pemain.',
                "Someone can't play, or want to change a match? Tap a name to swap players."),
            size: 12.5),
      const SizedBox(height: 10),
      _RoundCards(st, r, swap: !done),
      if (r > 0) ...[
        InkWell(
          onTap: () => setState(() => _earlier = !_earlier),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
            child: Row(children: [
              Expanded(child: Label(t('Ronde sebelumnya', 'Earlier rounds'))),
              Icon(_earlier ? Icons.expand_less : Icons.expand_more, color: c.muted),
            ]),
          ),
        ),
        if (_earlier)
          for (var i = r - 1; i >= 0; i--) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 0, 6),
              child: Row(children: [
                Text('${t('Ronde', 'Round')} ${i + 1}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                const SizedBox(width: 8),
                Expanded(child: Align(alignment: Alignment.centerLeft, child: Tag(roundLabel(s.rounds[i])))),
                SoftButton(label: t('Salin', 'Copy'), icon: Icons.copy, onPressed: () => _copy(i)),
              ]),
            ),
            _RoundCards(st, i, swap: false),
          ],
      ],
    ]);
  }
}

/// The courts of one round, with score boxes; names can be tapped to swap in the round being played.
class _RoundCards extends StatelessWidget {
  const _RoundCards(this.st, this.r, {required this.swap});
  final MabarState st;
  final int r;
  final bool swap;

  @override
  Widget build(BuildContext context) {
    final s = st.s, rd = s.rounds[r], c = context.c;

    Widget team(MMatch m, int mi, String side) {
      final ids = side == 'a' ? m.a : m.b, won = m.hasScore && (side == 'a' ? m.sa! > m.sb! : m.sb! > m.sa!);
      return Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
        decoration: BoxDecoration(
            color: won ? Palette.lime.withValues(alpha: .28) : null,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: won ? c.green : Colors.transparent, width: 1.5)),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final (i, id) in ids.indexed)
                InkWell(
                  onTap: swap ? () => _swapSheet(context, st, r, mi, side, i) : null,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(children: [
                      Avatar(s.nm(id), photo: s.byId(id)?.photo, size: 26),
                      const SizedBox(width: 8),
                      Flexible(
                          child: Text(s.nm(id),
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5))),
                    ]),
                  ),
                ),
            ]),
          ),
          ScoreBox(
              key: ValueKey('score-${s.sessionId}-$r-$mi-$side'),
              value: side == 'a' ? m.sa : m.sb,
              onChanged: (v) {
                side == 'a' ? m.sa = v : m.sb = v;
                st.save();
              }),
        ]),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (mi, m) in rd.matches.indexed)
        AppCard(
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(left: 8, bottom: 4), child: Label('${t('Lapangan', 'Court')} ${mi + 1}')),
            team(m, mi, 'a'),
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(children: [
                  Text('VS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.5, color: c.faint)),
                  const SizedBox(width: 8),
                  Expanded(child: Divider(color: c.line, height: 10)),
                ])),
            team(m, mi, 'b'),
          ]),
        ),
      if (rd.sitting.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
          child: Text.rich(TextSpan(children: [
            TextSpan(text: '${t('Istirahat', 'Sitting out')}  ', style: TextStyle(fontWeight: FontWeight.w800, color: c.muted, fontSize: 13)),
            TextSpan(text: rd.sitting.map(s.nm).join(', '), style: const TextStyle(fontSize: 14)),
          ])),
        ),
    ]);
  }
}

void _swapSheet(BuildContext context, MabarState st, int r, int m, String side, int idx) {
  final s = st.s, rd = s.rounds[r], out = (side == 'a' ? rd.matches[m].a : rd.matches[m].b)[idx];
  final stats = computeStats(s.players, s.rounds);
  final mates = {...rd.matches[m].a, ...rd.matches[m].b};
  final others = stableSort(s.players.where((p) => !mates.contains(p.id)), (a, b) => stats.of(a.id).played - stats.of(b.id).played);
  var off = false;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .75),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${t('Tukar', 'Swap')} ${s.nm(out)}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                Muted(t('Pilih penggantinya. Yang paling sedikit main ada di atas.', 'Pick who plays instead. Fewest games played first.')),
              ]),
            ),
            Flexible(
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), children: [
                if (others.isEmpty)
                  Padding(padding: const EdgeInsets.all(14), child: Muted(t('Nggak ada pemain lain di daftar.', 'Nobody else on the roster.'))),
                for (final p in others)
                  InkWell(
                    onTap: () {
                      final line = swapPlayers(s, r, m, side, idx, p.id, off: off);
                      st.save();
                      Navigator.pop(ctx);
                      toast(context, line);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Row(children: [
                        Avatar(p.name, photo: p.photo, size: 30),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                            Muted(
                                '${() {
                                  final ci = rd.matches.indexWhere((x) => x.a.contains(p.id) || x.b.contains(p.id));
                                  return ci >= 0
                                      ? '${t('Lapangan', 'Court')} ${ci + 1}'
                                      : rd.sitting.contains(p.id)
                                          ? t('Istirahat', 'Sitting out')
                                          : p.active
                                              ? t('Nggak di ronde ini', 'Not in this round')
                                              : t('Nonaktif', 'Off');
                                }()} · ${count(stats.of(p.id).played, 'game', 'game')} · ${t('istirahat', 'sat')} ${stats.of(p.id).sat}',
                                size: 12.5),
                          ]),
                        ),
                      ]),
                    ),
                  ),
              ]),
            ),
            CheckboxListTile(
              value: off,
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: (v) => setSheet(() => off = v ?? false),
              title: Text(t('${s.nm(out)} nggak bisa main lagi hari ini', "${s.nm(out)} can't play any more today")),
            ),
          ]),
        ),
      ),
    ),
  );
}

/// Picking the next round by hand: tap players onto the courts.
class _ManualView extends StatelessWidget {
  const _ManualView(this.st);
  final MabarState st;

  @override
  Widget build(BuildContext context) {
    final s = st.s, slots = st.manual!, c = context.c, half = perCourt(s.format) ~/ 2;
    final placed = slots.expand((x) => x).whereType<String>().toSet();
    final stats = computeStats(s.players, s.rounds);
    final avail = stableSort(s.players.where((p) => p.active && !placed.contains(p.id)), (a, b) {
      final d = stats.of(a.id).played - stats.of(b.id).played;
      return d != 0 ? d : stats.of(a.id).last - stats.of(b.id).last;
    });
    final least = avail.isEmpty ? 0 : stats.of(avail.first.id).played;
    final uneven = avail.any((p) => stats.of(p.id).played != least);

    Widget spot(int ci, int i) {
      final id = slots[ci][i];
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Material(
          color: id == null ? Colors.transparent : c.surface2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: id == null ? c.line : c.edge, width: 1.5)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: id == null
                ? null
                : () {
                    slots[ci][i] = null;
                    st.touch();
                  },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(children: [
                if (id != null) ...[Avatar(s.nm(id), photo: s.byId(id)?.photo, size: 24), const SizedBox(width: 8)],
                Expanded(
                    child: Text(id == null ? t('Slot kosong', 'Empty spot') : s.nm(id),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: id == null ? FontWeight.w500 : FontWeight.w700, color: id == null ? c.faint : c.text))),
                if (id != null) Icon(Icons.close, size: 16, color: c.muted),
              ]),
            ),
          ),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text('${t('Ronde', 'Round')} ${s.rounds.length + 1}',
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, height: 1.1, letterSpacing: -.5)),
        Tag(t('Pilih match', 'Pick matches')),
      ]),
      const SizedBox(height: 4),
      Muted(t('Ketuk pemain untuk menaruhnya di lapangan, dari atas ke bawah. Ketuk nama di lapangan untuk mengeluarkannya.',
          'Tap players to put them on court, top to bottom. Tap a name on a court to take them off.')),
      const SizedBox(height: 12),
      for (var ci = 0; ci < slots.length; ci++)
        AppCard(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Label('${t('Lapangan', 'Court')} ${ci + 1}'),
            const SizedBox(height: 4),
            for (var i = 0; i < half; i++) spot(ci, i),
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text('VS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.5, color: c.faint))),
            for (var i = half; i < half * 2; i++) spot(ci, i),
          ]),
        ),
      SectionHead('${t('Siap main', 'Available')} · ${avail.length}',
          trailing: SoftButton(
              label: t('Isi sisanya', 'Fill the rest'),
              icon: Icons.auto_awesome,
              onPressed: () {
                manualFill(s, slots, st.rnd);
                st.touch();
              })),
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(children: [
          if (avail.isEmpty)
            Padding(padding: const EdgeInsets.all(12), child: Muted(t('Semua yang siap main sudah di lapangan.', 'Everyone available is on a court.'))),
          for (final p in avail)
            InkWell(
              onTap: () {
                if (!manualPick(slots, p.id)) {
                  toast(
                      context,
                      t('Semua lapangan penuh. Ketuk nama di lapangan untuk mengosongkan slot.',
                          'All courts are full. Tap a name on a court to free a spot.'));
                  return;
                }
                st.touch();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Row(children: [
                  Avatar(p.name, photo: p.photo, size: 30),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      Muted(
                          t('main ${stats.of(p.id).played} game · istirahat ${stats.of(p.id).sat}',
                              '${plural(stats.of(p.id).played, 'game')} played · sat out ${stats.of(p.id).sat}'),
                          size: 12.5),
                    ]),
                  ),
                  if (uneven && stats.of(p.id).played == least) Tag(t('Paling sedikit', 'Least played')),
                ]),
              ),
            ),
        ]),
      ),
      Muted(
          t('Yang tersisa di sini istirahat ronde ini. Lapangan yang kosong nggak dipakai.',
              'Anyone left here sits out this round. Courts you leave empty are not used.'),
          size: 12.5),
    ]);
  }
}

/// The bar under Ronde.
Widget? roundsDock(BuildContext context, MabarState st) {
  final s = st.s, n = s.rounds.length;
  void say(String? line) {
    if (line != null) toast(context, line);
  }

  if (st.manual != null) {
    return Row(children: [
      Expanded(child: PrimaryButton(label: t('Mulai ronde ${n + 1}', 'Start round ${n + 1}'), icon: Icons.play_arrow, onPressed: () => say(st.startManualRound()))),
      const SizedBox(width: 8),
      SoftButton(label: t('Batal', 'Cancel'), onPressed: st.cancelManual),
    ]);
  }
  if (s.finishedAt != null) {
    return PrimaryButton(
        label: t('Selesai', 'Done'),
        icon: Icons.check,
        onPressed: () async {
          await st.doneEditing();
          if (context.mounted) toast(context, t('Skor tersimpan', 'Scores saved'));
        });
  }
  return Row(children: [
    Expanded(
      child: PrimaryButton(
          label: t('Buat ronde ${n + 1}', 'Generate round ${n + 1}'),
          icon: Icons.auto_awesome,
          onPressed: () async {
            if (s.mode == 'mexicano' && n > 0 && s.rounds.last.matches.any((m) => !m.hasScore)) {
              if (!await confirm(
                  context,
                  t('Ada skor di ronde terakhir yang masih kosong. Competitive memakai skor untuk menentukan match berikutnya. Tetap lanjut?',
                      'Some scores in the last round are empty. Competitive uses scores to pick the next matches. Continue anyway?'),
                  ok: t('Lanjut', 'Continue'))) {
                return;
              }
            }
            if (context.mounted) say(st.nextRound());
          }),
    ),
    if (n > 0) ...[
      const SizedBox(width: 8),
      SoftButton(
          label: t('Batalkan', 'Undo'),
          icon: Icons.undo,
          onPressed: () async {
            if (s.rounds.last.matches.any((m) => m.sa != null || m.sb != null) &&
                !await confirm(context, t('Hapus ronde terakhir beserta skornya?', 'Delete the last round and its scores?'),
                    ok: t('Hapus', 'Delete'), danger: true)) {
              return;
            }
            st.undoRound();
          }),
    ],
  ]);
}
