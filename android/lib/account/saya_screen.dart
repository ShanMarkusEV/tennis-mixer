// The Saya tab (the web app's Account): who you are, saving to Google, your self rating and game rating, your
// player code, reporting a problem, signing out and deleting the account.
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../diary/content.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'account.dart';

class SayaScreen extends StatefulWidget {
  const SayaScreen({super.key, required this.state, this.sessions});
  final AppState state;
  final Widget? sessions; // the Mabar session log, shown under the rating when there is one
  @override
  State<SayaScreen> createState() => _SayaScreenState();
}

class _SayaScreenState extends State<SayaScreen> {
  bool _busy = false;
  int? _pickLevel; // the level being chosen, while the picker is open

  AppState get app => widget.state;

  @override
  void initState() {
    super.initState();
    if (app.user != null && app.me == null) app.loadMe();
  }

  Future<void> _run(Future<String?> Function() job, {String? done}) async {
    if (_busy) return;
    setState(() => _busy = true);
    String? err;
    try {
      err = await job();
    } catch (e) {
      err = t('Gagal. Coba lagi.', 'That did not work. Try again.');
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      toast(context, err);
    } else if (done != null) {
      toast(context, done);
    }
  }

  String get _name {
    final m = app.user?.userMetadata ?? const {};
    final n = app.me?.name ?? m['display_name'] ?? m['full_name'] ?? m['name'] ?? app.user?.email?.split('@').first;
    return n == null || '$n'.isEmpty ? t('Kamu', 'You') : '$n';
  }

  Future<void> _editName() async {
    final ctl = TextEditingController(text: _name);
    final v = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(t('Nama kamu', 'Your name')),
        content: TextField(
            controller: ctl,
            maxLength: 40,
            autofocus: true,
            decoration: InputDecoration(hintText: t('Kosongkan untuk pakai nama Google', 'Leave empty to use your Google name'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: Text(t('Batal', 'Cancel'))),
          TextButton(onPressed: () => Navigator.pop(d, ctl.text), child: Text(t('Simpan', 'Save'))),
        ],
      ),
    );
    if (v == null) return;
    await _run(() async {
      await setMyName(app, v);
      return null;
    }, done: t('Nama tersimpan', 'Name saved'));
  }

  Future<void> _report() async {
    final msg = TextEditingController(), contact = TextEditingController(text: app.isAnon ? '' : app.user?.email ?? '');
    final c = context.c;
    InputDecoration dec(String hint) {
      final b = OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.edge, width: 2));
      return InputDecoration(hintText: hint, filled: true, fillColor: c.surface2, border: b, enabledBorder: b, counterText: '');
    }

    final send = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: c.surface,
      builder: (s) => Padding(
        padding: EdgeInsets.fromLTRB(18, 18, 18, 18 + MediaQuery.of(s).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t('Laporkan masalah', 'Report a problem'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Muted(t('Apa yang terjadi, dan kamu lagi mau ngapain?', 'What happened, and what were you trying to do?'), size: 14),
          const SizedBox(height: 12),
          TextField(
              controller: msg,
              maxLength: 2000,
              minLines: 3,
              maxLines: 6,
              autofocus: true,
              decoration: dec(t('Contoh: saya tap Selesai main lalu muncul pesan gagal simpan', 'Example: I tapped the button to finish playing and a message said it could not save'))),
          const SizedBox(height: 12),
          Label(t('Kontak (opsional)', 'Contact (optional)')),
          const SizedBox(height: 6),
          TextField(controller: contact, maxLength: 200, decoration: dec(t('Email atau nomor WhatsApp, supaya bisa dibalas', 'Email or WhatsApp number, so we can reply'))),
          const SizedBox(height: 8),
          Muted(t('Versi aplikasi dan layar yang dibuka ikut dikirim.', 'The app version and the open screen are sent too.'), size: 12),
          const SizedBox(height: 12),
          PrimaryButton(label: t('Kirim', 'Send'), onPressed: () => Navigator.pop(s, true)),
        ]),
      ),
    );
    if (send != true || !mounted) return;
    if (msg.text.trim().length < 3) return toast(context, t('Ceritakan dulu masalahnya', 'Describe the problem first'));
    await _run(() async {
      await sendFeedback(app, msg.text.trim(), contact.text.trim(), screen: 'saya');
      return null;
    }, done: t('Terima kasih! Kami cek.', 'Thank you! We will look into it.'));
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(t('Hapus ${app.isAnon ? 'data tamu' : 'akun'} kamu?', app.isAnon ? 'Delete your guest data?' : 'Delete your account?')),
        content: Text(t('Semua sesi yang tersimpan di server ikut terhapus. Ini tidak bisa dibatalkan.', 'Every session saved on the server is deleted too. This cannot be undone.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(t('Batal', 'Cancel'))),
          TextButton(onPressed: () => Navigator.pop(d, true), child: Text(t('Hapus', 'Delete'))),
        ],
      ),
    );
    if (ok == true) await _run(() => deleteAccount(app), done: t('Akun dihapus', 'Account deleted'));
  }

  // The page follows the language choice at once, also when only this page is rebuilt.
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String>(valueListenable: lang, builder: (context, _, _) => _page(context));

  Widget _page(BuildContext context) {
    final c = context.c, user = app.user, me = app.me, anon = app.isAnon;
    final photo = me?.photo ?? user?.userMetadata?['avatar_url'] as String?;

    final google = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(user == null ? t('Belum masuk', 'Not signed in') : t('Belum disimpan ke Google', 'Not saved to Google yet'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
        const SizedBox(height: 4),
        Muted(
            t('Diary kamu baru ada di HP ini. Simpan ke akun Google supaya bisa dibuka dari HP lain atau dari 10nis.win, dan tidak hilang kalau aplikasi dihapus.',
                'Your diary is only on this phone for now. Save it to your Google account so you can open it on another phone or on 10nis.win, and keep it if the app is deleted.'),
            size: 13.5),
        const SizedBox(height: 12),
        PrimaryButton(
            label: _busy ? t('Sebentar…', 'One moment…') : t('Lanjut dengan Google', 'Continue with Google'),
            icon: Icons.login,
            onPressed: _busy ? null : () => _run(() => signInWithGoogle(app), done: t('Tersimpan ke akun Google kamu', 'Saved to your Google account'))),
      ]),
    );

    final self = me?.selfLevel, rated = me != null && me.matches > 0 && me.score != null, sc = rated ? me.score! : null;
    Widget rateBox(String label, String big, String name, String sub, int? band) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: band == null ? c.surface : Color.lerp(c.surface, Palette.levelColors[band - 1], .22),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.edge, width: 2),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Label(label),
              Text(big, style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w900, height: 1.15)),
              Text(name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
              Muted(sub, size: 12),
            ]),
          ),
        );

    final rating = <Widget>[
      SectionHead(t('Level kamu', 'Your level')),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        rateBox(t('Level sendiri', 'Your own level'), self?.toString() ?? '–', self != null ? levels[self]!.$1 : t('Belum dipilih', 'Not picked yet'),
            self != null ? t('Kamu yang pilih', 'You picked it') : t('Pilih di bawah', 'Pick below'), self == null ? null : levelBand(self)),
        const SizedBox(width: 10),
        rateBox(
            t('Level dari game', 'Level from games'),
            sc?.toStringAsFixed(1) ?? '–',
            rated ? levels[sc!.round().clamp(1, 10)]!.$1 : t('Belum ada game', 'No games yet'),
            rated
                ? t('Dari ${me.matches} game${me.wins != null ? ' · ${me.wins}M ${me.matches - me.wins!}K' : ''}',
                    'From ${me.matches} game${me.matches == 1 ? '' : 's'}${me.wins != null ? ' · ${me.wins}W ${me.matches - me.wins!}L' : ''}')
                : t('Dari game yang kamu catat', 'From the games you log'),
            sc == null ? null : levelBand(sc)),
      ]),
      const SizedBox(height: 10),
      if (_pickLevel == null)
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Muted(
                self != null || rated
                    ? levels[(sc ?? self!).round().clamp(1, 10)]!.$2
                    : t('Pilih level yang paling cocok. Game yang kamu catat lalu memberi level dari game, mulai dari level pilihanmu.',
                        'Pick the level that fits you best. The games you log then give you a level from games, starting from the level you picked.'),
                size: 14),
            if (rated && self != null && (sc! - self).abs() >= 1.5)
              Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Muted(
                      t('Hasil game menempatkan kamu ${sc > self ? 'di atas' : 'di bawah'} level pilihanmu. Ubah kalau terasa pas.',
                          'Your game results put you ${sc > self ? 'above' : 'below'} the level you picked. Change it if that feels right.'),
                      size: 13)),
            const SizedBox(height: 12),
            SoftButton(
                label: self != null ? t('Ubah level sendiri', 'Change your own level') : t('Pilih level sendiri', 'Pick your own level'),
                icon: Icons.tune,
                onPressed: () => setState(() => _pickLevel = self ?? sc?.round() ?? app.onboard?.level ?? 4)),
          ]),
        )
      else
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Muted(
                t('Kira-kira kamu di level mana? Ini level pilihanmu; level dari game datang dari hasil main.',
                    'Roughly which level are you? This is the level you pick; the level from games comes from your results.'),
                size: 13.5),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 5,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.3,
              children: [
                for (final n in levels.keys)
                  Material(
                    color: Color.lerp(c.surface, Palette.levelColors[levelBand(n) - 1], _pickLevel == n ? 1 : .3),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: c.edge, width: _pickLevel == n ? 3 : 2)),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => setState(() => _pickLevel = n),
                      child: Center(child: Text('$n', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: _pickLevel == n ? Palette.limeInk : c.text))),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text('$_pickLevel · ${levels[_pickLevel]!.$1}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
            Muted(levels[_pickLevel]!.$2, size: 13.5),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: () => setState(() => _pickLevel = null), child: Text(t('Batal', 'Cancel'))),
              const SizedBox(width: 8),
              SoftButton(
                  label: t('Simpan level $_pickLevel', 'Save level $_pickLevel'),
                  icon: Icons.check,
                  onPressed: _busy
                      ? null
                      : () {
                          final lv = _pickLevel!;
                          _run(() async {
                            await setMyLevel(app, lv);
                            if (mounted) setState(() => _pickLevel = null);
                            return null;
                          }, done: t('Level sendiri: $lv · ${levels[lv]!.$1}', 'Your own level: $lv · ${levels[lv]!.$1}'));
                        }),
            ]),
          ]),
        ),
    ];

    return AppPage(onRefresh: app.refresh, children: [
      TitleText(t('Saya', 'Me')),
      Muted(
          user == null || anon
              ? t('Simpan diary kamu supaya bisa dibuka di mana saja.', 'Save your diary so you can open it anywhere.')
              : t('Akun, level, dan kode pemain kamu.', 'Your account, level, and player code.'),
          size: 15),
      const SizedBox(height: 14),
      if (user == null || anon)
        google
      else
        AppCard(
          child: Row(children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: Palette.lime,
              foregroundImage: photo != null ? NetworkImage(photo) : null,
              child: Text(_name.characters.first.toUpperCase(), style: const TextStyle(color: Palette.limeInk, fontWeight: FontWeight.w900, fontSize: 22)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: InkWell(
                onTap: _editName,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(child: Text(_name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
                    const SizedBox(width: 6),
                    Icon(Icons.edit_outlined, size: 16, color: c.muted),
                  ]),
                  Muted(user.email ?? '', size: 12.5),
                ]),
              ),
            ),
            SoftButton(label: t('Keluar', 'Sign out'), onPressed: _busy ? null : () => _run(() async {
                  await signOut(app);
                  return null;
                }, done: t('Sudah keluar', 'Signed out'))),
          ]),
        ),
      ...rating,
      if (me?.code != null) ...[
        SectionHead(t('Kode pemain kamu', 'Your player code')),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SelectableText(me!.code!, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: 3)),
            const SizedBox(height: 4),
            Muted(
                t('Tunjukkan ke penyelenggara mabar. Mereka ketik kode ini untuk menambahkan kamu, supaya hasil main kamu ikut tercatat.',
                    'Show it to the mabar host. They type this code to add you, so your results are recorded too.'),
                size: 13),
          ]),
        ),
      ],
      if (widget.sessions != null) ...[SectionHead(t('Sesi mabar', 'Mabar sessions')), widget.sessions!],
      SectionHead(t('Bahasa', 'Language')),
      Seg(options: const {'en': 'English', 'id': 'Indonesia'}, value: lang.value, onChanged: setLang),
      const SizedBox(height: 14),
      Center(child: SoftButton(label: t('Laporkan masalah', 'Report a problem'), icon: Icons.flag_outlined, onPressed: _report)),
      if (user != null)
        Center(
            child: TextButton(
                onPressed: _busy ? null : _delete,
                child: Text(anon ? t('Hapus data tamu', 'Delete guest data') : t('Hapus akun', 'Delete account'), style: TextStyle(color: c.warn)))),
      const SizedBox(height: 8),
      const Muted('10nis $appVersion · 10nis.win', size: 12, align: TextAlign.center),
    ]);
  }
}
