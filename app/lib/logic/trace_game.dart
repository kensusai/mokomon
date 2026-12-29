/// なぞってかこう(docs/game-design.md §5)。
/// 点線の形を指でなぞり、カバー率で星1〜3を獲得する。
library;

import 'dart:math';
import 'dart:ui';

/// 1セッションでなぞる形の数
const traceShapesPerSession = 3;

/// 判定: ターゲット点から この距離以内に線が通れば「なぞれた」
const traceHitDistance = 26.0;

/// なぞる形。足すときは [traceShapePath] の switch に輪郭を書く
/// (網羅的 switch なので、書き忘れるとコンパイルが通らない)。
enum TraceShape { star, heart, circle, moon, lightning }

/// 形の定義(300x300座標系)。
Path traceShapePath(TraceShape shape) {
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

/// カバー率 → 星(1〜3)とコイン。
(int stars, int coins) traceScore(double coverage) {
  if (coverage >= 0.85) return (3, 4);
  if (coverage >= 0.55) return (2, 3);
  return (1, 1);
}

/// 1回のあそび(形を [traceShapesPerSession] こ、じゅんばんに なぞる)の進行。
///
/// 画面は線の入力と表示だけを持ち、どの形をなぞるか・星とコインの合計・
/// おわりの判定はここが持つ(ほかのミニゲームの Game クラスと同じ分担。
/// docs/review-findings.md #109)。
class TraceSession {
  /// [shapes] を渡すとその順でなぞる(テスト用)。省略時は全種類から
  /// かぶりなしで [traceShapesPerSession] こを [rng] で選ぶ。
  TraceSession({List<TraceShape>? shapes, Random? rng})
    : shapes =
          shapes ??
          ([
            ...TraceShape.values,
          ]..shuffle(rng ?? Random())).take(traceShapesPerSession).toList();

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
    );
    starsEarned.add(stars);
    coins += earned;
    return stars;
  }

  /// 次の形へ進む。
  void advance() => index++;
}
