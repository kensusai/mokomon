import 'package:material_ui/material_ui.dart';

import '../logic/game_controller.dart';
import '../logic/minigames.dart';
import '../widgets/game_overlays.dart';
import '../widgets/minigame_scaffold.dart';
import '../widgets/ui_kit.dart';
import '../widgets/clock_face.dart';
import 'mistake_game_over.dart';
import 'timer_bag.dart';

/// とけい なんじ?(docs/game-design.md §5)。はりの ある とけいを見て、時刻を3択で。
class ClockScreen extends StatefulWidget {
  final GameController controller;

  /// テストで seeded ゲームを注入するためのフック。
  final ClockGame? game;

  const ClockScreen({super.key, required this.controller, this.game});

  @override
  State<ClockScreen> createState() => _ClockScreenState();
}

class _ClockScreenState extends State<ClockScreen>
    with
        TimerBagMixin<ClockScreen>,
        MistakeGameOverMixin<ClockScreen>,
        RoundGuessScreenMixin<ClockScreen> {
  late final _game = widget.game ?? ClockGame();

  @override
  GameController get controller => widget.controller;

  @override
  RoundGuessGame get game => _game;

  @override
  Widget build(BuildContext context) {
    return MinigameScaffold(
      title: '🕒 とけい なんじ?',
      topColor: const Color(0xFFE6F3FF),
      bottomColor: const Color(0xFFFFF6E0),
      overlays: buildRoundGuessOverlays(context, emoji: '🕒'),
      children: [
        const SizedBox(height: 6),
        const Text(
          'なんじ かな?',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: ink2Color,
          ),
        ),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280, maxHeight: 280),
              child: AspectRatio(
                aspectRatio: 1,
                child: ClockFace(
                  key: const ValueKey('clock-face'),
                  hour: _game.time.hour,
                  half: _game.time.half,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < _game.choices.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: _choiceButton(i)),
            ],
          ],
        ),
        const SizedBox(height: 8),
        RoundProgressDots(total: clockRounds, current: _game.round),
      ],
    );
  }

  Widget _choiceButton(int i) => ChoiceCard(
    key: ValueKey('clock-$i'),
    onTap: () => choose(i),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            clockLabel(_game.choices[i]),
            maxLines: 1,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: inkColor,
            ),
          ),
        ),
      ),
    ),
  );
}
