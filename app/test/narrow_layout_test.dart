import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mokomon/data/badges.dart';
import 'package:mokomon/data/coloring_pages.dart';
import 'package:mokomon/data/palette.dart';
import 'package:mokomon/data/species.dart';
import 'package:mokomon/models/album.dart';
import 'package:mokomon/models/coloring.dart';
import 'package:mokomon/logic/trace_game.dart';
import 'package:mokomon/models/game_state.dart';
import 'package:mokomon/screens/parents_screen.dart';
import 'package:mokomon/screens/trace_screen.dart';
import 'package:mokomon/widgets/game_overlays.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// 狭い端末でのレイアウト崩れの回帰テスト(docs/review-findings.md #80, #97)。
///
/// 画面を [width]x[height] の論理サイズにする(テスト後に戻す)。
void useScreen(WidgetTester tester, double width, double height) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  addTearDown(tester.view.reset);
}

const narrowScreens = [Size(320, 568), Size(360, 640), Size(393, 852)];

void main() {
  setUpAll(loadAppFont);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final size in narrowScreens) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('shop tabs fit without overflow at $label (#80)', (
      tester,
    ) async {
      useScreen(tester, size.width, size.height);
      await bootApp(tester, state: GameState()..stage = 1);
      await tester.tap(find.text('おみせ'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: 'あたま');
      for (final tab in ['🕶️ かお', '🖼️ はいけい']) {
        await tester.tap(find.text(tab));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull, reason: tab);
      }
      await drainTimers(tester);
    });

    testWidgets('top bar and a full album fit without overflow at $label', (
      tester,
    ) async {
      useScreen(tester, size.width, size.height);
      final album = Album();
      for (var n = 0; n < Album.maxEntries; n++) {
        album.add(
          AlbumEntry(
            pattern: base64Encode([n]),
            species: n % speciesList.length,
            stage: 1 + n % kingStage,
            color: 0xFF7ED9A7,
            savedAtMs: n,
          ),
        );
      }
      // コインの桁が多いと左のピルが広がり、右のボタン列が押し出される
      await bootApp(
        tester,
        state: GameState()
          ..stage = 1
          ..coins = 99999,
        album: album,
      );
      expect(tester.takeException(), isNull, reason: 'ホームの上のボタン列');
      await tester.tap(find.text('🖼️'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(const ValueKey('album-0')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('album-delete')));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'アルバム(えらんで すてる かくにん中)');
      expect(find.text('とじる'), findsOneWidget);
      await drainTimers(tester);
    });

    testWidgets('coloring chooser, screen and album tab fit at $label', (
      tester,
    ) async {
      useScreen(tester, size.width, size.height);
      final album = Album();
      for (var n = 0; n < Album.maxEntries; n++) {
        final page = coloringPages[n % coloringPages.length];
        album.addPicture(
          ColoringWork(
            pageKey: page.key,
            colors: sampleColoring(page, paintPalette, n),
            savedAtMs: n,
          ),
        );
      }
      await bootApp(
        tester,
        state: GameState()
          ..stage = 1
          ..framed = album.pictures.first,
        album: album,
      );
      await tester.tap(find.text('🖼️'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(const ValueKey('album-tab-pictures')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('picture-0')));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'アルバムの ぬりえ');
      await tester.tap(find.text('とじる'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      await tester.tap(find.text('おえかき'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: 'えらぶ画面');
      expect(find.text('とじる'), findsOneWidget);
      // ひみつの絵(鍵つき)も ならんでいる
      expect(
        find.byKey(const ValueKey('locked-coloring-onigiri')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('choose-coloring-kaiju')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull, reason: 'ぬりえの画面');
      expect(find.text('できた!'), findsOneWidget);
      await drainTimers(tester);
    });

    testWidgets('parent gate and parents page fit at $label', (tester) async {
      useScreen(tester, size.width, size.height);
      await bootApp(tester, state: GameState()..stage = 1);
      await tester.tap(find.text('💾'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.ensureVisible(find.byKey(const ValueKey('parents-entry')));
      await tester.tap(find.byKey(const ValueKey('parents-entry')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: 'おとなの確認');
      expect(find.byKey(const ValueKey('gate-ok')), findsOneWidget);
      await drainTimers(tester);

      await pumpScreen(tester, const ParentsScreen());
      expect(tester.takeException(), isNull, reason: 'おとなのかたへ');
    });

    testWidgets('badge book fits at $label', (tester) async {
      useScreen(tester, size.width, size.height);
      await bootApp(
        tester,
        state: GameState()
          ..stage = 1
          ..badges = {for (final b in badgeDefs.take(7)) b.key},
      );
      await tester.tap(find.byKey(const ValueKey('badge-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      // いちばん 文が ながい バッジを えらぶ
      await tester.tap(find.byKey(const ValueKey('badge-gameAll')));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('とじる'), findsOneWidget);
      await drainTimers(tester);
    });

    testWidgets('trace screen with a hiragana fits at $label', (tester) async {
      useScreen(tester, size.width, size.height);
      await pumpScreen(
        tester,
        TraceScreen(
          controller: stage1Controller(),
          // いちばん ことばが ながい「の」(のみもの)
          shapes: const [TraceShape.no, TraceShape.ro, TraceShape.star],
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('🥤 のみものの「の」'), findsOneWidget);
      expect(find.text('できた!'), findsOneWidget);
    });

    testWidgets('book and game chooser fit without overflow at $label (#80)', (
      tester,
    ) async {
      useScreen(tester, size.width, size.height);
      await bootApp(
        tester,
        state: GameState()
          ..stage = 1
          ..collection = List.filled(speciesList.length, true),
      );
      await tester.tap(find.text('📖'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: 'ずかん');
      await tester.tap(find.text('とじる'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.text('あそぶ'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: 'あそぶ');
      await drainTimers(tester);
    });
  }

  testWidgets('a wrapped result line stays centred with side margins (#97)', (
    tester,
  ) async {
    useScreen(tester, 320, 568);
    await pumpScreen(
      tester,
      const Scaffold(
        body: GameEndOverlay.reward(reward: 0, emoji: '🎵', zeroEmoji: '🙈'),
      ),
    );
    final result = find.text('ざんねん! また ちょうせんしてね');
    expect(tester.widget<Text>(result).textAlign, TextAlign.center);
    final rect = tester.getRect(result);
    expect(rect.left, greaterThanOrEqualTo(16));
    expect(rect.right, lessThanOrEqualTo(320 - 16));
  });

  testWidgets('the evolution line is never clipped on a narrow screen (#97)', (
    tester,
  ) async {
    useScreen(tester, 320, 568);
    // 進化後の名前がいちばん長い(種族, 段階)で確かめる
    var species = 0;
    var newStage = 2;
    for (var i = 0; i < speciesList.length; i++) {
      for (final st in [2, 3]) {
        if (speciesList[i].names[st].length >
            speciesList[species].names[newStage].length) {
          species = i;
          newStage = st;
        }
      }
    }
    final c = await bootApp(
      tester,
      state: GameState()
        ..stage = newStage - 1
        ..xp = evolveXp[newStage - 1].toDouble()
        ..species = species,
    );
    await tester.pump(const Duration(milliseconds: 1300)); // カットシーン開始
    await tester.pump(const Duration(seconds: 3)); // リビール
    final line = find.textContaining('に しんかした!!');
    expect(line, findsOneWidget);
    // 高さ36の枠に入っているので、2行に折り返すと下の行が切れて見えない
    final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: line, matching: find.byType(RichText)),
    );
    expect(
      paragraph.getMinIntrinsicHeight(paragraph.size.width),
      lessThanOrEqualTo(36),
      reason: 'いまの幅で必要な高さが枠に収まる(=1行)',
    );
    final rect = tester.getRect(line);
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(320));
    expect(c.state.stage, newStage);
    await tester.tap(find.text('すごい!!'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 15));
    await drainTimers(tester);
  });
}
