import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mokomon/logic/trace_game.dart';
import 'package:mokomon/screens/trace_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// なぞってかこう(docs/game-design.md §5)。
/// review-findings.md #13 で Future.delayed → Timer に変更したので、
/// 判定後の遅延中に画面を閉じても例外にならないことを確認する。
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('tracing all shapes advances rounds and finally pays out', (
    tester,
  ) async {
    final c = stage1Controller();
    await pumpScreen(
      tester,
      TraceScreen(
        controller: c,
        shapes: const [TraceShape.circle, TraceShape.heart, TraceShape.star],
      ),
    );

    for (var round = 0; round < 3; round++) {
      expect(find.text('${round + 1} / 3  てんせんを なぞってね'), findsOneWidget);
      await tester.drag(find.byType(CustomPaint).first, const Offset(20, 0));
      await tester.pump();
      await tester.tap(find.text('できた!'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
    }

    expect(find.textContaining('コイン!'), findsOneWidget);
  });

  testWidgets('a hiragana shows which letter it is and a word with it', (
    tester,
  ) async {
    final c = stage1Controller();
    await pumpScreen(
      tester,
      TraceScreen(
        controller: c,
        shapes: const [TraceShape.shi, TraceShape.circle, TraceShape.star],
      ),
    );
    expect(find.text('1 / 3  「し」を なぞってね'), findsOneWidget);
    expect(find.text('🦌 しかの「し」'), findsOneWidget);

    await tester.drag(find.byType(CustomPaint).first, const Offset(20, 0));
    await tester.pump();
    await tester.tap(find.text('できた!'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));

    // かたちには ことばの ヒントは 出さない
    expect(find.text('2 / 3  てんせんを なぞってね'), findsOneWidget);
    expect(find.textContaining('しかの'), findsNothing);
    await drainTimers(tester);
  });

  testWidgets('leaving the screen during the post-judge delay does not throw', (
    tester,
  ) async {
    final c = stage1Controller();
    await pumpScreen(
      tester,
      TraceScreen(
        controller: c,
        shapes: const [TraceShape.circle, TraceShape.heart, TraceShape.star],
      ),
    );

    await tester.drag(find.byType(CustomPaint).first, const Offset(20, 0));
    await tester.pump();
    await tester.tap(find.text('できた!'));
    await tester.pump(); // タイマー開始、まだ発火前

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pump(const Duration(seconds: 1)); // 保留タイマー・遷移を固定時間で流す
  });

  test(
    'each stroke is its own contour, never joined to the last one (#99)',
    () {
      // 指を離して描き直した2画。1本の Path に lineTo で繋ぐと、1画目の終点
      // から2画目の始点へ余計な直線が引かれる。
      final path = traceStrokesPath(const [
        [Offset(10, 10), Offset(60, 10)],
        [Offset(200, 200), Offset(250, 200)],
      ]);
      final contours = path.computeMetrics().toList();
      expect(contours, hasLength(2));
      expect(contours.fold(0.0, (a, m) => a + m.length), closeTo(100, 0.01));
    },
  );
}
