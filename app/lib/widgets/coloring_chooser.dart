import 'package:material_ui/material_ui.dart';

import '../data/coloring_pages.dart';
import 'coloring_painter.dart';
import 'toast.dart';
import 'ui_kit.dart';

/// 「ぬりえ」の入口: 塗る絵をえらぶ(docs/game-design.md §16)。
/// えらばずに閉じたら null。
///
/// ひみつの絵は、バッジを [badgeCount] こ以上あつめるまで鍵がかかる(§17)。
Future<ColoringPage?> showColoringChooser(
  BuildContext context, {
  required int badgeCount,
}) {
  return showDialog<ColoringPage>(
    context: context,
    builder: (dialogContext) => MokoModalShell(
      header: const [ModalTitle('🖍️ どれを ぬる?')],
      body: [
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
                  onTap: () => Navigator.of(dialogContext).pop(page),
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
