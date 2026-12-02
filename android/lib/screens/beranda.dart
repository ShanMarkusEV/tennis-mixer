// Beranda, the home screen (the web app's viewBeranda): start playing, your level, this week's focus, the last
// 30 days, and the history of sessions.
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../app_state.dart';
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

  @override
  Widget build(BuildContext context) {
    final diary = state.diary, done = state.finished, op = state.openPlay;
    if (state.onboard?.done != true && diary.isEmpty && coaching.list.isEmpty) return _welcome(context);

    final g30 = _recent(30).expand((p) => p.games).toList(), r30 = winLoss(g30);
    final weak = topTags(_recent(30).expand(tagItems), bad: true);
    // This week's focus: what the coach worked on in the last 14 days, else the weakness that came up most.
    final focus = coachingFocus(coaching.list) ?? topTags(_recent(14).expand(tagItems), bad: true, n: 1).firstOrNull?.t;
    // Sessions and coaching notes in one history, newest first.
    final history = <(DateTime, Play?, Coaching?)>[
      for (final p in done) (DateTime.parse(p.startedAt), p, null),
      for (final l in coaching.list) (coachingNoon(l).toUtc(), null, l),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    final steps = [
      (t('Cek level', 'Check your level'), state.onboard?.level != null || state.me?.selfLevel != null, () => _onboard(context, level: true)),
      (t('Catat game pertama', 'Log your first game'), diary.any((p) => p.games.isNotEmpty), onStartPlay),
      (t('Selesai main & lihat ringkasan', 'Finish playing & see the summary'), done.isNotEmpty, onStartPlay),
    ];
    final name = state.isAnon ? null : state.me?.name?.split(' ').first;
    final hiName = name == null || name.isEmpty ? '' : ', $name';

    return AppPage(children: [
      TitleText(t('Halo$hiName!', 'Hi$hiName!')),
      Muted(
          op != null
              ? t('Kamu lagi main. Catat tiap game, ya.', 'You are playing. Log each game.')
              : t('Mau main hari ini? Catat biar tahu apa yang perlu dilatih.', 'Playing today? Log it to see what to practice.'),
          size: 15),
      const SizedBox(height: 14),
      if (op != null)
        PinBar(
          filled: true,
          leading: const Icon(Icons.sports_tennis, color: Palette.lime),
          title: (() {
            final r = winLoss(op.games);
            return t('Lagi main · ${r.w} menang, ${r.l} kalah', 'Playing · ${r.w} won, ${r.l} lost');
          })(),
          subtitle: t('Mulai ${idTime(op.startedAt)}${op.place != null ? ' · ${op.place}' : ''} · tap untuk catat game',
              'Started ${idTime(op.startedAt)}${op.place != null ? ' · ${op.place}' : ''} · tap to log a game'),
          onTap: onStartPlay,
        )
      else
        PrimaryButton(label: t('Mulai main', 'Start playing'), icon: Icons.add, onPressed: onStartPlay),
      const SizedBox(height: 10),
      PinBar(
        leading: const CoachPill(),
        title: t('Habis coaching?', 'Just had coaching?'),
        subtitle: t('Catat yang diajarkan, kata kunci, dan PR-nya', 'Log what you were taught, the key words, and the homework'),
        onTap: () => openCoachingForm(context, coaching),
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
      _levelCard(context),
      FromCoachCard(coaching),
      if (focus != null) ...[SectionHead(t('Fokus minggu ini', "This week's focus")), CoachCard(focus, app: state)],
      if (g30.isNotEmpty) ...[
        SectionHead(t('30 hari terakhir', 'Last 30 days')),
        AppCard(
          child: Row(children: [
            _stat(context, '${g30.length}', t('game', g30.length == 1 ? 'game' : 'games')),
            _stat(context, '${r30.w}', t('menang', 'won')),
            _stat(context, '${r30.l}', t('kalah', 'lost')),
            _stat(context, '${(r30.w / g30.length * 100).round()}%', t('menang', 'win rate')),
          ]),
        ),
        if (weak.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Muted('${t('Paling sering kurang', 'Most often needs work')}: ${weak.map((x) => '${tags[x.t]!.bad} (${x.k}×)').join(', ')}'),
          ),
      ],
      SectionHead(t('Belajar teknik', 'Learn technique')),
      PinBar(
        leading: Icon(Icons.menu_book, color: context.c.court),
        title: t('Latihan', 'Practice'),
        subtitle: t('Tips teknik singkat: checkpoint dan 1 drill per topik', 'Short technique tips: checkpoints and 1 drill per topic'),
        onTap: () => openLatihan(context, state),
      ),
      SectionHead(t('Riwayat', 'History')),
      if (history.isEmpty)
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Muted(t('Belum ada catatan. Tap Mulai main waktu kamu mulai main.', 'Nothing logged yet. Tap Start playing when you start to play.')))
      else
        for (final (_, p0, l) in history.take(10))
          (() {
            if (l != null) {
              return PinBar(
                leading: const CoachPill(),
                title: coachingRowTitle(l),
                subtitle: coachingRowSub(l),
                onTap: () => openCoaching(context, coaching, l['id'] as String),
              );
            }
            final p = p0!;
            final r = winLoss(p.games), b = topTags(tagItems(p), bad: true, n: 1).firstOrNull;
            return PinBar(
              leading: ResultPill('${r.w}–${r.l}', won: r.w >= r.l && r.w > 0),
              title: '${idDay(p.startedAt)}${p.place != null ? ' · ${p.place}' : ''}',
              subtitle: '${p.games.length} ${t('game', p.games.length == 1 ? 'game' : 'games')}${b != null ? ' · ${t('kurang', 'needs work')}: ${tags[b.t]!.bad}' : ''}',
              onTap: () => onOpenSummary(p),
            );
          })(),
    ]);
  }

  Widget _stat(BuildContext context, String n, String label) => Expanded(
        child: Column(children: [
          Text(n, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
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
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Label(t('Level 10nis kamu', 'Your 10nis level')),
        const SizedBox(height: 6),
        Row(children: [
          Text(sc.toStringAsFixed(1), style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900, height: 1)),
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
