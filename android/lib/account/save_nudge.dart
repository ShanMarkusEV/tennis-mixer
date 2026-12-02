// A soft push for guests to save their diary to a Google account. It never blocks anything: one small card
// with a close button, and closing it hides it everywhere for two weeks.
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'account.dart';

class SaveNudge extends StatefulWidget {
  const SaveNudge({super.key, required this.app, this.minSessions = 2, this.orWhen = false});
  final AppState app;
  final int minSessions; // shown from this many finished sessions
  final bool orWhen; // or when this holds (a full can on the shelf)

  @override
  State<SaveNudge> createState() => _SaveNudgeState();
}

class _SaveNudgeState extends State<SaveNudge> {
  bool _busy = false;

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    String? err;
    try {
      err = await signInWithGoogle(widget.app);
    } catch (_) {
      err = t('Gagal. Coba lagi.', 'That did not work. Try again.');
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      toast(context, err);
    } else if (!widget.app.isAnon) {
      toast(context, t('Tersimpan ke akun Google kamu', 'Saved to your Google account'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app, n = app.finished.length, c = context.c;
    if (!app.isAnon || app.saveNudgeSnoozed || !(n >= widget.minSessions || widget.orWhen)) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(14, 8, 4, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Text('☁️', style: TextStyle(fontSize: 18)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                  n == 0
                      ? t('Diary kamu cuma ada di HP ini', 'Your diary is only on this phone')
                      : t('$n sesi kamu cuma ada di HP ini', n == 1 ? '1 session is only on this phone' : '$n sessions are only on this phone'),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            ),
            IconButton(
              tooltip: t('Nanti saja', 'Not now'),
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.close, size: 20, color: c.muted),
              onPressed: app.snoozeSaveNudge,
            ),
          ]),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Muted(
                  t('Simpan ke akun Google supaya tidak hilang kalau HP ganti atau aplikasi dihapus. Gratis, sekali tap.',
                      'Save it to your Google account so it is not lost if you change phones or delete the app. Free, one tap.'),
                  size: 13),
              const SizedBox(height: 10),
              SoftButton(
                  label: _busy ? t('Sebentar…', 'One moment…') : t('Simpan ke Google', 'Save to Google'),
                  icon: Icons.cloud_upload_outlined,
                  onPressed: _busy ? null : _save),
            ]),
          ),
        ]),
      ),
    );
  }
}
