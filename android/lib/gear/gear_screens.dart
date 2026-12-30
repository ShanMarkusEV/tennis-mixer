// Gear screens (the web app's /gear): the racket list, one racket with its string and history, and the form for
// a new racket, editing one, or a new string.
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'gear_logic.dart';
import 'gear_state.dart';

String shortDay(String d) {
  const id = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
  const en = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final day = DateTime.tryParse(d);
  if (day == null) return d;
  return '${day.day} ${(isId ? id : en)[day.month - 1]}${day.year != DateTime.now().year ? ' ${day.year}' : ''}';
}

/// The picture of a racket or string from the catalog, or the racket icon when it was typed.
class GearPic extends StatelessWidget {
  const GearPic(this.gear, {super.key, required this.racket, required this.id, this.size = 56});
  final GearState gear;
  final bool racket;
  final String? id;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.c, src = gear.catImage(racket, id);
    final icon = Icon(Icons.sports_tennis, size: size * .5, color: c.muted);
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: src != null ? Colors.white : c.surface2, borderRadius: BorderRadius.circular(size * .22), border: Border.all(color: c.edge, width: 2)),
      child: src == null
          ? icon
          : Image.network(src, fit: BoxFit.contain, errorBuilder: (_, _, _) => ColoredBox(color: c.surface2, child: Center(child: icon))),
    );
  }
}

class WearBlock extends StatelessWidget {
  const WearBlock(this.gear, this.r, {super.key});
  final GearState gear;
  final Racket r;

  @override
  Widget build(BuildContext context) {
    final c = context.c, w = gear.wear(r);
    if (w == null) {
      return Padding(
          padding: const EdgeInsets.only(top: 12), child: Muted(t('Tanggal pasang senar belum diisi.', 'The stringing date is not filled in yet.'), size: 13));
    }
    final color = w.level == 'red' ? c.warn : w.level == 'amber' ? const Color(0xFFF59E0B) : c.green, tip = wearTip(w.level);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: LinearProgressIndicator(value: w.pct.clamp(.03, 1).toDouble(), minHeight: 10, backgroundColor: c.surface2, color: color),
        ),
        const SizedBox(height: 8),
        Text(wearMessage(w.level), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
        Muted(
            t('~${fmtNum(w.hrs)} / ${w.life.h} jam main · dipasang ${shortDay(r['strung_on'] as String)} (${agoText(w.days)})',
                '~${fmtNum(w.hrs)} / ${w.life.h} hours played · strung ${shortDay(r['strung_on'] as String)} (${agoText(w.days)})'),
            size: 12.5),
        if (w.sessions > 0 && w.share < 1)
          Muted(t('Dipakai di ${(w.share * 100).round()}% sesi sejak pasang senar', 'Used in ${(w.share * 100).round()}% of sessions since stringing'), size: 12.5),
        if (tip.isNotEmpty) Muted(tip, size: 12.5),
      ]),
    );
  }
}

void _openForm(BuildContext context, GearState gear, String mode, [String? id]) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => GearFormScreen(gear: gear, mode: mode, id: id)));

// ---------- the list (the Gear tab) ----------
class GearScreen extends StatefulWidget {
  const GearScreen({super.key, required this.gear});
  final GearState gear;
  @override
  State<GearScreen> createState() => _GearScreenState();
}

class _GearScreenState extends State<GearScreen> {
  @override
  void initState() {
    super.initState();
    widget.gear.loadCatalog();
    widget.gear.refresh();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.gear,
        builder: (context, _) {
          final gear = widget.gear, c = context.c;
          if (gear.rackets.isEmpty) {
            return AppPage(onRefresh: gear.refresh, children: [
              const Kicker('Gear'),
              TitleText(t('Raket kamu', 'Your rackets')),
              const SizedBox(height: 30),
              Icon(Icons.sports_tennis, size: 56, color: c.faint),
              const SizedBox(height: 12),
              Text(t('Belum ada raket', 'No rackets yet'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              const SizedBox(height: 6),
              Muted(
                  t('Catat raket dan senarnya: tension, kapan dipasang, dan kapan waktunya ganti senar.',
                      'Keep track of your racket and its strings: tension, when they were strung, and when it is time for new ones.'),
                  size: 14.5,
                  align: TextAlign.center),
              const SizedBox(height: 18),
              PrimaryButton(label: t('Tambah raket', 'Add a racket'), icon: Icons.add, onPressed: () => _openForm(context, gear, 'new')),
            ]);
          }
          return AppPage(onRefresh: gear.refresh, children: [
            const Kicker('Gear'),
            TitleText(t('Raket kamu', 'Your rackets')),
            Muted(t('Tension, umur senar, dan kapan waktunya ganti.', 'Tension, string age, and when to restring.'), size: 15),
            const SizedBox(height: 14),
            for (final r in gear.rackets)
              AppCard(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => GearDetailScreen(gear: gear, id: r['id'] as String))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    GearPic(gear, racket: true, id: r['model_id'] as String?),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(racketName(r), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                        if (r['nickname'] != null) Muted(r['name'] as String, size: 12.5),
                        Muted(
                            (() {
                              final s = [stringText(r), gaugeText(r['gauge']), tensionText(r)].where((x) => x.isNotEmpty).join(' · ');
                              return s.isEmpty ? t('Senar belum diisi', 'No strings added yet') : s;
                            })(),
                            size: 12.5),
                      ]),
                    ),
                    const Icon(Icons.arrow_forward, size: 20),
                  ]),
                  WearBlock(gear, r),
                  if (gear.wear(r)?.level == 'red')
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: SoftButton(label: t('Pasang senar baru', 'New strings'), icon: Icons.sports_tennis, onPressed: () => _openForm(context, gear, 'string', r['id'] as String)),
                    ),
                ]),
              ),
            PrimaryButton(label: t('Tambah raket', 'Add a racket'), icon: Icons.add, onPressed: () => _openForm(context, gear, 'new')),
            SectionHead(t('Dalam 1 minggu, rata-rata main berapa jam?', 'How many hours do you play in a usual week?')),
            Seg(
                options: {for (final h in gearWeekHours) '$h': h == 12 ? '12+' : '$h'},
                value: '${gear.hoursPerWeek}',
                onChanged: (v) => gear.setHoursPerWeek(int.parse(v))),
            const SizedBox(height: 8),
            Muted(
                t(
                    'Jam main = minggu sejak senar dipasang × jam per minggu. Senar poly juga kendor walau jarang dipakai, jadi umur senar juga dibatasi minggu (poly ±${stringLife['poly']!.w} minggu), mana yang duluan. '
                        'Patokan: poly ±${stringLife['poly']!.h} jam, hybrid ±${stringLife['hybrid']!.h} jam, multifilamen & synthetic gut ±${stringLife['multi']!.h} jam, natural gut ±${stringLife['gut']!.h} jam.',
                    'Hours played = weeks since stringing × hours per week. Poly strings also lose tension when you play little, so string life is also limited in weeks (poly ±${stringLife['poly']!.w} weeks), whichever comes first. '
                        'Guide: poly ±${stringLife['poly']!.h} hours, hybrid ±${stringLife['hybrid']!.h} hours, multifilament & synthetic gut ±${stringLife['multi']!.h} hours, natural gut ±${stringLife['gut']!.h} hours.'),
                size: 12.5),
          ]);
        },
      );
}

// ---------- one racket ----------
class GearDetailScreen extends StatelessWidget {
  const GearDetailScreen({super.key, required this.gear, required this.id});
  final GearState gear;
  final String id;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: gear,
        builder: (context, _) {
          final r = gear.byId(id), c = context.c;
          if (r == null) return Scaffold(body: AppPage(children: [TitleText(t('Raket tidak ditemukan', 'Racket not found'))]));
          final spec = gear.catItem(true, r['model_id'] as String?), w = gear.wear(r);
          final hist = [for (final s in (r['restrings'] as List?) ?? const []) Racket.from(s as Map)];
          final specs = spec == null
              ? ''
              : [if (spec['head'] != null) '${spec['head']} sq in', if (spec['weight'] != null) '${spec['weight']} g', if (spec['pattern'] != null) '${spec['pattern']}']
                  .join(' · ');
          final tension = tensionText(r), hasString = r['string_name'] != null || r['strung_on'] != null;
          return Scaffold(
            appBar: AppBar(title: Text(t('Raket kamu', 'Your racket'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
            body: AppPage(children: [
              Row(children: [
                GearPic(gear, racket: true, id: r['model_id'] as String?, size: 96),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(racketName(r), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, height: 1.15)),
                    if (r['nickname'] != null) Muted(r['name'] as String, size: 13.5),
                    if (specs.isNotEmpty) Muted(specs, size: 13.5),
                  ]),
                ),
              ]),
              const SizedBox(height: 16),
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Label(t('Senar sekarang', 'Current strings')),
                  const SizedBox(height: 10),
                  if (!hasString)
                    Muted(t('Senar belum diisi.', 'No strings added yet.'), size: 14)
                  else ...[
                    Row(children: [
                      if (r['string_id'] != null) ...[GearPic(gear, racket: false, id: r['string_id'] as String?, size: 44), const SizedBox(width: 12)],
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(stringText(r).isEmpty ? t('Senar', 'Strings') : stringText(r), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                          Muted([typeLabel(r), gaugeText(r['gauge'])].where((x) => x.isNotEmpty).join(' · '), size: 12.5),
                        ]),
                      ),
                      if (tension.isNotEmpty)
                        Column(children: [
                          Text(tension.replaceAll(RegExp(r' (kg|lbs)$'), ''), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, height: 1)),
                          Muted('${r['tension_unit'] ?? 'kg'}', size: 12),
                        ]),
                    ]),
                    WearBlock(gear, r),
                  ],
                  const SizedBox(height: 14),
                  w != null && w.level != 'ok'
                      ? PrimaryButton(label: t('Pasang senar baru', 'New strings'), icon: Icons.sports_tennis, onPressed: () => _openForm(context, gear, 'string', id))
                      : SizedBox(
                          width: double.infinity,
                          child: SoftButton(label: t('Pasang senar baru', 'New strings'), icon: Icons.sports_tennis, onPressed: () => _openForm(context, gear, 'string', id))),
                ]),
              ),
              if (hist.isNotEmpty)
                Theme(
                  data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(horizontal: 4),
                    title: Text(t('Riwayat senar (${hist.length})', 'String history (${hist.length})'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    children: [
                      AppCard(
                        child: Column(children: [
                          for (final (i, s) in hist.indexed)
                            Padding(
                              padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
                              child: Row(children: [
                                if (s['string_id'] != null) ...[GearPic(gear, racket: false, id: s['string_id'] as String?, size: 40), const SizedBox(width: 12)],
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(stringText(s).isEmpty ? t('Senar', 'Strings') : stringText(s), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                                    Muted(
                                        [
                                          gaugeText(s['gauge']),
                                          tensionText(s),
                                          if (s['strung_on'] != null) '${shortDay(s['strung_on'] as String)}${s['until'] != null ? ' – ${shortDay(s['until'] as String)}' : ''}',
                                        ].where((x) => x.isNotEmpty).join(' · '),
                                        size: 12.5),
                                  ]),
                                ),
                              ]),
                            ),
                        ]),
                      ),
                    ],
                  ),
                ),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                TextButton.icon(onPressed: () => _openForm(context, gear, 'edit', id), icon: const Icon(Icons.edit_outlined, size: 18), label: Text(t('Ubah raket', 'Edit racket'))),
                TextButton(
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (d) => AlertDialog(title: Text(t('Hapus raket ini dan riwayat senarnya?', 'Delete this racket and its string history?')), actions: [
                        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(t('Batal', 'Cancel'))),
                        TextButton(onPressed: () => Navigator.pop(d, true), child: Text(t('Hapus', 'Delete'))),
                      ]),
                    );
                    if (ok != true || !context.mounted) return;
                    Navigator.of(context).pop();
                    await gear.delete(id);
                  },
                  child: Text(t('Hapus', 'Delete'), style: TextStyle(color: c.warn)),
                ),
              ]),
            ]),
          );
        },
      );
}

// ---------- the form ----------
const _pick = {
  'racket': (id: 'model_id', name: 'name', type: null),
  'string': (id: 'string_id', name: 'string_name', type: 'string_type'),
  'cross': (id: 'cross_id', name: 'cross_name', type: 'cross_type'),
};

class GearFormScreen extends StatefulWidget {
  const GearFormScreen({super.key, required this.gear, required this.mode, this.id});
  final GearState gear;
  final String mode; // 'new' | 'edit' | 'string' (the old string goes to the history)
  final String? id;
  @override
  State<GearFormScreen> createState() => _GearFormScreenState();
}

class _GearFormScreenState extends State<GearFormScreen> {
  late final Racket? old = widget.gear.byId(widget.id);
  late final Map<String, dynamic> f;
  final q = {'racket': TextEditingController(), 'string': TextEditingController(), 'cross': TextEditingController()};
  late final TextEditingController nickname, tMain, tCross;

  @override
  void initState() {
    super.initState();
    final gear = widget.gear, unit = gear.tensionUnit;
    gear.loadCatalog();
    f = {
      'id': old?['id'] ?? const Uuid().v4(), 'mode': widget.mode, 'model_id': null, 'name': '', 'nickname': '',
      'string_id': null, 'string_name': '', 'string_type': null, 'cross_id': null, 'cross_name': '', 'cross_type': null,
      'hybrid': false, 'gauge': null, 'tension_unit': unit, 'tension_main': unit == 'lbs' ? 50 : 23, 'tension_cross': '', 'strung_on': todayIso(),
    };
    if (old != null) {
      f['model_id'] = old!['model_id'];
      f['name'] = old!['name'] ?? '';
      f['nickname'] = old!['nickname'] ?? '';
      for (final k in strKeys) {
        if (old![k] != null) f[k] = old![k];
      }
      f['hybrid'] = old!['cross_name'] != null;
      if (widget.mode == 'string') f['strung_on'] = todayIso();
    }
    nickname = TextEditingController(text: f['nickname'] as String);
    tMain = TextEditingController(text: _show(f['tension_main']));
    tCross = TextEditingController(text: _show(f['tension_cross']));
  }

  String _show(Object? v) => v == null || '$v'.isEmpty ? '' : (v is num ? fmtNum(v).replaceAll(',', '.') : '$v');

  @override
  void dispose() {
    for (final c in [...q.values, nickname, tMain, tCross]) {
      c.dispose();
    }
    super.dispose();
  }

  void _choose(String k, Map<String, dynamic> x) => setState(() {
        final m = _pick[k]!;
        f[m.id] = x['id'];
        f[m.name] = catLabel(x, year: k == 'racket');
        if (m.type != null) f[m.type!] = x['type'];
      });

  /// Keep what was typed when it is not in the list.
  void _custom(String k) {
    final m = _pick[k]!, v = q[k]!.text.trim();
    if (v.isEmpty) return;
    setState(() {
      f[m.id] = null;
      f[m.name] = v.substring(0, v.length.clamp(0, 80));
      if (m.type != null) f[m.type!] = f[m.type!] ?? 'poly';
    });
  }

  void _unpick(String k) => setState(() {
        final m = _pick[k]!;
        q[k]!.clear();
        f[m.id] = null;
        f[m.name] = '';
        if (m.type != null) f[m.type!] = null;
      });

  InputDecoration _dec(String hint) {
    final c = context.c;
    final b = OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.edge, width: 2));
    return InputDecoration(hintText: hint, filled: true, fillColor: c.surface2, border: b, enabledBorder: b, counterText: '', isDense: true);
  }

  Widget _picker(String k) {
    final gear = widget.gear, c = context.c, m = _pick[k]!, sel = f[m.name] as String, racket = k == 'racket';
    if (sel.isNotEmpty) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (f[m.id] != null) ...[GearPic(gear, racket: racket, id: f[m.id] as String?, size: 44), const SizedBox(width: 12)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(sel, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              if (m.type != null && f[m.id] != null) Muted(stringType[f[m.type!]] ?? '', size: 12.5),
            ]),
          ),
          TextButton(onPressed: () => _unpick(k), child: Text(t('Ganti', 'Change'))),
        ]),
        if (m.type != null && f[m.id] == null) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in stringType.entries) _chip(e.value, f[m.type!] == e.key, () => setState(() => f[m.type!] = e.key)),
          ]),
        ],
      ]);
    }
    final text = q[k]!.text.trim(), found = catSearch(racket ? gear.catRackets : gear.catStrings, text);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      TextField(
        controller: q[k],
        autocorrect: false,
        onChanged: (_) => setState(() {}),
        decoration: _dec({
          'racket': t('Cari raket: contoh “blade 98” atau “pure aero”', 'Search rackets: e.g. “blade 98” or “pure aero”'),
          'string': t('Cari senar: contoh “alu power” atau “rpm blast”', 'Search strings: e.g. “alu power” or “rpm blast”'),
          'cross': t('Cari senar cross', 'Search cross strings'),
        }[k]!),
      ),
      if (text.isNotEmpty) ...[
        for (final x in found)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            onTap: () => _choose(k, x),
            leading: GearPic(gear, racket: racket, id: x['id'] as String?, size: 40),
            title: Text(catLabel(x, year: racket), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
            subtitle: Text(
                racket
                    ? [if (x['head'] != null) '${x['head']} sq in', if (x['weight'] != null) '${x['weight']} g', if (x['pattern'] != null) '${x['pattern']}'].join(' · ')
                    : stringType[x['type']] ?? '',
                style: TextStyle(fontSize: 12.5, color: c.muted)),
          ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          onTap: () => _custom(k),
          leading: Icon(Icons.edit_outlined, color: c.muted),
          title: Text(t('Pakai “${text.substring(0, text.length.clamp(0, 80))}”', 'Use “${text.substring(0, text.length.clamp(0, 80))}”'),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
          subtitle: Text(t('Nggak ada di daftar? Simpan seperti yang kamu ketik.', 'Not in the list? Save it as you typed it.'), style: TextStyle(fontSize: 12.5, color: c.muted)),
        ),
      ],
    ]);
  }

  Widget _chip(String label, bool on, VoidCallback onTap) {
    final c = context.c;
    return Material(
      color: on ? Palette.lime : c.surface2,
      shape: StadiumBorder(side: BorderSide(color: c.edge, width: 2)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          child: Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: on ? Palette.limeInk : c.text)),
        ),
      ),
    );
  }

  void _setUnit(String u) {
    if (f['tension_unit'] == u) return;
    setState(() {
      tMain.text = convertTension(tMain.text, u);
      tCross.text = convertTension(tCross.text, u);
      f['tension_unit'] = u;
    });
    widget.gear.setTensionUnit(u);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now(), cur = DateTime.tryParse(f['strung_on'] as String? ?? '') ?? now;
    final d = await showDatePicker(context: context, initialDate: cur.isAfter(now) ? now : cur, firstDate: DateTime(2015), lastDate: now);
    if (d != null) setState(() => f['strung_on'] = todayIso(d));
  }

  void _save() {
    // A name typed but not confirmed from the list still counts.
    for (final k in ['racket', 'string', 'cross']) {
      if ((f[_pick[k]!.name] as String).isEmpty && q[k]!.text.trim().isNotEmpty && (k != 'cross' || f['hybrid'] == true)) _custom(k);
    }
    final mode = widget.mode;
    if (mode != 'string' && (f['name'] as String).isEmpty) return toast(context, t('Pilih atau ketik raket kamu dulu', 'Pick or type your racket first'));
    if (mode == 'string' && (f['string_name'] as String).isEmpty) return toast(context, t('Pilih atau ketik senarnya dulu', 'Pick or type the strings first'));
    f['nickname'] = nickname.text;
    f['tension_main'] = tMain.text;
    f['tension_cross'] = tCross.text;
    final gear = widget.gear, r = applyGearForm(f, old);
    gear.save(r);
    if (old == null) gear.app.track('gear_add', {'catalog': r['model_id'] != null, 'string': r['string_name'] != null});
    if (mode == 'string') gear.app.track('gear_restring', {'catalog': r['string_id'] != null, 'type': r['string_type']});
    final nav = Navigator.of(context);
    nav.pop();
    // A new racket opens on its own page, like the web app.
    if (old == null) nav.push(MaterialPageRoute(builder: (_) => GearDetailScreen(gear: gear, id: r['id'] as String)));
    toast(context, t('Tersimpan', 'Saved'));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.gear, // the catalog may arrive while the form is open
        builder: (context, _) {
          final mode = widget.mode, title = mode == 'string' ? t('Senar baru', 'New strings') : mode == 'edit' ? t('Ubah raket', 'Edit racket') : t('Tambah raket', 'Add a racket');
          final lbs = f['tension_unit'] == 'lbs';
          Widget field(String label, Widget child) => Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Label(label), const SizedBox(height: 8), child]),
              );
          return Scaffold(
            appBar: AppBar(title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
            body: AppPage(children: [
              const Kicker('Gear'),
              TitleText(title),
              Muted(
                  mode == 'string'
                      ? t('${racketName(old!)}. Senar lama masuk riwayat.', '${racketName(old!)}. The old strings go to the history.')
                      : t('Pilih dari daftar, atau ketik sendiri kalau nggak ada.', 'Pick from the list, or type it yourself if it is not there.'),
                  size: 15),
              if (mode != 'string') ...[
                SectionHead(t('Raket', 'Racket')),
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _picker('racket'),
                    field(t('Nama panggilan (opsional)', 'Nickname (optional)'),
                        TextField(controller: nickname, maxLength: 40, decoration: _dec(t('Contoh: Raket utama', 'Example: Main racket')))),
                  ]),
                ),
              ],
              SectionHead(t('Senar', 'Strings')),
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _picker('string'),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: f['hybrid'] == true,
                    onChanged: (v) => setState(() => f['hybrid'] = v == true),
                    title: Text(t('Hybrid: senar cross beda', 'Hybrid: different cross strings'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                  ),
                  if (f['hybrid'] == true) field(t('Senar cross', 'Cross strings'), _picker('cross')),
                  field(
                      t('Ketebalan (gauge / mm)', 'Gauge (US / mm)'),
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          for (final (g, us) in gauges) _chip('$us / $g', f['gauge'] == g, () => setState(() => f['gauge'] = f['gauge'] == g ? null : g)),
                        ]),
                        const SizedBox(height: 6),
                        Muted(t('Angka besar = senar lebih tipis. Paling umum 16 / 1.30 dan 16L / 1.25.', 'A bigger number = thinner strings. The most common are 16 / 1.30 and 16L / 1.25.'),
                            size: 12.5),
                      ])),
                  field(
                      'Tension',
                      Column(children: [
                        Seg(options: const {'kg': 'kg', 'lbs': 'lbs'}, value: lbs ? 'lbs' : 'kg', onChanged: _setUnit),
                        const SizedBox(height: 10),
                        Row(children: [
                          for (final (label, ctl, hint) in [('Main', tMain, lbs ? '50' : '23'), ('Cross', tCross, t('Sama', 'Same'))]) ...[
                            if (label == 'Cross') const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Label(label),
                                const SizedBox(height: 6),
                                TextField(controller: ctl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: _dec(hint)),
                              ]),
                            ),
                          ],
                        ]),
                      ])),
                  field(
                      t('Tanggal pasang senar', 'Stringing date'),
                      SizedBox(
                          width: double.infinity,
                          child: SoftButton(
                              label: (f['strung_on'] as String? ?? '').isEmpty ? t('Pilih tanggal', 'Pick a date') : shortDay(f['strung_on'] as String),
                              icon: Icons.calendar_today_outlined,
                              onPressed: _pickDate))),
                ]),
              ),
              const SizedBox(height: 8),
              PrimaryButton(
                  label: mode == 'string' ? t('Simpan senar baru', 'Save new strings') : t('Simpan raket', 'Save racket'), icon: Icons.sports_tennis, onPressed: _save),
              Center(child: TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t('Batal', 'Cancel')))),
            ]),
          );
        },
      );
}
