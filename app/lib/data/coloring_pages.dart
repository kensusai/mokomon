/// ぬりえの絵(docs/game-design.md §16)。300x300 の座標系。
///
/// 1まいの絵は「ぬれる部分」の集まりでできている。部分は閉じた形で、
/// 奥から手前の順に並べる(手前の部分が奥の部分を隠す)。線でくぎった中を
/// タップで塗る方式なので、はみ出さず、保存するのは部分ごとの色だけで済む。
library;

import 'dart:math';
import 'dart:ui';

/// ぬりえの絵1まい。
class ColoringPage {
  /// 保存データで絵を指す名前。変えると、保存ずみの絵が開けなくなる。
  final String key;

  /// 画面に出す名前(ひらがな・カタカナ)。
  final String name;

  /// ぬれる部分。奥から手前の順。
  final List<Path> regions;

  /// ぬれない線(口・まゆげなど)。輪郭と同じ色でなぞるだけ。
  final List<Path> lines;

  /// ぬれない黒い点(ひとみなど)。
  final List<Path> dots;

  /// この数だけバッジを集めると ぬれるようになる(docs/game-design.md §17)。
  /// 0 なら さいしょから ぬれる。
  final int unlockBadges;

  const ColoringPage({
    required this.key,
    required this.name,
    required this.regions,
    this.lines = const [],
    this.dots = const [],
    this.unlockBadges = 0,
  });

  /// バッジを [badgeCount] こ持っているとき、この絵をぬれるか。
  bool isUnlocked(int badgeCount) => badgeCount >= unlockBadges;

  /// [point](300x300 の座標)にある、いちばん手前の部分の番号。
  /// どの部分でもなければ null。
  int? regionAt(Offset point) {
    for (var i = regions.length - 1; i >= 0; i--) {
      if (regions[i].contains(point)) return i;
    }
    return null;
  }
}

/// [key] の絵。無ければ null(絵を消した・名前を変えた版の保存データ)。
ColoringPage? coloringPageByKey(String key) {
  for (final page in coloringPages) {
    if (page.key == key) return page;
  }
  return null;
}

Path _oval(double cx, double cy, double rx, double ry) => Path()
  ..addOval(
    Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2),
  );

Path _circle(double cx, double cy, double r) => _oval(cx, cy, r, r);

Path _box(
  double left,
  double top,
  double width,
  double height,
  double radius,
) => Path()
  ..addRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(left, top, width, height),
      Radius.circular(radius),
    ),
  );

/// 点をつないだ多角形(x, y の並び)。
Path _poly(List<double> xy) {
  final path = Path()..moveTo(xy[0], xy[1]);
  for (var i = 2; i < xy.length; i += 2) {
    path.lineTo(xy[i], xy[i + 1]);
  }
  return path..close();
}

/// 2点をむすぶ、たわんだ線。[bend] が正なら下へ、負なら上へふくらむ。
Path _curve(double x1, double y1, double x2, double y2, double bend) => Path()
  ..moveTo(x1, y1)
  ..quadraticBezierTo((x1 + x2) / 2, (y1 + y2) / 2 + bend, x2, y2);

/// ぬりえの絵の一覧。こどもFB「ちょっと へんな かおの いきものとか、
/// おもしろいもの」に合わせた8まいと、バッジを集めると開く ひみつの3まい。
final List<ColoringPage> coloringPages = [
  // ---------- ひとつめモンスター ----------
  ColoringPage(
    key: 'hitotsume',
    name: 'ひとつめ モンスター',
    regions: [
      _poly([98, 82, 72, 18, 128, 62]), // つの(ひだり)
      _poly([202, 82, 228, 18, 172, 62]), // つの(みぎ)
      _oval(46, 182, 18, 36), // うで(ひだり)
      _oval(254, 182, 18, 36), // うで(みぎ)
      _oval(110, 270, 32, 15), // あし(ひだり)
      _oval(190, 270, 32, 15), // あし(みぎ)
      _oval(150, 165, 96, 102), // からだ
      _circle(150, 122, 44), // めだま
      _circle(150, 122, 21), // くろめの まわり
      _box(134, 190, 32, 44, 16), // べろ
    ],
    lines: [
      _curve(104, 186, 196, 186, 22), // くち
      _curve(112, 70, 188, 62, -14), // まゆげ
      _curve(150, 196, 150, 222, 0), // べろの すじ
    ],
    dots: [_circle(154, 126, 9)],
  ),

  // ---------- ベロだし おばけ ----------
  ColoringPage(
    key: 'obake',
    name: 'ベロだし おばけ',
    regions: [
      Path()
        ..moveTo(58, 262)
        ..lineTo(58, 150)
        ..arcToPoint(const Offset(242, 150), radius: const Radius.circular(92))
        ..lineTo(242, 262)
        ..quadraticBezierTo(219, 228, 196, 262)
        ..quadraticBezierTo(173, 228, 150, 262)
        ..quadraticBezierTo(127, 228, 104, 262)
        ..quadraticBezierTo(81, 228, 58, 262)
        ..close(), // からだ
      _poly([150, 6, 112, 70, 188, 70]), // ぼうし
      _box(104, 62, 92, 16, 8), // ぼうしの ふち
      _circle(150, 10, 10), // ぼんぼん
      _oval(112, 132, 24, 30), // め(ひだり・おおきい)
      _oval(188, 128, 16, 20), // め(みぎ・ちいさい)
      _circle(84, 178, 14), // ほっぺ(ひだり)
      _circle(216, 178, 14), // ほっぺ(みぎ)
      _oval(150, 186, 36, 24), // くち
      _oval(150, 212, 20, 28), // べろ
    ],
    lines: [_curve(150, 196, 150, 232, 0)],
    dots: [_circle(118, 138, 9), _circle(184, 124, 6)],
  ),

  // ---------- たこちゅー ----------
  ColoringPage(
    key: 'tako',
    name: 'たこちゅー',
    regions: [
      _oval(66, 228, 22, 46), // あし1
      _oval(122, 242, 21, 48), // あし2
      _oval(178, 242, 21, 48), // あし3
      _oval(234, 228, 22, 46), // あし4
      _oval(150, 118, 94, 86), // あたま
      _box(58, 52, 184, 26, 12), // はちまき
      _poly([236, 58, 282, 34, 276, 70]), // はちまきの はし
      _circle(92, 146, 14), // ほっぺ(ひだり)
      _circle(208, 146, 14), // ほっぺ(みぎ)
      _circle(118, 112, 18), // め(ひだり)
      _circle(182, 112, 18), // め(みぎ)
      _circle(150, 160, 22), // くち(そと)
      _circle(150, 160, 10), // くち(なか)
    ],
    lines: [
      _curve(100, 88, 132, 92, -6), // まゆげ(ひだり)
      _curve(168, 92, 200, 88, -6), // まゆげ(みぎ)
    ],
    dots: [_circle(122, 114, 7), _circle(178, 114, 7)],
  ),

  // ---------- がたがた ロボ ----------
  ColoringPage(
    key: 'robo',
    name: 'がたがた ロボ',
    regions: [
      _box(144, 26, 12, 32, 4), // アンテナ
      _circle(150, 20, 13), // アンテナの たま
      _box(26, 170, 34, 74, 15), // うで(ひだり)
      _box(240, 170, 34, 74, 15), // うで(みぎ)
      _box(88, 252, 50, 30, 9), // あし(ひだり)
      _box(162, 252, 50, 30, 9), // あし(みぎ)
      _box(68, 158, 164, 100, 18), // からだ
      _box(106, 178, 88, 56, 9), // おなかの パネル
      _circle(128, 206, 12), // ボタン(ひだり)
      _circle(172, 206, 12), // ボタン(みぎ)
      _box(82, 54, 136, 98, 20), // あたま
      _circle(122, 92, 22), // め(ひだり・まる)
      _box(160, 76, 40, 32, 7), // め(みぎ・しかく)
      _box(112, 122, 76, 18, 5), // くち
    ],
    lines: [
      _curve(131, 122, 131, 140, 0),
      _curve(150, 122, 150, 140, 0),
      _curve(169, 122, 169, 140, 0),
    ],
    dots: [_circle(126, 96, 8), _circle(184, 90, 6)],
  ),

  // ---------- みつめ うちゅうじん ----------
  ColoringPage(
    key: 'uchujin',
    name: 'みつめ うちゅうじん',
    regions: [
      _circle(92, 22, 13), // アンテナの たま(ひだり)
      _circle(208, 22, 13), // アンテナの たま(みぎ)
      _oval(92, 232, 24, 11), // うで(ひだり)
      _oval(208, 232, 24, 11), // うで(みぎ)
      _oval(130, 276, 20, 11), // あし(ひだり)
      _oval(170, 276, 20, 11), // あし(みぎ)
      _box(114, 204, 72, 66, 22), // からだ
      _oval(150, 118, 88, 96), // あたま
      _oval(102, 104, 21, 27), // め(ひだり)
      _oval(150, 86, 21, 27), // め(まんなか)
      _oval(198, 104, 21, 27), // め(みぎ)
      Path()
        ..moveTo(106, 152)
        ..quadraticBezierTo(150, 206, 194, 152)
        ..close(), // くち
    ],
    lines: [
      _curve(98, 34, 112, 62, 0), // アンテナ(ひだり)
      _curve(202, 34, 188, 62, 0), // アンテナ(みぎ)
    ],
    dots: [_circle(97, 108, 8), _circle(150, 80, 8), _circle(204, 108, 8)],
  ),

  // ---------- かおつき バーガー ----------
  ColoringPage(
    key: 'burger',
    name: 'かおつき バーガー',
    regions: [
      _oval(112, 256, 13, 24), // あし(ひだり)
      _oval(188, 256, 13, 24), // あし(みぎ)
      _oval(104, 280, 26, 11), // くつ(ひだり)
      _oval(196, 280, 26, 11), // くつ(みぎ)
      _box(46, 196, 208, 46, 22), // したの パン
      _poly([
        52,
        178,
        248,
        178,
        248,
        192,
        206,
        192,
        184,
        218,
        162,
        192,
        52,
        192,
      ]), // チーズ
      _box(48, 150, 204, 32, 15), // おにく
      Path()
        ..moveTo(40, 150)
        ..quadraticBezierTo(60, 122, 80, 150)
        ..quadraticBezierTo(100, 122, 120, 150)
        ..quadraticBezierTo(140, 122, 160, 150)
        ..quadraticBezierTo(180, 122, 200, 150)
        ..quadraticBezierTo(220, 122, 240, 150)
        ..quadraticBezierTo(250, 136, 260, 150)
        ..lineTo(260, 158)
        ..lineTo(40, 158)
        ..close(), // レタス
      Path()
        ..moveTo(44, 138)
        ..arcToPoint(const Offset(256, 138), radius: const Radius.circular(112))
        ..close(), // うえの パン
      _circle(114, 88, 18), // め(ひだり)
      _circle(186, 88, 18), // め(みぎ)
      _oval(150, 172, 19, 26), // べろ
    ],
    lines: [
      _curve(128, 118, 172, 118, 14), // くち
      _curve(86, 104, 98, 98, 0), // ごま
      _curve(143, 72, 157, 72, 0), // ごま
      _curve(202, 98, 214, 104, 0), // ごま
    ],
    dots: [_circle(118, 92, 7), _circle(182, 92, 7)],
  ),

  // ---------- あしつき さかな ----------
  ColoringPage(
    key: 'sakana',
    name: 'あしつき さかな',
    regions: [
      _poly([232, 128, 288, 78, 288, 178]), // しっぽ
      _poly([104, 74, 150, 22, 186, 76]), // せびれ
      _box(108, 186, 16, 62, 7), // あし(ひだり)
      _box(164, 186, 16, 62, 7), // あし(みぎ)
      _oval(104, 254, 28, 13), // くつ(ひだり)
      _oval(160, 254, 28, 13), // くつ(みぎ)
      _oval(142, 130, 104, 68), // からだ
      _oval(156, 164, 62, 22), // おなか
      _circle(96, 108, 24), // め
      _oval(40, 116, 18, 11), // くちびる(うえ)
      _oval(40, 140, 18, 11), // くちびる(した)
    ],
    lines: [
      _curve(136, 92, 136, 150, 0), // えら
      _curve(176, 104, 196, 104, 10), // うろこ
      _curve(186, 128, 206, 128, 10), // うろこ
    ],
    dots: [_circle(90, 112, 9)],
  ),

  // ---------- はみがき かいじゅう ----------
  ColoringPage(
    key: 'kaiju',
    name: 'はみがき かいじゅう',
    regions: [
      _poly([222, 214, 292, 250, 222, 258]), // しっぽ
      _poly([112, 44, 126, 6, 142, 38]), // とげ1
      _poly([136, 36, 150, 0, 164, 36]), // とげ2
      _poly([158, 38, 174, 6, 188, 44]), // とげ3
      _oval(62, 164, 15, 32), // うで(ひだり)
      _oval(238, 164, 15, 32), // うで(みぎ)
      _oval(108, 268, 36, 15), // あし(ひだり)
      _oval(192, 268, 36, 15), // あし(みぎ)
      _oval(150, 180, 84, 92), // からだ
      _oval(150, 204, 46, 58), // おなか
      _oval(150, 88, 74, 58), // あたま
      _circle(118, 64, 16), // め(ひだり)
      _circle(182, 64, 16), // め(みぎ)
      _box(98, 96, 104, 34, 14), // くち
    ],
    lines: [
      // は(ぎざぎざ)
      Path()
        ..moveTo(104, 104)
        ..lineTo(116, 122)
        ..lineTo(128, 104)
        ..lineTo(140, 122)
        ..lineTo(152, 104)
        ..lineTo(164, 122)
        ..lineTo(176, 104)
        ..lineTo(188, 122)
        ..lineTo(196, 108),
    ],
    dots: [_circle(122, 68, 7), _circle(178, 68, 7)],
  ),
  ..._secretPages(),
];

/// ひみつの絵(バッジ 5 / 10 / 15 こで開く)。[coloringPages] の末尾に入る。
List<ColoringPage> _secretPages() => [
  // ---------- おうさま モンスター ----------
  ColoringPage(
    key: 'ousama',
    name: 'おうさま モンスター',
    unlockBadges: 5,
    regions: [
      _poly([62, 150, 238, 150, 276, 272, 24, 272]), // マント
      _oval(114, 268, 28, 13), // あし(ひだり)
      _oval(186, 268, 28, 13), // あし(みぎ)
      _oval(150, 178, 84, 88), // からだ
      _oval(150, 214, 44, 36), // おなか
      _circle(96, 184, 11), // ほっぺ(ひだり)
      _circle(204, 184, 11), // ほっぺ(みぎ)
      _circle(122, 152, 17), // め(ひだり)
      _circle(178, 152, 17), // め(みぎ)
      _poly([
        94,
        98,
        94,
        40,
        122,
        70,
        150,
        28,
        178,
        70,
        206,
        40,
        206,
        98,
      ]), // かんむり
      _circle(150, 76, 10), // ほうせき
    ],
    lines: [_curve(132, 184, 168, 184, 14)],
    dots: [_circle(124, 154, 7), _circle(176, 154, 7)],
  ),

  // ---------- ねこの UFO ----------
  ColoringPage(
    key: 'ufo',
    name: 'ねこの UFO',
    unlockBadges: 10,
    regions: [
      _poly([108, 192, 192, 192, 252, 292, 48, 292]), // ひかり
      Path()
        ..moveTo(78, 152)
        ..arcToPoint(const Offset(222, 152), radius: const Radius.circular(72))
        ..close(), // まど
      _poly([120, 102, 116, 64, 144, 90]), // みみ(ひだり)
      _poly([180, 102, 184, 64, 156, 90]), // みみ(みぎ)
      _oval(150, 116, 38, 30), // ねこの かお
      _oval(150, 172, 126, 38), // きたい
      _circle(72, 172, 13), // ライト(ひだり)
      _circle(150, 188, 13), // ライト(まんなか)
      _circle(228, 172, 13), // ライト(みぎ)
    ],
    lines: [
      _curve(104, 118, 126, 116, 0), // ひげ
      _curve(174, 116, 196, 118, 0), // ひげ
      _curve(140, 124, 160, 124, 7), // くち
    ],
    dots: [_circle(137, 110, 5), _circle(163, 110, 5)],
  ),

  // ---------- おこりんぼ おにぎり ----------
  ColoringPage(
    key: 'onigiri',
    name: 'おこりんぼ おにぎり',
    unlockBadges: 15,
    regions: [
      _oval(46, 186, 16, 32), // うで(ひだり)
      _oval(254, 186, 16, 32), // うで(みぎ)
      _box(110, 238, 18, 42, 8), // あし(ひだり)
      _box(172, 238, 18, 42, 8), // あし(みぎ)
      _oval(108, 284, 26, 10), // くつ(ひだり)
      _oval(182, 284, 26, 10), // くつ(みぎ)
      Path()
        ..moveTo(150, 34)
        ..cubicTo(182, 34, 252, 168, 252, 204)
        ..cubicTo(252, 242, 220, 252, 150, 252)
        ..cubicTo(80, 252, 48, 242, 48, 204)
        ..cubicTo(48, 168, 118, 34, 150, 34)
        ..close(), // ごはん
      _box(104, 190, 92, 62, 9), // のり
      _circle(90, 168, 12), // ほっぺ(ひだり)
      _circle(210, 168, 12), // ほっぺ(みぎ)
      _circle(122, 132, 16), // め(ひだり)
      _circle(178, 132, 16), // め(みぎ)
      _circle(150, 74, 13), // うめぼし
    ],
    lines: [
      _curve(102, 106, 140, 120, 0), // まゆげ(ひだり)
      _curve(198, 106, 160, 120, 0), // まゆげ(みぎ)
      _curve(134, 172, 166, 172, -10), // への字ぐち
    ],
    dots: [_circle(125, 136, 6), _circle(175, 136, 6)],
  ),
];

/// 絵を [seed] できまる色でぜんぶ塗ったときの、部分ごとの色(開発用プレビュー・
/// テスト用)。[palette] から順にえらぶ。
List<int> sampleColoring(ColoringPage page, List<int> palette, int seed) {
  final rng = Random(seed);
  return [for (final _ in page.regions) palette[rng.nextInt(palette.length)]];
}
