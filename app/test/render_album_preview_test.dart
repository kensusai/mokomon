// 開発用プレビュー: さくひんアルバムの画面を PNG に書き出して目視確認する。
// MOKOMON_PREVIEW_DIR が未設定ならスキップされる(CIでは走らない)。
// テスト環境には絵文字フォントが無いので、絵文字は四角で出る(配置の確認用)。
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokomon/data/species.dart';
import 'package:mokomon/models/album.dart';
import 'package:mokomon/models/game_state.dart';
import 'package:mokomon/widgets/creature_painter.dart';

import 'helpers.dart';

/// 体の形の中に色の帯と丸を描いた、見分けのつく模様(300x300 の PNG)。
Future<String> _samplePattern(int species, int stage, int seed) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, 300, 300));
  canvas.clipPath(CreaturePainter.bodyPathFor(species, stage));
  final colors = [
    const Color(0xFFFF6EA6),
    const Color(0xFF54B9FF),
    const Color(0xFFFFC24B),
    const Color(0xFF8A78F5),
  ];
  for (var i = 0; i < 6; i++) {
    canvas.drawRect(
      Rect.fromLTWH(0, 60.0 + i * 40, 300, 18),
      Paint()..color = colors[(i + seed) % colors.length],
    );
  }
  canvas.drawCircle(
    Offset(110.0 + seed * 12, 170),
    26,
    Paint()..color = colors[(seed + 2) % colors.length],
  );
  final image = await recorder.endRecording().toImage(300, 300);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return base64Encode(bytes!.buffer.asUint8List());
}

void main() {
  final dir = Platform.environment['MOKOMON_PREVIEW_DIR'];

  testWidgets('render album dialog', (tester) async {
    if (dir == null) {
      markTestSkipped('MOKOMON_PREVIEW_DIR not set');
      return;
    }
    await loadAppFont();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    addTearDown(tester.view.reset);

    final album = Album();
    await tester.runAsync(() async {
      for (var n = 0; n < 8; n++) {
        final species = n % speciesList.length;
        final stage = 1 + n % kingStage;
        album.add(
          AlbumEntry(
            pattern: await _samplePattern(species, stage, n),
            species: species,
            stage: stage,
            color: speciesList[species].color.toARGB32(),
            savedAtMs: n,
          ),
        );
      }
    });
    await bootApp(tester, state: GameState()..stage = 2, album: album);
    await tester.tap(find.text('🖼️'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    // 模様のデコード(実 async)を待つ
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    await tester.tap(find.byKey(const ValueKey('album-1')));
    await tester.pump();

    // ダイアログは別のレイヤーに乗るので、画面全体(ルートのレイヤー)を写す
    final view = tester.binding.renderViews.first;
    final layer = view.debugLayer! as OffsetLayer;
    await tester.runAsync(() async {
      final image = await layer.toImage(Offset.zero & view.size, pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      File('$dir/album.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    await drainTimers(tester);
  });
}
