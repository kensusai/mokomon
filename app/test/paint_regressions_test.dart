import 'dart:convert';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mokomon/logic/game_controller.dart';
import 'package:mokomon/screens/paint_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// 「できた!」で保存し、保存された模様の (x, y) のアルファ値を返す
/// (300x300 座標系。0 なら何も描かれていない)。
Future<int> saveAndAlphaAt(
  WidgetTester tester,
  GameController c,
  int x,
  int y,
) async {
  late int alpha;
  await tester.runAsync(() async {
    await tester.tap(find.text('できた!'));
    for (var i = 0; i < 40 && c.state.pattern == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    final img = await decodeImageFromList(base64Decode(c.state.pattern!));
    final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    img.dispose();
    alpha = data!.buffer.asUint8List()[(y * 300 + x) * 4 + 3];
  });
  await tester.pump();
  return alpha;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final canvas = find.byKey(const ValueKey('paint-canvas'));
  final undo = find.byKey(const ValueKey('paint-undo'));

  testWidgets('mashing ぜんぶけす keeps the drawing recoverable (#81)', (
    tester,
  ) async {
    final c = stage1Controller();
    await pumpScreen(tester, PaintScreen(controller: c));
    final g = await tester.startGesture(tester.getCenter(canvas));
    await g.moveBy(const Offset(20, 0));
    await g.moveBy(const Offset(-40, 0));
    await g.up();
    await tester.pump();

    for (var i = 0; i < 5; i++) {
      await tester.tap(find.text('ぜんぶけす'));
      await tester.pump();
    }
    await tester.tap(undo);
    await tester.pump();
    expect(await saveAndAlphaAt(tester, c, 150, 150), 255, reason: '線が戻る');
  });

  testWidgets('press-then-drag is a single stroke for もどす (#98)', (
    tester,
  ) async {
    final c = stage1Controller();
    await pumpScreen(tester, PaintScreen(controller: c));
    // 先に別の場所へ1本(全部もどすと保存する模様が無くなるため)
    final first = await tester.startGesture(
      tester.getCenter(canvas) + const Offset(-60, -40),
    );
    await first.moveBy(const Offset(0, 30));
    await first.moveBy(const Offset(0, 30));
    await first.up();
    await tester.pump();

    // 指を置いて少し待ってからなぞる(こどもがよくやる描き方)
    final g = await tester.startGesture(tester.getCenter(canvas));
    await tester.pump(const Duration(milliseconds: 200));
    await g.moveBy(const Offset(0, 30));
    await g.moveBy(const Offset(0, 30));
    await g.up();
    await tester.pump();

    await tester.tap(undo);
    await tester.pump();
    expect(
      await saveAndAlphaAt(tester, c, 150, 150),
      0,
      reason: '1回の「もどす」で始点の点ごと消える',
    );
  });

  testWidgets('a plain tap still leaves a dot (#98)', (tester) async {
    final c = stage1Controller();
    await pumpScreen(tester, PaintScreen(controller: c));
    await tester.tap(canvas);
    await tester.pump();
    expect(await saveAndAlphaAt(tester, c, 150, 150), 255);
  });
}
