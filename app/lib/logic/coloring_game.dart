/// ぬりえ(docs/game-design.md §16)の操作: タップした部分を塗る・もどす。
library;

import 'dart:ui';

import '../data/coloring_pages.dart';
import '../models/coloring.dart';

/// 1まいの絵を塗っている間の状態。画面は入力と表示だけを持つ。
class ColoringSession {
  ColoringSession(this.page)
    : colors = List<int?>.filled(page.regions.length, null);

  final ColoringPage page;

  /// 部分ごとの色(ARGB)。null はまだ塗っていない。
  final List<int?> colors;

  /// もどす用の記録: (部分の番号, 塗る前の色)。
  final _history = <(int, int?)>[];

  /// まだどこも塗っていない。
  bool get isEmpty => colors.every((c) => c == null);

  /// ぜんぶの部分を塗った。
  bool get complete => colors.every((c) => c != null);

  bool get canUndo => _history.isNotEmpty;

  /// [point](300x300 の座標)にある部分を [color] で塗る。塗った部分の番号を
  /// 返す。絵の外なら null。もう同じ色なら何も変えない(もどすの1回分にもしない)。
  int? paintAt(Offset point, int color) {
    final index = page.regionAt(point);
    if (index == null) return null;
    if (colors[index] != color) {
      _history.add((index, colors[index]));
      colors[index] = color;
    }
    return index;
  }

  /// ひとつ前の塗りを取り消す。取り消すものが無ければ false。
  bool undo() {
    if (_history.isEmpty) return false;
    final (index, before) = _history.removeLast();
    colors[index] = before;
    return true;
  }

  /// いまの塗り方を、保存する形にする。
  ColoringWork toWork({required int savedAtMs}) => ColoringWork(
    pageKey: page.key,
    colors: List.of(colors),
    savedAtMs: savedAtMs,
  );
}
