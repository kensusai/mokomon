import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mokomon/data/backgrounds.dart';
import 'package:mokomon/data/species.dart';
import 'package:mokomon/models/game_state.dart';
import 'package:mokomon/widgets/creature_view.dart';

import 'helpers.dart';

/// ホームの上に別画面(ミニゲーム・おみせ相当)を積む。
Future<NavigatorState> pushCover(WidgetTester tester) async {
  final nav = tester.state<NavigatorState>(find.byType(Navigator));
  nav.push(
    MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('game'))),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  return nav;
}

int playCount(RecordingSfx rec) =>
    rec.players.fold(0, (n, p) => n + p.calls.where((c) => c == 'play').length);

void main() {
  testWidgets('evolution never starts on top of another screen (#82)', (
    tester,
  ) async {
    // しきい値超えで起動 → 追いつき進化(1200ms 後)の前に別画面を開く
    final c = await bootApp(
      tester,
      state: GameState()
        ..stage = 1
        ..xp = 45,
      rng: NoPuffRandom(),
    );
    final nav = await pushCover(tester);
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('game'), findsOneWidget, reason: '別画面が隠されない');
    expect(c.state.stage, 1, reason: '見えないところで進化を進めない');

    // ホームへ戻って次に操作すれば進化する(保留されるだけで失われない)
    nav.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byType(CreatureView));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(c.state.stage, 2);
    await tester.tap(find.text('すごい!!'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 15));
    await drainTimers(tester);
  });

  testWidgets('system back cannot skip the evolution before the reveal (#95)', (
    tester,
  ) async {
    final c = await bootApp(
      tester,
      state: GameState()
        ..stage = 3
        ..xp = 240,
    );
    await tester.pump(const Duration(milliseconds: 1300)); // カットシーン開始
    await tester.binding.handlePopRoute(); // Android の戻るボタン
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(c.state.stage, kingStage, reason: 'リビールまで進んで登録される');
    await tester.tap(find.text('すごい!!'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 15));
    await drainTimers(tester);
  });

  group('きらきら進捗の吹き出し (#83)', () {
    testWidgets('crossing 50% by petting shows the progress line', (
      tester,
    ) async {
      await bootApp(
        tester,
        state: GameState()
          ..stage = kingStage
          ..kingSparkle = 49,
        rng: NoPuffRandom(),
      );
      await tester.tap(find.byType(CreatureView)); // なでなで +2
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      // 吹き出しは縁取りと本体の2枚の Text で描かれる
      expect(find.text('きらきらが たまってきた…!'), findsWidgets);
      await drainTimers(tester);
    });

    testWidgets('booting above 50% does not replay the progress line', (
      tester,
    ) async {
      final c = await bootApp(
        tester,
        state: GameState()
          ..stage = kingStage
          ..kingSparkle = 60,
      );
      c.toggleSound(); // きらきらと無関係な状態変化
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('きらきらが たまってきた…!'), findsNothing);
      await drainTimers(tester);
    });
  });

  testWidgets('changing the background repaints the sky at once (#100)', (
    tester,
  ) async {
    final c = await bootApp(tester, state: GameState()..stage = 1);
    c.tapBackground(2); // よぞら(無料)
    await tester.pump();
    final box = tester.widget<Container>(
      find.byKey(const ValueKey('home-sky')),
    );
    final gradient =
        (box.decoration! as BoxDecoration).gradient! as LinearGradient;
    expect(gradient.colors.first, bgThemes[2].top);
    await drainTimers(tester);
  });

  testWidgets('idle chatter stays quiet while home is covered (#101)', (
    tester,
  ) async {
    final rec = RecordingSfx();
    await bootApp(tester, state: GameState()..stage = 1, sfx: rec.sfx);
    final nav = await pushCover(tester);
    final before = playCount(rec);
    await tester.pump(const Duration(seconds: 40)); // ひとりごとの間隔は20〜32秒
    expect(playCount(rec), before, reason: '別画面の最中に鳴かない');
    nav.pop();
    await tester.pump();
    await drainTimers(tester);
  });

  testWidgets('touching home postpones the idle chatter (#101)', (
    tester,
  ) async {
    final rec = RecordingSfx();
    await bootApp(tester, state: GameState()..stage = 1, sfx: rec.sfx);
    // ひとりごとは最後の操作から20〜32秒後。19秒目にさわれば、次は早くても
    // 39秒目になる(さわっても延びないなら32秒目までに必ず鳴く)。
    await tester.pump(const Duration(seconds: 19));
    await tester.tap(find.text('🪙 10')); // 何も起きない場所へのタッチ
    await tester.pump();
    final before = playCount(rec);
    await tester.pump(const Duration(seconds: 19));
    expect(playCount(rec), before, reason: 'さわってから20秒たつまで鳴かない');
    await drainTimers(tester);
  });
}
