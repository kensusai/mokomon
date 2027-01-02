import 'package:material_ui/material_ui.dart';

import '../logic/game_controller.dart';
import '../logic/minigames.dart';
import '../widgets/game_overlays.dart';
import '../widgets/minigame_scaffold.dart';
import '../widgets/ui_kit.dart';
import 'mistake_game_over.dart';
import 'timer_bag.dart';

/// おかいもの(docs/game-design.md §5)。ねだんと ちょうど同じになる コインを3択で。
class ShopScreen extends StatefulWidget {
  final GameController controller;

  /// テストで seeded ゲームを注入するためのフック。
  final ShopGame? game;

  const ShopScreen({super.key, required this.controller, this.game});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen>
    with
        TimerBagMixin<ShopScreen>,
        MistakeGameOverMixin<ShopScreen>,
        RoundGuessScreenMixin<ShopScreen> {
  late final _game = widget.game ?? ShopGame();

  @override
  GameController get controller => widget.controller;

  @override
  RoundGuessGame get game => _game;

  @override
  Widget build(BuildContext context) {
    return MinigameScaffold(
      title: '🛒 おかいもの',
      topColor: const Color(0xFFFFF3E0),
      bottomColor: const Color(0xFFE9F7EC),
      overlays: buildRoundGuessOverlays(context, emoji: '🛒'),
      children: [
        const SizedBox(height: 6),
        const Text(
          'ちょうどの おかねは どれ?',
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
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_game.item, style: const TextStyle(fontSize: 80)),
                  const SizedBox(width: 12),
                  // ねふだ
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: inkColor, width: 3),
                    ),
                    child: Text(
                      '${_game.price}えん',
                      key: const ValueKey('shop-price'),
                      style: const TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w800,
                        color: inkColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < _game.options.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                _choiceButton(i),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        RoundProgressDots(total: shopRounds, current: _game.round),
      ],
    );
  }

  Widget _choiceButton(int i) => ChoiceCard(
    key: ValueKey('shop-$i'),
    onTap: () => choose(i),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      // コインは多いと9まい。1だんに入りきらなければ全体を縮める
      child: SizedBox(
        height: 40,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [for (final coin in _game.options[i]) _Coin(coin)],
          ),
        ),
      ),
    ),
  );
}

/// コイン1まい(10えん=どう色・5えん=きん色・1えん=ぎん色)。大きさも少し変える。
class _Coin extends StatelessWidget {
  final int value;
  const _Coin(this.value);

  @override
  Widget build(BuildContext context) {
    final (size, fill, edge) = switch (value) {
      10 => (38.0, const Color(0xFFD9935A), const Color(0xFFA8642F)),
      5 => (34.0, const Color(0xFFF2CB55), const Color(0xFFC29A22)),
      _ => (30.0, const Color(0xFFE3E7EE), const Color(0xFFA6ADBD)),
    };
    return Container(
      width: size,
      height: size,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill,
        border: Border.all(color: edge, width: 3),
      ),
      child: Text(
        '$value',
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w800,
          color: inkColor,
          height: 1,
        ),
      ),
    );
  }
}
