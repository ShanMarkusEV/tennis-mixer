import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'account/saya_screen.dart';
import 'app_state.dart';
import 'cans/can_widgets.dart';
import 'coaching/coaching_state.dart';
import 'diary/models.dart';
import 'gear/gear_screens.dart';
import 'gear/gear_state.dart';
import 'intro.dart';
import 'l10n.dart';
import 'mabar/mabar_screen.dart';
import 'screens/beranda.dart';
import 'screens/play.dart';
import 'screens/summary.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  await loadLang();
  await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseAnonKey);
  final state = await AppState.load();
  state.start();
  final gear = await GearState.load(state);
  await CanStore.init();
  final coaching = await CoachingState.load(state);
  gear.coachings = () => coaching.list;
  state.track('open');
  runApp(TennisApp(state: state, gear: gear, coaching: coaching));
}

class TennisApp extends StatelessWidget {
  const TennisApp({super.key, required this.state, required this.gear, required this.coaching});
  final AppState state;
  final GearState gear;
  final CoachingState coaching;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '10nis',
    debugShowCheckedModeBanner: false,
    theme: appTheme(Brightness.light),
    darkTheme: appTheme(Brightness.dark),
    home: IntroOverlay(
      child: ListenableBuilder(
        listenable: Listenable.merge([state, coaching, lang]),
        builder: (context, _) => Home(state: state, gear: gear, coaching: coaching),
      ),
    ),
  );
}

/// The bottom bar, in the web app's order: Beranda, Gear, Main, Mabar, Saya.
class Home extends StatefulWidget {
  const Home({super.key, required this.state, required this.gear, required this.coaching});
  final AppState state;
  final GearState gear;
  final CoachingState coaching;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  int tab = 0;
  bool _mabarSeen = false;
  final _mabarKey = GlobalKey();
  DateTime _fresh = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back to the front: pick up what changed on the web or another phone. At most once a minute.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s != AppLifecycleState.resumed || DateTime.now().difference(_fresh) < const Duration(minutes: 1)) return;
    _fresh = DateTime.now();
    widget.state.refresh();
    widget.gear.refresh();
    widget.coaching.refresh();
  }

  void _summary(Play p) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => SummaryScreen(state: widget.state, playId: p.id),
    ),
  );

  @override
  Widget build(BuildContext context) {
    // Mabar is built on its first visit and then kept alive, so a running session and its sync survive tab changes.
    if (tab == 3) _mabarSeen = true;
    final Widget? page = tab == 0
        ? BerandaScreen(
            state: widget.state,
            coaching: widget.coaching,
            onStartPlay: () => setState(() => tab = 2),
            onOpenSummary: _summary,
          )
        : tab == 1
        ? GearScreen(gear: widget.gear)
        : tab == 2
        ? PlayScreen(
            state: widget.state,
            coaching: widget.coaching,
            onHome: () => setState(() => tab = 0),
            onFinished: (p) {
              setState(() => tab = 0);
              _summary(p);
              // Was this the week's first check-in? Then its ball drops into the can, over the summary.
              final list = widget.coaching.list;
              final before = CanStore.now(widget.state, list, withoutPlay: p.id), after = CanStore.now(widget.state, list);
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) celebrateIfEarned(context, before: before, after: after);
              });
            },
          )
        : tab == 4
        ? SayaScreen(state: widget.state)
        : null;
    return Scaffold(
      body: Stack(
        children: [
          if (_mabarSeen)
            Offstage(
              offstage: tab != 3,
              child: TickerMode(enabled: tab == 3, child: MabarScreen(key: _mabarKey, state: widget.state)),
            ),
          ?page,
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: [
          // Mabar keeps its name in both languages: it is what players call a group session.
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: t('Beranda', 'Home'),
          ),
          const NavigationDestination(icon: Icon(Icons.sports_tennis), label: 'Gear'),
          NavigationDestination(
            icon: const Icon(Icons.add_circle_outline),
            selectedIcon: const Icon(Icons.add_circle),
            label: t('Main', 'Play'),
          ),
          const NavigationDestination(
            icon: Icon(Icons.groups_outlined),
            label: 'Mabar',
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            label: t('Saya', 'Me'),
          ),
        ],
      ),
    );
  }
}
