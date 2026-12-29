/// テスト共通ヘルパー(boot/drain/決定的Random/偽AudioPlayer)。
library;

import 'dart:io';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mokomon/audio/sfx_player.dart';
import 'package:mokomon/audio/sound_synth.dart';
import 'package:mokomon/data/save_store.dart';
import 'package:mokomon/logic/game_controller.dart';
import 'package:mokomon/main.dart';
import 'package:mokomon/logic/badges.dart';
import 'package:mokomon/models/album.dart';
import 'package:mokomon/models/game_state.dart';

/// 単一画面を MaterialApp で包んで表示する(ミニゲーム画面テストの共通足場。
/// docs/review-findings.md #62)。
Future<void> pumpScreen(WidgetTester tester, Widget screen) =>
    tester.pumpWidget(MaterialApp(home: screen));

/// stage1 の標準テスト用コントローラ(ミニゲーム画面テストの既定。#62)。
GameController stage1Controller({int coins = 10, SfxPlayer? sfx}) =>
    GameController(
      GameState()
        ..stage = 1
        ..coins = coins,
      SaveStore(),
      sfx: sfx,
    );

/// ミニゲーム報酬後のタイマー掃除: 注入した SfxPlayer が張るジングル/勝利曲の
/// タイマーを、最長の曲(victoryTune)の実長+余裕の仮想時間で流す。
/// 報酬バランスが bigScoreCoins を跨いでも壊れない(docs/review-findings.md #64)。
Future<void> drainRewardJingle(WidgetTester tester) => tester.pump(
  SoundSynth().durationFor(Sfx.victoryTune) + const Duration(seconds: 1),
);

/// 記録用 SfxPlayer の組み立て(FakeAudioPlayer 注入。#62)。
/// 生成された全プレイヤーは [players] に溜まる。
class RecordingSfx {
  RecordingSfx({bool Function()? enabled}) : _enabled = enabled ?? (() => true);
  final bool Function() _enabled;
  final players = <FakeAudioPlayer>[];
  late final SfxPlayer sfx = SfxPlayer(
    enabled: _enabled,
    bgmTrack: () => 0,
    playerFactory: () {
      final p = FakeAudioPlayer();
      players.add(p);
      return p;
    },
  );
}

/// 呼び出しを記録するだけの偽 AudioPlayer(プラグイン不要)。
/// `SfxPlayer(playerFactory: ...)` に注入して再生内容を検証する
/// (docs/review-findings.md #22)。
class FakeAudioPlayer extends Fake implements AudioPlayer {
  final calls = <String>[];
  final playedBytes = <Uint8List>[];

  /// true の間は play() が例外を投げる(再生失敗経路の検証用。#49)。
  var throwOnPlay = false;

  @override
  Future<void> setPlayerMode(PlayerMode playerMode) async {}

  @override
  Future<void> play(
    Source source, {
    double? volume,
    double? balance,
    AudioContext? ctx,
    Duration? position,
    PlayerMode? mode,
  }) async {
    if (throwOnPlay) {
      calls.add('play-failed');
      throw Exception('play failed (injected)');
    }
    calls.add('play');
    playedBytes.add((source as BytesSource).bytes);
  }

  @override
  Future<void> stop() async => calls.add('stop');

  @override
  Future<void> pause() async => calls.add('pause');

  @override
  Future<void> resume() async => calls.add('resume');

  @override
  Future<void> setReleaseMode(ReleaseMode releaseMode) async =>
      calls.add('release');

  @override
  Future<void> dispose() async => calls.add('dispose');
}

/// 経過時間をテストが決める Stopwatch。
///
/// 本物の Stopwatch は widget test の仮想時間に従わず、経過がほぼ 0ms のままに
/// なる。時間で点が変わる画面(リズムタッチ/ぴかっとタッチ/じゅんばんタッチ)の
/// `stopwatch:` に渡し、[elapsedMs] を書き換えて各分岐に届かせる
/// (docs/review-findings.md #106)。reset() では [elapsedMs] を戻さない
/// (画面が計りはじめに reset するため、テストが決めた値を保つ)。
class FakeStopwatch implements Stopwatch {
  FakeStopwatch([this.elapsedMs = 0]);

  int elapsedMs;
  var _running = false;

  @override
  bool get isRunning => _running;
  @override
  void start() => _running = true;
  @override
  void stop() => _running = false;
  @override
  void reset() {}
  @override
  int get elapsedMilliseconds => elapsedMs;
  @override
  int get elapsedMicroseconds => elapsedMs * 1000;
  @override
  Duration get elapsed => Duration(milliseconds: elapsedMs);
  @override
  int get elapsedTicks => elapsedMs * 1000;
  @override
  int get frequency => 1000000;
}

/// なでなでの6%💨判定を出さない決定的Random(フレーク防止)。
class NoPuffRandom implements Random {
  @override
  double nextDouble() => 0.99;
  @override
  int nextInt(int max) => 0;
  @override
  bool nextBool() => false;
}

/// nextDouble が固定値を返すテスト用 Random(💨の6%判定を制御する)。
class FixedRandom implements Random {
  final double value;
  FixedRandom(this.value);
  @override
  double nextDouble() => value;
  @override
  int nextInt(int max) => 0;
  @override
  bool nextBool() => false;
}

/// 既定のテスト用フォントは行高が実物より低く、はみ出しを見逃す。アプリの
/// フォント(M PLUS Rounded 1c)を読み込み、実物に近い行高で確かめる。
/// 絵文字フォントは環境依存なので読み込まない(絵文字は実機より低く出る)。
Future<void> loadAppFont() async {
  final loader = FontLoader('MPLUSRounded1c');
  for (final weight in ['Bold', 'ExtraBold']) {
    final bytes = File(
      'assets/fonts/MPLUSRounded1c-$weight.ttf',
    ).readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

/// アプリ全体を起動してコントローラを返す。
/// いきものをタップするテストは rng に [NoPuffRandom] を渡して決定的にする。
/// [sfx] に [RecordingSfx.sfx] を渡すと再生内容を検証できる。
///
/// 開始時点で条件を満たしているバッジ(生まれている、など)は、もう もらって
/// あることにする。そうしないと、どのテストでも起動直後にバッジの吹き出しと
/// コインが入ってしまう。バッジをもらうところを見るテストは
/// [freshBadges] を true にする。
Future<GameController> bootApp(
  WidgetTester tester, {
  GameState? state,
  Random? rng,
  SfxPlayer? sfx,
  Album? album,
  bool freshBadges = false,
}) async {
  final initial = state ?? GameState();
  if (!freshBadges) initial.badges.addAll(earnedBadgeKeys(initial));
  final c = GameController(
    initial,
    SaveStore(),
    rng: rng,
    sfx: sfx,
    album: album,
  );
  await tester.pumpWidget(MokomonApp(controller: c));
  return c;
}

/// ホームのタイマー(ヒント・キラキラ等)を流してから画面を破棄する。
/// 常時アニメーションがあるため pumpAndSettle は使えない(docs/frontend.md)。
Future<void> drainTimers(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 5));
}

/// 実 async の処理(画像のデコード・ぬりつぶし等)の完了を、条件が真になる
/// まで待つ(50ms×最大40回)。固定時間の待ちは負荷の高い CI で落ちるので
/// 使わない(docs/review-findings.md #44, #91)。
Future<void> waitFor(WidgetTester tester, bool Function() cond) async {
  for (var i = 0; i < 40 && !cond(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }
}

/// おえかきの「もどす」が押せる状態か。ぬりつぶしは完了時に「もどす」用の
/// 世代を積むので、最初のぬりつぶしの完了待ちに使える。
bool paintUndoEnabled(WidgetTester tester) =>
    tester
        .widget<Opacity>(
          find
              .ancestor(
                of: find.byKey(const ValueKey('paint-undo')),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity ==
    1;
