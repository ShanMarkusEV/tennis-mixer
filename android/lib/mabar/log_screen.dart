// The session log: sessions this account hosted (continue, results, edit scores, delete) and games played in
// other organizers' sessions (view only).
import 'package:material_ui/material_ui.dart';

import '../l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'logic.dart';
import 'mabar_state.dart';
import 'parts.dart';

class LogScreen extends StatefulWidget {
  const LogScreen(this.st, {super.key});
  final MabarState st;
  @override
  State<LogScreen> createState() => _LogScreenState();
}

class _LogScreenState extends State<LogScreen> {
  bool _all = false;
  String? _err;
  MabarState get st => widget.st;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _err = null);
    await st.syncSession(); // so the open session's latest scores are in the list
    await st.ensureUser();
    final err = await st.loadLog();
    if (mounted) setState(() => _err = err);
  }

  Future<void> _open(String id) async {
    final ok = await st.openSession(id);
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
      toast(context, t('Sesi dibuka', 'Session opened'));
    } else {
      toast(context, t('Gagal membuka sesi itu', "Couldn't open that session"));
    }
  }

  Future<void> _results(String id) async {
    final err = await st.showResults(id);
    if (!mounted) return;
    err != null ? toast(context, err) : Navigator.pop(context);
  }

  Future<void> _delete(String id) async {
    final open = id == st.s.sessionId;
    if (!await confirm(
        context,
        open
            ? t('Hapus sesi yang lagi kamu buka? Rondenya juga dihapus di sini.', 'Delete the session you have open? Its rounds are cleared here too.')
            : t('Hapus sesi ini dari riwayatmu?', 'Delete this session from your log?'),
        ok: t('Hapus', 'Delete'),
        danger: true)) {
      return;
    }
    final err = await st.deleteSession(id);
    if (mounted && err != null) toast(context, err);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(t('Riwayat sesi', 'Session log'))),
        body: ListenableBuilder(
          listenable: st,
          builder: (context, _) {
            if (_err != null) {
              return AppPage(children: [
                Muted(t('Gagal memuat riwayatmu ($_err).', "Couldn't load your log ($_err).")),
                const SizedBox(height: 10),
                Center(child: SoftButton(label: t('Coba lagi', 'Try again'), icon: Icons.refresh, onPressed: _load)),
              ]);
            }
            if (st.sessionLog == null || st.myMatches == null) return const Center(child: CircularProgressIndicator());
            final list = st.logItems, shown = _all ? list : list.take(8).toList();
            return AppPage(children: [
              if (list.isEmpty)
                Muted(t(
                    'Belum ada sesi. Buat ronde dan sesinya muncul di sini. Game yang kamu mainkan di sesi host lain juga muncul di sini, setelah mereka menghubungkan kamu.',
                    "No sessions yet. Generate a round and it shows up here. Games you play in other organizers' sessions show up here too, once they link you.")),
              for (final it in shown) _card(context, it),
              if (list.length > shown.length)
                Center(child: SoftButton(label: t('Lihat semua ${list.length} sesi', 'Show all ${list.length} sessions'), onPressed: () => setState(() => _all = true))),
            ]);
          },
        ),
      );

  Widget _card(BuildContext context, LogItem it) {
    final c = context.c, h = it.own, mm = it.mm, day = dayLabel(it.playedOn), matches = it.matches;
    final rounds = it.rounds, current = h != null && it.id == st.s.sessionId, finished = h?['finished_at'] != null;
    final label = h != null
        ? (rounds.isNotEmpty ? roundLabel(rounds.last) : modeName('${h['mode']}'))
        : modeName('${mm!['mode']}') + (matches.every((m) => m['partners'] is! List || (m['partners'] as List).isEmpty) ? t(' single', ' singles') : '');
    final info = h != null
        ? '${t('Kamu host', 'You hosted')} · $label · ${count(rounds.length, 'ronde', 'round')} · ${count(h['players'] is List ? (h['players'] as List).length : 0, 'pemain', 'player')}'
        : t('Host: ${mm!['host'] ?? 'host lain'} · $label · hanya lihat', 'Hosted by ${mm['host'] ?? 'another organizer'} · $label · view only');
    final before = mm?['before'] as num?, after = mm?['after'] as num?;
    final d = before != null && after != null ? ((after - before) * 10).round() / 10 : null;
    String names(Object? l) => l is List ? l.join(' & ') : '';
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(it.title ?? day, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                if (current) Tag(t('Aktif', 'Current')) else if (finished) Tag(t('Selesai', 'Finished')),
              ]),
              const SizedBox(height: 2),
              Muted('${it.title != null ? '$day · ' : ''}$info', size: 12.5),
            ]),
          ),
          if (d != null)
            Padding(
              padding: const EdgeInsets.only(left: 8, right: 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Muted('${before!.toStringAsFixed(1)} → ${after!.toStringAsFixed(1)}', size: 12),
                Text('${d > 0 ? '+' : ''}${d.toStringAsFixed(1)}',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: d > 0 ? c.green : d < 0 ? c.warn : c.muted)),
              ]),
            ),
        ]),
        for (final m in matches)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(children: [
              SizedBox(
                  width: 58,
                  child: () {
                    final my = (m['mine'] as num?) ?? 0, their = (m['theirs'] as num?) ?? 0;
                    return ResultPill('${resultLetter(my, their)} $my–$their', won: my >= their);
                  }()),
              const SizedBox(width: 10),
              Expanded(
                  child: Text('${names(m['partners']).isNotEmpty ? '${t('bareng', 'with')} ${names(m['partners'])} ' : ''}vs ${names(m['opponents'])}',
                      style: const TextStyle(fontSize: 13.5, height: 1.3))),
            ]),
          ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: Wrap(spacing: 8, children: [
              if (h == null)
                SoftButton(label: t('Hasil', 'Results'), icon: Icons.emoji_events_outlined, onPressed: () => _results(it.id))
              else if (current)
                SoftButton(label: t('Lanjut', 'Continue'), icon: Icons.arrow_forward, onPressed: () => _open(it.id))
              else if (finished) ...[
                SoftButton(label: t('Hasil', 'Results'), icon: Icons.emoji_events_outlined, onPressed: () => _results(it.id)),
                SoftButton(label: t('Ubah skor', 'Edit scores'), icon: Icons.edit_outlined, onPressed: () => _open(it.id)),
              ] else
                SoftButton(label: t('Buka', 'Open'), icon: Icons.arrow_forward, onPressed: () => _open(it.id)),
            ]),
          ),
          if (h != null)
            IconButton(
                onPressed: () => _delete(it.id),
                tooltip: t('Hapus sesi', 'Delete session'),
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.close, size: 18, color: c.muted)),
        ]),
      ]),
    );
  }
}
