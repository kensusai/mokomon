import 'package:material_ui/material_ui.dart';

import '../logic/game_controller.dart';
import '../logic/minigames.dart';
import '../widgets/game_overlays.dart';
import '../widgets/minigame_scaffold.dart';
import '../widgets/ui_kit.dart';
import 'mistake_game_over.dart';
import 'timer_bag.dart';

/// ちがうのどっち?(docs/game-design.md §5)。1つだけ違う絵文字を探す。
class OddOneScreen extends StatefulWidget {
  final GameController controller;

  /// テストで seeded ゲームを注入するためのフック。
  final OddOneGame? game;

  const OddOneScreen({super.key, required this.controller, this.game});

  @override
  State<OddOneScreen> createState() => _OddOneScreenState();
}

class _OddOneScreenState extends State<OddOneScreen>
    with
        TimerBagMixin<OddOneScreen>,
        MistakeGameOverMixin<OddOneScreen>,
        RoundGuessScreenMixin<OddOneScreen> {
  late final _game = widget.game ?? OddOneGame();

  @override
  GameController get controller => widget.controller;

  @override
  RoundGuessGame get game => _game;

  @override
  Widget build(BuildContext context) {
    return MinigameScaffold(
      title: '👀 ちがうの どっち?',
      topColor: const Color(0xFFFFF0D9),
      bottomColor: const Color(0xFFE3F2FF),
      overlays: buildRoundGuessOverlays(
        context,
        emoji: '🏆',
        result: 'ぜんぶ みつけた! +${_game.reward} コイン!',
      ),
      children: [
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                '1つだけ ちがうのが いるよ!',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: ink2Color,
                ),
              ),
              const SizedBox(height: 14),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 330),
                  child: GridView.count(
                    // 難化で最大25枚: 枚数に応じて列数を増やす
                    crossAxisCount: _game.cells.length >= 25
                        ? 5
                        : _game.cells.length >= 16
                        ? 4
                        : 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    children: [
                      for (var i = 0; i < _game.cells.length; i++) _cell(i),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _dots(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _cell(int i) {
    return ChoiceCard(
      key: ValueKey('odd-$i'),
      radius: 18,
      onTap: () => choose(i),
      child: Center(
        child: Text(_game.cells[i], style: const TextStyle(fontSize: 34)),
      ),
    );
  }

  Widget _dots() => RoundProgressDots(total: oddRounds, current: _game.round);
}
