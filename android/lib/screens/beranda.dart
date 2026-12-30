// Beranda, the home screen (the web app's viewBeranda): start playing, your level, this week's focus, the last
// 30 days, and the history of sessions.
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../account/save_nudge.dart';
import '../app_state.dart';
import '../cans/can_widgets.dart';
import '../coaching/coaching_logic.dart';
import '../coaching/coaching_screens.dart';
import '../coaching/coaching_state.dart';
import '../diary/content.dart';
import '../diary/logic.dart';
import '../diary/models.dart';
import '../l10n.dart';
import '../latihan/latihan.dart';
import '../theme.dart';
import '../widgets.dart';
import 'beranda_parts.dart';
import 'onboarding.dart';

String idDay(String iso) => DateFormat('EEE, d MMM', dateLocale).format(DateTime.parse(iso).toLocal());
String idTime(String iso) => DateFormat(isId ? 'HH.mm' : 'HH:mm', dateLocale).format(DateTime.parse(iso).toLocal());

class BerandaScreen extends StatelessWidget {
  const BerandaScreen({super.key, required this.state, required this.coaching, required this.onStartPlay, required this.onOpenSummary});
  final AppState state;
  final CoachingState coaching;
  final VoidCallback onStartPlay; // opens the playing screen (phase 2)
  final void Function(Play) onOpenSummary;

  void _onboard(BuildContext context, {bool level = false}) => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => OnboardingScreen(state: state, startAtLevel: level)));

  List<Play> _recent(int days) =>
      state.diary.where((p) => DateTime.now().difference(DateTime.parse(p.startedAt)).inDays < days).toList();

  /// Finished sessions and coaching notes in one list, newest first.
  List<(DateTime, Play?, Coaching?)> _history() => <(DateTime, Play?, Coaching?)>[
        for (final p in state.finished) (DateTime.parse(p.startedAt), p, null),
        for (final l in coaching.list) (coachingNoon(l).toUtc(), null, l),
      ]..sort((a, b) => b.$1.compareTo(a.$1));

  Widget _historyRow(BuildContext context, Play? p, Coaching? l) {
    if (l != null) {
      return PinBar(
        leading: const CoachPill(),
        title: coachingRowTitle(l),
        subtitle: coachingRowSub(l),
        extra: state.gear?.racketLine(idsOf(l['racket_ids'])),
        onTap: () => openCoaching(context, coaching, l['id'] as String),
      );
    }
    final r = winLoss(p!.games), b = topTags(tagItems(p), bad: true, n: 1).firstOrNull;
    return PinBar(
      leading: ResultPill('${r.w}–${r.l}', won: r.w >= r.l && r.w > 0),
      title: '${idDay(p.startedAt)}${p.place != null ? ' · ${p.place}' : ''}',
      subtitle: '${p.games.length} ${t('game', p.games.length == 1 ? 'game' : 'games')}${r.d > 0 ? ' · ${r.d} ${t('seri', r.d == 1 ? 'draw' : 'draws')}' : ''}${b != null ? ' · ${t('kurang', 'needs work')}: ${tags[b.t]!.bad}' : ''}',
      extra: state.gear?.racketLine(p.racketIds),
      onTap: () => onOpenSummary(p),
    );
  }

  @override
  Widget build(BuildContext context) {
    final diary = state.diary, done = state.finished, op = state.openPlay;
    if (state.onboard?.done != true && diary.isEmpty && coaching.list.isEmpty) return _welcome(context);

    final g30 = _recent(30).expand((p) => p.games).toList(), r30 = winLoss(g30);
    final weak = topTags(_recent(30).expand(tagItems), bad: true);
    // This week's focus: what the coach worked on in the last 14 days, else the weakness that came up most.
    final focus = coachingFocus(coaching.list) ?? topTags(_recent(14).expand(tagItems), bad: true, n: 1).firstOrNull?.t;
    final history = _history();
    final steps = [
      (t('Cek level', 'Check your level'), state.onboard?.level != null || state.me?.selfLevel != null, () => _onboard(context, level: true)),
      (t('Catat game pertama', 'Log your first game'), diary.any((p) => p.games.isNotEmpty), onStartPlay),
      (t('Selesai main & lihat ringkasan', 'Finish playing & see the summary'), done.isNotEmpty, onStartPlay),
    ];
    final name = state.isAnon ? null : state.me?.name?.split(' ').first;

    return AppPage(onRefresh: () => Future.wait([state.refresh(), coaching.refresh()]), children: [
      Enter(0, child: HeroCard(name: name, diary: diary, coachings: coaching.list, playing: op != null)),
      Enter(1, child: CanCard(app: state, coachings: coaching.list)),
      if (state.isAnon) SaveNudge(app: state, minSessions: 3, orWhen: CanStore.now(state, coaching.list).cans > 0),
      if (op != null)
        PinBar(
          filled: true,
          leading: const Icon(Icons.sports_tennis, color: Palette.lime),
          title: (() {
            final r = winLoss(op.games);
            return '${t('Lagi main', 'Playing')} · ${wlText(r)}';
          })(),
          subtitle: t('Mulai ${idTime(op.startedAt)}${op.place != null ? ' · ${op.place}' : ''} · tap untuk catat game',
              'Started ${idTime(op.startedAt)}${op.place != null ? ' · ${op.place}' : ''} · tap to log a game'),
          onTap: onStartPlay,
        ),
      // No "Mulai main" button here: a session is started from the Main tab in the bottom bar.
      Enter(
        1,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                child: ActionTile(
                  badge: const Text('🧑‍🏫', style: TextStyle(fontSize: 20)),
                  tint: context.c.court.withValues(alpha: .22),
                  title: t('Habis coaching?', 'Just had coaching?'),
                  subtitle: t('Catat kata kunci dan PR-nya', 'Log the cue words and homework'),
                  onTap: () => openCoachingForm(context, coaching),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ActionTile(
                  badge: const Icon(Icons.menu_book, color: Palette.limeInk, size: 21),
                  tint: Palette.lime,
                  title: t('Latihan', 'Practice'),
                  subtitle: t('Tips teknik dan 1 drill per topik', 'Technique tips and 1 drill per topic'),
                  onTap: () => openLatihan(context, state),
                ),
              ),
            ]),
          ),
        ),
      ),
      if (!steps.every((s) => s.$2)) ...[
        SectionHead(t('Langkah pertama', 'First steps')),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            for (final s in steps)
              ListTile(
                dense: true,
                onTap: s.$2 ? null : s.$3,
                leading: Icon(s.$2 ? Icons.check_circle : Icons.radio_button_unchecked, color: s.$2 ? context.c.green : context.c.faint),
                title: Text(s.$1,
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: s.$2 ? context.c.muted : context.c.text,
                        decoration: s.$2 ? TextDecoration.lineThrough : null)),
                trailing: s.$2 ? null : const Icon(Icons.arrow_forward, size: 18),
              ),
          ]),
        ),
      ],
      Enter(2, child: _levelCard(context)),
      Enter(3, child: FromCoachCard(coaching)),
      if (focus != null) Enter(4, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [SectionHead(t('Fokus minggu ini', "This week's focus")), CoachCard(focus, app: state)])),
      if (g30.isNotEmpty) ...[
        SectionHead(t('30 hari terakhir', 'Last 30 days')),
        AppCard(
          child: Column(children: [
            Row(children: [
              WinRing(rate: r30.w / g30.length),
              const SizedBox(width: 8),
              _stat(context, '${g30.length}', t('game', g30.length == 1 ? 'game' : 'games')),
              _stat(context, '${r30.w}', t('menang', 'won'), color: context.c.green),
              _stat(context, '${r30.l}', t('kalah', 'lost'), color: context.c.warn),
            ]),
            if (weak.isNotEmpty) ...[
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Muted(t('Paling sering kurang', 'Most often needs work'), size: 12.5),
                  for (final x in weak)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(color: context.c.warn.withValues(alpha: .16), borderRadius: BorderRadius.circular(20)),
                      child: Text('${tags[x.t]!.bad} · ${x.k}×', style: TextStyle(color: context.c.warn, fontWeight: FontWeight.w800, fontSize: 12.5)),
                    ),
                ]),
              ),
            ],
          ]),
        ),
      ],
      SectionHead(t('Riwayat', 'History')),
      if (history.isEmpty)
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Muted(t('Belum ada catatan. Tap Main di bawah waktu kamu mulai main.', 'Nothing logged yet. Tap Play below when you start to play.')))
      else ...[
        // The 5 newest; the rest is one tap away.
        for (final h in history.take(5)) _historyRow(context, h.$2, h.$3),
        if (history.length > 5)
          Center(
            child: TextButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ListenableBuilder(
                        listenable: Listenable.merge([state, coaching]),
                        builder: (context, _) => Scaffold(
                          appBar: AppBar(title: Text(t('Riwayat', 'History'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
                          body: AppPage(children: [for (final h in _history()) _historyRow(context, h.$2, h.$3)]),
                        ),
                      ))),
              icon: const Icon(Icons.expand_more, size: 20),
              label: Text(t('Lihat semua (${history.length})', 'See all (${history.length})')),
            ),
          ),
      ],
    ]);
  }

  Widget _stat(BuildContext context, String n, String label, {Color? color}) => Expanded(
        child: Column(children: [
          Text(n, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: color)),
          Muted(label, size: 12.5),
        ]),
      );

  Widget _levelCard(BuildContext context) {
    final me = state.me;
    if (state.user == null) return const SizedBox.shrink();
    if (me?.score == null || me!.matches == 0) {
      return AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Label(t('Level 10nis kamu', 'Your 10nis level')),
          const SizedBox(height: 6),
          Muted(
              '${me?.score != null ? t('Sekarang ${me!.score!.toStringAsFixed(1)}, dari level yang kamu pilih. ', 'Now ${me.score!.toStringAsFixed(1)}, from the level you picked. ') : ''}'
              '${t('Naik turun dari setiap game yang kamu catat dan main di Mabar. Muncul setelah sesi pertama selesai.', 'It goes up and down with every game you log and play in Mabar. It shows after your first finished session.')}',
              size: 14),
        ]),
      );
    }
    final sc = me.score!, pr = state.playRatings;
    final last = state.finished.where((p) => pr != null && pr.containsKey(p.id)).firstOrNull;
    final d = last == null ? null : toScore(pr![last.id]!.after) - toScore(pr[last.id]!.before);
    final band = Palette.levelColors[levelBand(sc) - 1], next = sc.floor() + 1;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Label(t('Level 10nis kamu', 'Your 10nis level')),
        const SizedBox(height: 6),
        Row(children: [
          CountUp(sc, style: TextStyle(fontSize: 44, fontWeight: FontWeight.w900, height: 1, color: band)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(levels[sc.round().clamp(1, 10)]!.$1, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              Muted('${me.matches} ${t('game', me.matches == 1 ? 'game' : 'games')} · diary & mabar', size: 12.5),
            ]),
          ),
          if (d != null && d.abs() >= .05)
            Column(children: [
              Text(fmtDelta(d), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: d > 0 ? context.c.green : context.c.warn)),
              Muted(t('sesi terakhir', 'last session'), size: 11),
            ]),
        ]),
        if (next <= 10) ...[
          const SizedBox(height: 12),
          FillBar(value: sc - sc.floor(), color: band),
          const SizedBox(height: 6),
          Muted(t('${(next - sc).toStringAsFixed(1)} lagi ke level $next', '${(next - sc).toStringAsFixed(1)} to level $next'), size: 12),
        ],
        // Only good news: shown when the level went up this week and that beats at least one other player.
        if (state.levelWeek case final w? when w.gain >= .05 && w.beat >= 1) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: context.c.green.withValues(alpha: .14), borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              const Text('🚀', style: TextStyle(fontSize: 20)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  // No exact count: "most other players" when it beats more than half of them, else "other players".
                  w.beat * 2 > w.others
                      ? t('Naik ${w.gain.toStringAsFixed(1)} dalam 7 hari. Kamu berkembang lebih cepat dari kebanyakan pemain lain!',
                          'Up ${w.gain.toStringAsFixed(1)} in 7 days. You\'re improving faster than most other players!')
                      : t('Naik ${w.gain.toStringAsFixed(1)} dalam 7 hari. Kamu berkembang lebih cepat dari pemain lain!',
                          'Up ${w.gain.toStringAsFixed(1)} in 7 days. You\'re improving faster than other players!'),
                  style: TextStyle(color: context.c.green, fontWeight: FontWeight.w800, fontSize: 13.5, height: 1.3),
                ),
              ),
            ]),
          ),
        ],
      ]),
    );
  }

  Widget _welcome(BuildContext context) => AppPage(children: [
        const Kicker('10nis.win'),
        TitleText(t('Skor cuma awal.', 'The score is just the start.')),
        Muted(
            t('10nis bantu kamu jadi lebih baik. Catat tiap game waktu main, tulis apa yang jalan dan apa yang belum, lalu dapat tips sesudahnya.',
                '10nis helps you get better. Log each game as you play, write what worked and what did not, then get tips afterwards.'),
            size: 16),
        const SizedBox(height: 16),
        PrimaryButton(label: t('Cek level kamu (1 menit)', 'Check your level (1 minute)'), icon: Icons.arrow_forward, onPressed: () => _onboard(context)),
        Center(child: TextButton(onPressed: onStartPlay, child: Text(t('Langsung mulai main', 'Start playing right away')))),
        SectionHead(t('Cara kerjanya', 'How it works')),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final (i, s) in [
              (
                t('Mulai main', 'Start playing'),
                t('Pilih single atau double, lalu catat waktu kamu turun ke lapangan.', 'Pick singles or doubles, then log as you step on court.')
              ),
              (t('Catat tiap game', 'Log each game'), t('Menang atau kalah, skor kalau mau. 5 detik.', 'Win or loss, the score if you like. 5 seconds.')),
              (
                t('Selesai main', 'Finish playing'),
                t('Sekali catat apa yang bagus dan yang kurang, lalu dapat ringkasan, pujian, dan 1–2 hal yang perlu dilatih.',
                    'Log once what went well and what needs work, then get a summary, praise, and 1–2 things to practice.')
              ),
            ].indexed)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${i + 1}. ${s.$1}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  Muted(s.$2, size: 13),
                ]),
              ),
          ]),
        ),
      ]);
}
