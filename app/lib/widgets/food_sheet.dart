import 'package:material_ui/material_ui.dart';

import '../data/foods.dart';
import '../logic/game_controller.dart';
import 'toast.dart';
import 'ui_kit.dart';

const _foodGradients = {
  'apple': greenGradient,
  'meat': orangeGradient,
  'cake': pinkGradient,
  'onigiri': blueGradient,
  'ramen': [Color(0xFFFF9A62), Color(0xFFE8702A)],
  'parfait': purpleGradient,
  'tamago': [Color(0xFFFFD86B), Color(0xFFF0B429)],
  'pizza': [Color(0xFFFF8A65), Color(0xFFE05B3A)],
  'burger': [Color(0xFFD9A05B), Color(0xFFB0722E)],
  'ice': [Color(0xFF9AD9F5), Color(0xFF5FB4E0)],
  'sushi': [Color(0xFFFF9E80), Color(0xFFE8532F)],
  'pudding': [Color(0xFFFFD98A), Color(0xFFD9942B)],
  'steak': [Color(0xFFE87A7A), Color(0xFFB03A3A)],
  'dinner': [Color(0xFFB78CFF), Color(0xFF6B4BC6)],
};

/// ごはんモーダル。2列グリッドで14種・安い順(必要なら本文だけスクロール)。
/// 給餌に成功したら閉じて [onFed] を呼ぶ。コイン不足はトーストで誘導。
Future<void> showFoodModal(
  BuildContext context,
  GameController controller, {
  required void Function(Food) onFed,
}) {
  return showDialog(
    context: context,
    builder: (dialogContext) => MokoModalShell(
      header: const [ModalTitle('なにを たべる?')],
      body: [
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 2.05,
          children: [
            for (final f in foods)
              Opacity(
                opacity: controller.state.coins < f.cost ? 0.55 : 1,
                child: PressableGradient(
                  colors: _foodGradients[f.key]!,
                  radius: 18,
                  onTap: () {
                    switch (controller.feed(f)) {
                      case FeedOutcome.notEnoughCoins:
                        showNotEnoughCoinsToast(context);
                      case FeedOutcome.full:
                        showToast(context, 'おなか いっぱい みたい!');
                      case FeedOutcome.fed:
                        Navigator.of(dialogContext).pop();
                        onFed(f);
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(f.emoji, style: const TextStyle(fontSize: 26)),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${f.name}  🪙${f.cost}',
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
      footer: [
        ModalCloseButton(
          label: 'やめる',
          onTap: () => Navigator.of(dialogContext).pop(),
        ),
      ],
    ),
  );
}
