import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mokomon/logic/minigames.dart';
import 'package:mokomon/screens/rhythm_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// リズムタッチの画面フロー(docs/game-design.md §5)。
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('rhythm: hitting every beat pays 20 coins', (tester) async {
    final c = stage1Controller();
    final game = RhythmGame(rng: Random(2));
    await pumpScreen(tester, RhythmScreen(controller: c, game: game));

    // じゅんび(800ms)のあと1ビート目が光る
    await tester.pump(const Duration(milliseconds: 800));
    for (var i = 0; i < rhythmBeats; i++) {
      await tester.tap(find.byKey(ValueKey('rhythm-${game.pads[i]}')));
      await tester.pump(Duration(milliseconds: RhythmGame.intervalMsAt(i)));
    }
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.textContaining('+20 コイン'), findsOneWidget);
    expect(c.state.coins, 30); // 10 + 20
  });

  testWidgets('rhythm: only a tap within 150ms shows the perfect star', (
    tester,
  ) async {
    final c = stage1Controller();
    final game = RhythmGame(rng: Random(2));
    final watch = FakeStopwatch();
    await pumpScreen(
      tester,
      RhythmScreen(controller: c, game: game, stopwatch: watch),
    );
    await tester.pump(const Duration(milliseconds: 800));

    watch.elapsedMs = 300; // おそめ: あたりだが ぴったりではない
    await tester.tap(find.byKey(ValueKey('rhythm-${game.pads[0]}')));
    await tester.pump();
    expect(game.hits, 1);
    expect(find.text('★ ぴったり!'), findsNothing);
    await tester.pump(Duration(milliseconds: RhythmGame.intervalMsAt(0)));

    watch.elapsedMs = 100; // ひかって すぐ
    await tester.tap(find.byKey(ValueKey('rhythm-${game.pads[1]}')));
    await tester.pump();
    expect(game.hits, 2);
    expect(find.text('★ ぴったり!'), findsOneWidget);
    await drainTimers(tester);
  });

  testWidgets('rhythm: wrong pads earn nothing and end with encouragement', (
    tester,
  ) async {
    final c = stage1Controller();
    final game = RhythmGame(rng: Random(2));
    await pumpScreen(tester, RhythmScreen(controller: c, game: game));

    await tester.pump(const Duration(milliseconds: 800));
    for (var i = 0; i < rhythmBeats; i++) {
      // わざと違うパッドをタッチ
      final wrong = (game.pads[i] + 1) % rhythmPads;
      await tester.tap(find.byKey(ValueKey('rhythm-$wrong')));
      await tester.pump(Duration(milliseconds: RhythmGame.intervalMsAt(i)));
    }
    await tester.pump(const Duration(milliseconds: 600));

    expect(game.hits, 0);
    expect(find.text('ざんねん! また ちょうせんしてね'), findsOneWidget);
    expect(find.text('つぎは がんばる!'), findsOneWidget);
    expect(c.state.coins, 10);
  });

  testWidgets('rhythm: no "get ready" text after the last beat (#102)', (
    tester,
  ) async {
    final c = stage1Controller();
    final game = RhythmGame(rng: Random(2));
    await pumpScreen(tester, RhythmScreen(controller: c, game: game));
    expect(find.text('じゅんび…'), findsOneWidget); // 開始前は出る

    await tester.pump(const Duration(milliseconds: 800));
    for (var i = 0; i < rhythmBeats; i++) {
      await tester.pump(Duration(milliseconds: RhythmGame.intervalMsAt(i)));
    }
    // 最後のビートが終わって結果表示を待つ500msの間
    await tester.pump(const Duration(milliseconds: 100));
    expect(game.finished, isTrue);
    expect(find.text('じゅんび…'), findsNothing);
    await tester.pump(const Duration(milliseconds: 600));
  });
}
