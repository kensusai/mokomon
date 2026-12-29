// 開発用プレビュー: ぬりえまわりの画面を PNG に書き出して目視確認する。
// MOKOMON_PREVIEW_DIR が未設定ならスキップされる(CIでは走らない)。
// テスト環境には絵文字フォントが無いので、絵文字は出ない(配置の確認用)。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokomon/data/badges.dart';
import 'package:mokomon/data/coloring_pages.dart';
import 'package:mokomon/data/palette.dart';
import 'package:mokomon/models/album.dart';
import 'package:mokomon/models/coloring.dart';
import 'package:mokomon/models/game_state.dart';

import 'helpers.dart';

void main() {
  final dir = Platform.environment['MOKOMON_PREVIEW_DIR'];

  testWidgets('render coloring screens', (tester) async {
    if (dir == null) {
      markTestSkipped('MOKOMON_PREVIEW_DIR not set');
      return;
    }
    await loadAppFont();
    tester.view.devicePixelRatio = 1;
    // MOKOMON_PREVIEW_SMALL=1 で、いちばん小さい端末(320x568)の見た目を出す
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

    final album = Album();
    for (var i = 0; i < coloringPages.length; i++) {
      album.addPicture(
        ColoringWork(
          pageKey: coloringPages[i].key,
          colors: sampleColoring(coloringPages[i], paintPalette, i),
          savedAtMs: i,
        ),
      );
    }
    final state = GameState()
      ..stage = 2
      ..badges = {for (final b in badgeDefs.take(7)) b.key}
      ..framed = album.pictures[3];
    await bootApp(tester, state: state, album: album);
    await shot('home');
    await tester.pump(const Duration(milliseconds: 300));
    await shot('home_framed');

    await tester.tap(find.text('🖼️'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('album-tab-pictures')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('picture-1')));
    await tester.pump();
    await shot('album_pictures');
    await tester.tap(find.text('とじる'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    await tester.tap(find.text('ぬりえ'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await shot('paint_chooser');

    // バッジちょう(7こ もっている状態)
    await tester.tap(find.text('とじる'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.byKey(const ValueKey('badge-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('badge-gameAll')));
    await tester.pump();
    await shot('badge_book');
    await tester.tap(find.text('とじる'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('ぬりえ'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final page = coloringPages[1];
    await tester.tap(find.byKey(ValueKey('choose-coloring-${page.key}')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final rect = tester.getRect(find.byKey(const ValueKey('coloring-canvas')));
    await tester.tapAt(rect.center);
    await tester.pump();
    await shot('coloring_screen');
    await drainTimers(tester);
  });
}
