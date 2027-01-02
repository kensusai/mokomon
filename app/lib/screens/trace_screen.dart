import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../audio/sound_synth.dart';
import '../logic/game_controller.dart';
import '../logic/trace_game.dart';
import '../widgets/game_overlays.dart';
import '../widgets/minigame_scaffold.dart';
import '../widgets/ui_kit.dart';
import 'timer_bag.dart';

/// なぞってかこう / なぞって ひらがな・カタカナ・すうじ(docs/game-design.md
/// §5)。点線をなぞって星をもらう。[kind] で なぞるものが変わる(同じ画面を使う)。
class TraceScreen extends StatefulWidget {
  final GameController controller;

  /// テストで形の順番を固定するフック。
  final List<TraceShape>? shapes;

  /// なぞるもの。かたち以外は、字を10こ なぞる。
  final TraceKind kind;

  const TraceScreen({
    super.key,
    required this.controller,
    this.shapes,
    this.kind = TraceKind.figure,
  });

  @override
  State<TraceScreen> createState() => _TraceScreenState();
}

class _TraceScreenState extends State<TraceScreen>
    with TimerBagMixin<TraceScreen> {
  late final _session = TraceSession(shapes: widget.shapes, kind: widget.kind);

  bool get _glyphGame => widget.kind != TraceKind.figure;

  /// なぞった線(1画ごとの点列)。指を置くたびに新しい画を始める。
  final _strokes = <List<Offset>>[];
  int? _lastStars; // 直前の判定結果(★表示用)

  TraceShape get _shape => _session.current;

  void _judge() {
    // 採点は点の集合で見るので、画の区切りは関係ない
    final stars = _session.judge([for (final stroke in _strokes) ...stroke]);
    widget.controller.sfx.play(
      stars >= 3 ? Sfx.happy : (stars == 2 ? Sfx.pop : Sfx.tap),
    );
    final glyph = _shape.glyph;
    if (glyph != null && _shape.kind == TraceKind.hiragana && stars >= 2) {
      widget.controller.recordKanaTraced(glyph); // バッジの記録(§17)
    }
    setState(() => _lastStars = stars);
    later(const Duration(milliseconds: 900), () {
      setState(() {
        _lastStars = null;
        _strokes.clear();
        _session.advance();
        if (_session.finished) {
          widget.controller.finishMinigame(_session.coins);
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return MinigameScaffold(
      title: switch (widget.kind) {
        TraceKind.figure => '✏️ なぞって かこう!',
        TraceKind.hiragana => '✍️ なぞって ひらがな',
        TraceKind.katakana => '🖋️ なぞって カタカナ',
        TraceKind.digit => '🔟 なぞって すうじ',
      },
      topColor: const Color(0xFFE8E4FF),
      bottomColor: const Color(0xFFFFF3E0),
      overlays: [
        if (_session.finished)
          GameEndOverlay(
            emoji: '🏆',
            // 字が多い回は星が30こ近くになるので、数で出す
            result: _glyphGame
                ? '⭐ × ${_session.totalStars}\n+${_session.coins} コイン!'
                : '${'⭐' * _session.totalStars}\n+${_session.coins} コイン!',
          ),
      ],
      children: [
        const SizedBox(height: 6),
        Text(
          '${min(_session.index, _session.shapes.length - 1) + 1} / ${_session.shapes.length}  '
          '${_shape.isGlyph ? '「${_shape.glyph}」を' : 'てんせんを'} なぞってね',
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: ink2Color,
          ),
        ),
        // 字は、その字が入ることば(すうじは数と よみかた)を そえる。
        // かたちのときも同じ高さを空けて、キャンバスの位置が動かないようにする。
        SizedBox(
          height: 30,
          child: Center(
            // すうじは絵文字が9こ並ぶので、せまい端末では縮める
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _shape.hint,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: inkColor,
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: Center(
            child: LayoutBuilder(
              builder: (context, box) {
                final size = min(min(box.maxWidth, box.maxHeight), 340.0);
                return Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: const [cardShadow],
                  ),
                  child: GestureDetector(
                    key: const ValueKey('trace-canvas'),
                    onPanStart: (d) => setState(
                      () => _strokes.add([d.localPosition * (300 / size)]),
                    ),
                    onPanUpdate: (d) => setState(
                      () => _strokes.last.add(d.localPosition * (300 / size)),
                    ),
                    child: CustomPaint(
                      painter: _TracePainter(
                        shape: _session.current,
                        strokes: _strokes,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (_lastStars != null)
          Text('⭐' * _lastStars!, style: const TextStyle(fontSize: 40))
        else
          Row(
            children: [
              Expanded(
                child: BigActionButton(
                  icon: '🧽',
                  label: 'やりなおす',
                  colors: const [Color(0xFFC3C9DD), Color(0xFFA6ADC7)],
                  onTap: () => setState(_strokes.clear),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: BigActionButton(
                  icon: '✨',
                  label: 'できた!',
                  colors: greenGradient,
                  onTap: _strokes.isEmpty ? () {} : _judge,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// 点線ターゲット+なぞり線の描画(300x300座標系)。
class _TracePainter extends CustomPainter {
  final TraceShape shape;
  final List<List<Offset>> strokes;
  _TracePainter({required this.shape, required this.strokes});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 300;
    canvas.scale(s, s);

    // ターゲットの点線(サンプル点を丸で)
    final dot = Paint()..color = const Color(0xFFB9C2D0);
    final targets = traceTargets(shape, count: 60);
    for (final p in targets) {
      canvas.drawCircle(p, 4, dot);
    }
    // 字は書きはじめを みどりの丸で示す(線の向き=書き順)。2画の字は
    // 丸を大きくして、書く順の番号を入れる。
    final starts = traceStrokeStarts(shape);
    for (var i = 0; i < starts.length; i++) {
      final numbered = starts.length > 1;
      canvas.drawCircle(
        starts[i],
        numbered ? 15 : 11,
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(
        starts[i],
        numbered ? 12 : 8,
        Paint()..color = accentGreen,
      );
      if (!numbered) continue;
      final label = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: const TextStyle(
            fontFamily: appFontFamily,
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(
        canvas,
        starts[i] - Offset(label.width / 2, label.height / 2),
      );
      label.dispose();
    }

    // なぞった線
    canvas.drawPath(
      traceStrokesPath(strokes),
      Paint()
        ..color = const Color(0xFFFF6EA6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_TracePainter old) => true;
}
