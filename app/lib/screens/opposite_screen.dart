import 'package:material_ui/material_ui.dart';

import '../logic/game_controller.dart';
import '../logic/minigames.dart';
import '../widgets/game_overlays.dart';
import '../widgets/minigame_scaffold.dart';
import '../widgets/ui_kit.dart';
import 'mistake_game_over.dart';
import 'timer_bag.dart';

/// はんたいことば(docs/game-design.md §5)。はんたいの いみの ことばを3択で。
class OppositeScreen extends StatefulWidget {
  final GameController controller;

  /// テストで seeded ゲームを注入するためのフック。
  final OppositeGame? game;

  const OppositeScreen({super.key, required this.controller, this.game});

  @override
  State<OppositeScreen> createState() => _OppositeScreenState();
}

class _OppositeScreenState extends State<OppositeScreen>
    with
        TimerBagMixin<OppositeScreen>,
        MistakeGameOverMixin<OppositeScreen>,
        RoundGuessScreenMixin<OppositeScreen> {
  late final _game = widget.game ?? OppositeGame();

  @override
  GameController get controller => widget.controller;

  @override
  RoundGuessGame get game => _game;

  @override
  Widget build(BuildContext context) {
    return MinigameScaffold(
      title: '↔️ はんたいことば',
      topColor: const Color(0xFFF1EAFF),
      bottomColor: const Color(0xFFE6F7F1),
      overlays: buildRoundGuessOverlays(context, emoji: '↔️'),
      children: [
        const SizedBox(height: 6),
        const Text(
          'はんたいの ことばは どれ?',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: ink2Color,
          ),
        ),
        Expanded(
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _game.prompt,
                key: const ValueKey('opposite-prompt'),
                style: const TextStyle(
                  fontSize: 52,
                  fontWeight: FontWeight.w800,
                  color: inkColor,
                ),
              ),
            ),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < _game.choices.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                _choiceButton(i),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        RoundProgressDots(total: oppositeRounds, current: _game.round),
      ],
    );
  }

  Widget _choiceButton(int i) => ChoiceCard(
    key: ValueKey('opposite-$i'),
    onTap: () => choose(i),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: Text(
          _game.choices[i],
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: inkColor,
          ),
        ),
      ),
    ),
  );
}
