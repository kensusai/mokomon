import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'ui_kit.dart';

/// はりの ある とけい(「とけい なんじ?」docs/game-design.md §5)。
/// みじかい はり(あか)が「なんじ」、ながい はり(あお)が「なんぷん」。
/// [half] のときは ながい はりが 6 をさし、みじかい はりは 数字の あいだに来る。
class ClockFace extends StatelessWidget {
  final int hour;
  final bool half;
  const ClockFace({super.key, required this.hour, required this.half});

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _ClockPainter(hour: hour, half: half),
    child: const SizedBox.expand(),
  );
}

/// みじかい はりの向き(ラジアン。12 が 0 で、時計まわり)。
double clockHourAngle(int hour, bool half) =>
    (hour % 12 + (half ? 0.5 : 0)) * pi / 6;

/// ながい はりの向き(ラジアン。12 が 0 で、時計まわり)。
double clockMinuteAngle(bool half) => half ? pi : 0;

class _ClockPainter extends CustomPainter {
  final int hour;
  final bool half;
  _ClockPainter({required this.hour, required this.half});

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = size.center(Offset.zero);
    Offset at(double angle, double length) =>
        c + Offset(sin(angle), -cos(angle)) * length;

    canvas.drawCircle(c, r - 4, Paint()..color = Colors.white);
    canvas.drawCircle(
      c,
      r - 4,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..color = inkColor,
    );
    for (var n = 1; n <= 12; n++) {
      final label = TextPainter(
        text: TextSpan(
          text: '$n',
          style: TextStyle(
            fontFamily: appFontFamily,
            fontSize: r * 0.2,
            fontWeight: FontWeight.w800,
            color: inkColor,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(
        canvas,
        at(n * pi / 6, r * 0.74) - Offset(label.width / 2, label.height / 2),
      );
      label.dispose();
    }
    Paint hand(Color color, double width) => Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    // ながい はり → みじかい はり の順(みじかい はりを 手前に)
    canvas.drawLine(
      c,
      at(clockMinuteAngle(half), r * 0.56),
      hand(const Color(0xFF4A90E2), r * 0.06),
    );
    canvas.drawLine(
      c,
      at(clockHourAngle(hour, half), r * 0.4),
      hand(const Color(0xFFFF6B6B), r * 0.09),
    );
    canvas.drawCircle(c, r * 0.06, Paint()..color = inkColor);
  }

  @override
  bool shouldRepaint(_ClockPainter old) => old.hour != hour || old.half != half;
}
