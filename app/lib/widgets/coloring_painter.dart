import 'package:material_ui/material_ui.dart';

import '../data/coloring_pages.dart';
import 'ui_kit.dart';

/// ぬりえの絵を描く(300x300 の座標系を、与えられた大きさに合わせて拡大縮小)。
///
/// [colors] は部分ごとの色(ARGB)。null の部分はまだ塗っていない(白)。
/// 長さが絵の部分の数より短いときは、足りない分を塗っていないものとして扱う。
class ColoringPainter extends CustomPainter {
  final ColoringPage page;
  final List<int?> colors;

  /// 塗っていない部分の色。
  static const blank = Color(0xFFFFFFFF);

  ColoringPainter({required this.page, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 300, size.height / 300);
    final outline = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final fill = Paint();
    // 部分ごとに「塗り → 輪郭」の順で重ねる。手前の部分の塗りが、奥の部分の
    // 輪郭のうち隠れるところを消してくれる。
    for (var i = 0; i < page.regions.length; i++) {
      final argb = i < colors.length ? colors[i] : null;
      fill.color = argb == null ? blank : Color(argb);
      canvas.drawPath(page.regions[i], fill);
      canvas.drawPath(page.regions[i], outline);
    }
    for (final line in page.lines) {
      canvas.drawPath(line, outline);
    }
    final ink = Paint()..color = inkColor;
    for (final dot in page.dots) {
      canvas.drawPath(dot, ink);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ColoringPainter old) =>
      old.page != page || !_sameColors(old.colors, colors);

  static bool _sameColors(List<int?> a, List<int?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
