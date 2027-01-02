import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mokomon/logic/minigames.dart';
import 'package:mokomon/logic/trace_game.dart';

void main() {
  group('WhackGame (もぐらたたき)', () {
    // 種族数の範囲は test/registry_and_items_test.dart が検証する(#88)
    test('spawns up to 3 moles in distinct holes and expires them', () {
      final g = WhackGame(rng: Random(1));
      for (var i = 0; i < 60; i++) {
        g.update(0.05); // 3秒
        expect(g.moles.length, lessThanOrEqualTo(3));
        final holes = g.moles.map((m) => m.hole).toList();
        expect(holes.toSet().length, holes.length); // 穴はかぶらない
      }
      expect(g.timeLeft, 27);
    });

    test('tapping scores by mole type', () {
      final g = WhackGame(rng: Random(1));
      g.moles.addAll([
        WhackMole(
          hole: 0,
          speciesIndex: 0,
          golden: false,
          stinky: false,
          ttl: 5,
        ),
        WhackMole(
          hole: 1,
          speciesIndex: 3,
          golden: true,
          stinky: false,
          ttl: 5,
        ),
        WhackMole(
          hole: 2,
          speciesIndex: 5,
          golden: false,
          stinky: true,
          ttl: 5,
        ),
      ]);
      expect(g.tapHole(0)!.golden, isFalse);
      expect(g.score, 1);
      expect(g.tapHole(1)!.golden, isTrue);
      expect(g.score, 4); // +3
      expect(g.tapHole(2)!.stinky, isTrue);
      expect(g.score, 4); // 💨は0点
      expect(g.tapHole(5), isNull);
    });

    test('accelerates as time runs out', () {
      final g = WhackGame(rng: Random(1));
      expect(g.speedFactor, 1.0);
      g.timeLeft = 1;
      expect(g.speedFactor, closeTo(1.77, 0.03));
    });
  });

  group('OddOneGame (ちがうのどっち?)', () {
    test('each round has exactly one odd cell from a lookalike pair', () {
      for (var seed = 0; seed < 20; seed++) {
        final g = OddOneGame(rng: Random(seed));
        final odd = g.cells[g.oddIndex];
        final others = [...g.cells]..removeAt(g.oddIndex);
        expect(others.toSet(), hasLength(1)); // 多数派は全部同じ
        expect(odd, isNot(others.first));
      }
    });

    test('grid grows 12 → 16 → 20 → 25 and pays +2 per correct', () {
      final g = OddOneGame(rng: Random(4));
      final sizes = <int>[];
      while (!g.finished) {
        sizes.add(g.cells.length);
        expect(g.guess(g.oddIndex), isTrue);
      }
      expect(sizes, [12, 12, 16, 16, 20, 20, 25, 25]);
      expect(g.reward, 16);
    });

    test('wrong guesses do not advance', () {
      final g = OddOneGame(rng: Random(4));
      final wrong = (g.oddIndex + 1) % g.cells.length;
      expect(g.guess(wrong), isFalse);
      expect(g.round, 0);
    });
  });

  group('TraceGame (なぞってかこう)', () {
    test('targets are sampled along every shape', () {
      for (final shape in TraceShape.values) {
        final t = traceTargets(shape);
        expect(t.length, greaterThanOrEqualTo(26), reason: shape.name);
      }
    });

    test('coverage: tracing the shape scores high, scribble scores low', () {
      final targets = traceTargets(TraceShape.circle);
      // 完璧になぞった(ターゲットそのもの)
      expect(traceCoverage(targets, targets), 1.0);
      // 中央にぐちゃぐちゃ描いただけ
      final scribble = [
        for (var i = 0; i < 50; i++) Offset(140 + i % 10.0, 145 + i % 7.0),
      ];
      expect(traceCoverage(targets, scribble), lessThan(0.3));
    });

    test('score thresholds', () {
      expect(traceScore(0.9), (3, 4));
      expect(traceScore(0.6), (2, 3));
      expect(traceScore(0.2), (1, 1));
    });

    test('the figure game draws 3 different figures, never hiragana', () {
      final seen = <TraceShape>{};
      for (var seed = 0; seed < 60; seed++) {
        final s = TraceSession(rng: Random(seed));
        expect(s.shapes, hasLength(traceShapesPerSession));
        expect(s.shapes.toSet(), hasLength(traceShapesPerSession));
        expect(s.shapes.where((x) => x.isGlyph), isEmpty, reason: '$seed');
        seen.addAll(s.shapes);
      }
      expect(seen, TraceShape.figures.toSet(), reason: 'どの形も でてくる');
    });

    test('the hiragana game draws 10 different hiragana, never figures', () {
      final seen = <TraceShape>{};
      for (var seed = 0; seed < 60; seed++) {
        final s = TraceSession(kind: TraceKind.hiragana, rng: Random(seed));
        expect(s.shapes, hasLength(traceKanaPerSession));
        expect(s.shapes.toSet(), hasLength(traceKanaPerSession));
        expect(s.shapes.every((x) => x.isGlyph), isTrue, reason: '$seed');
        seen.addAll(s.shapes);
      }
      expect(seen, TraceShape.kanas.toSet(), reason: 'どの字も でてくる');
    });

    test('the hiragana game pays at most 20 coins for 10 letters', () {
      final s = TraceSession(kind: TraceKind.hiragana, rng: Random(1));
      while (!s.finished) {
        expect(s.judge(traceTargets(s.current, count: 60)), 3);
        s.advance();
      }
      expect(s.coins, 20);
      expect(traceScore(0.6, glyph: true), (2, 1));
      expect(traceScore(0.1, glyph: true), (1, 1));
    });

    test('the katakana and digit games draw 10 of their own kind', () {
      for (final kind in [TraceKind.katakana, TraceKind.digit]) {
        final seen = <TraceShape>{};
        for (var seed = 0; seed < 60; seed++) {
          final s = TraceSession(kind: kind, rng: Random(seed));
          expect(s.shapes, hasLength(traceKanaPerSession));
          expect(s.shapes.toSet(), hasLength(traceKanaPerSession));
          expect(s.shapes.every((x) => x.kind == kind), isTrue);
          seen.addAll(s.shapes);
        }
        expect(seen, TraceShape.ofKind(kind).toSet(), reason: 'どの字も でてくる');
      }
      expect(TraceShape.ofKind(TraceKind.katakana), hasLength(12));
      // すうじは 0〜9 を ぜんぶ なぞる
      expect(
        TraceShape.ofKind(TraceKind.digit).map((s) => s.glyph).join(),
        '0123456789',
      );
      // 字の回は どれも 10字で最大20コイン
      final s = TraceSession(kind: TraceKind.digit, rng: Random(1));
      while (!s.finished) {
        expect(s.judge(traceTargets(s.current, count: 60)), 3);
        s.advance();
      }
      expect(s.coins, 20);
    });

    test('each stroke of a letter has a start mark, in writing order', () {
      // ひらがなは ひとふで。カタカナ・すうじは 2画まで
      expect(traceStrokeStarts(TraceShape.shi), hasLength(1));
      expect(traceStrokeStarts(TraceShape.kNo), hasLength(1));
      expect(traceStrokeStarts(TraceShape.d5), hasLength(2));
      expect(traceStrokeStarts(TraceShape.star), isEmpty, reason: 'かたち');
      // コ は うえの よこぼうから
      final ko = traceStrokeStarts(TraceShape.kKo);
      expect(ko, hasLength(2));
      expect(ko[0].dy, lessThan(ko[1].dy));
      for (final shape in TraceShape.values) {
        final starts = traceStrokeStarts(shape);
        // 番号の丸(半径 15)が かさならない
        for (var i = 0; i < starts.length; i++) {
          for (var j = i + 1; j < starts.length; j++) {
            expect(
              (starts[i] - starts[j]).distance,
              greaterThan(22),
              reason: shape.name,
            );
          }
        }
      }
    });

    test('hints name a word with the letter, or show the number', () {
      expect(TraceShape.shi.hint, '🦌 しかの「し」');
      expect(TraceShape.kRe.hint, '🍋 レモンの「レ」');
      expect(TraceShape.d3.hint, '🍎🍎🍎 さん');
      expect(TraceShape.d0.hint, 'れい(なにも ない)');
      expect(TraceShape.star.hint, '');
    });

    test('letters are open strokes with a word; figures are closed', () {
      expect(TraceShape.kanas, hasLength(11));
      final glyphs = [
        for (final s in TraceShape.values)
          if (s.isGlyph) s.glyph,
      ];
      expect(glyphs.toSet(), hasLength(glyphs.length), reason: '字は かぶらない');
      for (final shape in TraceShape.values) {
        final contours = traceShapePath(shape).computeMetrics().toList();
        if (shape.isGlyph) {
          expect(
            contours,
            hasLength(
              shape.kind == TraceKind.hiragana ? 1 : inInclusiveRange(1, 2),
            ),
            reason: '${shape.name}: ひらがなは ひとふでがき、ほかは 2画まで',
          );
          expect(
            contours.every((c) => !c.isClosed),
            isTrue,
            reason: shape.name,
          );
          if (shape.kind != TraceKind.digit) {
            // ことばには その字が はいっている
            expect(shape.word, contains(shape.glyph), reason: shape.name);
          }
          expect(shape.word, isNotEmpty);
          expect(shape.emoji, isNotNull);
        } else {
          expect(contours.every((c) => c.isClosed), isTrue, reason: shape.name);
        }
        // キャンバス(300x300)の中に、はしから 20 以上 あけて おさまる
        final b = traceShapePath(shape).getBounds();
        expect(
          b.left >= 20 && b.top >= 20 && b.right <= 280 && b.bottom <= 280,
          isTrue,
          reason: '${shape.name}: $b',
        );
      }
    });

    test('the first target of a hiragana is where the stroke starts', () {
      // し は うえから かきはじめる
      final targets = traceTargets(TraceShape.shi);
      expect(targets.first.dy, lessThan(targets.last.dy));
      expect(targets.first.dy, lessThan(100));
    });

    test(
      'a session adds up stars and coins, and ends after the last shape',
      () {
        final s = TraceSession(
          shapes: const [TraceShape.circle, TraceShape.heart, TraceShape.star],
        );
        expect(s.current, TraceShape.circle);
        // 1つめ: ぴったりなぞる → ★3・4コイン
        expect(s.judge(traceTargets(TraceShape.circle)), 3);
        expect(s.finished, isFalse);
        s.advance();
        expect(s.index, 1);
        expect(s.current, TraceShape.heart);
        // 2つめ: すみっこに点を打っただけ → ★1・1コイン
        expect(s.judge(const [Offset(5, 5)]), 1);
        s.advance();
        // 3つめ
        expect(s.judge(traceTargets(TraceShape.star)), 3);
        expect(s.finished, isFalse, reason: 'さいごの形も advance するまでは表示中');
        s.advance();
        expect(s.finished, isTrue);
        expect(s.totalStars, 7);
        expect(s.coins, 9);
      },
    );
  });

  group('BalloonGame (ふうせんわり)', () {
    test('balloons rise, bombs subtract but never below zero', () {
      final g = BalloonGame(rng: Random(2));
      g.items.add(
        BalloonItem(
          x: 100,
          y: 300,
          vy: 0,
          emoji: '💣',
          golden: false,
          bomb: true,
          wobble: 0,
        ),
      );
      expect(g.tapAt(100, 300)!.bomb, isTrue);
      expect(g.score, 0); // 0未満にならない
      g.items.add(
        BalloonItem(
          x: 100,
          y: 300,
          vy: 0,
          emoji: '⭐',
          golden: true,
          bomb: false,
          wobble: 0,
        ),
      );
      g.tapAt(100, 300);
      expect(g.score, 3);
    });

    test('items rise and despawn above the top', () {
      final g = BalloonGame(rng: Random(2));
      for (var i = 0; i < 100; i++) {
        g.update(0.05, 400, 600); // 5秒
      }
      expect(g.timeLeft, 25);
      expect(g.items.every((it) => it.y > -60), isTrue);
    });
  });

  group('OrderGame (じゅんばんタッチ)', () {
    test('must tap 1..9 in order', () {
      final g = OrderGame(rng: Random(3));
      expect(g.cells.toSet(), {1, 2, 3, 4, 5, 6, 7, 8, 9});
      final wrong = g.cells.indexOf(5);
      expect(g.tap(wrong), isFalse); // まだ1
      for (var n = 1; n <= 9; n++) {
        expect(g.tap(g.cells.indexOf(n)), isTrue);
      }
      expect(g.finished, isTrue);
    });

    test('coins scale with speed', () {
      expect(OrderGame.coinsForSeconds(10), 16);
      expect(OrderGame.coinsForSeconds(18), 10);
      expect(OrderGame.coinsForSeconds(30), 6);
    });
  });
}
