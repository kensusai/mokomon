/// なぞってかこう(docs/game-design.md §5)。
/// 点線の形を指でなぞり、カバー率で星1〜3を獲得する。
library;

import 'dart:math';
import 'dart:ui';

/// 「なぞってかこう」1回でなぞる形の数
const traceShapesPerSession = 3;

/// 「なぞって ひらがな」1回でなぞる字の数
const traceKanaPerSession = 10;

/// 判定: ターゲット点から この距離以内に線が通れば「なぞれた」
const traceHitDistance = 26.0;

/// なぞる形。足すときは [traceShapePath] の switch に線を書く
/// (網羅的 switch なので、書き忘れるとコンパイルが通らない)。
///
/// かたち(ほし・ハートなど)は閉じた輪郭、ひらがなは一筆で書ける字の
/// 「書く線」(書きはじめから書きおわりまで)。かたちは「なぞってかこう」、
/// ひらがなは「なぞって ひらがな」で出す(docs/game-design.md §5)。
enum TraceShape {
  star,
  heart,
  circle,
  moon,
  lightning,
  shi(kana: 'し', word: 'しか', emoji: '🦌'),
  tsu(kana: 'つ', word: 'つき', emoji: '🌙'),
  ku(kana: 'く', word: 'くま', emoji: '🐻'),
  he(kana: 'へ', word: 'へび', emoji: '🐍'),
  no(kana: 'の', word: 'のみもの', emoji: '🥤'),
  te(kana: 'て', word: 'て', emoji: '✋'),
  ro(kana: 'ろ', word: 'ろけっと', emoji: '🚀'),
  n(kana: 'ん', word: 'ぱん', emoji: '🍞'),
  hi(kana: 'ひ', word: 'ひこうき', emoji: '✈️'),
  so(kana: 'そ', word: 'そら', emoji: '☁️'),
  ru(kana: 'る', word: 'かえる', emoji: '🐸');

  const TraceShape({this.kana, this.word, this.emoji});

  /// ひらがなの字。かたちは null。
  final String? kana;

  /// その字が入ることば(ひらがな)と絵文字。かたちは null。
  final String? word;
  final String? emoji;

  bool get isKana => kana != null;

  /// かたち(ひらがなでないもの)。
  static List<TraceShape> get figures => [
    for (final s in values)
      if (!s.isKana) s,
  ];

  /// ひらがな。
  static List<TraceShape> get kanas => [
    for (final s in values)
      if (s.isKana) s,
  ];
}

/// 形の定義(300x300座標系)。ひらがなは書きはじめから書きおわりまでの一筆
/// (閉じない線)で、線の向きが書き順になる。
Path traceShapePath(TraceShape shape) {
  final path = _shapePath(shape);
  // ひらがなの線は、フォントの字に重ねて合わせた座標(字が上に寄っている)。
  // キャンバスのまんなかに来るよう下げる。
  return shape.isKana ? path.shift(const Offset(0, 25)) : path;
}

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

/// カバー率 → 星(1〜3)とコイン。[kana] のときは字の数が多いので、
/// 1字あたりのコインを へらす(10字で最大20。ほかのゲームと そろえる)。
(int stars, int coins) traceScore(double coverage, {bool kana = false}) {
  if (coverage >= 0.85) return (3, kana ? 2 : 4);
  if (coverage >= 0.55) return (2, kana ? 1 : 3);
  return (1, 1);
}

/// 1回のあそび(形や字を じゅんばんに なぞる)の進行。
///
/// 画面は線の入力と表示だけを持ち、どの形をなぞるか・星とコインの合計・
/// おわりの判定はここが持つ(ほかのミニゲームの Game クラスと同じ分担。
/// docs/review-findings.md #109)。
class TraceSession {
  /// [shapes] を渡すとその順でなぞる(テスト用)。省略時は [rng] で
  /// かぶりなしに選ぶ: [kana] なら ひらがな [traceKanaPerSession] こ、
  /// そうでなければ かたち [traceShapesPerSession] こ。
  TraceSession({List<TraceShape>? shapes, this.kana = false, Random? rng})
    : shapes = shapes ?? _draw(kana, rng ?? Random());

  static List<TraceShape> _draw(bool kana, Random rng) {
    final pool = (kana ? TraceShape.kanas : TraceShape.figures)..shuffle(rng);
    return pool
        .take(kana ? traceKanaPerSession : traceShapesPerSession)
        .toList();
  }

  /// 「なぞって ひらがな」か(コインの数が変わる)。
  final bool kana;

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
      kana: kana,
    );
    starsEarned.add(stars);
    coins += earned;
    return stars;
  }

  /// 次の形へ進む。
  void advance() => index++;
}
