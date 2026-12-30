// The summary of one session (the web app's /catat/<id>): praise, the level change, the games (tap to edit),
// what went well, coaching for what didn't, the note, and the share picture.
import 'package:material_ui/material_ui.dart';

import '../account/save_nudge.dart';
import '../app_state.dart';
import '../diary/content.dart';
import '../diary/logic.dart';
import '../gear/racket_chips.dart';
import '../l10n.dart';
import '../share/share_section.dart';
import '../theme.dart';
import '../widgets.dart';
import 'beranda.dart' show idDay;
import 'sheets.dart';

class SummaryScreen extends StatelessWidget {
  const SummaryScreen({super.key, required this.state, required this.playId, this.showShare = true});
  final AppState state;
  final String playId;
  final bool showShare; // off in tests: the picture needs the real typeface and image engine

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final p = state.playById(playId), c = context.c;
          if (p == null) return Scaffold(body: AppPage(children: [TitleText(t('Sesi tidak ditemukan', 'Session not found'))]));
          final r = winLoss(p.games), pr = praise(r.w, r.l, p.id, r.d);
          final good = topTags(tagItems(p), bad: false, n: 3), bad = topTags(tagItems(p), bad: true);
          final rt = state.playRatings?[p.id];
          final hasNotes = p.good.isNotEmpty || p.bad.isNotEmpty || p.lesson != null;

          Widget stat(String n, String label) => Expanded(
                child: Column(children: [Text(n, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)), Muted(label, size: 12.5)]),
              );

          return Scaffold(
            appBar: AppBar(title: Text(t('Ringkasan', 'Summary'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
            body: AppPage(children: [
              Kicker('${idDay(p.startedAt)} · ${formatName[p.format]}${p.place != null ? ' · ${p.place}' : ''}'),
              TitleText(pr.h),
              Muted(pr.p, size: 15),
              const SizedBox(height: 14),
              AppCard(child: Row(children: [
                stat('${p.games.length}', t('game', p.games.length == 1 ? 'game' : 'games')),
                stat('${r.w}', t('menang', 'won')),
                stat('${r.l}', t('kalah', 'lost')),
                if (r.d > 0) stat('${r.d}', t('seri', 'drawn')),
              ])),
              if (rt != null) ...[
                AppCard(
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Muted('Level 10nis', size: 12.5),
                        Text('${toScore(rt.before).toStringAsFixed(1)} → ${toScore(rt.after).toStringAsFixed(1)}',
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                      ]),
                    ),
                    Text(fmtDelta(toScore(rt.after) - toScore(rt.before)),
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: rt.after >= rt.before ? c.green : c.warn)),
                  ]),
                ),
                if (p.format == 'double' && r.l > 0)
                  Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                      child: Muted(t('Double: kalah dihitung setengah, karena sebagian bukan salah kamu.',
                          'Doubles: a loss counts half, because part of it was not your fault.'))),
              ] else if (state.user != null && p.games.isNotEmpty)
                Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                    child: Muted(t('Level 10nis kamu diperbarui setelah sesi ini tersimpan.', 'Your 10nis level updates after this session is saved.'))),
              if (p.games.isNotEmpty)
                AppCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(children: [
                    for (final (i, g) in p.games.indexed)
                      ListTile(
                        onTap: () => showGameSheet(context, state, p, i),
                        leading: SizedBox(width: 40, child: ResultPill(g.won ? '✓' : g.drawn ? '=' : '✕', won: g.won, drawn: g.drawn)),
                        title: Text('Game ${i + 1}${g.scoreText.isEmpty ? '' : ' · ${g.scoreText}'}',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                        subtitle: g.note == null ? null : Text('“${g.note}”', style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 13)),
                        trailing: Icon(Icons.edit_outlined, size: 18, color: c.muted),
                      ),
                  ]),
                ),
              Row(children: [
                Expanded(child: Muted(
                        p.games.isNotEmpty
                            ? t('Tap game untuk ubah hasil atau skor.', 'Tap a game to change the result or score.')
                            : t('Belum ada game.', 'No games yet.'),
                        size: 13)),
                SoftButton(label: t('Tambah game', 'Add a game'), icon: Icons.add, onPressed: () => showGameSheet(context, state, p)),
              ]),
              PlayRacketCard(state: state, play: p),
              if (good.isNotEmpty) ...[
                SectionHead(t('👍 Yang jalan bagus', '👍 What went well')),
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final x in good)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Text('${goodLine[x.t]} 👏${x.k > 1 ? ' (${x.k} ${t('game', 'games')})' : ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                  ]),
                ),
              ],
              if (bad.isNotEmpty) ...[
                SectionHead(t('🎯 Yang perlu diperbaiki', '🎯 What to improve')),
                for (final x in bad) CoachCard(x.t, times: x.k > 1 ? x.k : 0, app: state),
              ] else if (p.games.isNotEmpty)
                Padding(
                    padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
                    child: Muted(t('Nggak ada yang dicatat kurang. Lain kali coba tandai satu hal yang mau diperbaiki.',
                        'Nothing marked as needing work. Next time, try marking one thing you want to improve.'))),
              SectionHead(t('📝 Catatan', '📝 Notes'),
                  trailing: SoftButton(
                      label: hasNotes ? t('Ubah', 'Edit') : t('Tambah', 'Add'),
                      icon: Icons.edit_outlined,
                      onPressed: () async {
                        if (await showNotesSheet(context, state, p) && context.mounted) toast(context, t('Tersimpan', 'Saved'));
                      })),
              AppCard(
                onTap: () => showNotesSheet(context, state, p),
                child: p.lesson != null
                    ? Text('“${p.lesson}”', style: const TextStyle(fontStyle: FontStyle.italic, height: 1.4))
                    : Muted(t('Satu hal yang kamu pelajari hari ini? Contoh: kalau ragu, crosscourt aja', 'One thing you learned today? Example: when not sure, go crosscourt'), size: 14),
              ),
              if (showShare) SaveNudge(app: state), // guests, from the second finished session
              if (showShare) ShareSection(state: state, play: p),
              const SizedBox(height: 12),
              Center(
                child: TextButton(
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (d) => AlertDialog(title: Text(t('Hapus sesi ini dari diary kamu?', 'Delete this session from your diary?')), actions: [
                        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(t('Batal', 'Cancel'))),
                        TextButton(onPressed: () => Navigator.pop(d, true), child: Text(t('Hapus', 'Delete'))),
                      ]),
                    );
                    if (ok != true || !context.mounted) return;
                    Navigator.of(context).pop();
                    await state.deletePlay(p);
                  },
                  child: Text(t('Hapus sesi ini', 'Delete this session'), style: TextStyle(color: c.warn)),
                ),
              ),
            ]),
          );
        },
      );
}
