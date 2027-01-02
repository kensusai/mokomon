// 開発用プレビュー: なぞってかこうの形を一覧で PNG に書き出して目視確認する。
// ひらがなは、アプリのフォントの字(うすい灰色)の上に「書く線」(ピンク)と
// 書きはじめ(みどりの丸)を重ねる。線が字からずれていないかを見るため。
// MOKOMON_PREVIEW_DIR が未設定ならスキップされる(CIでは走らない)。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:mokomon/logic/trace_game.dart';
import 'package:mokomon/screens/trace_screen.dart';

import 'helpers.dart';

void main() {
  final dir = Platform.environment['MOKOMON_PREVIEW_DIR'];

  test('render trace shapes sheet', () async {
    if (dir == null) {
      markTestSkipped('MOKOMON_PREVIEW_DIR not set');
      return;
    }
    await loadAppFont();
    const cell = 300.0;
    const cols = 4;
    final rows = (TraceShape.values.length / cols).ceil();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, cell * cols, cell * rows),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, 0, cell * cols, cell * rows),
      Paint()..color = Colors.white,
    );
    for (var i = 0; i < TraceShape.values.length; i++) {
      final shape = TraceShape.values[i];
      canvas.save();
      canvas.translate((i % cols) * cell, (i ~/ cols) * cell);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, cell, cell),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0xFFDDDDDD),
      );
      final kana = shape.glyph;
      if (kana != null) {
        final glyph = TextPainter(
          text: TextSpan(
            text: kana,
            style: const TextStyle(
              fontFamily: 'MPLUSRounded1c',
              fontWeight: FontWeight.w700,
              fontSize: 250,
              color: Color(0xFFD8DCE6),
              height: 1,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        glyph.paint(
          canvas,
          // 線は字に合わせたあと 25 下げてあるので、字も同じだけ下げて重ねる
          Offset(
            (cell - glyph.width) / 2,
            (cell - glyph.height) / 2 +
                (shape.kind == TraceKind.hiragana ? 25 : 0),
          ),
        );
        glyph.dispose();
      }
      canvas.drawPath(
        traceShapePath(shape),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = const Color(0xFFFF6EA6),
      );
      // 書きはじめ(2画めは うすい色)
      final starts = traceStrokeStarts(shape);
      for (var k = 0; k < starts.length; k++) {
        canvas.drawCircle(
          starts[k],
          12,
          Paint()..color = Color(k == 0 ? 0xFF34C98E : 0xFF9BE3C4),
        );
      }
      canvas.restore();
    }
    final image = await recorder.endRecording().toImage(
      (cell * cols).toInt(),
      (cell * rows).toInt(),
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/trace_sheet.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });

  testWidgets('render trace screen with a hiragana', (tester) async {
    if (dir == null) {
      markTestSkipped('MOKOMON_PREVIEW_DIR not set');
      return;
    }
    await loadAppFont();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    addTearDown(tester.view.reset);
    await pumpScreen(
      tester,
      TraceScreen(
        controller: stage1Controller(),
        shapes: const [TraceShape.no, TraceShape.circle, TraceShape.star],
      ),
    );
    final view = tester.binding.renderViews.first;
    final layer = view.debugLayer! as OffsetLayer;
    await tester.runAsync(() async {
      final image = await layer.toImage(Offset.zero & view.size, pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      File(
        '$dir/trace_screen.png',
      ).writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  });
}
