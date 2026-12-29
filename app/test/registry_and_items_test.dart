import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mokomon/data/items.dart';
import 'package:mokomon/data/species.dart';
import 'package:mokomon/logic/minigames.dart';
import 'package:mokomon/models/game_state.dart';
import 'package:mokomon/screens/game_registry.dart';
import 'package:mokomon/screens/memory_screen.dart';
import 'package:mokomon/widgets/creature_items.dart';
import 'package:mokomon/widgets/creature_painter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// 描画呼び出し(draw*)の回数だけ数える Canvas。
/// 画像化せずに「何か描いたか」を確かめるために使う。
class DrawCounter extends Fake implements Canvas {
  var draws = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName.toString().contains('draw')) draws++;
    return null;
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('gameRegistry (docs/review-findings.md #89)', () {
    test('lists 20 games with unique keys and titles', () {
      expect(gameRegistry, hasLength(20));
      expect(gameRegistry.map((g) => g.key).toSet(), hasLength(20));
      expect(gameRegistry.map((g) => g.title).toSet(), hasLength(20));
    });

    for (final entry in gameRegistry) {
      testWidgets('${entry.key}: the screen builds and tears down cleanly', (
        tester,
      ) async {
        await pumpScreen(tester, entry.build(stage1Controller()));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
        // 画面を破棄して、残ったタイマー・Ticker を流す
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('home → あそぶ → tile opens the game and returns to home', (
      tester,
    ) async {
      // 3列×7行のタイルが全部見えるよう縦長にする
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await bootApp(tester, state: GameState()..stage = 1);

      await tester.tap(find.text('あそぶ'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('ペアさがし'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(MemoryScreen), findsOneWidget);

      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400)); // 退場アニメ後の破棄
      expect(find.byType(MemoryScreen), findsNothing);
      expect(find.text('たのしかった〜!'), findsWidgets);
      await drainTimers(tester);
    });
  });

  group('きせかえ40種の描画 (#90)', () {
    test('every shop item has a painter case that draws something', () {
      // paintEquipItem は default の無い文字列 switch。キーを足し忘れると
      // 例外にならず「何も描かれない」だけなので、描画回数で確かめる。
      for (final item in shopItems) {
        final canvas = DrawCounter();
        paintEquipItem(canvas, item.key);
        expect(canvas.draws, greaterThan(0), reason: item.key);
      }
    });

    testWidgets('every item renders on a creature without throwing', (
      tester,
    ) async {
      for (final item in shopItems) {
        await tester.pumpWidget(
          MaterialApp(
            home: CustomPaint(
              size: const Size(300, 300),
              painter: CreaturePainter(
                speciesIndex: 0,
                stage: 2,
                sad: false,
                equipHead: item.slot == ItemSlot.head ? item.key : null,
                equipFace: item.slot == ItemSlot.face ? item.key : null,
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull, reason: item.key);
      }
    });
  });

  group('WhackGame の種族数 (#6 の回帰テストを実効化。#88)', () {
    /// ゲーム終了までに出現した種族 index の集合。
    Set<int> seenSpecies(WhackGame g) {
      final seen = <int>{};
      for (var i = 0; i < 2000 && !g.finished; i++) {
        g.update(0.05);
        seen.addAll(g.moles.map((m) => m.speciesIndex));
      }
      return seen;
    }

    test('moles are drawn from the whole species list', () {
      // 元のバグは「種族数を9にハードコード」。範囲チェックだけでは
      // 0〜8 しか出なくても通ってしまうので、後ろの種族が出ることを見る。
      final seen = <int>{
        for (var seed = 0; seed < 10; seed++)
          ...seenSpecies(WhackGame(rng: Random(seed))),
      };
      expect(seen.every((i) => i >= 0 && i < speciesList.length), isTrue);
      expect(seen, contains(speciesList.length - 1));
      expect(seen.where((i) => i >= 9), isNotEmpty);
    });

    test('speciesCount narrows the range', () {
      final seen = seenSpecies(WhackGame(rng: Random(3), speciesCount: 2));
      expect(seen, isNotEmpty);
      expect(seen.every((i) => i < 2), isTrue);
    });
  });
}
