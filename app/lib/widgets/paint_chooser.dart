import 'package:material_ui/material_ui.dart';

import '../data/coloring_pages.dart';
import 'coloring_painter.dart';
import 'toast.dart';
import 'ui_kit.dart';

/// 「おえかき」で なにを するか。
sealed class PaintChoice {
  const PaintChoice();
}

/// もようがえ(いまの子の体に模様を描く)。
class ChoosePattern extends PaintChoice {
  const ChoosePattern();
}

/// ぬりえ(えらんだ絵を塗る)。
class ChooseColoring extends PaintChoice {
  final ColoringPage page;
  const ChooseColoring(this.page);
}

/// 「おえかき」の入口: もようがえ か、ぬりえの絵をえらぶ
/// (docs/game-design.md §16)。えらばずに閉じたら null。
///
/// ひみつの絵は、バッジを [badgeCount] こ以上あつめるまで鍵がかかる(§17)。
Future<PaintChoice?> showPaintChooser(
  BuildContext context, {
  required int badgeCount,
}) {
  return showDialog<PaintChoice>(
    context: context,
    builder: (dialogContext) => MokoModalShell(
      header: const [ModalTitle('なにを かく?')],
      body: [
        PressableGradient(
          key: const ValueKey('choose-pattern'),
          colors: purpleGradient,
          radius: 18,
          onTap: () => Navigator.of(dialogContext).pop(const ChoosePattern()),
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 12, horizontal: 10),
            child: Column(
              children: [
                Text(
                  '🎨 もようがえ',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                Text(
                  'いきものに もようを かく',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          '🖍️ ぬりえ',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: inkColor,
          ),
        ),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [
            for (final page in coloringPages)
              if (page.isUnlocked(badgeCount))
                ChoiceCard(
                  key: ValueKey('choose-coloring-${page.key}'),
                  radius: 14,
                  elevation: 2,
                  onTap: () =>
                      Navigator.of(dialogContext).pop(ChooseColoring(page)),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: CustomPaint(
                      painter: ColoringPainter(page: page, colors: const []),
                      child: const SizedBox.expand(),
                    ),
                  ),
                )
              else
                // ひみつの絵: 中身は見せず、あと何のバッジで開くかだけ出す
                ChoiceCard(
                  key: ValueKey('locked-coloring-${page.key}'),
                  radius: 14,
                  elevation: 0,
                  color: fieldGray,
                  onTap: () => showToast(
                    dialogContext,
                    'バッジを ${page.unlockBadges}こ あつめると ぬれるよ!',
                  ),
                  // 小さい端末ではマスが 60px ほどになるので、入りきらなければ縮める
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('🔒', style: TextStyle(fontSize: 20)),
                          Text(
                            '🏅 ${page.unlockBadges}こ',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: ink2Color,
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
          label: 'とじる',
          onTap: () => Navigator.of(dialogContext).pop(),
        ),
      ],
    ),
  );
}
