import 'package:material_ui/material_ui.dart';

import '../logic/game_controller.dart';
import '../logic/minigames.dart';
import '../widgets/game_overlays.dart';
import '../widgets/minigame_scaffold.dart';
import '../widgets/ui_kit.dart';
import 'mistake_game_over.dart';
import 'timer_bag.dart';

/// しりとり(docs/game-design.md §5)。ことばの さいごの字で はじまる絵を3択で。
class ShiritoriScreen extends StatefulWidget {
  final GameController controller;

  /// テストで seeded ゲームを注入するためのフック。
  final ShiritoriGame? game;

  const ShiritoriScreen({super.key, required this.controller, this.game});

  @override
  State<ShiritoriScreen> createState() => _ShiritoriScreenState();
}

class _ShiritoriScreenState extends State<ShiritoriScreen>
    with
        TimerBagMixin<ShiritoriScreen>,
        MistakeGameOverMixin<ShiritoriScreen>,
        RoundGuessScreenMixin<ShiritoriScreen> {
  late final _game = widget.game ?? ShiritoriGame();

  @override
  GameController get controller => widget.controller;

  @override
  RoundGuessGame get game => _game;

  @override
  Widget build(BuildContext context) {
    return MinigameScaffold(
      title: '🔗 しりとり',
      topColor: const Color(0xFFEAF8EC),
      bottomColor: const Color(0xFFFFF3E0),
      overlays: buildRoundGuessOverlays(context, emoji: '🔗'),
      children: [
        const SizedBox(height: 6),
        Text(
          '「${_game.tail}」から はじまるのは どれ?',
          key: const ValueKey('shiri-question'),
          style: const TextStyle(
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
                  Text(_game.prompt.$1, style: const TextStyle(fontSize: 88)),
                  // さいごの字(つぎに つなぐ字)だけ 色をかえる
                  Text.rich(
                    TextSpan(
                      text: _game.prompt.$2.substring(
                        0,
                        _game.prompt.$2.length - 1,
                      ),
                      children: [
                        TextSpan(
                          text: _game.tail,
                          style: const TextStyle(color: Color(0xFFFF6EA6)),
                        ),
                      ],
                    ),
                    key: const ValueKey('shiri-prompt'),
                    style: const TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w800,
                      color: inkColor,
                      letterSpacing: 2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Row(
          children: [
            for (var i = 0; i < _game.choices.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: _choiceButton(i)),
            ],
          ],
        ),
        const SizedBox(height: 8),
        RoundProgressDots(total: shiritoriRounds, current: _game.round),
      ],
    );
  }

  Widget _choiceButton(int i) => ChoiceCard(
    key: ValueKey('shiri-$i'),
    onTap: () => choose(i),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(_game.choices[i].$1, style: const TextStyle(fontSize: 40)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _game.choices[i].$2,
              maxLines: 1,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: inkColor,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
