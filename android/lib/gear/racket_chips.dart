// Toggle chips for picking the rackets used in a session or a coaching note (the web's racketChips), and the
// card that shows and changes a session's rackets on its own page (the web's playRacketCard).
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../diary/models.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'gear_logic.dart';
import 'gear_state.dart';

class RacketChips extends StatelessWidget {
  const RacketChips({super.key, required this.gear, required this.selected, required this.onToggle});
  final GearState gear;
  final List<String> selected;
  final void Function(String id) onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final r in gear.rackets)
        if (r['id'] is String)
          Material(
            color: selected.contains(r['id']) ? c.court.withValues(alpha: .25) : c.surface2,
            shape: StadiumBorder(side: BorderSide(color: selected.contains(r['id']) ? c.court : c.edge, width: 2)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onToggle(r['id'] as String),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                child: Text(racketName(r), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              ),
            ),
          ),
    ]);
  }
}

/// A session's rackets on its page (open session and summary): one tap changes them and saves.
/// Nothing when the player has no rackets in Gear.
class PlayRacketCard extends StatelessWidget {
  const PlayRacketCard({super.key, required this.state, required this.play});
  final AppState state;
  final Play play;

  @override
  Widget build(BuildContext context) {
    final gear = state.gear;
    if (gear == null || gear.rackets.isEmpty) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: gear,
      builder: (context, _) {
        final ids = gear.inBag(play.racketIds);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionHead(t('🎾 Raket yang dipakai', '🎾 Rackets used')),
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              RacketChips(
                gear: gear,
                selected: ids,
                onToggle: (id) {
                  toggleId(ids, id);
                  play
                    ..racketIds = ids
                    ..racketsKnown = true;
                  gear.rememberRackets(ids);
                  state.touch(play);
                },
              ),
              const SizedBox(height: 8),
              Muted(
                  ids.isNotEmpty
                      ? t('Tap untuk ganti. Boleh lebih dari satu.', 'Tap to change. You can pick more than one.')
                      : t('Belum dipilih. Tap raket yang kamu pakai.', 'Not picked yet. Tap the racket you used.'),
                  size: 12.5),
            ]),
          ),
        ]);
      },
    );
  }
}
