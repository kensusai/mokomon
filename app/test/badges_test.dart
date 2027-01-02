import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mokomon/data/badges.dart';
import 'package:mokomon/data/coloring_pages.dart';
import 'package:mokomon/data/foods.dart';
import 'package:mokomon/data/save_store.dart';
import 'package:mokomon/data/species.dart';
import 'package:mokomon/logic/badges.dart';
import 'package:mokomon/logic/game_controller.dart';
import 'package:mokomon/logic/trace_game.dart';
import 'package:mokomon/models/coloring.dart';
import 'package:mokomon/models/game_state.dart';
import 'package:mokomon/models/play_stats.dart';
import 'package:mokomon/screens/game_registry.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// バッジちょう(docs/game-design.md §17)。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('badge master', () {
    test('there are 20 badges with unique keys', () {
      expect(badgeDefs, hasLength(20));
      expect(badgeDefs.map((b) => b.key).toSet(), hasLength(20));
    });

    test('the "all games" goal matches the real number of games', () {
      expect(badgeAllGamesCount, gameRegistry.length);
    });
  });

  group('earnedBadgeKeys', () {
    test('a fresh egg has earned nothing', () {
      expect(earnedBadgeKeys(GameState()), isEmpty);
    });

    test('growing: hatching and kings', () {
      final s = GameState()..stage = 1;
      expect(earnedBadgeKeys(s), {'hatch'});
      s.collection[0] = true;
      expect(earnedBadgeKeys(s), containsAll(['hatch', 'king1']));
      expect(earnedBadgeKeys(s), isNot(contains('king3')));
      for (var i = 0; i < 3; i++) {
        s.collection[i] = true;
      }
      expect(earnedBadgeKeys(s), contains('king3'));
      s.collection = List.filled(speciesList.length, true);
      expect(earnedBadgeKeys(s), containsAll(['king8', 'kingAll']));
    });

    test('painting and coloring', () {
      final s = GameState()..stats.paints = 1;
      expect(earnedBadgeKeys(s), contains('paint1'));
      s.stats.paints = 10;
      expect(earnedBadgeKeys(s), contains('paint10'));
      s.stats.coloredPages.add(coloringPages.first.key);
      expect(earnedBadgeKeys(s), contains('color1'));
      expect(earnedBadgeKeys(s), isNot(contains('colorAll')));
      // ひみつの絵は かぞえない(さいしょから ぬれる絵が ぜんぶ)
      s.stats.coloredPages.addAll([
        for (final p in coloringPages)
          if (p.unlockBadges == 0) p.key,
      ]);
      expect(earnedBadgeKeys(s), contains('colorAll'));
      s.stats.framed = true;
      expect(earnedBadgeKeys(s), contains('frame'));
    });

    test('playing', () {
      final s = GameState()..stats.games = 1;
      expect(earnedBadgeKeys(s), contains('game1'));
      s.stats.games = 30;
      expect(earnedBadgeKeys(s), contains('game30'));
      s.stats.playedGames.addAll([for (final g in gameRegistry) g.key]);
      expect(earnedBadgeKeys(s), contains('gameAll'));
      s.stats.bigScore = true;
      expect(earnedBadgeKeys(s), contains('bigScore'));
      s.stats.tracedKana.addAll([for (final k in TraceShape.kanas) k.glyph!]);
      expect(earnedBadgeKeys(s), contains('kanaAll'));
    });

    test('caring, saving and shopping', () {
      final s = GameState()
        ..stats.pets = 100
        ..stats.feeds = 30
        ..coins = 500
        ..owned = {for (var i = 0; i < 10; i++) 'item$i'}
        ..ownedBg = {for (var i = 0; i < 5; i++) 'bg$i'};
      expect(
        earnedBadgeKeys(s),
        containsAll(['pet100', 'feed30', 'coin500', 'item10', 'bg5']),
      );
    });

    test('every badge can be earned by some state', () {
      final s = GameState()
        ..stage = 1
        ..coins = 500
        ..collection = List.filled(speciesList.length, true)
        ..owned = {for (var i = 0; i < 10; i++) 'item$i'}
        ..ownedBg = {for (var i = 0; i < 5; i++) 'bg$i'}
        ..stats.paints = 10
        ..stats.games = 30
        ..stats.pets = 100
        ..stats.feeds = 30
        ..stats.bigScore = true
        ..stats.framed = true;
      s.stats.coloredPages.addAll([for (final p in coloringPages) p.key]);
      s.stats.playedGames.addAll([for (final g in gameRegistry) g.key]);
      s.stats.tracedKana.addAll([for (final k in TraceShape.kanas) k.glyph!]);
      expect(earnedBadgeKeys(s), {for (final b in badgeDefs) b.key});
    });
  });

  group('PlayStats', () {
    test('round-trips through the main save; broken values fall back', () {
      final s = GameState()
        ..stats.games = 7
        ..stats.pets = 3
        ..stats.bigScore = true
        ..badges = {'hatch'};
      s.stats.playedGames.add('catch');
      s.stats.tracedKana.add('し');
      final back = GameState()
        ..loadJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);
      expect(back.stats.games, 7);
      expect(back.stats.pets, 3);
      expect(back.stats.bigScore, isTrue);
      expect(back.stats.playedGames, {'catch'});
      expect(back.stats.tracedKana, {'し'});
      expect(back.badges, {'hatch'});

      final broken = PlayStats.parse({
        'games': -5,
        'pets': 'x',
        'playedGames': 3,
      });
      expect(broken.games, 0);
      expect(broken.pets, 0);
      expect(broken.playedGames, isEmpty);
      expect(PlayStats.parse(null).games, 0);
    });
  });

  group('GameController badges', () {
    GameController controller([GameState? s]) =>
        GameController(s ?? (GameState()..stage = 1), SaveStore());

    test('a new badge pays coins once and is reported once', () {
      final c = controller(GameState()); // たまご
      expect(c.awardNewBadges(), isEmpty);
      c.state.stage = 1;
      c.pet();
      expect(c.state.coins, 10, reason: '画面が うけとるまでは ふえない');
      expect(c.awardNewBadges().map((b) => b.key), ['hatch']);
      expect(c.state.badges, {'hatch'});
      expect(c.state.coins, 10 + badgeRewardCoins);
      expect(c.awardNewBadges(), isEmpty, reason: '2かいは もらえない');
      expect(c.state.coins, 10 + badgeRewardCoins);
    });

    test('a badge stays even when its condition stops holding', () {
      final c = controller(
        GameState()
          ..stage = 1
          ..coins = 500,
      );
      c.awardNewBadges();
      expect(c.state.badges, contains('coin500'));
      c.state.coins = 0;
      expect(c.awardNewBadges(), isEmpty);
      expect(c.state.badges, contains('coin500'));
    });

    test('actions are counted', () {
      final c = controller();
      c.pet();
      c.pet();
      expect(c.state.stats.pets, 2);
      c.state.coins = 100;
      c.state.hunger = 0;
      c.feed(foods.first);
      expect(c.state.stats.feeds, 1);
      c.savePaint(base64Encode([1, 2, 3]));
      expect(c.state.stats.paints, 1);
      c.recordGameOpened('catch');
      c.recordGameOpened('catch');
      c.recordGameOpened('whack');
      expect(c.state.stats.games, 3);
      expect(c.state.stats.playedGames, {'catch', 'whack'});
      c.finishMinigame(bigScoreCoins);
      expect(c.state.stats.bigScore, isTrue);
      c.recordKanaTraced('し');
      expect(c.state.stats.tracedKana, {'し'});
    });

    test('only a finished coloring counts toward the coloring goals', () {
      final c = controller();
      final page = coloringPages.first;
      c.saveColoring(
        ColoringWork(
          pageKey: page.key,
          colors: [1, ...List.filled(page.regions.length - 1, null)],
          savedAtMs: 0,
        ),
      );
      expect(c.state.stats.coloredPages, isEmpty);
      c.saveColoring(
        ColoringWork(
          pageKey: page.key,
          colors: List.filled(page.regions.length, 1),
          savedAtMs: 0,
        ),
      );
      expect(c.state.stats.coloredPages, {page.key});
      c.framePicture(0);
      expect(c.state.stats.framed, isTrue);
      expect(
        c.awardNewBadges().map((b) => b.key),
        containsAll(['color1', 'frame']),
      );
    });
  });

  group('secret coloring pages', () {
    test('twelve pages open one at a time, the last with every badge', () {
      final secret = [
        for (final p in coloringPages)
          if (p.unlockBadges > 0) p,
      ];
      // 2こごとに1まい。5・10・15 は はじめの3まい(もう開けた子のために変えない)
      expect(secret.map((p) => p.unlockBadges), [
        2, 4, 5, 6, 8, 10, 12, 14, 15, 16, 18, 20, //
      ]);
      expect(secret.last.unlockBadges, badgeDefs.length);
      expect(coloringPageByKey('ousama')!.unlockBadges, 5);
      expect(coloringPageByKey('ufo')!.unlockBadges, 10);
      expect(coloringPageByKey('onigiri')!.unlockBadges, 15);
      expect(coloringPages.where((p) => p.unlockBadges == 0), hasLength(8));
      expect(secret.first.isUnlocked(1), isFalse);
      expect(secret.first.isUnlocked(2), isTrue);
      expect(coloringPages.first.isUnlocked(0), isTrue);
    });
  });
}
