import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mokomon/logic/minigames.dart';

/// リズムタッチのロジック(docs/game-design.md §5)。
void main() {
  test('generates 20 beats with no immediate pad repeats', () {
    for (var seed = 0; seed < 30; seed++) {
      final g = RhythmGame(rng: Random(seed));
      expect(g.pads, hasLength(rhythmBeats));
      for (var i = 0; i < g.pads.length; i++) {
        expect(g.pads[i], inInclusiveRange(0, rhythmPads - 1));
        if (i > 0) {
          expect(g.pads[i], isNot(g.pads[i - 1]), reason: '同じパッドが連続しない');
        }
      }
    }
  });

  test('beat interval accelerates from 650ms to 480ms', () {
    expect(RhythmGame.intervalMsAt(0), 650);
    expect(RhythmGame.intervalMsAt(rhythmBeats - 1), 480);
    for (var i = 1; i < rhythmBeats; i++) {
      expect(
        RhythmGame.intervalMsAt(i),
        lessThanOrEqualTo(RhythmGame.intervalMsAt(i - 1)),
        reason: 'だんだん速くなる',
      );
    }
  });

  test('correct pad scores, tight timing is a perfect', () {
    final g = RhythmGame(rng: Random(1));
    expect(g.tap(g.pads[0], 100), RhythmTap.perfect);
    expect(g.hits, 1);
    expect(g.tap(g.pads[0], 200), RhythmTap.ignored, reason: '1ビート1回だけ');
    expect(g.hits, 1);
    g.nextBeat();
    expect(g.tap(g.pads[1], 300), RhythmTap.hit);
    expect(g.hits, 2);
    expect(g.reward, 2, reason: 'あたり1回=1コイン');
  });

  test('a wrong pad misses the beat: the right pad no longer scores on it', () {
    final g = RhythmGame(rng: Random(2));
    final wrong = (g.pads[0] + 1) % rhythmPads;
    expect(g.tap(wrong, 100), RhythmTap.wrongPad);
    expect(g.hits, 0);
    expect(g.tap(g.pads[0], 200), RhythmTap.ignored);
    expect(g.hits, 0);
    g.nextBeat();
    expect(g.tap(g.pads[1], 200), RhythmTap.hit, reason: 'つぎのビートは とれる');
  });

  // 4つのパッドを同時に連打すれば満点、にならないこと(review-findings #105)。
  test('mashing every pad on every beat does not earn a full score', () {
    // 光が移った直後(遅れたタッチを見のがす間)でも、そのあとでも同じ
    for (final ms in [100, 300]) {
      final g = RhythmGame(rng: Random(5));
      while (!g.finished) {
        for (var pad = 0; pad < rhythmPads; pad++) {
          g.tap(pad, ms);
        }
        g.nextBeat();
      }
      expect(g.reward, lessThan(rhythmBeats ~/ 2), reason: '$ms ms');
    }
  });

  test('finishes after all beats and taps are then ignored', () {
    final g = RhythmGame(rng: Random(3));
    for (var i = 0; i < rhythmBeats; i++) {
      expect(g.finished, isFalse);
      g.tap(g.pads[i], 50);
      g.nextBeat();
    }
    expect(g.finished, isTrue);
    expect(g.hits, rhythmBeats);
    expect(g.reward, rhythmBeats, reason: '全部あたりで最大20コイン');
    expect(g.tap(0, 10), RhythmTap.ignored);
  });

  test('a slightly late tap on the previous pad does not spoil the beat', () {
    final g = RhythmGame(rng: Random(1));
    g.nextBeat();
    // 光が移った直後の「ひとつ前のパッド」は見のがす
    expect(g.tap(g.pads[0], 100), RhythmTap.ignored);
    expect(g.tap(g.pads[1], 200), RhythmTap.hit);
    g.nextBeat();
    // 見のがすのは直後だけ。おそいタッチは ふつうのミス
    expect(g.tap(g.pads[1], RhythmGame.lateTapGraceMs + 1), RhythmTap.wrongPad);
    expect(g.tap(g.pads[2], 300), RhythmTap.ignored);
    expect(g.hits, 1);
  });
}
