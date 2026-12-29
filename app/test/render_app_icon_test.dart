// 開発用: アプリアイコンの元絵をゲーム内の描画コードから書き出す。
// 各プラットフォームへの配置は tool/gen_icons.sh が行う。
// MOKOMON_PREVIEW_DIR が未設定ならスキップされる(CIでは走らない)。
//
// 書き出すのは3枚(どれも 1024px):
//   app_icon.png             全面の絵(Web / iOS / macOS / Android 7 以前)。アルファなし
//   app_icon_background.png  Android の adaptive icon の背景レイヤー。アルファなし
//   app_icon_foreground.png  同 前景レイヤー(いきものだけ・背景は透明)
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mokomon/data/backgrounds.dart';
import 'package:mokomon/widgets/creature_painter.dart';

const _size = 1024.0;
const _rect = Rect.fromLTWH(0, 0, _size, _size);

/// Android の adaptive icon は 108dp のレイヤーの中央 72dp だけが見える
/// (残りは端末ごとの形で切り抜かれ、視差の動きに使われる)。全面の絵を
/// そのまま中央 72dp に収めると、ほかのプラットフォームと同じ見た目になる。
const _adaptiveScale = 72 / 108;

/// 背景: 既定テーマ「そら」のグラデーション(ホーム画面と同じ色)と雲2つ。
/// [scale] は絵を中央に寄せる倍率。グラデーションは常に全面に塗る。
void _paintSky(Canvas canvas, {double scale = 1}) {
  final sora = bgThemes.first;
  canvas.drawRect(
    _rect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [sora.top, sora.bottom],
      ).createShader(_rect),
  );
  _centered(canvas, scale, () {
    // 雲(ホーム背景の装飾と同じ白い丸の重なり)
    final cloud = Paint()..color = Colors.white;
    for (final (cx, cy, r) in [(190.0, 250.0, 70.0), (840.0, 330.0, 55.0)]) {
      canvas.drawCircle(Offset(cx, cy), r, cloud);
      canvas.drawCircle(Offset(cx - r * 0.9, cy + r * 0.3), r * 0.7, cloud);
      canvas.drawCircle(Offset(cx + r * 0.9, cy + r * 0.3), r * 0.7, cloud);
    }
  });
}

/// 主役: ゲーム名の由来「もこもん」(moko ステージ2)。
/// maskable の安全域(中央80%)に収まるよう 72% の大きさで中央に置く。
void _paintCreature(Canvas canvas, {double scale = 1}) {
  _centered(canvas, scale, () {
    const creature = _size * 0.72;
    canvas.translate((_size - creature) / 2, (_size - creature) / 2 + 30);
    canvas.scale(creature / 300);
    CreaturePainter(
      speciesIndex: 0,
      stage: 2,
      sad: false,
    ).paint(canvas, const Size(300, 300));
  });
}

/// [paint] の絵を、キャンバスの中心に向けて [scale] 倍に縮めて描く。
void _centered(Canvas canvas, double scale, VoidCallback paint) {
  canvas.save();
  canvas.translate(_size / 2, _size / 2);
  canvas.scale(scale);
  canvas.translate(-_size / 2, -_size / 2);
  paint();
  canvas.restore();
}

Future<ui.Image> _render(void Function(Canvas) paint) {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder, _rect));
  return recorder.endRecording().toImage(_size.toInt(), _size.toInt());
}

/// アルファつきの PNG(dart:ui の標準の書き出し)。
Future<Uint8List> _pngWithAlpha(ui.Image image) async {
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  return bytes!.buffer.asUint8List();
}

/// アルファなし(RGB 8bit)の PNG。
///
/// App Store Connect はアルファチャンネルのある 1024px アイコンを受け付けない
/// (docs/review-findings.md #116)。dart:ui の PNG 書き出しは必ず RGBA に
/// なるので、不透明な絵はここで RGB に詰め直す(フィルタなし+zlib)。
Future<Uint8List> _pngWithoutAlpha(ui.Image image) async {
  final rgba = (await image.toByteData(
    format: ui.ImageByteFormat.rawRgba,
  ))!.buffer.asUint8List();
  final w = image.width, h = image.height;
  final raw = Uint8List(h * (1 + w * 3));
  var o = 0;
  for (var y = 0; y < h; y++) {
    raw[o++] = 0; // この行はフィルタなし
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      raw[o++] = rgba[i];
      raw[o++] = rgba[i + 1];
      raw[o++] = rgba[i + 2];
    }
  }
  final header = ByteData(13)
    ..setUint32(0, w)
    ..setUint32(4, h)
    ..setUint8(8, 8) // bit depth
    ..setUint8(9, 2); // color type 2 = RGB(アルファなし)
  return Uint8List.fromList([
    ...const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A],
    ..._pngChunk('IHDR', header.buffer.asUint8List()),
    ..._pngChunk('IDAT', zlib.encode(raw)),
    ..._pngChunk('IEND', const []),
  ]);
}

List<int> _pngChunk(String type, List<int> data) {
  final body = [...type.codeUnits, ...data];
  final head = ByteData(4)..setUint32(0, data.length);
  final tail = ByteData(4)..setUint32(0, _crc32(body));
  return [...head.buffer.asUint8List(), ...body, ...tail.buffer.asUint8List()];
}

int _crc32(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final b in bytes) {
    crc ^= b;
    for (var k = 0; k < 8; k++) {
      crc = crc.isOdd ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}

void main() {
  final dir = Platform.environment['MOKOMON_PREVIEW_DIR'];

  test('render app icon', () async {
    if (dir == null) {
      markTestSkipped('MOKOMON_PREVIEW_DIR not set');
      return;
    }
    final full = await _render((canvas) {
      _paintSky(canvas);
      _paintCreature(canvas);
    });
    final background = await _render(
      (canvas) => _paintSky(canvas, scale: _adaptiveScale),
    );
    final foreground = await _render(
      (canvas) => _paintCreature(canvas, scale: _adaptiveScale),
    );

    File('$dir/app_icon.png').writeAsBytesSync(await _pngWithoutAlpha(full));
    File(
      '$dir/app_icon_background.png',
    ).writeAsBytesSync(await _pngWithoutAlpha(background));
    File(
      '$dir/app_icon_foreground.png',
    ).writeAsBytesSync(await _pngWithAlpha(foreground));
  });
}
