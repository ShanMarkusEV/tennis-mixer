// Gabung: the player's side of a game PIN. Enter the PIN, say who you are, then follow your court each round.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'logic.dart';
import 'mabar_state.dart';
import 'parts.dart';
import 'standings_view.dart';

class JoinView extends StatefulWidget {
  const JoinView(this.st, {super.key});
  final MabarState st;
  @override
  State<JoinView> createState() => _JoinViewState();
}

class _JoinViewState extends State<JoinView> with WidgetsBindingObserver {
  final _pin = TextEditingController();
  MabarState get st => widget.st;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    st.startFollowing();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    st.stopFollowing();
    _pin.dispose();
    super.dispose();
  }

  // Only check the game while the app is showing.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      state == AppLifecycleState.resumed ? st.startFollowing() : st.stopFollowing();

  void _join() {
    if (!st.join(_pin.text)) {
      toast(context, t('PIN game itu 6 angka', 'Game PINs have 6 digits'));
      return;
    }
    FocusScope.of(context).unfocus();
    _pin.clear();
    st.startFollowing();
  }

  Future<void> _leave() async {
    if (st.game != null && !st.game!.finished) {
      if (!await confirm(
          context,
          t('Keluar dari game ini? Kamu nggak lagi mengikuti lapanganmu. Bisa gabung lagi pakai PIN.',
              "Leave this game? You'll stop following your court. You can join again with the PIN."),
          ok: t('Keluar', 'Leave'))) {
        return;
      }
    }
    st.leaveGame();
  }

  Future<void> _claim(String name) async {
    if (!await confirm(
        context,
        t('Kamu $name? Hasil atas nama ini akan dihitung ke level 10nis kamu.',
            'Are you $name? Results under this name will count towards your 10nis level.'),
        ok: t('Itu saya', "That's me"))) {
      return;
    }
    final err = await st.claim();
    if (mounted) toast(context, err ?? t('Kamu terhubung sebagai $name', "You're linked as $name"));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, g = st.game;
    if (st.followPin == null) return _enter(c);
    if (g == null) {
      final expired = st.gameErr == 'expired';
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 40),
        if (st.gameErr == null) const Center(child: CircularProgressIndicator()),
        if (st.gameErr != null) ...[
          Text(
              expired
                  ? t('Nggak ada game aktif dengan PIN ${pinText(st.followPin)}. Cek nomornya ke host kamu.',
                      'No active game with PIN ${pinText(st.followPin)}. Check the number with your host.')
                  : st.gameErrText!,
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.4)),
          const SizedBox(height: 14),
          Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
            if (!expired) SoftButton(label: t('Coba lagi', 'Try again'), icon: Icons.refresh, onPressed: st.loadGame),
            SoftButton(label: t('Masukkan PIN lain', 'Enter another PIN'), onPressed: st.leaveGame),
          ]),
        ],
      ]);
    }
    final me = st.followMe != null && g.players.any((p) => p.id == st.followMe) ? st.followMe : null;
    final head = <Widget>[
      Kicker(t('PIN game ${pinText(g.pin)}${g.host != null ? ' · host: ${g.host}' : ''}',
          'Game PIN ${pinText(g.pin)}${g.host != null ? ' · hosted by ${g.host}' : ''}')),
      TitleText(g.title ?? t('Tenis', 'Tennis')),
      if (g.venue != null || g.playedOn != null)
        Muted([if (g.playedOn != null) dayLabel(g.playedOn!), if (g.venue != null) g.venue!].join(' · ')),
      const SizedBox(height: 12),
    ];
    if (me == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ...head,
        SectionHead(t('Kamu yang mana?', 'Who are you?')),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Column(children: [
            if (g.players.isEmpty)
              Padding(padding: const EdgeInsets.all(12), child: Muted(t('Host belum menambahkan pemain.', 'The host has not added players yet.'))),
            for (final p in g.players)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  Avatar(p.name, photo: p.photo, size: 30),
                  const SizedBox(width: 10),
                  Expanded(child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                  SoftButton(label: t('Itu saya', "That's me"), onPressed: () => st.pickMe(p.id)),
                ]),
              ),
          ]),
        ),
        Muted(
            t('Nggak ada di daftar? Minta host menambahkan kamu. Klasemen tetap bisa dilihat di bawah.',
                'Not on the list? Ask your host to add you. You can still watch the standings below.'),
            size: 12.5),
        if (g.rounds.isNotEmpty) ...[SectionHead(t('Klasemen', 'Standings')), StandingsList(standingsRows(g.players, g.rounds))],
        Center(child: TextButton(onPressed: _leave, child: Text(t('Keluar dari game', 'Exit game')))),
      ]);
    }

    final spot = spotOf(g, me), rows = standingsRows(g.players, g.rounds), place = rows.indexWhere((r) => r.id == me) + 1;
    final flags = g.flags[me];
    String team(List<String> ids) => ids.map((id) => id == me ? t('Kamu', 'You') : g.name(id)).join(' & ');
    final (big, small) = switch (spot.kind) {
      'playing' => (t('Lapangan ${spot.court}', 'Court ${spot.court}'), t('Ronde ${spot.n} · Live', 'Round ${spot.n} · Live')),
      'sitting' => (t('Istirahat', 'Sit out'), t('Minum dulu. Kemungkinan kamu main di ronde berikutnya.', "Grab some water. You're likely on next round.")),
      'out' => (t('Nggak main', 'Not playing'), t('Host menandai kamu lagi nggak main.', 'The host has you marked as not playing right now.')),
      'waiting' => (
          t('Pemanasan', 'Warm up'),
          t('Host belum mulai. Lapanganmu muncul di sini begitu ronde 1 dimulai.',
              "The host hasn't started yet. Your court shows here as soon as round 1 starts.")
        ),
      _ => (
          place > 0 ? '#$place' : t('Selesai', 'Done'),
          place > 0
              ? t('Kamu finis di posisi $place dari ${rows.length}. Klasemen akhir ada di bawah.',
                  'You finished $place of ${rows.length}. Final standings are below.')
              : t('Klasemen akhir ada di bawah.', 'Final standings are below.')
        ),
    };
    final games = <Widget>[];
    for (var r = g.rounds.length - 1; r >= 0; r--) {
      for (final (ci, m) in g.rounds[r].matches.indexed) {
        final a = m.a.contains(me);
        if (!a && !m.b.contains(me) || !m.hasScore) continue;
        final my = a ? m.sa! : m.sb!, their = a ? m.sb! : m.sa!, mates = (a ? m.a : m.b).where((id) => id != me).map(g.name);
        games.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(children: [
            SizedBox(width: 58, child: ResultPill('${resultLetter(my, their)} $my–$their', won: my >= their)),
            const SizedBox(width: 10),
            Expanded(
                child: Text('${mates.isNotEmpty ? '${t('bareng', 'with')} ${mates.join(' & ')} ' : ''}vs ${(a ? m.b : m.a).map(g.name).join(' & ')}',
                    style: const TextStyle(fontSize: 14, height: 1.3))),
            Muted('R${r + 1} · ${t('L', 'C')}${ci + 1}', size: 12),
          ]),
        ));
      }
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ...head,
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: spot.kind == 'playing' ? c.court : c.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: c.edge, width: 2)),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: spot.kind == 'playing'
                ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(small.toUpperCase(), style: const TextStyle(color: Palette.lime, fontWeight: FontWeight.w800, fontSize: 12.5, letterSpacing: 1.2)),
                    Text(big, style: const TextStyle(color: Colors.white, fontSize: 44, fontWeight: FontWeight.w900, height: 1.15)),
                    const SizedBox(height: 10),
                    for (final (ids, score, label) in [(spot.mine, spot.my, t('TIM KAMU', 'YOUR SIDE')), (spot.theirs, spot.their, t('LAWAN', 'AGAINST'))])
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(label, style: const TextStyle(color: Colors.white60, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1)),
                              Text(team(ids), style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800, height: 1.25)),
                            ]),
                          ),
                          if (score != null) Text('$score', style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900)),
                        ]),
                      ),
                  ])
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(big, style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w900, height: 1.15)),
                    const SizedBox(height: 4),
                    Muted(small, size: 14.5),
                  ]),
          ),
        ),
      ),
      if (flags?.claimable == true)
        PinBar(
            leading: Icon(Icons.link, color: c.court),
            title: t('Hitung game ini ke level saya', 'Count these games for my level'),
            subtitle: t('Hubungkan ${g.name(me)} ke riwayat 10nis kamu', 'Link ${g.name(me)} to your 10nis log'),
            onTap: () => _claim(g.name(me)))
      else if (flags?.mine == true)
        Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
            child: Muted(t('Game ini dihitung ke level 10nis kamu.', 'These games count towards your 10nis level.'))),
      if (games.isNotEmpty) ...[
        SectionHead(t('Game kamu', 'Your games')),
        AppCard(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), child: Column(children: games)),
      ],
      if (g.rounds.isNotEmpty) ...[SectionHead(t('Klasemen', 'Standings')), StandingsList(rows, me: me)],
      const SizedBox(height: 6),
      Wrap(alignment: WrapAlignment.center, spacing: 4, children: [
        if (flags?.mine != true) TextButton(onPressed: () => st.pickMe(null), child: Text(t('Bukan ${g.name(me)}?', 'Not ${g.name(me)}?'))),
        TextButton(onPressed: _leave, child: Text(g.finished ? t('Selesai', 'Done') : t('Keluar dari game', 'Exit game'))),
      ]),
      if (st.gameErr != null)
        Muted(t('${st.gameErrText}. Menampilkan update terakhir.', '${st.gameErrText}. Showing the last update.'), size: 12.5, align: TextAlign.center),
    ]);
  }

  Widget _enter(Palette c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 12),
        Kicker(t('Ikut main, bukan host?', 'Playing, not hosting?')),
        TitleText(t('Gabung ke game', 'Join a game')),
        Muted(t('Masukkan PIN game dari host. Kamu bisa lihat lapangan, partner, dan lawanmu tiap ronde.',
            "Enter the game PIN from your host. You'll see your court, partner and opponents every round.")),
        const SizedBox(height: 16),
        TextField(
          controller: _pin,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d ]')), LengthLimitingTextInputFormatter(7)],
          style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 6),
          decoration: InputDecoration(
            hintText: '000 000',
            hintStyle: TextStyle(color: c.faint),
            filled: true,
            fillColor: c.surface,
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c.edge, width: 2)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c.court, width: 2.5)),
          ),
          onSubmitted: (_) => _join(),
        ),
        const SizedBox(height: 12),
        PrimaryButton(label: t('Gabung', 'Join game'), icon: Icons.arrow_forward, onPressed: _join),
        const SizedBox(height: 12),
        Muted(
            t('Nggak perlu akun. Jadi host hari ini? Buat PIN di tab Pemain.', 'No account needed. Hosting today? Get a PIN on the Players tab.'),
            size: 12.5,
            align: TextAlign.center),
      ]);
}
