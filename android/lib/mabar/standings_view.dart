// Klasemen: the standings of the open session, or the results of the last finished one.
import 'package:material_ui/material_ui.dart';

import '../l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'logic.dart';
import 'mabar_state.dart';
import 'model.dart';
import 'parts.dart';

/// The table itself, shared by the host's standings, results, and the game a player follows.
class StandingsList extends StatelessWidget {
  const StandingsList(this.rows, {super.key, this.sort = 'pts', this.me});
  final List<StandRow> rows;
  final String sort;
  final String? me;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Column(children: [
        for (final (i, r) in rows.indexed)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: c.line))),
            child: Row(children: [
              SizedBox(width: 26, child: Text('${i + 1}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: c.muted))),
              Avatar(r.name, photo: r.photo, size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.id == me ? '${r.name} ${t('(kamu)', '(you)')}' : r.name,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: r.id == me ? FontWeight.w900 : FontWeight.w700, fontSize: 15)),
                  Muted(
                      '${count(r.s.scored, 'match', 'match')} · ${r.s.w}${t('M', 'W')} ${r.s.l}${t('K', 'L')}${r.s.d > 0 ? ' ${r.s.d}${t('S', 'D')}' : ''} · ${r.s.diff > 0 ? '+' : ''}${r.s.diff}',
                      size: 12.5),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(sort == 'avg' ? r.s.avg.toStringAsFixed(1) : '${r.s.pts}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, height: 1.1)),
                Text(sort == 'avg' ? t('rata-rata', 'avg') : t('game', 'games'), style: TextStyle(fontSize: 11, color: c.muted)),
              ]),
            ]),
          ),
      ]),
    );
  }
}

class _Podium extends StatelessWidget {
  const _Podium(this.rows, this.sort);
  final List<StandRow> rows;
  final String sort;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Widget step(int place, double h) {
      final r = rows[place - 1];
      return Expanded(
        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          if (place == 1) const Text('👑', style: TextStyle(fontSize: 22)),
          Avatar(r.name, photo: r.photo, size: place == 1 ? 52 : 42),
          const SizedBox(height: 4),
          Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
          Text(sort == 'avg' ? r.s.avg.toStringAsFixed(1) : '${r.s.pts}', style: TextStyle(fontWeight: FontWeight.w900, color: c.muted, fontSize: 13)),
          const SizedBox(height: 4),
          Container(
            height: h,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: place == 1 ? Palette.lime : c.surface2,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                border: Border.all(color: c.edge, width: 2)),
            child: Text('$place', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: place == 1 ? Palette.limeInk : c.text)),
          ),
        ]),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
      child: SizedBox(
        height: 216,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [step(2, 44), const SizedBox(width: 8), step(1, 64), const SizedBox(width: 8), step(3, 30)]),
      ),
    );
  }
}

class StandingsView extends StatelessWidget {
  const StandingsView(this.st, {super.key});
  final MabarState st;

  @override
  Widget build(BuildContext context) {
    final s = st.s, c = context.c;
    if (s.rounds.isEmpty) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 40),
        Icon(Icons.emoji_events_outlined, size: 44, color: c.faint),
        const SizedBox(height: 10),
        Text(t('Belum ada hasil', 'No results yet'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Muted(t('Klasemen muncul setelah ronde pertama.', 'Standings appear after the first round.'), align: TextAlign.center),
      ]);
    }
    final rows = standingsRows(s.players, s.rounds, sort: s.sort);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TitleText(t('Klasemen', 'Standings')),
      Muted(t('Setelah ${s.rounds.length} ronde', 'After ${plural(s.rounds.length, 'round')}')),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          child: Seg(
              options: {'pts': t('Total game', 'Total games'), 'avg': t('Rata-rata/match', 'Avg per match')},
              value: s.sort,
              onChanged: (v) {
                s.sort = v;
                st.save();
              }),
        ),
      ]),
      const SizedBox(height: 12),
      if (rows.length >= 3 && rows.first.s.scored > 0) _Podium(rows, s.sort),
      StandingsList(rows, sort: s.sort),
      Center(
        child: SoftButton(
            label: t('Salin teks', 'Copy text'),
            icon: Icons.copy,
            onPressed: () async {
              await copyText(standingsText(s.title, s.players, s.rounds));
              if (context.mounted) toast(context, t('Klasemen disalin', 'Standings copied'));
            }),
      ),
      const SizedBox(height: 10),
      Muted(
          t('Kalau ada yang lebih sering istirahat atau absen, "Rata-rata/match" lebih adil.',
              'If some people sat out or skipped more, "Avg per match" is the fairer ranking.'),
          size: 12.5,
          align: TextAlign.center),
      const SizedBox(height: 14),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Label('Social vs Competitive'),
          const SizedBox(height: 6),
          Muted(t('Social: partner (atau lawan) baru tiap ronde, jadi semua main dengan semua.',
              'Social: a new partner (or opponent) every round, so everyone plays with everyone.')),
          const SizedBox(height: 4),
          Muted(t('Competitive: dipasangkan sesuai klasemen tiap habis ronde, jadi game tetap ketat.',
              'Competitive: matched by standings after each round, so games stay close.')),
        ]),
      ),
    ]);
  }
}

/// The last finished session: winner, final standings, and the way back to edit its scores.
class ResultsView extends StatelessWidget {
  const ResultsView(this.st, {super.key});
  final MabarState st;

  @override
  Widget build(BuildContext context) {
    final LastResult last = st.s.last!;
    final c = context.c, rows = standingsRows(last.players, last.rounds, sort: st.s.sort);
    final top = rows.firstOrNull;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TitleText(t('Hasil', 'Results')),
      Muted([if (last.title != null) last.title!, dayLabel(last.playedOn), count(last.rounds.length, 'ronde', 'round')].join(' · ')),
      const SizedBox(height: 12),
      if (last.readonly)
        Padding(padding: const EdgeInsets.only(bottom: 10), child: Muted(t('Host lain · hanya lihat', 'Hosted by another organizer · view only'))),
      if (top != null && top.s.scored > 0)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: c.court,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: c.edge, width: 2)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                const Text('🏆', style: TextStyle(fontSize: 34)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t('JUARA', 'WINNER'), style: const TextStyle(color: Palette.lime, fontWeight: FontWeight.w800, fontSize: 12.5, letterSpacing: 1.2)),
                    Text(top.name, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, height: 1.2)),
                    Text(
                        t('${top.s.pts} game · rata-rata ${top.s.avg.toStringAsFixed(1)} per match · ${top.s.w}M ${top.s.l}K',
                            '${top.s.pts} games · ${top.s.avg.toStringAsFixed(1)} avg per match · ${top.s.w}W ${top.s.l}L'),
                        style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      Seg(
          options: {'pts': t('Total game', 'Total games'), 'avg': t('Rata-rata/match', 'Avg per match')},
          value: st.s.sort,
          onChanged: (v) {
            st.s.sort = v;
            st.save();
          }),
      const SizedBox(height: 12),
      StandingsList(rows, sort: st.s.sort),
      Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
        SoftButton(
            label: t('Salin teks', 'Copy text'),
            icon: Icons.copy,
            onPressed: () async {
              await copyText(standingsText(last.title, last.players, last.rounds, finalResult: true));
              if (context.mounted) toast(context, t('Klasemen disalin', 'Standings copied'));
            }),
        if (!last.readonly && last.id != null)
          SoftButton(
              label: t('Ubah skor', 'Edit scores'),
              icon: Icons.edit_outlined,
              onPressed: () async {
                if (st.s.rounds.isNotEmpty && st.s.sessionId != last.id) {
                  if (!await confirm(
                      context,
                      t('Buka sesi ini untuk ubah skornya? Sesi yang lagi jalan tetap tersimpan di riwayatmu.',
                          'Open this session to edit its scores? The session on court now stays saved in your log.'),
                      ok: t('Buka', 'Open'))) {
                    return;
                  }
                }
                final ok = await st.openSession(last.id!);
                if (context.mounted) {
                  toast(
                      context,
                      ok
                          ? t('Sesi dibuka', 'Session opened')
                          : t('Gagal membuka sesi itu. Cek koneksimu.', "Couldn't open that session. Check your connection."));
                }
              }),
      ]),
    ]);
  }
}
