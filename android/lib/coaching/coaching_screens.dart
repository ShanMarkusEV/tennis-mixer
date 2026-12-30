// "Catatan coaching" (the web app's /coaching): after a coaching session the player notes, once, what was
// practised, the coach's cue words, homework (PR) and a target. Between sessions it shows on Beranda.
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../cans/can_widgets.dart';
import '../diary/content.dart';
import '../diary/logic.dart';
import '../diary/models.dart' show idsOf, toggleId;
import '../gear/gear_logic.dart' show racketName;
import '../gear/racket_chips.dart';
import '../l10n.dart';
import '../latihan/latihan.dart';
import '../theme.dart';
import '../widgets.dart';
import 'coaching_logic.dart';
import 'coaching_state.dart';

String coachDay(Coaching l) => DateFormat('EEE, d MMM', dateLocale).format(coachingNoon(l));

void openCoachingForm(BuildContext context, CoachingState st, [String? id, Map<String, dynamic>? fromLink]) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => CoachingFormScreen(st: st, id: id, fromLink: fromLink)));
void openCoaching(BuildContext context, CoachingState st, String id) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => CoachingDetailScreen(st: st, id: id)));

const _barTitle = TextStyle(fontWeight: FontWeight.w800, fontSize: 17);
const _cue = TextStyle(fontSize: 17, fontWeight: FontWeight.w800, height: 1.3);

/// "✓ Sudah coba PR · 2×" / "✓ Tried the homework · 2×"
class HomeworkButton extends StatelessWidget {
  const HomeworkButton(this.st, this.l, {super.key});
  final CoachingState st;
  final Coaching l;
  @override
  Widget build(BuildContext context) {
    final n = (l['pr_tries'] as num?)?.toInt() ?? 0;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SoftButton(
        label: '${t('Sudah coba PR', 'Tried the homework')}${n > 0 ? ' · $n×' : ''}',
        icon: Icons.check,
        onPressed: () {
          final tries = st.triedHomework(l); // counts the try: called once
          toast(context, t('Mantap! PR dicoba $tries× 💪', 'Great! Homework tried $tries× 💪'));
        },
      ),
    );
  }
}

/// Beranda: the latest coaching session of the last 3 weeks, so the coach's words and the homework stay in sight.
class FromCoachCard extends StatelessWidget {
  const FromCoachCard(this.st, {super.key});
  final CoachingState st;
  @override
  Widget build(BuildContext context) {
    final l = fromCoach(st.list);
    if (l == null) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHead(t('🧑‍🏫 Dari pelatih', '🧑‍🏫 From your coach'),
          trailing: TextButton(
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
              onPressed: () => openCoaching(context, st, l['id'] as String),
              child: Text(t('Lihat', 'View')))),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Muted('${coachDay(l)}${l['coach'] != null ? ' · ${l['coach']}' : ''}', size: 13),
          const SizedBox(height: 6),
          for (final c in cuesOf(l)) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('“$c”', style: _cue)),
          if (l['homework'] != null) ...[
            const SizedBox(height: 6),
            Text.rich(TextSpan(children: [
              TextSpan(text: t('PR: ', 'Homework: '), style: const TextStyle(fontWeight: FontWeight.w800)),
              TextSpan(text: '${l['homework']}'),
            ]), style: const TextStyle(height: 1.4)),
            HomeworkButton(st, l),
          ],
          if (l['target'] != null) Padding(padding: const EdgeInsets.only(top: 10), child: Muted('🎯 Target: ${l['target']}')),
        ]),
      ),
    ]);
  }
}

/// The emoji pill of a coaching row in the history.
class CoachPill extends StatelessWidget {
  const CoachPill({super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: 38,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: context.c.surface2, borderRadius: BorderRadius.circular(9)),
        child: const Text('🧑‍🏫', style: TextStyle(fontSize: 16)),
      );
}

String coachingRowTitle(Coaching l) => 'Coaching · ${coachDay(l)}${l['coach'] != null ? ' · ${l['coach']}' : ''}';
String coachingRowSub(Coaching l) {
  final topics = topicsOf(l);
  return topics.isEmpty ? t('Catatan coaching', 'Coaching notes') : topics.map((x) => tags[x]?.good ?? x).join(', ');
}

// ---------- one note ----------
class CoachingDetailScreen extends StatelessWidget {
  const CoachingDetailScreen({super.key, required this.st, required this.id});
  final CoachingState st;
  final String id;

  Future<void> _delete(BuildContext context) async {
    final nav = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        content: Text(t('Hapus catatan coaching ini?', 'Delete this coaching note?')),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: Text(t('Batal', 'Cancel'))),
          TextButton(onPressed: () => Navigator.of(d).pop(true), child: Text(t('Hapus', 'Delete'), style: TextStyle(color: d.c.warn))),
        ],
      ),
    );
    if (ok != true) return;
    nav.pop();
    st.delete(id);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: st,
        builder: (context, _) {
          final l = st.byId(id);
          if (l == null) return const Scaffold(body: SizedBox.shrink());
          final topics = topicsOf(l).where(tags.containsKey).toList(), cues = cuesOf(l);
          final learn = topics.where((k) => coach[k]?.slug != null).toList();
          Widget text(Object? s) => AppCard(child: SizedBox(width: double.infinity, child: Text('$s', style: const TextStyle(height: 1.45, fontSize: 15))));
          return Scaffold(
            appBar: AppBar(title: Text(t('Catatan coaching', 'Coaching notes'), style: _barTitle)),
            body: AppPage(children: [
              Kicker([coachDay(l), l['coach'], l['place']].nonNulls.join(' · ')),
              TitleText(topics.isEmpty ? 'Coaching' : topics.map((k) => tags[k]!.good).join(', ')),
              if (feelText[l['feel']] != null) Muted(feelText[l['feel']]!, size: 15),
              if (cues.isNotEmpty) ...[
                SectionHead(t('Kata kunci dari pelatih', "Coach's cue words")),
                AppCard(
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      for (final (i, c) in cues.indexed) Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : 8), child: Text('“$c”', style: _cue)),
                    ]),
                  ),
                ),
              ],
              if (l['homework'] != null) ...[
                SectionHead(t('PR sampai coaching berikutnya', 'Homework until the next coaching')),
                AppCard(
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${l['homework']}', style: const TextStyle(height: 1.45, fontSize: 15)),
                      HomeworkButton(st, l),
                    ]),
                  ),
                ),
              ],
              if (l['target'] != null) ...[SectionHead(t('🎯 Target coaching berikutnya', '🎯 Target for the next coaching')), text(l['target'])],
              if (l['note'] != null) ...[SectionHead(t('Catatan', 'Notes')), text(l['note'])],
              if (st.app.gear case final gear? when gear.rackets.isNotEmpty) ...[
                SectionHead(t('🎾 Raket yang dipakai', '🎾 Rackets used')),
                (() {
                  final names = [for (final rid in gear.inBag(idsOf(l['racket_ids']))) racketName(gear.byId(rid)!)];
                  return AppCard(
                    onTap: () => openCoachingForm(context, st, id),
                    child: Row(children: [
                      Expanded(
                        child: names.isEmpty
                            ? Muted(t('Belum dipilih.', 'Not picked yet.'), size: 15)
                            : Text(names.join(' · '), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      ),
                      Text(names.isEmpty ? t('Pilih', 'Pick') : t('Ubah', 'Change'), style: TextStyle(color: context.c.court, fontWeight: FontWeight.w800)),
                    ]),
                  );
                })(),
              ],
              if (learn.isNotEmpty) ...[
                SectionHead(t('Pelajari lagi', 'Learn more')),
                for (final k in learn)
                  PinBar(
                    leading: Icon(Icons.sports_tennis, color: context.c.court),
                    title: tags[k]!.good,
                    subtitle: '“${coach[k]!.cue}”',
                    onTap: () => openLatihan(context, st.app, coach[k]!.slug),
                  ),
              ],
              const SizedBox(height: 18),
              Center(child: SoftButton(label: t('Ubah', 'Edit'), icon: Icons.edit, onPressed: () => openCoachingForm(context, st, id))),
              const SizedBox(height: 10),
              Center(
                child: TextButton(
                    onPressed: () => _delete(context), child: Text(t('Hapus catatan ini', 'Delete this note'), style: TextStyle(color: context.c.warn))),
              ),
            ]),
          );
        },
      );
}

// ---------- writing or changing a note ----------
class CoachingFormScreen extends StatefulWidget {
  const CoachingFormScreen({super.key, required this.st, this.id, this.fromLink});
  final CoachingState st;
  final String? id; // null: a new note
  final Map<String, dynamic>? fromLink; // a new note started from a Kuyy/Reclub link on Mulai main: what /api/import read
  @override
  State<CoachingFormScreen> createState() => _CoachingFormScreenState();
}

class _CoachingFormScreenState extends State<CoachingFormScreen> {
  late final Coaching? old = widget.st.byId(widget.id);
  late String heldOn = old?['held_on'] as String? ?? DateFormat('yyyy-MM-dd').format(DateTime.now());
  late final List<String> topics = old == null ? [] : topicsOf(old!);
  late int? feel = (old?['feel'] as num?)?.toInt();
  // The rackets used: the note's own, or for a new note the ones picked last time.
  late final List<String> rackets = (() {
    final gear = widget.st.app.gear;
    // No rackets on this phone (yet): keep the note's own list untouched rather than wipe it.
    if (old != null) return gear != null && gear.rackets.isNotEmpty ? gear.inBag(idsOf(old!['racket_ids'])) : idsOf(old!['racket_ids']);
    return gear?.lastRackets ?? <String>[];
  })();
  bool racketsTouched = false;
  bool reading = false;

  TextEditingController _c(Object? v) => TextEditingController(text: '${v ?? ''}');
  late final link = _c(''), coachName = _c(old == null ? widget.st.lastCoach : old!['coach']), place = _c(old?['place']);
  late final cue1 = _c(old == null ? '' : cuesOf(old!).elementAtOrNull(0)), cue2 = _c(old == null ? '' : cuesOf(old!).elementAtOrNull(1));
  late final homework = _c(old?['homework']), target = _c(old?['target']), note = _c(old?['note']);

  @override
  void initState() {
    super.initState();
    final d = widget.fromLink;
    if (d != null) {
      final got = _applyImport(d);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          toast(context, got.isEmpty ? t('Link ${d['source']} terbaca', 'The ${d['source']} link was read') : t('Diisi dari ${d['source']}: ${got.join(', ')}', 'Filled from ${d['source']}: ${got.join(', ')}'));
        }
      });
    }
  }

  // Put what /api/import read into the form fields. Returns what was filled, in words.
  List<String> _applyImport(Map<String, dynamic> d) {
    final f = <String, dynamic>{'topics': topics, 'note': note.text};
    final got = fillFromImport(f, d);
    if (f['held_on'] != null) heldOn = f['held_on'] as String;
    if (f['place'] != null) place.text = f['place'] as String;
    if (f['coach'] != null) coachName.text = f['coach'] as String;
    final filled = [for (final x in f['topics'] as List) '$x'];
    topics
      ..clear()
      ..addAll(filled);
    note.text = '${f['note'] ?? ''}';
    return got;
  }

  @override
  void dispose() {
    for (final c in [link, coachName, place, cue1, cue2, homework, target, note]) {
      c.dispose();
    }
    super.dispose();
  }

  InputDecoration _dec(String hint) {
    final c = context.c;
    final b = OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.edge, width: 2));
    return InputDecoration(
        hintText: hint, hintStyle: TextStyle(color: c.faint), filled: true, fillColor: c.surface2, border: b, enabledBorder: b, counterText: '', isDense: true);
  }

  Widget _field(String label, Widget child) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Label(label),
        const SizedBox(height: 6),
        child,
      ]);

  Future<void> _pickDate() async {
    final now = DateTime.now(), cur = DateTime.tryParse(heldOn) ?? now;
    final d = await showDatePicker(
        context: context, initialDate: cur.isAfter(now) ? now : cur, firstDate: DateTime(2015), lastDate: now.add(const Duration(days: 1)));
    if (d != null) setState(() => heldOn = DateFormat('yyyy-MM-dd').format(d));
  }

  Future<void> _fill() async {
    final url = link.text.trim();
    if (!RegExp(r'https?://\S+').hasMatch(url)) return toast(context, t('Tempel link lengkap, mulai dengan https://', 'Paste the full link, starting with https://'));
    FocusScope.of(context).unfocus();
    setState(() => reading = true);
    try {
      final d = await widget.st.readLink(url);
      if (!mounted) return;
      late final List<String> got;
      setState(() => got = _applyImport(d));
      toast(
          context,
          got.isEmpty
              ? t('Link ${d['source']} terbaca, tapi detailnya kosong', 'The ${d['source']} link was read, but it has no details')
              : t('Diisi dari ${d['source']}: ${got.join(', ')}', 'Filled from ${d['source']}: ${got.join(', ')}'));
    } catch (e) {
      if (mounted) toast(context, '$e');
    } finally {
      if (mounted) setState(() => reading = false);
    }
  }

  void _save() {
    final st = widget.st;
    final row = applyCoachingForm({
      'id': old?['id'] ?? const Uuid().v4(),
      'held_on': heldOn,
      'coach': coachName.text,
      'place': place.text,
      'topics': topics,
      'cues': [cue1.text, cue2.text],
      'homework': homework.text,
      'target': target.text,
      'feel': feel,
      'note': note.text,
      // A new note, a note that already has a list, or one the player picked rackets for. Otherwise left alone.
      if (old == null || old!.containsKey('racket_ids') || racketsTouched) 'racket_ids': rackets,
    }, old);
    if (row == null) return toast(context, t('Pilih yang dilatih atau tulis kata kunci dari pelatih dulu', "Pick what you practiced or write the coach's cue words first"));
    if (row.containsKey('racket_ids')) st.app.gear?.rememberRackets(rackets);
    final before = CanStore.now(st.app, st.list, withoutCoaching: row['id'] as String);
    st.save(row);
    HapticFeedback.heavyImpact(); // a firm buzz: the note is saved
    final after = CanStore.now(st.app, st.list);
    if (old == null) {
      st.app.track('les_save', {'topics': topicsOf(row).length, 'cues': cuesOf(row).length, 'pr': row['homework'] != null});
    }
    toast(context, t('Tersimpan', 'Saved'));
    final nav = Navigator.of(context);
    old == null
        ? nav.pushReplacement(MaterialPageRoute(builder: (_) => CoachingDetailScreen(st: st, id: row['id'] as String)))
        : nav.pop();
    // The week's first check-in: its ball drops into the can.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (nav.mounted) celebrateIfEarned(nav.context, before: before, after: after);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, editing = old != null;
    final c0 = coach[topics.where(coach.containsKey).firstOrNull];
    return Scaffold(
      appBar: AppBar(title: Text(editing ? t('Ubah catatan', 'Edit note') : t('Catat coaching', 'Log coaching'), style: _barTitle)),
      body: AppPage(children: [
        Kicker(t('Catatan coaching', 'Coaching notes')),
        TitleText(editing ? t('Ubah catatan coaching', 'Edit coaching note') : t('Habis coaching?', 'Just had coaching?')),
        Muted(
            t('Catat sekali sesudah coaching, biar yang diajarkan pelatih nggak lupa sampai main berikutnya. Semuanya opsional.',
                'Write it down once after coaching, so you remember what your coach taught until you next play. Everything is optional.'),
            size: 15),
        const SizedBox(height: 14),
        if (!editing) ...[
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Label(t('Ada link Kuyy / Reclub?', 'Have a Kuyy / Reclub link?')),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: TextField(
                      controller: link, keyboardType: TextInputType.url, autocorrect: false, decoration: _dec(t('Tempel link kuyy.id atau reclub.co', 'Paste a kuyy.id or reclub.co link'))),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: reading ? null : _fill,
                  style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                  child: Text(reading ? t('Membaca…', 'Reading…') : t('Isi otomatis', 'Autofill')),
                ),
              ]),
              const SizedBox(height: 8),
              Muted(
                  t('Tanggal, tempat, pelatih, dan topik diambil dari link. Cek lagi sebelum simpan.',
                      'The date, place, coach, and topics come from the link. Check them before you save.'),
                  size: 12.5),
            ]),
          ),
          const SizedBox(height: 10),
        ],
        AppCard(
          child: Column(children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: _field(
                  t('Tanggal', 'Date'),
                  SizedBox(
                    width: double.infinity,
                    child: SoftButton(
                        label: DateFormat('EEE, d MMM', dateLocale).format(DateTime.parse(heldOn)), icon: Icons.calendar_today, onPressed: _pickDate),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _field(
                    t('Pelatih', 'Coach'),
                    TextField(
                        controller: coachName, maxLength: 80, textCapitalization: TextCapitalization.words, decoration: _dec(t('Nama pelatih', "Coach's name")))),
              ),
            ]),
            const SizedBox(height: 12),
            _field(t('Tempat', 'Place'),
                TextField(controller: place, maxLength: 120, textCapitalization: TextCapitalization.words, decoration: _dec(t('Contoh: Senayan', 'Example: Senayan')))),
            if (widget.st.app.gear case final gear? when gear.rackets.isNotEmpty) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: _field(t('Raket yang dipakai', 'Rackets used'),
                    RacketChips(
                        gear: gear,
                        selected: rackets,
                        onToggle: (id) => setState(() {
                              toggleId(rackets, id);
                              racketsTouched = true;
                            }))),
              ),
            ],
          ]),
        ),
        SectionHead(t('Yang dilatih hari ini', 'What you practiced today')),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Muted(t('Pilih sampai 3.', 'Pick up to 3.')),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in tags.entries)
                Material(
                  color: topics.contains(e.key) ? Palette.lime : c.surface2,
                  shape: StadiumBorder(side: BorderSide(color: topics.contains(e.key) ? Palette.lime : c.edge, width: 2)),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => setState(() {
                      // Up to 3: a fourth pick drops the oldest.
                      if (!topics.remove(e.key)) {
                        topics.add(e.key);
                        if (topics.length > 3) topics.removeAt(0);
                      }
                    }),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      child: Text(e.value.good,
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 14, color: topics.contains(e.key) ? Palette.limeInk : c.text)),
                    ),
                  ),
                ),
            ]),
          ]),
        ),
        SectionHead(t('Kata kunci dari pelatih', "Coach's cue words")),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Muted(t('Kalimat pendek yang diulang-ulang pelatih. Ini yang kamu ingat waktu main.', 'Short phrases your coach keeps repeating. These are what you remember when you play.')),
            const SizedBox(height: 8),
            TextField(
                controller: cue1,
                maxLength: 120,
                textCapitalization: TextCapitalization.sentences,
                decoration: _dec(c0?.cue ?? t('Contoh: putar bahu dulu, baru ayun', 'Example: turn your shoulders first, then swing'))),
            const SizedBox(height: 8),
            TextField(
                controller: cue2,
                maxLength: 120,
                textCapitalization: TextCapitalization.sentences,
                decoration: _dec(t('Kata kunci kedua (opsional)', 'Second cue (optional)'))),
          ]),
        ),
        SectionHead(t('PR sampai coaching berikutnya', 'Homework until the next coaching')),
        TextField(
            controller: homework,
            maxLength: 280,
            minLines: 2,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: _dec(c0?.drill ?? t('Contoh: shadow swing 3×10 tiap pagi', 'Example: shadow swing 3×10 every morning'))),
        SectionHead(t('Target coaching berikutnya', 'Target for the next coaching')),
        TextField(
            controller: target,
            maxLength: 280,
            textCapitalization: TextCapitalization.sentences,
            decoration: _dec(t('Contoh: backhand crosscourt 10× tanpa error', 'Example: backhand crosscourt 10× with no errors'))),
        SectionHead(t('Rasanya?', 'How did it feel?')),
        Seg(
          options: {for (final e in feelText.entries) '${e.key}': e.value},
          value: '${feel ?? ''}',
          onChanged: (v) => setState(() => feel = '$feel' == v ? null : int.parse(v)),
        ),
        SectionHead(t('Catatan', 'Notes')),
        TextField(
            controller: note,
            maxLength: 500,
            minLines: 3,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            decoration: _dec(t('Apa lagi yang mau diingat?', 'Anything else to remember?'))),
        const SizedBox(height: 18),
        PrimaryButton(label: t('Simpan catatan coaching', 'Save coaching note'), icon: Icons.edit, onPressed: _save),
        if (editing) Center(child: TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t('Batal', 'Cancel')))),
      ]),
    );
  }
}
