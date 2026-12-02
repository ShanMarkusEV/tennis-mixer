// The practice library (the web app's /latihan): short technique tips, a few checkpoints and one drill per
// topic. The content is latihan.json on 10nis.win, so a new topic needs no app update; the last copy stays on
// the phone for offline use.
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_state.dart';
import '../gear/gear_state.dart' show siteUrl;
import '../l10n.dart' as l10n; // with a prefix: `t` is a topic in this file
import '../theme.dart';
import '../widgets.dart';

const _key = '10nis-latihan';

typedef Topic = Map<String, dynamic>;

class Latihan {
  Latihan(this.categories, this.topics);
  final List<String> categories;
  final List<Topic> topics;

  factory Latihan.fromJson(Map<String, dynamic> j) => Latihan(
        [for (final c in j['categories'] as List) '$c'],
        [for (final t in j['topics'] as List) Map<String, dynamic>.from(t as Map)],
      );

  Topic? bySlug(String slug) => topics.where((t) => t['slug'] == slug).firstOrNull;
  Topic after(Topic t) => topics[(topics.indexOf(t) + 1) % topics.length];
}

Latihan? _cached;
bool _fresh = false;

/// The library: fetched once per app start, else the copy kept on the phone. Null when neither is there.
Future<Latihan?> loadLatihan() async {
  if (_fresh) return _cached;
  final prefs = await SharedPreferences.getInstance();
  try {
    final r = await http.get(Uri.parse('$siteUrl/latihan.json')).timeout(const Duration(seconds: 12));
    if (r.statusCode != 200) throw 'HTTP ${r.statusCode}';
    final body = utf8.decode(r.bodyBytes);
    _cached = Latihan.fromJson(jsonDecode(body) as Map<String, dynamic>);
    _fresh = true;
    prefs.setString(_key, body);
  } catch (_) {
    try {
      final c = prefs.getString(_key);
      if (_cached == null && c != null) _cached = Latihan.fromJson(jsonDecode(c) as Map<String, dynamic>);
    } catch (_) {}
  }
  return _cached;
}

void openLatihan(BuildContext context, AppState app, [String? slug]) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => LatihanScreen(app: app, slug: slug)));

/// All topics by category, or one topic when [slug] is given.
class LatihanScreen extends StatefulWidget {
  const LatihanScreen({super.key, required this.app, this.slug, this.preloaded});
  final AppState app;
  final String? slug;
  final Latihan? preloaded; // for tests
  @override
  State<LatihanScreen> createState() => _LatihanScreenState();
}

class _LatihanScreenState extends State<LatihanScreen> {
  late Future<Latihan?> data = widget.preloaded != null ? Future.value(widget.preloaded) : loadLatihan();

  @override
  void initState() {
    super.initState();
    if (widget.slug != null) widget.app.track('latihan', {'topic': widget.slug});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(l10n.t('Latihan', 'Practice'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
        body: FutureBuilder(
          future: data,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            final l = snap.data, t = l == null || widget.slug == null ? null : l.bySlug(widget.slug!);
            if (l == null || widget.slug != null && t == null) return _failed(l == null);
            return t == null ? _list(l) : _topic(l, t);
          },
        ),
      );

  Widget _failed(bool offline) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(offline ? l10n.t('Belum bisa dibuka', 'Could not open this yet') : l10n.t('Topik ini tidak ada', 'This topic does not exist'),
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            const SizedBox(height: 6),
            if (offline) Muted(l10n.t('Cek sinyal, lalu coba lagi.', 'Check your signal, then try again.'), align: TextAlign.center),
            const SizedBox(height: 16),
            if (offline) SoftButton(label: l10n.t('Coba lagi', 'Try again'), onPressed: () => setState(() => data = loadLatihan())),
          ]),
        ),
      );

  Widget _row(Topic t, {bool replace = false}) => PinBar(
        leading: Icon(Icons.sports_tennis, color: context.c.court),
        title: '${t['title']}',
        subtitle: '${t['hook']}',
        onTap: () {
          final route = MaterialPageRoute<void>(builder: (_) => LatihanScreen(app: widget.app, slug: '${t['slug']}', preloaded: widget.preloaded));
          replace ? Navigator.of(context).pushReplacement(route) : Navigator.of(context).push(route);
        },
      );

  Widget _list(Latihan l) => AppPage(children: [
        Kicker(l10n.t('10nis latihan', '10nis practice')),
        TitleText(l10n.t('Latihan', 'Practice')),
        Muted(
            l10n.t('Tips teknik singkat: beberapa checkpoint dan 1 drill per topik. Pilih satu, pakai di latihan berikutnya.',
                'Short technique tips: a few checkpoints and 1 drill per topic. Pick one and use it in your next practice.'),
            size: 15),
        // The lessons themselves (latihan.json) exist only in Indonesian.
        if (!l10n.isId) const Muted('The lessons are written in Indonesian for now.', size: 13),
        for (final c in l.categories.where((c) => l.topics.any((t) => t['cat'] == c))) ...[
          SectionHead(c),
          for (final t in l.topics.where((t) => t['cat'] == c)) _row(t),
        ],
      ]);

  Widget _topic(Latihan l, Topic t) {
    final c = context.c, next = l.after(t);
    final steps = [for (final s in t['steps'] as List? ?? const []) Map<String, dynamic>.from(s as Map)];
    const body = TextStyle(fontSize: 15.5, height: 1.5);
    return AppPage(children: [
      Kicker('${t['cat']}'),
      TitleText('${t['title']}'),
      Muted('${t['hook']}', size: 15),
      const SizedBox(height: 14),
      if (t['img'] != null) ...[
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: AspectRatio(
            aspectRatio: 720 / 900,
            child: Image.network('$siteUrl${t['img']}',
                fit: BoxFit.cover, errorBuilder: (_, _, _) => ColoredBox(color: c.surface2), semanticLabel: '${t['title']}'),
          ),
        ),
        const SizedBox(height: 12),
      ],
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (i, p) in (t['intro'] as List? ?? const []).indexed)
            Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : 10), child: Text('$p', style: body)),
        ]),
      ),
      SectionHead(l10n.t('Checkpoint', 'Checkpoints')),
      AppCard(
        child: Column(children: [
          for (final (i, s) in steps.indexed)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 14),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: Palette.lime, shape: BoxShape.circle),
                  child: Text('${i + 1}', style: const TextStyle(color: Palette.limeInk, fontWeight: FontWeight.w900)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${s['t']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                    Muted('${s['d']}', size: 14),
                  ]),
                ),
              ]),
            ),
        ]),
      ),
      if (t['mistake'] != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.close, size: 18, color: c.warn),
            const SizedBox(width: 8),
            Expanded(child: Text(l10n.t('Yang sering salah: ${t['mistake']}', 'Common mistake: ${t['mistake']}'), style: TextStyle(color: c.warn, fontSize: 14, height: 1.4))),
          ]),
        ),
      const SectionHead('Drill'),
      AppCard(child: Text('${t['drill']}', style: body)),
      const SizedBox(height: 10),
      Align(
        alignment: Alignment.centerLeft,
        child: SoftButton(
          label: l10n.t('Bagikan ke teman', 'Share with a friend'),
          icon: Icons.share,
          onPressed: () {
            widget.app.track('share_latihan', {'topic': t['slug']});
            SharePlus.instance.share(ShareParams(text: '${t['title']}: ${t['hook']}\n$siteUrl/latihan/${t['slug']}'));
          },
        ),
      ),
      SectionHead(l10n.t('Berikutnya', 'Next')),
      _row(next, replace: true),
    ]);
  }
}
