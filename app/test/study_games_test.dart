import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mokomon/logic/minigames.dart';

/// べんきょう系のゲーム6種のロジック(docs/game-design.md §5)。
void main() {
  test('picture words are plain hiragana that shiritori can continue', () {
    expect(
      pictureWords.map((w) => w.$2).toSet(),
      hasLength(pictureWords.length),
    );
    expect(
      pictureWords.map((w) => w.$1).toSet(),
      hasLength(pictureWords.length),
    );
    for (final (_, word) in pictureWords) {
      expect(word, matches(RegExp(r'^[ぁ-ん]+$')), reason: word);
      expect(word.length, greaterThanOrEqualTo(2), reason: word);
      // 「ん」・ちいさい字では おわらない
      expect('んぁぃぅぇぉゃゅょっ'.contains(word[word.length - 1]), isFalse);
    }
  });

  group('FirstKanaGame', () {
    test('asks the first letter of 8 different words, 4 choices each', () {
      for (var seed = 0; seed < 30; seed++) {
        final g = FirstKanaGame(rng: Random(seed));
        final words = <String>{};
        while (!g.finished) {
          expect(pictureWords, contains((g.emoji, g.word)));
          expect(g.answer, g.word[0]);
          expect(g.masked, '◯${g.word.substring(1)}');
          expect(g.choices, hasLength(4));
          expect(g.choices.toSet(), hasLength(4));
          expect(g.choices, contains(g.answer));
          words.add(g.word);
          expect(g.guess(g.choices.indexOf(g.answer)), isTrue);
        }
        expect(words, hasLength(firstKanaRounds));
        expect(g.reward, firstKanaRounds * firstKanaRewardPerRound);
      }
    });

    test('a wrong letter counts a mistake and does not advance', () {
      final g = FirstKanaGame(rng: Random(1));
      final wrong = g.choices.indexWhere((c) => c != g.answer);
      expect(g.guess(wrong), isFalse);
      expect(g.mistakes, 1);
      expect(g.round, 0);
    });
  });

  group('ShiritoriGame', () {
    test('exactly one choice continues the word, and words never repeat', () {
      var chained = 0;
      for (var seed = 0; seed < 40; seed++) {
        final g = ShiritoriGame(rng: Random(seed));
        final seen = <String>{};
        String? lastAnswer;
        while (!g.finished) {
          final word = g.prompt.$2;
          expect(g.tail, word[word.length - 1]);
          expect(g.choices, hasLength(3));
          expect(g.choices.toSet(), hasLength(3));
          final fits = [
            for (final c in g.choices)
              if (c.$2[0] == g.tail) c,
          ];
          expect(fits, [g.choices[g.answerIndex]], reason: 'seed $seed: $word');
          expect(g.choices, isNot(contains(g.prompt)));
          expect(seen.add(word), isTrue, reason: 'seed $seed: $word again');
          if (word == lastAnswer) chained++;
          lastAnswer = g.choices[g.answerIndex].$2;
          // 答えは、あとで おだいに なるとき以外は もう出ない
          expect(seen.contains(lastAnswer), isFalse);
          expect(g.guess(g.answerIndex), isTrue);
        }
        expect(g.reward, shiritoriRounds * shiritoriRewardPerRound);
      }
      // えらんだ ことばが つぎの おだいに なることが多い
      expect(chained, greaterThan(40 * 3));
    });

    test('a wrong picture counts a mistake', () {
      final g = ShiritoriGame(rng: Random(2));
      expect(g.guess((g.answerIndex + 1) % 3), isFalse);
      expect(g.mistakes, 1);
      expect(g.round, 0);
    });
  });

  group('OppositeGame', () {
    test('the answer is the other word of the pair, pairs never repeat', () {
      for (var seed = 0; seed < 30; seed++) {
        final g = OppositeGame(rng: Random(seed));
        final pairs = <(String, String)>{};
        while (!g.finished) {
          final pair = oppositePairs.firstWhere(
            (p) => p.$1 == g.prompt || p.$2 == g.prompt,
          );
          expect(g.answer, pair.$1 == g.prompt ? pair.$2 : pair.$1);
          expect(g.choices, hasLength(3));
          expect(g.choices.toSet(), hasLength(3));
          expect(g.choices, contains(g.answer));
          expect(g.choices, isNot(contains(g.prompt)));
          expect(pairs.add(pair), isTrue);
          expect(g.guess(g.choices.indexOf(g.answer)), isTrue);
        }
        expect(g.reward, oppositeRounds * oppositeRewardPerRound);
      }
    });

    test('every word belongs to one pair only', () {
      final words = [
        for (final p in oppositePairs) ...[p.$1, p.$2],
      ];
      expect(words.toSet(), hasLength(words.length));
    });
  });

  group('ClockGame', () {
    test('starts on the hour, then mixes in half past', () {
      var halves = 0;
      for (var seed = 0; seed < 30; seed++) {
        final g = ClockGame(rng: Random(seed));
        final hours = <int>{};
        while (!g.finished) {
          final round = g.round;
          expect(g.time.hour, inInclusiveRange(1, 12));
          expect(hours.add(g.time.hour), isTrue, reason: '同じ時は出さない');
          expect(g.choices, hasLength(3));
          expect(g.choices.toSet(), hasLength(3));
          expect(g.choices, contains(g.time));
          if (round < 3) {
            expect(g.choices.any((c) => c.half), isFalse, reason: 'ちょうどだけ');
          } else {
            if (round == 3) expect(g.time.half, isTrue);
            if (g.time.half) halves++;
            // 同じ時の「ちょうど」と「はん」が ならぶ
            expect(
              g.choices,
              contains((hour: g.time.hour, half: !g.time.half)),
            );
          }
          expect(g.guess(g.choices.indexOf(g.time)), isTrue);
        }
        expect(g.reward, clockRounds * clockRewardPerRound);
      }
      expect(halves, inExclusiveRange(30, 90), reason: 'あとの3問は まざる');
    });

    test('labels read the way a child says them', () {
      expect(clockLabel((hour: 3, half: false)), '3じ');
      expect(clockLabel((hour: 12, half: true)), '12じはん');
    });
  });

  group('MakeTenGame', () {
    test('asks the partner of 6 different numbers, with a hint at first', () {
      final positions = <int>{};
      for (var seed = 0; seed < 30; seed++) {
        final g = MakeTenGame(rng: Random(seed));
        final asked = <int>{};
        while (!g.finished) {
          expect(g.have, inInclusiveRange(1, 9));
          expect(g.have + g.answer, 10);
          expect(asked.add(g.have), isTrue);
          expect(g.showFrame, g.round < 3);
          final sorted = [...g.choices]..sort();
          expect(sorted, [sorted[0], sorted[0] + 1, sorted[0] + 2]);
          expect(sorted.first, greaterThanOrEqualTo(1));
          expect(sorted.last, lessThanOrEqualTo(9));
          positions.add(sorted.indexOf(g.answer));
          expect(g.guess(g.choices.indexOf(g.answer)), isTrue);
        }
        expect(g.reward, makeTenRounds * makeTenRewardPerRound);
      }
      expect(positions, {0, 1, 2}, reason: '正解が いつも まんなか、に しない');
    });
  });

  group('ShopGame', () {
    test('coins are the fewest 10s, 5s and 1s', () {
      expect(shopCoinsFor(30), [10, 10, 10]);
      expect(shopCoinsFor(15), [10, 5]);
      expect(shopCoinsFor(28), [10, 10, 5, 1, 1, 1]);
      expect(shopCoinsFor(4), [1, 1, 1, 1]);
    });

    test('one option pays the price exactly; coins get smaller by level', () {
      for (var seed = 0; seed < 40; seed++) {
        final g = ShopGame(rng: Random(seed));
        final prices = <int>{};
        while (!g.finished) {
          final round = g.round;
          expect(shopGoods, contains(g.item));
          expect(prices.add(g.price), isTrue, reason: '同じ ねだんは出さない');
          expect(g.options, hasLength(3));
          final totals = [
            for (final o in g.options) o.fold(0, (a, b) => a + b),
          ];
          expect(totals.toSet(), hasLength(3));
          expect(totals.every((t) => t > 0), isTrue);
          expect(totals.indexOf(g.price), g.answerIndex);
          final coins = {for (final o in g.options) ...o};
          if (round < 2) {
            expect(coins, {10}, reason: '10えんだけ');
          } else if (round < 4) {
            expect(coins.contains(1), isFalse, reason: '1えんは まだ');
            expect(g.price % 10, 5);
          } else {
            expect(g.price % 5, isNot(0), reason: '1えんを つかう');
          }
          // ならべても 入りきる まいすう
          expect(g.options.every((o) => o.length <= 9), isTrue);
          expect(g.guess(g.answerIndex), isTrue);
        }
        expect(g.reward, shopRounds * shopRewardPerRound);
      }
    });

    test('three wrong picks fail the game until continued', () {
      final g = ShopGame(rng: Random(3));
      final wrong = (g.answerIndex + 1) % 3;
      g.guess(wrong);
      g.guess(wrong);
      g.guess(wrong);
      expect(g.failed, isTrue);
      expect(g.finished, isTrue);
      g.continueAfterFail();
      expect(g.finished, isFalse);
    });
  });
}
