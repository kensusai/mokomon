import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mokomon/data/backgrounds.dart';
import 'package:mokomon/widgets/bg_decor.dart';
import 'package:mokomon/widgets/cloud.dart';

/// 飾りの「中身」を比べるための署名(絵文字と部品の種類の並び)。
String signature(List<Widget> decor) => [
  for (final w in decor)
    switch ((w as Positioned).child) {
      Text(:final data) => data ?? '',
      Cloud() => 'cloud',
      final other => other.runtimeType.toString(),
    },
].join(',');

void main() {
  // docs/review-findings.md #79: 背景テーマを足したのに飾りの case を足し
  // 忘れると、黙って「そら」の雲と鳥が出ていた。
  test('every theme except sora has its own decor', () {
    final sora = signature(bgDecor('sora'));
    for (final theme in bgThemes.skip(1)) {
      expect(signature(bgDecor(theme.key)), isNot(sora), reason: theme.key);
    }
  });

  test('theme keys are unique and every decor is non-empty', () {
    expect(bgThemes.map((t) => t.key).toSet(), hasLength(bgThemes.length));
    for (final theme in bgThemes) {
      expect(bgDecor(theme.key), isNotEmpty, reason: theme.key);
    }
  });

  testWidgets('every decor lays out inside a home-sized stack', (tester) async {
    for (final theme in bgThemes) {
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 390,
            height: 400,
            child: Stack(children: bgDecor(theme.key)),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: theme.key);
    }
  });
}
