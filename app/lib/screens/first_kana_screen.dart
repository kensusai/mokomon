import 'package:material_ui/material_ui.dart';

import '../logic/game_controller.dart';
import '../logic/minigames.dart';
import '../widgets/game_overlays.dart';
import '../widgets/minigame_scaffold.dart';
import '../widgets/ui_kit.dart';
import 'mistake_game_over.dart';
import 'timer_bag.dart';

/// さいしょの もじ(docs/game-design.md §5)。絵を見て、ことばの さいしょの字を4択で。
class FirstKanaScreen extends StatefulWidget {
  final GameController controller;

  /// テストで seeded ゲームを注入するためのフック。
  final FirstKanaGame? game;

  const FirstKanaScreen({super.key, required this.controller, this.game});

  @override
  State<FirstKanaScreen> createState() => _FirstKanaScreenState();
}

class _FirstKanaScreenState extends State<FirstKanaScreen>
    with
        TimerBagMixin<FirstKanaScreen>,
        MistakeGameOverMixin<FirstKanaScreen>,
        RoundGuessScreenMixin<FirstKanaScreen> {
  late final _game = widget.game ?? FirstKanaGame();

  @override
  GameController get controller => widget.controller;

  @override
  RoundGuessGame get game => _game;

  @override
  Widget build(BuildContext context) {
    return MinigameScaffold(
      title: '💬 さいしょの もじ',
      topColor: const Color(0xFFFFF6E0),
      bottomColor: const Color(0xFFE8F4FF),
      overlays: buildRoundGuessOverlays(context, emoji: '💬'),
      children: [
        const SizedBox(height: 6),
        const Text(
          'さいしょの もじは どれ?',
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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_game.emoji, style: const TextStyle(fontSize: 96)),
                  Text(
                    _game.masked,
                    key: const ValueKey('first-word'),
                    style: const TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w800,
                      color: inkColor,
                      letterSpacing: 4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.4,
            children: [
              for (var i = 0; i < _game.choices.length; i++) _choiceButton(i),
            ],
          ),
        ),
        const SizedBox(height: 8),
        RoundProgressDots(total: firstKanaRounds, current: _game.round),
      ],
    );
  }

  Widget _choiceButton(int i) => ChoiceCard(
    key: ValueKey('first-$i'),
    onTap: () => choose(i),
    child: Center(
      child: Text(
        _game.choices[i],
        style: const TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w800,
          color: inkColor,
        ),
      ),
    ),
  );
}
