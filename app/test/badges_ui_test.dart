import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokomon/data/badges.dart';
import 'package:mokomon/logic/trace_game.dart';
import 'package:mokomon/models/game_state.dart';
import 'package:mokomon/screens/coloring_screen.dart';
import 'package:mokomon/screens/trace_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// バッジちょうの画面フロー(docs/game-design.md §17)。
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> openBadges(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('badge-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('badges already earned are handed over shortly after launch', (
    tester,
  ) async {
    final c = await bootApp(
      tester,
      state: GameState()..stage = 1,
      freshBadges: true,
    );
    expect(c.state.badges, isEmpty);
    await tester.pump(const Duration(milliseconds: 1700));
    expect(c.state.badges, {'hatch'});
    expect(c.state.coins, 10 + badgeRewardCoins);
    await tester.pump();
    // 進化と同じ お祝いの画面で知らせる(トーストは気づきにくかった)
    expect(find.text('バッジ げっと!\n「たまごが かえった」'), findsOneWidget);
    expect(find.text('+$badgeRewardCoins コイン!'), findsOneWidget);
    await tester.tap(find.text('わーい!'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('わーい!'), findsNothing);
    await drainTimers(tester);
  });

  testWidgets('several badges at once are told in one notice', (tester) async {
    await bootApp(
      tester,
      state: GameState()
        ..stage = 1
        ..coins = 500
        ..badges = {'king1', 'paint1', 'game1'},
      freshBadges: true,
    );
    await tester.pump(const Duration(milliseconds: 1700));
    await tester.pump();
    // たまご+おかねもち で 5こに とどき、ひみつの ぬりえが ひらく
    expect(find.text('バッジを 2こ げっと!'), findsOneWidget);
    expect(find.textContaining('ひみつの ぬりえが ひらいたよ!'), findsOneWidget);
    await drainTimers(tester);
  });

  testWidgets('a badge earned while opening a game is told after coming back', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(900, 1600);
    addTearDown(tester.view.reset);
    final c = await bootApp(tester, state: GameState()..stage = 1);
    expect(c.state.badges, isNot(contains('game1')));
    await tester.tap(find.text('あそぶ'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('ペアさがし'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.state.badges, contains('game1'));
    expect(find.text('わーい!'), findsNothing, reason: 'ゲームの上には出さない');

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump();
    expect(find.textContaining('バッジ げっと!'), findsOneWidget);
    await drainTimers(tester);
  });

  testWidgets('the badge book shows the count and how to earn a badge', (
    tester,
  ) async {
    await bootApp(tester, state: GameState()..stage = 1);
    await openBadges(tester);
    expect(find.text('🏅 バッジちょう  1 / 20'), findsOneWidget);
    expect(find.text('あと 4こで ひみつの ぬりえが ひらくよ'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('badge-king1')));
    await tester.pump();
    expect(find.text('👑 はじめての キング\nキングまで そだてよう'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('badge-hatch')));
    await tester.pump();
    expect(find.text('🐣 たまごが かえった\nもう もらったよ!'), findsOneWidget);
    await tester.tap(find.text('とじる'));
    await drainTimers(tester);
  });

  testWidgets('a secret coloring page opens once enough badges are collected', (
    tester,
  ) async {
    final c = await bootApp(
      tester,
      state: GameState()
        ..stage = 1
        ..badges = {'hatch', 'king1', 'paint1', 'game1'},
    );
    Future<void> openChooser() async {
      await tester.tap(find.text('ぬりえ'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    await openChooser();
    expect(find.byKey(const ValueKey('choose-coloring-ousama')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('locked-coloring-ousama')));
    await tester.pump();
    expect(find.text('バッジを 5こ あつめると ぬれるよ!'), findsOneWidget);
    await tester.tap(find.text('とじる'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3)); // トーストが きえるまで

    c.state.badges.add('pet100'); // 5こめ
    await openChooser();
    await tester.tap(find.byKey(const ValueKey('choose-coloring-ousama')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ColoringScreen), findsOneWidget);
    await drainTimers(tester);
  });

  testWidgets('opening a game from the list is recorded', (tester) async {
    final c = await bootApp(tester, state: GameState()..stage = 1);
    await tester.tap(find.text('あそぶ'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('フルーツキャッチ'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.state.stats.games, 1);
    expect(c.state.stats.playedGames, {'catch'});
    await drainTimers(tester);
  });

  testWidgets('tracing a hiragana well is recorded, a scribble is not', (
    tester,
  ) async {
    final c = stage1Controller();
    await pumpScreen(
      tester,
      TraceScreen(
        controller: c,
        shapes: const [TraceShape.he, TraceShape.circle, TraceShape.star],
      ),
    );
    // ちょっとだけ なぞる(★1)
    await tester.drag(find.byType(CustomPaint).first, const Offset(20, 0));
    await tester.pump();
    await tester.tap(find.text('できた!'));
    await tester.pump();
    expect(c.state.stats.tracedKana, isEmpty);
    await drainTimers(tester);

    // せんの とおりに なぞる(★3)
    final c2 = stage1Controller();
    await pumpScreen(
      tester,
      TraceScreen(
        controller: c2,
        shapes: const [TraceShape.he, TraceShape.circle, TraceShape.star],
      ),
    );
    final rect = tester.getRect(find.byKey(const ValueKey('trace-canvas')));
    final points = traceTargets(TraceShape.he, count: 40);
    Offset at(Offset p) => rect.topLeft + p * (rect.width / 300);
    final gesture = await tester.startGesture(at(points.first));
    for (final p in points.skip(1)) {
      await gesture.moveTo(at(p));
    }
    await gesture.up();
    await tester.pump();
    await tester.tap(find.text('できた!'));
    await tester.pump();
    expect(c2.state.stats.tracedKana, {'へ'});
    await drainTimers(tester);
  });
}
