// Onboarding (the web app's /mulai): what 10nis is, then your level, then straight to playing.
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../diary/content.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.state, this.startAtLevel = false});
  final AppState state;
  final bool startAtLevel; // "Cek level" from Beranda skips the welcome step

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late int step = widget.startAtLevel ? 1 : 0;
  late int? level = widget.state.onboard?.level;

  void _done({bool skip = false, bool noLevel = false}) {
    widget.state.finishOnboard(level: noLevel ? null : level, skip: skip);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final dots = Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(children: [
        for (var i = 0; i < 2; i++)
          Container(
            width: 28,
            height: 6,
            margin: const EdgeInsets.only(right: 6),
            decoration: BoxDecoration(color: i <= step ? Palette.lime : c.surface2, borderRadius: BorderRadius.circular(3), border: Border.all(color: c.edge)),
          ),
      ]),
    );
    return Scaffold(
      body: AppPage(
        children: step == 0
            ? [
                dots,
                Kicker(t('Selamat datang', 'Welcome')),
                TitleText(t('Diary tenis kamu', 'Your tennis diary')),
                Muted(
                    t('Main sendiri, main bareng teman, atau mabar di Reclub/Kuyy: catat di 10nis. Habis main, kamu dapat ringkasan dan 1–2 hal yang perlu dilatih.',
                        'Play alone, with friends, or in a mabar on Reclub/Kuyy: log it in 10nis. After you play, you get a summary and 1–2 things to practice.'),
                    size: 16),
                const SizedBox(height: 14),
                AppCard(
                  child: Column(children: [
                    for (final (i, s) in [
                      (
                        t('Catat tiap game', 'Log each game'),
                        t('Menang atau kalah, skor boleh dikosongkan. Lawannya siapa nggak perlu.',
                            'Win or loss, the score can stay empty. No need to say who you played.')
                      ),
                      (
                        t('Refleksi sekali per sesi', 'Reflect once per session'),
                        t('Apa yang jalan bagus, apa yang kurang. Isi kapan pun, atau waktu selesai main.',
                            'What went well, what needs work. Fill it in any time, or when you finish playing.')
                      ),
                      (t('Dapat tips', 'Get tips'), t('Pujian, semangat, dan drill untuk yang kurang.', 'Praise, encouragement, and a drill for what needs work.')),
                    ].indexed)
                      Padding(
                        padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          CircleAvatar(
                              radius: 13,
                              backgroundColor: Palette.lime,
                              child: Text('${i + 1}', style: const TextStyle(color: Palette.limeInk, fontWeight: FontWeight.w900, fontSize: 13))),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(s.$1, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                              Muted(s.$2, size: 13),
                            ]),
                          ),
                        ]),
                      ),
                  ]),
                ),
                const SizedBox(height: 4),
                PrimaryButton(label: t('Lanjut', 'Next'), icon: Icons.arrow_forward, onPressed: () => setState(() => step = 1)),
                Center(child: TextButton(onPressed: () => _done(skip: true), child: Text(t('Lewati', 'Skip')))),
              ]
            : [
                dots,
                Kicker(t('Satu langkah lagi', 'One more step')),
                TitleText(t('Level kamu?', 'Your level?')),
                Muted(t('Kira-kira aja. Bisa diubah kapan pun.', 'A rough guess is fine. You can change it any time.')),
                const SizedBox(height: 14),
                GridView.count(
                  crossAxisCount: 5,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1.25,
                  children: [
                    for (final n in levels.keys)
                      Material(
                        color: Color.lerp(c.surface, Palette.levelColors[levelBand(n) - 1], level == n ? 1 : .3),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: c.edge, width: level == n ? 3 : 2)),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => setState(() => level = n),
                          child: Center(
                              child: Text('$n',
                                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: level == n ? Palette.limeInk : c.text))),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (level != null)
                  AppCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('$level · ${levels[level]!.$1}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      const SizedBox(height: 6),
                      Text(levels[level]!.$2, style: const TextStyle(height: 1.4)),
                    ]),
                  ),
                const SizedBox(height: 4),
                PrimaryButton(label: t('Simpan level', 'Save level'), icon: Icons.check, onPressed: level == null ? null : _done),
                Center(child: TextButton(onPressed: () => _done(noLevel: true), child: Text(t('Nggak yakin, lewati', 'Not sure, skip')))),
              ],
      ),
    );
  }
}
