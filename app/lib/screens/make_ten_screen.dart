import 'package:material_ui/material_ui.dart';

import '../logic/game_controller.dart';
import '../logic/minigames.dart';
import '../widgets/game_overlays.dart';
import '../widgets/minigame_scaffold.dart';
import '../widgets/ui_kit.dart';
import 'mistake_game_over.dart';
import 'timer_bag.dart';

/// 10を つくろう(docs/game-design.md §5)。「7と いくつで 10?」を3択で。
class MakeTenScreen extends StatefulWidget {
  final GameController controller;

  /// テストで seeded ゲームを注入するためのフック。
  final MakeTenGame? game;

  const MakeTenScreen({super.key, required this.controller, this.game});

  @override
  State<MakeTenScreen> createState() => _MakeTenScreenState();
}

class _MakeTenScreenState extends State<MakeTenScreen>
    with
        TimerBagMixin<MakeTenScreen>,
        MistakeGameOverMixin<MakeTenScreen>,
        RoundGuessScreenMixin<MakeTenScreen> {
  late final _game = widget.game ?? MakeTenGame();

  @override
  GameController get controller => widget.controller;

  @override
  RoundGuessGame get game => _game;

  @override
  Widget build(BuildContext context) {
    return MinigameScaffold(
      title: '🙌 10を つくろう',
      topColor: const Color(0xFFFFF0E6),
      bottomColor: const Color(0xFFE8F1FF),
      overlays: buildRoundGuessOverlays(context, emoji: '🙌'),
      children: [
        const SizedBox(height: 6),
        const Text(
          'あわせて 10に しよう',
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
                  Text(
                    '${_game.have} と いくつで 10?',
                    key: const ValueKey('ten-problem'),
                    style: const TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w800,
                      color: inkColor,
                    ),
                  ),
                  const SizedBox(height: 18),
                  // 10このマス(5こ×2だん)。はじめの3問だけ出す。あとの問題でも
                  // 同じ高さを空けて、もんだいの位置が動かないようにする
                  Visibility(
                    visible: _game.showFrame,
                    maintainSize: true,
                    maintainAnimation: true,
                    maintainState: true,
                    child: _tenFrame(),
                  ),
                ],
              ),
            ),
          ),
        ),
        Row(
          children: [
            for (var i = 0; i < _game.choices.length; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(child: _choiceButton(i)),
            ],
          ],
        ),
        const SizedBox(height: 8),
        RoundProgressDots(total: makeTenRounds, current: _game.round),
      ],
    );
  }

  Widget _tenFrame() => Column(
    key: const ValueKey('ten-frame'),
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var row = 0; row < 2; row++)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var col = 0; col < 5; col++)
              Container(
                width: 44,
                height: 44,
                margin: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: row * 5 + col < _game.have
                      ? const Color(0xFFFF8A5C)
                      : Colors.white,
                  border: Border.all(color: const Color(0xFFD9DEEA), width: 3),
                ),
              ),
          ],
        ),
    ],
  );

  Widget _choiceButton(int i) => ChoiceCard(
    key: ValueKey('ten-$i'),
    onTap: () => choose(i),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Center(
        child: Text(
          '${_game.choices[i]}',
          style: const TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            color: inkColor,
          ),
        ),
      ),
    ),
  );
}
