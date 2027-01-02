import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokomon/logic/minigames.dart';
import 'package:mokomon/screens/clock_screen.dart';
import 'package:mokomon/screens/first_kana_screen.dart';
import 'package:mokomon/screens/make_ten_screen.dart';
import 'package:mokomon/screens/opposite_screen.dart';
import 'package:mokomon/screens/shiritori_screen.dart';
import 'package:mokomon/screens/shop_screen.dart';
import 'package:mokomon/widgets/clock_face.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// べんきょう系のゲーム6種の画面フロー(docs/game-design.md §5)。
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> tapChoice(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pump(const Duration(milliseconds: 600));
  }

  testWidgets(
    'first letter: the word hides its first letter; 8 rounds pay 16',
    (tester) async {
      final c = stage1Controller();
      final game = FirstKanaGame(rng: Random(2));
      await pumpScreen(tester, FirstKanaScreen(controller: c, game: game));
      expect(find.text(game.masked), findsOneWidget);
      expect(find.text(game.word), findsNothing);

      final wrong = game.choices.indexWhere((x) => x != game.answer);
      await tapChoice(tester, 'first-$wrong');
      expect(game.mistakes, 1);
      expect(game.round, 0);

      for (var round = 0; round < firstKanaRounds; round++) {
        await tapChoice(tester, 'first-${game.choices.indexOf(game.answer)}');
      }
      expect(find.textContaining('+16 コイン'), findsOneWidget);
      expect(c.state.coins, 26);
      await drainRewardJingle(tester);
    },
  );

  testWidgets('shiritori: asks for the last letter; 8 rounds pay 16', (
    tester,
  ) async {
    final c = stage1Controller();
    final game = ShiritoriGame(rng: Random(3));
    await pumpScreen(tester, ShiritoriScreen(controller: c, game: game));
    expect(find.text('「${game.tail}」から はじまるのは どれ?'), findsOneWidget);
    for (final choice in game.choices) {
      expect(find.text(choice.$2), findsOneWidget);
    }

    for (var round = 0; round < shiritoriRounds; round++) {
      await tapChoice(tester, 'shiri-${game.answerIndex}');
    }
    expect(find.textContaining('+16 コイン'), findsOneWidget);
    expect(c.state.coins, 26);
    await drainRewardJingle(tester);
  });

  testWidgets('opposites: 8 rounds pay 16', (tester) async {
    final c = stage1Controller();
    final game = OppositeGame(rng: Random(4));
    await pumpScreen(tester, OppositeScreen(controller: c, game: game));
    expect(find.text(game.prompt), findsOneWidget);

    for (var round = 0; round < oppositeRounds; round++) {
      await tapChoice(tester, 'opposite-${game.choices.indexOf(game.answer)}');
    }
    expect(find.textContaining('+16 コイン'), findsOneWidget);
    expect(c.state.coins, 26);
    await drainRewardJingle(tester);
  });

  testWidgets('clock: shows the time on a clock face; 6 rounds pay 18', (
    tester,
  ) async {
    final c = stage1Controller();
    final game = ClockGame(rng: Random(5));
    await pumpScreen(tester, ClockScreen(controller: c, game: game));
    final face = tester.widget<ClockFace>(find.byType(ClockFace));
    expect((hour: face.hour, half: face.half), game.time);
    for (final choice in game.choices) {
      expect(find.text(clockLabel(choice)), findsOneWidget);
    }

    for (var round = 0; round < clockRounds; round++) {
      await tapChoice(tester, 'clock-${game.choices.indexOf(game.time)}');
    }
    expect(find.textContaining('+18 コイン'), findsOneWidget);
    expect(c.state.coins, 28);
    await drainRewardJingle(tester);
  });

  test('clock hands: short hand sits between numbers at half past', () {
    expect(clockHourAngle(3, false), closeTo(pi / 2, 1e-9));
    expect(clockHourAngle(12, false), 0);
    expect(clockHourAngle(3, true), closeTo(pi / 2 + pi / 12, 1e-9));
    expect(clockMinuteAngle(false), 0);
    expect(clockMinuteAngle(true), pi);
  });

  testWidgets('make ten: the dot frame is a hint for the first 3 rounds only', (
    tester,
  ) async {
    final c = stage1Controller();
    final game = MakeTenGame(rng: Random(6));
    await pumpScreen(tester, MakeTenScreen(controller: c, game: game));
    Visibility frame() => tester.widget<Visibility>(
      find.ancestor(
        of: find.byKey(const ValueKey('ten-frame'), skipOffstage: false),
        matching: find.byType(Visibility),
      ),
    );

    for (var round = 0; round < makeTenRounds; round++) {
      expect(find.text('${game.have} と いくつで 10?'), findsOneWidget);
      expect(frame().visible, round < 3);
      await tapChoice(tester, 'ten-${game.choices.indexOf(game.answer)}');
    }
    expect(find.textContaining('+18 コイン'), findsOneWidget);
    expect(c.state.coins, 28);
    await drainRewardJingle(tester);
  });

  testWidgets('shopping: 3 wrong picks end the game, coins continue it', (
    tester,
  ) async {
    final c = stage1Controller();
    final game = ShopGame(rng: Random(7));
    await pumpScreen(tester, ShopScreen(controller: c, game: game));
    expect(find.text('${game.price}えん'), findsOneWidget);

    final wrong = (game.answerIndex + 1) % 3;
    for (var i = 0; i < 3; i++) {
      await tapChoice(tester, 'shop-$wrong');
    }
    expect(find.textContaining('つづける'), findsOneWidget);
    await tester.tap(find.textContaining('つづける'));
    await tester.pump();
    expect(c.state.coins, 10 - minigameContinueCost);

    for (var round = 0; round < shopRounds; round++) {
      await tapChoice(tester, 'shop-${game.answerIndex}');
    }
    expect(find.textContaining('+18 コイン'), findsOneWidget);
    expect(c.state.coins, 10 - minigameContinueCost + 18);
    await drainRewardJingle(tester);
  });
}
