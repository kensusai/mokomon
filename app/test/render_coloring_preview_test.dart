// 開発用プレビュー: ぬりえの絵を一覧で PNG に書き出して目視確認する。
// 上の段は塗る前、下の段はでたらめな色で全部塗ったところ。
// MOKOMON_PREVIEW_DIR が未設定ならスキップされる(CIでは走らない)。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokomon/data/coloring_pages.dart';
import 'package:mokomon/widgets/coloring_painter.dart';

const _palette = [
  0xFFFF6EA6,
  0xFFFFAB49,
  0xFFFFD23E,
  0xFF34C98E,
  0xFF54B9FF,
  0xFF9B8CFF,
];

void main() {
  final dir = Platform.environment['MOKOMON_PREVIEW_DIR'];

  test('render coloring pages sheet', () async {
    if (dir == null) {
      markTestSkipped('MOKOMON_PREVIEW_DIR not set');
      return;
    }
    // 4列。絵ごとに「塗る前」と「でたらめな色で全部塗ったところ」を上下に並べる。
    const cell = 300.0;
    const cols = 4;
    final blocks = (coloringPages.length / cols).ceil();
    final width = cell * cols, height = cell * 2 * blocks;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, width, height));
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width, height),
      Paint()..color = const Color(0xFFFFF3E0),
    );
    for (var i = 0; i < coloringPages.length; i++) {
      final page = coloringPages[i];
      for (var row = 0; row < 2; row++) {
        canvas.save();
        canvas.translate((i % cols) * cell, ((i ~/ cols) * 2 + row) * cell);
        ColoringPainter(
          page: page,
          colors: row == 0 ? const [] : sampleColoring(page, _palette, i),
        ).paint(canvas, const Size(cell, cell));
        canvas.restore();
      }
    }
    final image = await recorder.endRecording().toImage(
      width.toInt(),
      height.toInt(),
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File(
      '$dir/coloring_sheet.png',
    ).writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}
