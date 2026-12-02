// "Bagikan" on the summary: pick a frame and theme, optionally your own photo, see the picture, share it.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_state.dart';
import '../diary/models.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'card.dart';

// The last frame and theme picked, and the photo per session (this phone only, until the app closes).
String _frame = 'skor';
bool _darkCard = true, _loadedOpt = false;
final Map<String, ui.Image> _photos = {};

class ShareSection extends StatefulWidget {
  const ShareSection({super.key, required this.state, required this.play});
  final AppState state;
  final Play play;
  @override
  State<ShareSection> createState() => _ShareSectionState();
}

class _ShareSectionState extends State<ShareSection> {
  ui.Image? _card;
  String _key = '';
  bool _busy = false;

  Play get p => widget.play;
  // Everything the picture shows: when any of it changes, draw again.
  String get _want => [lang.value, _frame, _darkCard, _photos[p.id]?.hashCode, p.place, p.games.map((g) => '${g.res}${g.scoreText}').join(',')].join('|');

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    if (!_loadedOpt) {
      final prefs = await SharedPreferences.getInstance();
      _frame = cardFrames.containsKey(prefs.getString('10nis-card-frame')) ? prefs.getString('10nis-card-frame')! : 'skor';
      _darkCard = prefs.getString('10nis-card-theme') != 'light';
      _loadedOpt = true;
    }
    _draw();
  }

  @override
  void didUpdateWidget(ShareSection old) {
    super.didUpdateWidget(old);
    if (_want != _key) _draw();
  }

  Future<void> _draw() async {
    final want = _want;
    _key = want;
    final img = await renderPlayCard(p, frame: _frame, dark: _darkCard, photo: _photos[p.id]);
    if (!mounted || want != _want) return;
    setState(() => _card = img);
  }

  Future<void> _setOpt({String? frame, bool? dark}) async {
    setState(() {
      _frame = frame ?? _frame;
      _darkCard = dark ?? _darkCard;
    });
    _draw();
    final prefs = await SharedPreferences.getInstance();
    prefs.setString('10nis-card-frame', _frame);
    prefs.setString('10nis-card-theme', _darkCard ? 'dark' : 'light');
  }

  Future<void> _pickPhoto() async {
    try {
      final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2160, maxHeight: 2160);
      if (f == null) return;
      final codec = await ui.instantiateImageCodec(await f.readAsBytes());
      _photos[p.id] = (await codec.getNextFrame()).image;
      if (mounted) setState(() {});
      _draw();
    } catch (_) {
      if (mounted) toast(context, t('Foto nggak bisa dibuka', 'Could not open the photo'));
    }
  }

  Future<void> _shareImage() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final img = await renderPlayCard(p, frame: _frame, dark: _darkCard, photo: _photos[p.id]);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      final file = File('${(await getTemporaryDirectory()).path}/10nis-${p.startedAt.substring(0, 10)}.png');
      await file.writeAsBytes(png!.buffer.asUint8List());
      widget.state.track('play_share', {'kind': 'image', 'frame': _frame});
      await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'image/png')], text: t('Catat main kamu juga 👉 $appUrl', 'Log your tennis too 👉 $appUrl')));
    } catch (_) {
      if (mounted) toast(context, t('Gambar nggak bisa dibagikan', 'Could not share the picture'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareText() async {
    widget.state.track('play_share', {'kind': 'text'});
    await SharePlus.instance.share(ShareParams(text: playShareText(p)));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, hasPhoto = _photos.containsKey(p.id);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHead(t('Bagikan', 'Share')),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, children: [
            for (final e in cardFrames.entries)
              Material(
                color: _frame == e.key ? Palette.lime : c.surface2,
                shape: StadiumBorder(side: BorderSide(color: c.edge, width: 2)),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _setOpt(frame: e.key),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    child: Text(e.value,
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: _frame == e.key ? Palette.limeInk : c.text)),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 10),
          Seg(options: {'dark': t('Gelap', 'Dark'), 'light': t('Terang', 'Light')}, value: _darkCard ? 'dark' : 'light', onChanged: (v) => _setOpt(dark: v == 'dark')),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: AspectRatio(
              aspectRatio: 1080 / 1350,
              child: _card == null ? ColoredBox(color: c.surface2) : RawImage(image: _card, fit: BoxFit.cover),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            SoftButton(label: hasPhoto ? t('Ganti foto', 'Change photo') : t('Pakai foto kamu', 'Use your photo'), icon: Icons.add_photo_alternate_outlined, onPressed: _pickPhoto),
            if (hasPhoto)
              TextButton(
                  onPressed: () {
                    setState(() => _photos.remove(p.id));
                    _draw();
                  },
                  child: Text(t('Hapus foto', 'Remove photo'))),
          ]),
          const SizedBox(height: 6),
          Muted(t('Foto cuma dipakai untuk gambar ini, nggak di-upload.', 'The photo is only used for this picture, it is not uploaded.'), size: 12),
        ]),
      ),
      PrimaryButton(label: _busy ? t('Menyiapkan…', 'Preparing…') : t('Bagikan gambar', 'Share picture'), icon: Icons.ios_share, onPressed: _busy ? null : _shareImage),
      const SizedBox(height: 6),
      Muted(t('Ke Instagram Story, WhatsApp, Telegram, atau aplikasi lain di HP kamu.', 'To Instagram Story, WhatsApp, Telegram, or another app on your phone.'),
          size: 12, align: TextAlign.center),
      const SizedBox(height: 8),
      Center(child: SoftButton(label: t('Bagikan teks', 'Share text'), icon: Icons.ios_share, onPressed: _shareText)),
    ]);
  }
}
