import 'dart:io';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokomon/audio/sfx_player.dart';
import 'package:mokomon/data/app_info.dart';
import 'package:mokomon/models/game_state.dart';
import 'package:mokomon/screens/parents_screen.dart';
import 'package:mokomon/widgets/parent_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// おとなのかたへ(docs/game-design.md §18)。
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the version shown in the app matches pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version = RegExp(
      r'^version:\s*([0-9.]+)\+',
      multiLine: true,
    ).firstMatch(pubspec)!.group(1);
    expect(appVersion, version);
  });

  test('the parent gate asks a times-table question with a 2-digit answer', () {
    for (var seed = 0; seed < 50; seed++) {
      final q = ParentGateQuestion.random(Random(seed));
      expect(q.a, inInclusiveRange(6, 9));
      expect(q.b, inInclusiveRange(6, 9));
      expect(q.answer, q.a * q.b);
      expect(q.answer, greaterThanOrEqualTo(36));
      expect(q.isCorrect('${q.answer}'), isTrue);
      expect(q.isCorrect('${q.answer + 1}'), isFalse);
      expect(q.isCorrect(''), isFalse);
    }
  });

  test('iPhone follows the silent switch; Android is left as it is', () {
    final context = SfxPlayer.audioContext;
    expect(context.iOS.category, AVAudioSessionCategory.soloAmbient);
    expect(context.android, const AudioContextAndroid());
  });

  Future<void> openGate(WidgetTester tester) async {
    await tester.tap(find.text('💾'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.ensureVisible(find.byKey(const ValueKey('parents-entry')));
    await tester.tap(find.byKey(const ValueKey('parents-entry')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> typeDigits(WidgetTester tester, int number) async {
    for (final digit in '$number'.split('')) {
      await tester.tap(find.byKey(ValueKey('gate-$digit')));
      await tester.pump();
    }
  }

  ParentGateQuestion shownQuestion(WidgetTester tester) {
    final text = tester.widget<Text>(
      find.byKey(const ValueKey('gate-question')),
    );
    final m = RegExp(r'(\d) × (\d)').firstMatch(text.data!)!;
    return ParentGateQuestion(int.parse(m.group(1)!), int.parse(m.group(2)!));
  }

  testWidgets('a wrong answer keeps the parents page closed', (tester) async {
    await bootApp(tester, state: GameState()..stage = 1);
    await openGate(tester);
    final q = shownQuestion(tester);
    await typeDigits(tester, q.answer + 1);
    await tester.tap(find.byKey(const ValueKey('gate-ok')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(ParentsScreen), findsNothing);
    expect(find.text('こたえが ちがうみたい'), findsOneWidget);
    await drainTimers(tester);
  });

  testWidgets('the right answer opens the parents page', (tester) async {
    await bootApp(tester, state: GameState()..stage = 1);
    await openGate(tester);
    final q = shownQuestion(tester);
    await typeDigits(tester, q.answer);
    await tester.tap(find.byKey(const ValueKey('gate-ok')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ParentsScreen), findsOneWidget);
    expect(find.textContaining('バージョン $appVersion'), findsOneWidget);
    expect(find.textContaining(privacyPolicyUrl), findsOneWidget);
    // ライセンスのボタンは いちばん下(画面の外)にある
    await tester.dragUntilVisible(
      find.text('ライセンスを みる'),
      find.byType(ListView),
      const Offset(0, -200),
    );
    expect(find.text('ライセンスを みる'), findsOneWidget);
    await drainTimers(tester);
  });
}
