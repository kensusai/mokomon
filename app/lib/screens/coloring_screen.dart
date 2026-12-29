import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../audio/sound_synth.dart';
import '../data/coloring_pages.dart';
import '../data/palette.dart';
import '../logic/coloring_game.dart';
import '../logic/game_controller.dart';
import '../widgets/coloring_painter.dart';
import '../widgets/minigame_scaffold.dart';
import '../widgets/ui_kit.dart';

/// ぬりえ(docs/game-design.md §16)。色をえらんで、線でくぎった部分をタップで塗る。
/// 「できた!」でアルバムに入る(保存したら true を返して閉じる)。
class ColoringScreen extends StatefulWidget {
  final GameController controller;
  final ColoringPage page;

  const ColoringScreen({
    super.key,
    required this.controller,
    required this.page,
  });

  @override
  State<ColoringScreen> createState() => _ColoringScreenState();
}

class _ColoringScreenState extends State<ColoringScreen> {
  late final _session = ColoringSession(widget.page);
  var _color = paintPalette.first;

  /// [local] はキャンバス([size] の正方形)の中の位置。
  void _paint(Offset local, double size) {
    final index = _session.paintAt(local * (300 / size), _color);
    if (index == null) return;
    widget.controller.sfx.play(Sfx.pop);
    setState(() {});
  }

  void _undo() {
    if (!_session.undo()) return;
    widget.controller.sfx.play(Sfx.tap);
    setState(() {});
  }

  void _done() {
    // なにも塗っていなければ、保存せずに戻るだけ
    if (_session.isEmpty) {
      Navigator.of(context).pop(false);
      return;
    }
    widget.controller.saveColoring(
      _session.toWork(savedAtMs: DateTime.now().millisecondsSinceEpoch),
    );
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return MinigameScaffold(
      title: '🖍️ ${widget.page.name}',
      topColor: const Color(0xFFFFF3E0),
      bottomColor: const Color(0xFFE6F4FF),
      children: [
        const SizedBox(height: 4),
        const Text(
          'いろを えらんで タッチで ぬろう',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: ink2Color,
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Center(
            child: LayoutBuilder(
              builder: (context, box) {
                final size = min(min(box.maxWidth, box.maxHeight), 400.0);
                return GestureDetector(
                  key: const ValueKey('coloring-canvas'),
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => _paint(d.localPosition, size),
                  child: Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: const [cardShadow],
                    ),
                    child: CustomPaint(
                      painter: ColoringPainter(
                        page: widget.page,
                        colors: List.of(_session.colors),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 10),
        ColorSwatches(
          colors: paintPalette,
          size: 34,
          selected: _color,
          onTap: (c) => setState(() => _color = c),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Opacity(
                opacity: _session.canUndo ? 1 : 0.5,
                child: BigActionButton(
                  icon: '↩️',
                  label: 'もどす',
                  colors: const [Color(0xFFC3C9DD), Color(0xFFA6ADC7)],
                  onTap: _undo,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: BigActionButton(
                icon: '✨',
                label: 'できた!',
                colors: greenGradient,
                onTap: _done,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
