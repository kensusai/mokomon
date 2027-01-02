// 開発用プレビュー: べんきょう系のゲーム画面と「どれで あそぶ?」を PNG に
// 書き出して目視確認する。MOKOMON_PREVIEW_DIR が未設定ならスキップされる
// (CIでは走らない)。MOKOMON_PREVIEW_SMALL=1 で いちばん小さい端末(320x568)。
// テスト環境には絵文字フォントが無いので、絵文字は出ない(配置の確認用)。
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokomon/logic/minigames.dart';
import 'package:mokomon/logic/trace_game.dart';
import 'package:mokomon/models/game_state.dart';
import 'package:mokomon/screens/clock_screen.dart';
import 'package:mokomon/screens/first_kana_screen.dart';
import 'package:mokomon/screens/make_ten_screen.dart';
import 'package:mokomon/screens/opposite_screen.dart';
import 'package:mokomon/screens/shiritori_screen.dart';
import 'package:mokomon/screens/shop_screen.dart';
import 'package:mokomon/screens/trace_screen.dart';

import 'helpers.dart';

void main() {
  final dir = Platform.environment['MOKOMON_PREVIEW_DIR'];

  testWidgets('render study game screens', (tester) async {
    if (dir == null) {
      markTestSkipped('MOKOMON_PREVIEW_DIR not set');
      return;
    }
    await loadAppFont();
    tester.view.devicePixelRatio = 1;
    final small = Platform.environment['MOKOMON_PREVIEW_SMALL'] == '1';
    tester.view.physicalSize = small
        ? const Size(320, 568)
        : const Size(393, 852);
    addTearDown(tester.view.reset);

    Future<void> shot(String name) async {
      final view = tester.binding.renderViews.first;
      final layer = view.debugLayer! as OffsetLayer;
      await tester.runAsync(() async {
        final image = await layer.toImage(
          Offset.zero & view.size,
          pixelRatio: 2,
        );
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        File('$dir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }

    final c = stage1Controller();
    // あとの問題(むずかしい ほう)の見た目も出す
    T advanced<T extends RoundGuessGame>(T game, int rounds) {
      for (var r = 0; r < rounds; r++) {
        for (var i = 0; game.round == r; i++) {
          game.guess(i);
          game.continueAfterFail();
        }
      }
      return game;
    }

    final screens = <String, Widget>{
      'study_first': FirstKanaScreen(
        controller: c,
        game: FirstKanaGame(rng: Random(1)),
      ),
      'study_shiritori': ShiritoriScreen(
        controller: c,
        game: ShiritoriGame(rng: Random(1)),
      ),
      'study_opposite': OppositeScreen(
        controller: c,
        game: OppositeGame(rng: Random(1)),
      ),
      'study_clock': ClockScreen(
        controller: c,
        game: advanced(ClockGame(rng: Random(1)), 3),
      ),
      'study_ten': MakeTenScreen(
        controller: c,
        game: MakeTenGame(rng: Random(1)),
      ),
      'study_shop': ShopScreen(
        controller: c,
        game: advanced(ShopGame(rng: Random(1)), 4),
      ),
      'study_trace_kata': TraceScreen(
        controller: c,
        kind: TraceKind.katakana,
        shapes: const [TraceShape.kKu],
      ),
      'study_trace_digit': TraceScreen(
        controller: c,
        kind: TraceKind.digit,
        shapes: const [TraceShape.d9, TraceShape.d5],
      ),
    };
    for (final entry in screens.entries) {
      // 画面ごとに State を作りなおし、アプリと同じフォントで出す
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(entry.key),
          theme: ThemeData(fontFamily: 'MPLUSRounded1c'),
          home: entry.value,
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull, reason: entry.key);
      await shot(entry.key);
    }

    await bootApp(tester, state: GameState()..stage = 1);
    await tester.tap(find.text('あそぶ'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull, reason: 'chooser');
    await shot('study_chooser');
    await tester.tap(find.byKey(const ValueKey('games-tab-study')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'chooser (study tab)');
    await shot('study_chooser_study');
    await drainTimers(tester);
  });
}
