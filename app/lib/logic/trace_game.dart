/// なぞってかこう(docs/game-design.md §5)。
/// 点線の形を指でなぞり、カバー率で星1〜3を獲得する。
library;

import 'dart:math';
import 'dart:ui';

/// 「なぞってかこう」1回でなぞる形の数
const traceShapesPerSession = 3;

/// 「なぞって ひらがな」「なぞって カタカナ」「なぞって すうじ」1回でなぞる字の数
const traceKanaPerSession = 10;

/// なぞるものの種類。あそぶ一覧では、種類ごとに別のゲームになる。
enum TraceKind {
  /// かたち(ほし・ハートなど)。「なぞってかこう」。
  figure,

  /// ひらがな(一筆で書ける字)。「なぞって ひらがな」。
  hiragana,

  /// カタカナ(1〜2画の字)。「なぞって カタカナ」。
  katakana,

  /// すうじ(0〜9)。「なぞって すうじ」。
  digit,
}

/// 判定: ターゲット点から この距離以内に線が通れば「なぞれた」
const traceHitDistance = 26.0;

/// なぞる形。足すときは [traceShapePath] の switch に線を書く
/// (網羅的 switch なので、書き忘れるとコンパイルが通らない)。
///
/// かたち(ほし・ハートなど)は閉じた輪郭、字(ひらがな・カタカナ・すうじ)は
/// 「書く線」(書きはじめから書きおわりまで。2画の字は線が2本)。種類
/// ([TraceKind])ごとに別のゲームで出す(docs/game-design.md §5)。
enum TraceShape {
  star,
  heart,
  circle,
  moon,
  lightning,
  shi(glyph: 'し', word: 'しか', emoji: '🦌'),
  tsu(glyph: 'つ', word: 'つき', emoji: '🌙'),
  ku(glyph: 'く', word: 'くま', emoji: '🐻'),
  he(glyph: 'へ', word: 'へび', emoji: '🐍'),
  no(glyph: 'の', word: 'のみもの', emoji: '🥤'),
  te(glyph: 'て', word: 'て', emoji: '✋'),
  ro(glyph: 'ろ', word: 'ろけっと', emoji: '🚀'),
  n(glyph: 'ん', word: 'ぱん', emoji: '🍞'),
  hi(glyph: 'ひ', word: 'ひこうき', emoji: '✈️'),
  so(glyph: 'そ', word: 'そら', emoji: '☁️'),
  ru(glyph: 'る', word: 'かえる', emoji: '🐸'),
  // ---- カタカナ(1〜2画。まっすぐな線が多い字) ----
  kNo(kind: TraceKind.katakana, glyph: 'ノ', word: 'ノート', emoji: '📓'),
  kFu(kind: TraceKind.katakana, glyph: 'フ', word: 'フライパン', emoji: '🍳'),
  kHe(kind: TraceKind.katakana, glyph: 'ヘ', word: 'ヘリコプター', emoji: '🚁'),
  kRe(kind: TraceKind.katakana, glyph: 'レ', word: 'レモン', emoji: '🍋'),
  kKu(kind: TraceKind.katakana, glyph: 'ク', word: 'クレヨン', emoji: '🖍️'),
  kKo(kind: TraceKind.katakana, glyph: 'コ', word: 'コアラ', emoji: '🐨'),
  kHa(kind: TraceKind.katakana, glyph: 'ハ', word: 'ハート', emoji: '💗'),
  kTo(kind: TraceKind.katakana, glyph: 'ト', word: 'トマト', emoji: '🍅'),
  kI(kind: TraceKind.katakana, glyph: 'イ', word: 'イルカ', emoji: '🐬'),
  kMe(kind: TraceKind.katakana, glyph: 'メ', word: 'メロン', emoji: '🍈'),
  kRi(kind: TraceKind.katakana, glyph: 'リ', word: 'リボン', emoji: '🎀'),
  kRu(kind: TraceKind.katakana, glyph: 'ル', word: 'ボール', emoji: '⚽'),
  // ---- すうじ(ことばは よみかた。絵文字は その数だけ ならべる) ----
  d0(kind: TraceKind.digit, glyph: '0', word: 'れい', emoji: '🍎'),
  d1(kind: TraceKind.digit, glyph: '1', word: 'いち', emoji: '🍎'),
  d2(kind: TraceKind.digit, glyph: '2', word: 'に', emoji: '🍎'),
  d3(kind: TraceKind.digit, glyph: '3', word: 'さん', emoji: '🍎'),
  d4(kind: TraceKind.digit, glyph: '4', word: 'よん', emoji: '🍎'),
  d5(kind: TraceKind.digit, glyph: '5', word: 'ご', emoji: '🍎'),
  d6(kind: TraceKind.digit, glyph: '6', word: 'ろく', emoji: '🍎'),
  d7(kind: TraceKind.digit, glyph: '7', word: 'なな', emoji: '🍎'),
  d8(kind: TraceKind.digit, glyph: '8', word: 'はち', emoji: '🍎'),
  d9(kind: TraceKind.digit, glyph: '9', word: 'きゅう', emoji: '🍎');

  const TraceShape({TraceKind? kind, this.glyph, this.word, this.emoji})
    : kind = kind ?? (glyph == null ? TraceKind.figure : TraceKind.hiragana);

  final TraceKind kind;

  /// なぞる字(ひらがな・カタカナ・すうじ)。かたちは null。
  final String? glyph;

  /// その字が入ることば(すうじは よみかた)と絵文字。かたちは null。
  final String? word;
  final String? emoji;

  /// 字(かたちでないもの)。書きはじめの丸と、ことばのヒントが付く。
  bool get isGlyph => glyph != null;

  /// 字にそえる ひとこと。かたちは空。
  /// 例: 🦌 しかの「し」 / 🍎🍎🍎 さん
  String get hint {
    final g = glyph;
    if (g == null) return '';
    if (kind != TraceKind.digit) return '$emoji $wordの「$g」';
    final n = int.parse(g);
    return n == 0 ? '$word(なにも ない)' : '${emoji! * n} $word';
  }

  /// [kind] の形ぜんぶ(定義した順)。
  static List<TraceShape> ofKind(TraceKind kind) => [
    for (final s in values)
      if (s.kind == kind) s,
  ];

  /// かたち。
  static List<TraceShape> get figures => ofKind(TraceKind.figure);

  /// ひらがな(バッジ「なぞり めいじん」が数える字)。
  static List<TraceShape> get kanas => ofKind(TraceKind.hiragana);
}

/// 形の定義(300x300座標系)。字は書きはじめから書きおわりまでの線
/// (閉じない)で、線の向きと並びが書き順になる。2画の字は線が2本。
Path traceShapePath(TraceShape shape) {
  final path = _shapePath(shape);
  // ひらがなの線は、フォントの字に重ねて合わせた座標(字が上に寄っている)。
  // キャンバスのまんなかに来るよう下げる。
  return shape.kind == TraceKind.hiragana
      ? path.shift(const Offset(0, 25))
      : path;
}

/// 1画ごとの書きはじめの点(書き順)。かたちは空。
List<Offset> traceStrokeStarts(TraceShape shape) => [
  if (shape.isGlyph)
    for (final m in traceShapePath(shape).computeMetrics())
      m.getTangentForOffset(0)!.position,
];

Path _shapePath(TraceShape shape) {
  switch (shape) {
    case TraceShape.star:
      final path = Path();
      for (var i = 0; i < 10; i++) {
        final r = i.isEven ? 110.0 : 48.0;
        final a = -pi / 2 + i * pi / 5;
        final p = Offset(150 + r * cos(a), 158 + r * sin(a));
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      return path..close();
    case TraceShape.heart:
      return Path()
        ..moveTo(150, 250)
        ..cubicTo(60, 185, 30, 120, 55, 75)
        ..cubicTo(80, 30, 140, 40, 150, 95)
        ..cubicTo(160, 40, 220, 30, 245, 75)
        ..cubicTo(270, 120, 240, 185, 150, 250)
        ..close();
    case TraceShape.moon:
      return Path()
        ..moveTo(190, 40)
        ..arcToPoint(
          const Offset(190, 260),
          radius: const Radius.circular(115),
          clockwise: false,
        )
        ..arcToPoint(
          const Offset(190, 40),
          radius: const Radius.circular(150),
          clockwise: true,
        )
        ..close();
    case TraceShape.lightning:
      return Path()
        ..moveTo(170, 30)
        ..lineTo(95, 165)
        ..lineTo(145, 165)
        ..lineTo(120, 270)
        ..lineTo(205, 130)
        ..lineTo(155, 130)
        ..close();
    case TraceShape.circle:
      return Path()
        ..addOval(Rect.fromCircle(center: const Offset(150, 150), radius: 105));
    // ---- ひらがな(書きはじめ → 書きおわり の一筆。閉じない) ----
    case TraceShape.shi:
      return Path()
        ..moveTo(90, 35)
        ..cubicTo(86, 90, 84, 160, 92, 190)
        ..cubicTo(100, 222, 135, 222, 160, 212)
        ..cubicTo(195, 198, 218, 170, 232, 140);
    case TraceShape.tsu:
      return Path()
        ..moveTo(60, 68)
        ..cubicTo(110, 55, 175, 40, 215, 60)
        ..cubicTo(255, 85, 250, 150, 205, 180)
        ..cubicTo(175, 198, 135, 200, 102, 200);
    case TraceShape.ku:
      return Path()
        ..moveTo(192, 30)
        ..lineTo(66, 112)
        ..lineTo(198, 214);
    case TraceShape.he:
      return Path()
        ..moveTo(48, 150)
        ..lineTo(125, 72)
        ..lineTo(250, 176);
    case TraceShape.no:
      return Path()
        ..moveTo(155, 48)
        ..cubicTo(148, 110, 125, 175, 98, 198)
        ..cubicTo(72, 205, 48, 165, 52, 130)
        ..cubicTo(58, 75, 110, 36, 165, 38)
        ..cubicTo(220, 40, 258, 90, 252, 140)
        ..cubicTo(246, 180, 215, 205, 185, 200);
    case TraceShape.te:
      return Path()
        ..moveTo(58, 52)
        ..lineTo(242, 44)
        ..cubicTo(170, 70, 112, 105, 110, 150)
        ..cubicTo(110, 195, 160, 208, 220, 204);
    case TraceShape.ro:
      return Path()
        ..moveTo(78, 42)
        ..lineTo(208, 42)
        ..lineTo(65, 132)
        ..cubicTo(120, 100, 235, 95, 238, 150)
        ..cubicTo(240, 195, 160, 212, 100, 204);
    case TraceShape.n:
      return Path()
        ..moveTo(128, 30)
        ..lineTo(62, 205)
        ..cubicTo(90, 140, 130, 100, 160, 112)
        ..cubicTo(185, 125, 175, 190, 205, 195)
        ..cubicTo(225, 198, 238, 175, 246, 152);
    case TraceShape.hi:
      return Path()
        ..moveTo(55, 42)
        ..lineTo(128, 42)
        ..cubicTo(85, 75, 55, 130, 75, 175)
        ..cubicTo(98, 228, 165, 228, 183, 150)
        ..cubicTo(190, 115, 192, 75, 192, 40)
        ..cubicTo(205, 55, 230, 80, 252, 97);
    case TraceShape.so:
      return Path()
        ..moveTo(90, 38)
        ..lineTo(200, 38)
        ..lineTo(55, 120)
        ..lineTo(245, 105)
        ..cubicTo(170, 110, 110, 130, 110, 165)
        ..cubicTo(110, 200, 170, 210, 225, 208);
    case TraceShape.ru:
      return Path()
        ..moveTo(80, 38)
        ..lineTo(208, 38)
        ..lineTo(68, 125)
        ..cubicTo(130, 90, 238, 95, 238, 155)
        ..cubicTo(238, 200, 170, 218, 125, 212)
        ..cubicTo(85, 205, 85, 170, 125, 170)
        ..cubicTo(150, 170, 165, 185, 150, 197);
    // ---- カタカナ(1画め → 2画め の順。閉じない) ----
    case TraceShape.kNo:
      return Path()
        ..moveTo(205, 50)
        ..cubicTo(195, 130, 150, 210, 85, 250);
    case TraceShape.kFu:
      return Path()
        ..moveTo(75, 65)
        ..lineTo(225, 65)
        ..cubicTo(215, 150, 165, 220, 90, 255);
    case TraceShape.kHe:
      return Path()
        ..moveTo(45, 175)
        ..lineTo(120, 95)
        ..lineTo(255, 205);
    case TraceShape.kRe:
      return Path()
        ..moveTo(95, 45)
        ..lineTo(95, 245)
        ..cubicTo(150, 225, 200, 180, 235, 130);
    case TraceShape.kKu:
      return Path()
        ..moveTo(130, 45)
        ..cubicTo(120, 90, 95, 125, 65, 150)
        ..moveTo(135, 85)
        ..lineTo(225, 85)
        ..cubicTo(215, 160, 170, 220, 95, 258);
    case TraceShape.kKo:
      return Path()
        ..moveTo(75, 70)
        ..lineTo(225, 70)
        ..lineTo(225, 245)
        ..moveTo(75, 230)
        ..lineTo(225, 230);
    case TraceShape.kHa:
      return Path()
        ..moveTo(125, 85)
        ..cubicTo(115, 150, 95, 200, 55, 240)
        ..moveTo(175, 85)
        ..cubicTo(190, 150, 215, 200, 250, 240);
    case TraceShape.kTo:
      return Path()
        ..moveTo(110, 40)
        ..lineTo(110, 260)
        ..moveTo(110, 120)
        ..lineTo(215, 175);
    case TraceShape.kI:
      return Path()
        ..moveTo(215, 45)
        ..cubicTo(180, 100, 130, 140, 65, 170)
        ..moveTo(155, 115)
        ..lineTo(155, 260);
    case TraceShape.kMe:
      return Path()
        ..moveTo(210, 55)
        ..cubicTo(190, 140, 140, 210, 70, 250)
        ..moveTo(95, 110)
        ..cubicTo(140, 140, 185, 175, 215, 205);
    case TraceShape.kRi:
      return Path()
        ..moveTo(100, 55)
        ..lineTo(100, 170)
        ..moveTo(200, 50)
        ..lineTo(200, 150)
        ..cubicTo(200, 200, 170, 235, 120, 260);
    case TraceShape.kRu:
      return Path()
        ..moveTo(115, 70)
        ..cubicTo(115, 150, 105, 210, 60, 250)
        ..moveTo(170, 50)
        ..lineTo(170, 245)
        ..cubicTo(210, 230, 240, 200, 258, 165);
    // ---- すうじ(学校でならう書き順。4・5・7 は2画) ----
    case TraceShape.d0:
      return Path()
        ..moveTo(150, 45)
        ..cubicTo(95, 45, 80, 110, 80, 150)
        ..cubicTo(80, 190, 95, 255, 150, 255)
        ..cubicTo(205, 255, 220, 190, 220, 150)
        ..cubicTo(220, 110, 205, 45, 152, 45);
    case TraceShape.d1:
      return Path()
        ..moveTo(150, 45)
        ..lineTo(150, 255);
    case TraceShape.d2:
      return Path()
        ..moveTo(90, 95)
        ..cubicTo(95, 40, 205, 35, 210, 100)
        ..cubicTo(212, 145, 130, 195, 85, 250)
        ..lineTo(220, 250);
    case TraceShape.d3:
      return Path()
        ..moveTo(90, 75)
        ..cubicTo(120, 35, 205, 40, 205, 95)
        ..cubicTo(205, 130, 165, 145, 135, 145)
        ..cubicTo(175, 145, 215, 165, 215, 200)
        ..cubicTo(215, 260, 115, 265, 85, 220);
    case TraceShape.d4:
      return Path()
        ..moveTo(160, 45)
        ..lineTo(70, 185)
        ..lineTo(235, 185)
        ..moveTo(190, 80)
        ..lineTo(190, 255);
    case TraceShape.d5:
      return Path()
        ..moveTo(102, 60)
        ..lineTo(98, 135)
        ..cubicTo(130, 110, 215, 115, 215, 180)
        ..cubicTo(215, 250, 120, 270, 85, 220)
        ..moveTo(124, 46)
        ..lineTo(218, 46);
    case TraceShape.d6:
      return Path()
        ..moveTo(195, 50)
        ..cubicTo(130, 70, 85, 140, 85, 195)
        ..cubicTo(85, 240, 120, 258, 150, 258)
        ..cubicTo(190, 258, 215, 230, 215, 198)
        ..cubicTo(215, 160, 185, 140, 150, 140)
        ..cubicTo(120, 140, 95, 160, 87, 190);
    case TraceShape.d7:
      return Path()
        ..moveTo(86, 58)
        ..lineTo(86, 92)
        ..moveTo(108, 50)
        ..lineTo(215, 50)
        ..cubicTo(180, 110, 155, 180, 150, 255);
    case TraceShape.d8:
      return Path()
        ..moveTo(200, 85)
        ..cubicTo(190, 40, 105, 40, 100, 90)
        ..cubicTo(98, 135, 205, 150, 208, 205)
        ..cubicTo(210, 265, 92, 265, 92, 205)
        ..cubicTo(95, 150, 195, 135, 198, 88);
    case TraceShape.d9:
      return Path()
        ..moveTo(205, 100)
        ..cubicTo(205, 55, 165, 42, 148, 42)
        ..cubicTo(115, 42, 90, 65, 90, 100)
        ..cubicTo(90, 135, 115, 155, 148, 155)
        ..cubicTo(180, 155, 205, 135, 205, 100)
        ..cubicTo(208, 160, 200, 220, 170, 258);
  }
}

/// 形の輪郭上のターゲット点(等間隔サンプル)。
List<Offset> traceTargets(TraceShape shape, {int count = 28}) {
  final metrics = traceShapePath(shape).computeMetrics().toList();
  final total = metrics.fold(0.0, (a, m) => a + m.length);
  final targets = <Offset>[];
  var step = total / count;
  var next = 0.0;
  for (final m in metrics) {
    while (next < m.length) {
      final t = m.getTangentForOffset(next);
      if (t != null) targets.add(t.position);
      next += step;
    }
    next -= m.length;
  }
  return targets;
}

/// なぞった線の描画用パス。[strokes] は1画ごとの点列で、画ごとに別の
/// 輪郭にする(1本に繋ぐと、指を離して描き直した時に前の画の終点から
/// 直線が引かれる。docs/review-findings.md #99)。空の画は無視する。
Path traceStrokesPath(List<List<Offset>> strokes) {
  final path = Path();
  for (final stroke in strokes) {
    if (stroke.isEmpty) continue;
    path.moveTo(stroke.first.dx, stroke.first.dy);
    for (final p in stroke.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
  }
  return path;
}

/// なぞりの採点: ターゲット点のうち、線が近くを通った割合。
double traceCoverage(List<Offset> targets, List<Offset> strokePoints) {
  if (targets.isEmpty || strokePoints.isEmpty) return 0;
  var hits = 0;
  for (final t in targets) {
    for (final p in strokePoints) {
      if ((t - p).distance <= traceHitDistance) {
        hits++;
        break;
      }
    }
  }
  return hits / targets.length;
}

/// カバー率 → 星(1〜3)とコイン。[glyph](字をなぞる回)は数が多いので、
/// 1字あたりのコインを へらす(10字で最大20。ほかのゲームと そろえる)。
(int stars, int coins) traceScore(double coverage, {bool glyph = false}) {
  if (coverage >= 0.85) return (3, glyph ? 2 : 4);
  if (coverage >= 0.55) return (2, glyph ? 1 : 3);
  return (1, 1);
}

/// 1回のあそび(形や字を じゅんばんに なぞる)の進行。
///
/// 画面は線の入力と表示だけを持ち、どの形をなぞるか・星とコインの合計・
/// おわりの判定はここが持つ(ほかのミニゲームの Game クラスと同じ分担。
/// docs/review-findings.md #109)。
class TraceSession {
  /// [shapes] を渡すとその順でなぞる(テスト用)。省略時は [rng] で
  /// [kind] の形から かぶりなしに選ぶ: かたちは [traceShapesPerSession] こ、
  /// 字は [traceKanaPerSession] こ。
  TraceSession({
    List<TraceShape>? shapes,
    this.kind = TraceKind.figure,
    Random? rng,
  }) : shapes = shapes ?? _draw(kind, rng ?? Random());

  static List<TraceShape> _draw(TraceKind kind, Random rng) {
    final pool = TraceShape.ofKind(kind)..shuffle(rng);
    return pool
        .take(
          kind == TraceKind.figure
              ? traceShapesPerSession
              : traceKanaPerSession,
        )
        .toList();
  }

  /// なぞるものの種類(字の回は コインの数が変わる)。
  final TraceKind kind;

  final List<TraceShape> shapes;

  /// いま なぞっている形の番号(0はじまり)。
  var index = 0;
  final starsEarned = <int>[];
  var coins = 0;

  /// さいごの形まで [advance] した。
  bool get finished => index >= shapes.length;

  /// いま なぞる形。[finished] のあとは さいごの形を返す(おわりの画面の裏で
  /// 描きつづけるため)。
  TraceShape get current => shapes[min(index, shapes.length - 1)];

  int get totalStars => starsEarned.fold(0, (a, b) => a + b);

  /// いまの形を [strokePoints](なぞった線の点。画の区切りは問わない)で採点し、
  /// 星とコインを足す。もらえた星(1〜3)を返す。次の形へは [advance] で進む
  /// (結果を見せる間は同じ形を出しておくため、分けている)。
  int judge(List<Offset> strokePoints) {
    final (stars, earned) = traceScore(
      traceCoverage(traceTargets(current), strokePoints),
      glyph: kind != TraceKind.figure,
    );
    starsEarned.add(stars);
    coins += earned;
    return stars;
  }

  /// 次の形へ進む。
  void advance() => index++;
}
