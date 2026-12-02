// Pemain: who is playing today, how many courts, the format, the game PIN, and the way out (finish, log).
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'log_screen.dart';
import 'logic.dart';
import 'mabar_state.dart';
import 'model.dart';
import 'parts.dart';

class PlayersView extends StatelessWidget {
  const PlayersView(this.st, {super.key});
  final MabarState st;

  MSession get s => st.s;

  Future<void> _add(BuildContext context) async {
    final name = await askText(context, t('Nama pemain', 'Player name'),
        hint: t('Kosongkan untuk nama lucu', 'Leave empty for a fun name'), ok: t('Tambah', 'Add'));
    if (name == null || !context.mounted) return;
    final n = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    final other = n.isEmpty ? null : nameTaken(s, n);
    if (other != null) {
      toast(context, _taken(other.name));
      return;
    }
    s.players.add(MPlayer(id: newId(st.rnd), name: n.isEmpty ? funPlayer(s.players.map((p) => p.name).toList(), st.rnd) : n));
    st.save();
  }

  Future<void> _rename(BuildContext context, MPlayer p) async {
    if (p.linked) {
      toast(context, t('${p.name} punya akun 10nis, jadi namanya ikut akun dia', '${p.name} has a 10nis account, so the name is theirs'));
      return;
    }
    final name = await askText(context, t('Ganti nama pemain', 'Rename player'), initial: p.name);
    if (name == null || !context.mounted) return;
    final n = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (n.isEmpty || n == p.name) return;
    final other = nameTaken(s, n, except: p.id);
    if (other != null) {
      toast(context, _taken(other.name));
      return;
    }
    p.name = n;
    st.save();
  }

  String _taken(String name) => t('$name sudah ada di daftar. Aktifkan saja, atau tambahkan inisial nama belakang.',
      '$name is already on the roster. Switch them on instead, or add a last initial.');

  void _remove(BuildContext context, MPlayer p) {
    if (playedIds(s.rounds).contains(p.id)) {
      toast(context, t('Sudah masuk ronde. Nonaktifkan saja supaya dilewati', 'Already in a round, switch them off to skip instead'));
      return;
    }
    s.players.remove(p);
    st.save();
  }

  Future<void> _paste(BuildContext context) async {
    final text = await askText(context, t('Pemain hari ini', "Today's players"),
        hint: t('Dari WhatsApp, satu nama per baris', 'From WhatsApp, one name per line'), ok: t('Pakai daftar', 'Apply list'), lines: 6);
    if (text == null || !context.mounted) return;
    final names = parseList(text);
    if (names.isEmpty) {
      toast(context, t('Tempel minimal satu nama', 'Paste at least one name'));
      return;
    }
    applyNames(s, names, st.rnd);
    st.save();
    final n = s.players.where((p) => p.active).length;
    toast(context, t('$n pemain siap main', '${plural(n, 'player')} available'));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, avail = s.players.where((p) => p.active).length, courts = courtsFor(s);
    final sit = avail - courts * perCourt(s.format), singles = s.format == 'singles';
    final closed = s.autoClosed;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TitleText(t('Pemain', 'Players')),
      Muted(t('$avail main · ${s.courts} lapangan · ${sit > 0 ? '$sit istirahat tiap ronde' : 'nggak ada yang istirahat'}',
          '$avail playing · ${plural(s.courts, 'court')} · ${sit > 0 ? '$sit sit${sit == 1 ? 's' : ''} out each round' : 'nobody sits out'}')),
      const SizedBox(height: 14),
      if (closed != null)
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                t(
                    'Mabar kamu${closed['title'] != null ? ' “${closed['title']}”' : ''} ditutup otomatis setelah 3 hari tanpa perubahan. '
                        '${(closed['rounds'] as num? ?? 0) > 0 ? '${(closed['rounds'] as num).toInt()} ronde tersimpan di riwayatmu.' : 'Nggak ada skor, jadi nggak ada yang disimpan.'}',
                    'Your mabar${closed['title'] != null ? ' “${closed['title']}”' : ''} was closed automatically after 3 days with no changes. '
                        '${(closed['rounds'] as num? ?? 0) > 0 ? '${plural((closed['rounds'] as num).toInt(), 'round')} saved to your log.' : 'It had no scores, so nothing was saved.'}'),
                style: const TextStyle(height: 1.4)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              if ((closed['rounds'] as num? ?? 0) > 0 && s.last != null)
                SoftButton(
                    label: t('Lihat hasil', 'See results'),
                    icon: Icons.emoji_events_outlined,
                    onPressed: () {
                      s.autoClosed = null;
                      st.goTab('results');
                    }),
              TextButton(onPressed: st.dismissClosed, child: Text(t('Tutup', 'Dismiss'))),
            ]),
          ]),
        ),
      PinPanel(st),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Label('Format'),
          const SizedBox(height: 8),
          Seg(
              options: {'doubles': t('Double', 'Doubles'), 'singles': t('Single', 'Singles')},
              value: s.format,
              onChanged: (v) {
                s.format = v;
                st.save();
              }),
          const SizedBox(height: 10),
          for (final (mode, title, sub) in [
            (
              'americano',
              '🤝 Social',
              singles
                  ? t('Lawan baru tiap ronde. Ketemu semua orang.', 'New opponent every round. Meet everyone.')
                  : t('Partner baru tiap ronde. Semua main dengan semua.', 'New partner every round. Everyone plays with everyone.')
            ),
            ('mexicano', '🔥 Competitive', t('Dipasangkan sesuai klasemen, jadi game tetap ketat.', 'Matched by standings, so games stay close.')),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: s.mode == mode ? Palette.lime : c.surface2,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: c.edge, width: 2)),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    s.mode = mode;
                    st.save();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    child: SizedBox(
                      width: double.infinity,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(title, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5, color: s.mode == mode ? Palette.limeInk : c.text)),
                        Text(sub, style: TextStyle(fontSize: 12.5, height: 1.35, color: s.mode == mode ? Palette.limeInk : c.muted)),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 4),
          Row(children: [
            Expanded(child: Label(t('Lapangan', 'Courts'))),
            IconButton.outlined(
                onPressed: s.courts > 1
                    ? () {
                        s.courts--;
                        st.save();
                      }
                    : null,
                icon: const Icon(Icons.remove)),
            SizedBox(
                width: 44,
                child: Text('${s.courts}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900))),
            IconButton.outlined(
                onPressed: s.courts < 10
                    ? () {
                        s.courts++;
                        st.save();
                      }
                    : null,
                icon: const Icon(Icons.add)),
          ]),
          const SizedBox(height: 4),
          Muted(t('Format bisa diganti di antara ronde.', 'You can switch format between rounds.'), size: 12.5),
        ]),
      ),
      SectionHead('${t('Pemain', 'Roster')} · ${s.players.length}',
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            SoftButton(label: t('Tempel daftar', 'Paste list'), icon: Icons.content_paste, onPressed: () => _paste(context)),
            const SizedBox(width: 8),
            SoftButton(label: t('Tambah', 'Add'), icon: Icons.add, onPressed: () => _add(context)),
          ])),
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Column(children: [
          for (final (i, p) in s.players.indexed)
            Container(
              decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: c.line))),
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Opacity(opacity: p.active ? 1 : .45, child: Avatar(p.name, photo: p.photo)),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: () => _rename(context, p),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, color: p.active ? c.text : c.muted)),
                    ),
                  ),
                ),
                if (p.pid != null) ...[LevelPill(st.ratings[p.pid]), const SizedBox(width: 6)],
                Switch(
                    value: p.active,
                    onChanged: (v) {
                      p.active = v;
                      st.save();
                    }),
                IconButton(
                    onPressed: () => _remove(context, p),
                    visualDensity: VisualDensity.compact,
                    tooltip: t('Hapus ${p.name}', 'Remove ${p.name}'),
                    icon: Icon(Icons.close, size: 18, color: c.muted)),
              ]),
            ),
          if (s.players.isEmpty)
            Padding(padding: const EdgeInsets.all(14), child: Muted(t('Belum ada pemain. Ketuk Tambah.', 'No players yet. Tap Add.'))),
        ]),
      ),
      Muted(
          t('Ketuk nama untuk menggantinya. Tempel daftar: nomor, bullet, dan ✅ dibuang. Yang ada di daftar main, yang nggak ada dilewati, nama baru ditambahkan.',
              'Tap a name to rename. Paste list: numbers, bullets and ✅ are removed. Everyone listed plays, anyone missing is skipped, new names are added.'),
          size: 12.5),
      const SizedBox(height: 14),
      Wrap(spacing: 8, runSpacing: 4, alignment: WrapAlignment.center, children: [
        SoftButton(
            label: t('Riwayat sesi', 'Session log'),
            icon: Icons.history,
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LogScreen(st)))),
        if (s.last != null && s.rounds.isEmpty)
          SoftButton(label: t('Hasil terakhir', 'Last results'), icon: Icons.emoji_events_outlined, onPressed: () => st.goTab('results')),
        if (s.rounds.isNotEmpty && s.finishedAt == null)
          TextButton(onPressed: () => finishSession(context, st), child: Text(t('Selesaikan sesi', 'Finish session'))),
      ]),
      const SizedBox(height: 6),
      Muted(
          st.signedIn
              ? t('Tersimpan di HP ini dan di riwayat 10nis kamu.', 'Saved on this phone and to your 10nis log.')
              : t('Tersimpan di HP ini. Masuk lewat tab Saya supaya sesimu tersimpan di semua HP.',
                  'Saved on this phone. Sign in under Me to keep your sessions across phones.'),
          size: 12.5,
          align: TextAlign.center),
    ]);
  }
}

/// Finish, as on the web: confirm, drop unscored matches, save to the log, clear the courts.
Future<void> finishSession(BuildContext context, MabarState st) async {
  final s = st.s;
  if (s.rounds.isEmpty) {
    toast(context, t('Belum ada ronde untuk diselesaikan', 'No rounds to finish yet'));
    return;
  }
  final open = unscoredCount(s.rounds), name = s.title ?? t('sesi ini', 'this session');
  await st.ensureUser();
  if (!context.mounted) return;
  final drop = open > 0
      ? t(' $open match tanpa skor dibuang.', ' ${plural(open, 'match')} without a score ${open == 1 ? 'is' : 'are'} dropped.')
      : '';
  final ok = await confirm(
      context,
      st.user != null
          ? t('Selesaikan $name? Sesinya tersimpan di riwayat sesi, dan skornya masih bisa diubah di sana.$drop Lapangan dikosongkan; daftar pemain tetap.',
              "Finish $name? It's saved to your session log, where you can still edit scores.$drop The courts are cleared; your roster stays.")
          : t('Selesaikan $name? Kamu lagi offline, jadi sesinya disimpan di HP ini dulu dan masuk riwayat begitu kamu online lagi.$drop Lapangan dikosongkan; daftar pemain tetap.',
              "Finish $name? You're offline, so it's kept on this phone and saved to your log when you're back online.$drop The courts are cleared; your roster stays."),
      ok: t('Selesai', 'Finish'));
  if (!ok) return;
  final line = await st.finish();
  if (context.mounted) toast(context, line);
}

/// The game PIN on the host's side: get one, invite players, say where and when, turn it off.
class PinPanel extends StatelessWidget {
  const PinPanel(this.st, {super.key});
  final MabarState st;

  Future<void> _open(BuildContext context) async {
    if (st.s.pin == null) {
      final err = await st.openPin();
      if (!context.mounted) return;
      if (err != null) {
        toast(context, err);
        return;
      }
    }
    showPinSheet(context, st);
  }

  @override
  Widget build(BuildContext context) {
    final pin = st.s.pin;
    if (st.s.finishedAt != null) return const SizedBox.shrink();
    return PinBar(
      leading: Icon(Icons.wifi_tethering, color: pin != null ? Palette.lime : context.c.court),
      title: pin != null ? t('PIN game ${pinText(pin)}', 'Game PIN ${pinText(pin)}') : t('Buat PIN game', 'Get a game PIN'),
      subtitle: pin != null
          ? t('Undang pemain, atur tempat dan waktu', 'Invite players, set where and when')
          : t('Pemain pantau lapangannya live dan dapat notifikasi tiap ronde', 'Players follow their court live and get pinged each round'),
      filled: pin != null,
      onTap: () => _open(context),
    );
  }
}

void showPinSheet(BuildContext context, MabarState st) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => ListenableBuilder(
      listenable: st,
      builder: (ctx, _) {
        final s = st.s, c = ctx.c, at = DateTime.tryParse(s.startsAt ?? '')?.toLocal();
        if (s.pin == null) return const SizedBox(height: 40);
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(child: Label(t('PIN game', 'Game PIN'))),
              Center(
                  child: Text(pinText(s.pin),
                      style: const TextStyle(fontSize: 46, fontWeight: FontWeight.w900, letterSpacing: 2, height: 1.2))),
              Muted(
                  t('Pemain buka 10nis, ketuk Gabung, lalu masukkan PIN ini. Mereka bisa lihat lapangan, partner, dan lawannya tiap ronde.',
                      'Players open 10nis, tap Join and enter this PIN. They see their court, partner and opponents every round.'),
                  align: TextAlign.center),
              const SizedBox(height: 14),
              _field(ctx, t('Venue', 'Where'), s.venue ?? t('Tambah venue', 'Add the venue'), Icons.place_outlined, () async {
                final v = await askText(ctx, t('Main di mana?', 'Where'),
                    initial: s.venue ?? '', hint: t('Venue atau lapangan', 'Venue or court'), max: 120);
                if (v == null) return;
                s.venue = v.trim().isEmpty ? null : v.trim();
                st.save();
              }),
              _field(
                  ctx,
                  t('Kapan', 'When'),
                  at == null ? t('Tambah jam mulai', 'Add the start time') : '${dayLabel(today(at))} · ${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}',
                  Icons.schedule, () async {
                final now = DateTime.now();
                final d = await showDatePicker(
                    context: ctx, initialDate: at ?? now, firstDate: now.subtract(const Duration(days: 1)), lastDate: now.add(const Duration(days: 365)));
                if (d == null || !ctx.mounted) return;
                final tm = await showTimePicker(context: ctx, initialTime: TimeOfDay.fromDateTime(at ?? now));
                if (tm == null) return;
                s.startsAt = DateTime(d.year, d.month, d.day, tm.hour, tm.minute).toUtc().toIso8601String();
                st.save();
              }),
              const SizedBox(height: 8),
              PrimaryButton(
                  label: t('Undang pemain', 'Invite players'),
                  icon: Icons.ios_share,
                  onPressed: () => SharePlus.instance.share(ShareParams(text: st.inviteText))),
              const SizedBox(height: 4),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                TextButton(
                    onPressed: () async {
                      await copyText(st.inviteText);
                      if (ctx.mounted) toast(ctx, t('Undangan disalin', 'Invite copied'));
                    },
                    child: Text(t('Salin undangan', 'Copy invite'))),
                TextButton(
                    onPressed: () async {
                      if (!await confirm(
                          ctx,
                          t('Matikan PIN game ini? Pemain yang mengikuti game nggak bisa melihatnya lagi.',
                              'Turn off this game PIN? Players following the game stop seeing it.'),
                          ok: t('Matikan', 'Turn off'),
                          danger: true)) {
                        return;
                      }
                      final err = await st.dropPin();
                      if (!ctx.mounted) return;
                      if (err != null) {
                        toast(ctx, err);
                      } else {
                        Navigator.pop(ctx);
                      }
                    },
                    child: Text(t('Matikan PIN', 'Turn off PIN'), style: TextStyle(color: c.warn))),
              ]),
            ]),
          ),
        );
      },
    ),
  );
}

Widget _field(BuildContext context, String label, String value, IconData icon, VoidCallback onTap) {
  final c = context.c;
  return Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: c.surface2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: c.edge, width: 2)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            Icon(icon, size: 20, color: c.muted),
            const SizedBox(width: 10),
            SizedBox(width: 56, child: Label(label)),
            Expanded(child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
            Icon(Icons.edit_outlined, size: 16, color: c.muted),
          ]),
        ),
      ),
    ),
  );
}
