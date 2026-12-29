import 'package:material_ui/material_ui.dart';

import '../data/coloring_pages.dart';
import '../models/coloring.dart';
import 'coloring_painter.dart';
import 'ui_kit.dart';

/// ホームに かざる ぬりえ(docs/game-design.md §16)。木のがくぶちに入れて、
/// すこし かたむけて かける。絵が無い(消した版の保存データ)なら何も出さない。
class FramedPicture extends StatelessWidget {
  final ColoringWork work;
  final double size;
  const FramedPicture({super.key, required this.work, this.size = 76});

  @override
  Widget build(BuildContext context) {
    final page = coloringPageByKey(work.pageKey);
    if (page == null) return const SizedBox.shrink();
    return Transform.rotate(
      angle: -0.07,
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFB98A5A), width: 5),
          boxShadow: const [cardShadow],
        ),
        child: CustomPaint(
          painter: ColoringPainter(page: page, colors: work.colors),
        ),
      ),
    );
  }
}
