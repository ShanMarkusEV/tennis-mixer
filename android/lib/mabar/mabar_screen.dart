// Mabar: the group mixer, ported from the web app. One tab body with the web's four sub-tabs
// (Pemain · Ronde · Klasemen · Gabung) and a bar of main actions under the list.
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'join_view.dart';
import 'mabar_state.dart';
import 'players_view.dart';
import 'rounds_view.dart';
import 'standings_view.dart';

class MabarScreen extends StatefulWidget {
  const MabarScreen({super.key, required this.state});
  final AppState state;
  @override
  State<MabarScreen> createState() => _MabarScreenState();
}

class _MabarScreenState extends State<MabarScreen> with WidgetsBindingObserver {
  late final MabarState st = MabarState(widget.state);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    st.load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    st.dispose();
    super.dispose();
  }

  // Back on screen: a session left open for days closes itself, and anything unsent is sent.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !st.loaded) return;
    st.autoCloseIdle().then((_) => st.queueSync());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: st,
        builder: (context, _) {
          if (!st.loaded) return const Center(child: CircularProgressIndicator());
          final s = st.s, c = context.c;
          final results = s.last != null && (s.tab == 'results' || s.tab == 'standings' && s.rounds.isEmpty);
          final seg = s.tab == 'results' ? 'standings' : s.tab;
          final (Widget view, Widget? dock) = switch (seg) {
            'rounds' => (RoundsView(st), roundsDock(context, st)),
            'standings' => (results ? ResultsView(st) : StandingsView(st), null),
            'join' => (JoinView(st), null),
            _ => (
                PlayersView(st),
                PrimaryButton(
                    label: s.rounds.isEmpty ? t('Mulai main', 'Start playing') : t('Ke ronde', 'Go to rounds'),
                    icon: Icons.arrow_forward,
                    onPressed: () {
                      if (s.rounds.isNotEmpty) return st.goTab('rounds');
                      final err = st.nextRound();
                      if (err != null) toast(context, err);
                    })
              ),
          };
          return SafeArea(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Seg(
                    options: {
                      'players': t('Pemain', 'Players'),
                      'rounds': t('Ronde', 'Rounds'),
                      'standings': t('Klasemen', 'Standings'),
                      'join': t('Gabung', 'Join'),
                    },
                    value: seg,
                    onChanged: st.goTab),
              ),
              Expanded(
                child: ListView(
                  key: PageStorageKey('mabar-$seg'),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [view],
                ),
              ),
              if (dock != null)
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  decoration: BoxDecoration(color: c.bg, border: Border(top: BorderSide(color: c.line))),
                  child: dock,
                ),
            ]),
          );
        },
      );
}
