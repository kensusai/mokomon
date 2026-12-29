import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokomon/data/coloring_pages.dart';
import 'package:mokomon/data/palette.dart';
import 'package:mokomon/models/album.dart';
import 'package:mokomon/models/coloring.dart';
import 'package:mokomon/models/game_state.dart';
import 'package:mokomon/screens/coloring_screen.dart';
import 'package:mokomon/widgets/framed_picture.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// ぬりえの画面フロー(docs/game-design.md §16)。
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final page = coloringPages.first;

  /// 部分 [i] の中の、ほかの部分に隠れていない点(300x300 の座標)。
  Offset pointIn(int i) {
    final bounds = page.regions[i].getBounds();
    for (var y = bounds.top + 2; y < bounds.bottom; y += 3) {
      for (var x = bounds.left + 2; x < bounds.right; x += 3) {
        if (page.regionAt(Offset(x, y)) == i) return Offset(x, y);
      }
    }
    fail('region $i is hidden');
  }

  /// キャンバス上で、絵の座標 [p] にあたる場所をタップする。
  Future<void> tapCanvas(WidgetTester tester, Offset p) async {
    final rect = tester.getRect(find.byKey(const ValueKey('coloring-canvas')));
    await tester.tapAt(rect.topLeft + p * (rect.width / 300));
    await tester.pump();
  }

  Future<void> openChooser(WidgetTester tester) async {
    await tester.tap(find.text('ぬりえ'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('painting every region and finishing files the picture', (
    tester,
  ) async {
    final c = await bootApp(tester, state: GameState()..stage = 1);
    await openChooser(tester);
    expect(find.text('🖍️ どれを ぬる?'), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('choose-coloring-${page.key}')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(ColoringScreen), findsOneWidget);

    // 2ばんめの色を えらんで、ぜんぶの部分を ぬる
    final color = paintPalette[1];
    await tester.tap(find.byKey(ValueKey('swatch-$color')));
    await tester.pump();
    for (var i = 0; i < page.regions.length; i++) {
      await tapCanvas(tester, pointIn(i));
    }
    await tester.tap(find.text('できた!'));
    await tester.pump();
    expect(find.text('じょうずに ぬれたね!'), findsWidgets);
    // 絵が消えたように見えないよう、行き先を知らせる
    expect(find.text('🖼️ アルバムに はいったよ!'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1)); // 画面が閉じる演出を流す

    expect(find.byType(ColoringScreen), findsNothing);
    final work = c.album.pictures.single;
    expect(work.pageKey, page.key);
    expect(work.colors, everyElement(color));
    expect(c.state.xp, 4);
    await drainTimers(tester);
  });

  testWidgets('undo takes back the last fill; an empty picture is not saved', (
    tester,
  ) async {
    final c = stage1Controller();
    await pumpScreen(tester, ColoringScreen(controller: c, page: page));
    await tapCanvas(tester, pointIn(0));
    await tester.tap(find.text('もどす'));
    await tester.pump();
    await tester.tap(find.text('できた!'));
    await tester.pump();
    expect(c.album.pictures, isEmpty);
    expect(c.state.xp, 0);
  });

  testWidgets('the egg stage can color too', (tester) async {
    final c = await bootApp(tester, state: GameState());
    await openChooser(tester);
    await tester.tap(find.byKey(ValueKey('choose-coloring-${page.key}')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tapCanvas(tester, pointIn(0));
    await tester.tap(find.text('できた!'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.album.pictures, hasLength(1));
    expect(c.state.xp, 0, reason: 'ぬりかけには ごほうびは つかない');
    await drainTimers(tester);
  });

  testWidgets('a picture from the album can be hung on the home screen', (
    tester,
  ) async {
    ColoringWork work(int color, int at) => ColoringWork(
      pageKey: page.key,
      colors: List.filled(page.regions.length, color),
      savedAtMs: at,
    );
    final album = Album()
      ..addPicture(work(paintPalette[0], 1))
      ..addPicture(work(paintPalette[4], 2));
    final c = await bootApp(
      tester,
      state: GameState()..stage = 1,
      album: album,
    );
    expect(find.byType(FramedPicture), findsNothing);

    await tester.tap(find.text('🖼️'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('album-tab-pictures')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('picture-1')));
    await tester.pump();
    expect(find.text('🖼️ かざる'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('picture-frame')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(c.state.framed!.colors.first, paintPalette[0]);
    expect(find.byType(FramedPicture), findsOneWidget);
    expect(find.text('🖼️ さくひん アルバム'), findsNothing);

    // もういちど ひらくと、かざってある絵は「はずす」に なる
    await tester.tap(find.text('🖼️'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('album-tab-pictures')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('picture-1')));
    await tester.pump();
    await tester.tap(find.text('かざりを はずす'));
    await tester.pump();
    expect(c.state.framed, isNull);
    await tester.tap(find.text('とじる'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(FramedPicture), findsNothing);
    await drainTimers(tester);
  });

  testWidgets('throwing a picture away needs a second tap', (tester) async {
    final album = Album()
      ..addPicture(
        ColoringWork(
          pageKey: page.key,
          colors: List.filled(page.regions.length, paintPalette[0]),
          savedAtMs: 1,
        ),
      );
    final c = await bootApp(
      tester,
      state: GameState()..stage = 1,
      album: album,
    );
    await tester.tap(find.text('🖼️'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('album-tab-pictures')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('picture-0')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('picture-delete')));
    await tester.pump();
    expect(c.album.pictures, hasLength(1));
    await tester.tap(find.byKey(const ValueKey('picture-delete')));
    await tester.pump();
    expect(c.album.pictures, isEmpty);
    expect(find.textContaining('まだ ぬりえが ないよ'), findsOneWidget);
    await tester.tap(find.text('とじる'));
    await drainTimers(tester);
  });
}
