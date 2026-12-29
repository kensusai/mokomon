import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../audio/sound_synth.dart';
import '../logic/game_controller.dart';
import '../logic/trace_game.dart';
import '../widgets/game_overlays.dart';
import '../widgets/minigame_scaffold.dart';
import '../widgets/ui_kit.dart';
import 'timer_bag.dart';

/// なぞってかこう / なぞって ひらがな(docs/game-design.md §5)。点線を
/// なぞって星をもらう。[kana] で ひらがなの回になる(同じ画面を使う)。
class TraceScreen extends StatefulWidget {
  final GameController controller;

  /// テストで形の順番を固定するフック。
  final List<TraceShape>? shapes;

  /// 「なぞって ひらがな」として開く(字を10こ なぞる)。
  final bool kana;

  const TraceScreen({
    super.key,
    required this.controller,
    this.shapes,
    this.kana = false,
  });

  @override
  State<TraceScreen> createState() => _TraceScreenState();
}

class _TraceScreenState extends State<TraceScreen>
    with TimerBagMixin<TraceScreen> {
  late final _session = TraceSession(shapes: widget.shapes, kana: widget.kana);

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
    final kana = _shape.kana;
    if (kana != null && stars >= 2) {
      widget.controller.recordKanaTraced(kana); // バッジの記録(§17)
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
      title: widget.kana ? '✍️ なぞって ひらがな' : '✏️ なぞって かこう!',
      topColor: const Color(0xFFE8E4FF),
      bottomColor: const Color(0xFFFFF3E0),
      overlays: [
        if (_session.finished)
          GameEndOverlay(
            emoji: '🏆',
            // 字が多い回は星が30こ近くになるので、数で出す
            result: widget.kana
                ? '⭐ × ${_session.totalStars}\n+${_session.coins} コイン!'
                : '${'⭐' * _session.totalStars}\n+${_session.coins} コイン!',
          ),
      ],
      children: [
        const SizedBox(height: 6),
        Text(
          '${min(_session.index, _session.shapes.length - 1) + 1} / ${_session.shapes.length}  '
          '${_shape.isKana ? '「${_shape.kana}」を' : 'てんせんを'} なぞってね',
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: ink2Color,
          ),
        ),
        // ひらがなは、その字が入ることばを そえる(みどりの丸から書きはじめる)。
        // かたちのときも同じ高さを空けて、キャンバスの位置が動かないようにする。
        SizedBox(
          height: 30,
          child: Center(
            child: Text(
              _shape.isKana
                  ? '${_shape.emoji} ${_shape.word}の「${_shape.kana}」'
                  : '',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: inkColor,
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
    // ひらがなは書きはじめを みどりの丸で示す(線の向き=書き順)
    if (shape.isKana) {
      canvas.drawCircle(targets.first, 11, Paint()..color = Colors.white);
      canvas.drawCircle(targets.first, 8, Paint()..color = accentGreen);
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
