import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mokomon/data/save_store.dart';
import 'package:mokomon/data/species.dart';
import 'package:mokomon/models/game_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// チェックサムの合うあいことばを、任意のフィールド列から手作りする。
String codeOf(List<Object> fields) {
  final body = fields.join(',');
  var sum = 0;
  for (final c in body.codeUnits) {
    sum = (sum + c) % 97;
  }
  final b64 = base64Encode(
    utf8.encode('$body;$sum'),
  ).replaceAll(RegExp(r'=+$'), '');
  return 'MOKO-$b64';
}

void main() {
  group('あいことば: 失敗時は状態を変えない (review-findings #75)', () {
    test('a code that fails halfway leaves the state untouched', () {
      final s = GameState()
        ..stage = 1
        ..coins = 12
        ..species = 2;
      final before = jsonEncode(s.toJson()..remove('last'));
      // チェックサムは合うが、ずかんのビット列が数値でない
      final ok = s.loadCode(
        codeOf([2, 4, 0, 99999, 100, 100, 5, 'x', 0, -1, -1]),
      );
      expect(ok, isFalse);
      expect(jsonEncode(s.toJson()..remove('last')), before);
    });

    test('out-of-range fields are clamped (review-findings #88)', () {
      final s = GameState();
      expect(
        s.loadCode(codeOf([2, 9, -5, -1, 500, -20, 99, 0, 0, -1, -1])),
        isTrue,
      );
      expect(s.stage, kingStage);
      expect(s.xp, 0);
      expect(s.coins, 0);
      expect(s.hunger, 100);
      expect(s.happy, 0);
      expect(s.species, speciesList.length - 1);
    });
  });

  group('SaveStore.load: 壊れたセーブは初期状態 (review-findings #76)', () {
    test('a save that fails halfway yields a pristine state', () async {
      SharedPreferences.setMockInitialValues({
        // owned が配列でないため、途中まで読んだところで例外になる
        'mokomon-v1': jsonEncode({
          'v': 2,
          'stage': 4,
          'xp': 300,
          'coins': 777,
          'species': 5,
          'owned': 5,
        }),
      });
      final loaded = await SaveStore().load();
      final fresh = GameState();
      expect(loaded.stage, fresh.stage);
      expect(loaded.coins, fresh.coins);
      expect(loaded.species, fresh.species);
      expect(loaded.color, fresh.color);
    });
  });

  group('たまご抽選 (docs/game-design.md §4)', () {
    GameState threeKings() {
      final s = GameState()..stage = 1;
      for (final i in [0, 1, 2]) {
        s.collection[i] = true;
      }
      return s;
    }

    test('no second golden egg while pika is being raised (#77)', () {
      final s = threeKings()..species = secretSpeciesIndex;
      for (var seed = 0; seed < 20; seed++) {
        expect(s.nextEggSpecies(Random(seed)), isNot(secretSpeciesIndex));
      }
    });

    test('no second golden egg while pika waits in the roster (#77)', () {
      final s = threeKings()..species = 4;
      s.roster.add(CreatureSnapshot.fromJson({'species': secretSpeciesIndex}));
      for (var seed = 0; seed < 20; seed++) {
        expect(s.nextEggSpecies(Random(seed)), isNot(secretSpeciesIndex));
      }
    });

    test('all collected with an empty roster still allows a new egg (#93)', () {
      // あいことばは名簿を運ばないので、全種コンプのコードを復元するとこうなる
      final s = GameState()
        ..stage = kingStage
        ..collection = List.filled(speciesList.length, true);
      expect(s.roster, isEmpty);
      expect(s.needsFarewell, isFalse);
      expect(s.nextEggSpecies(Random(1)), isNot(s.species));
    });
  });

  group('オフライン減衰 (#94)', () {
    test('never raises a stat that is already below the floor', () {
      final s = GameState()
        ..hunger = 0
        ..happy = 5
        ..lastSavedMs = DateTime.now().millisecondsSinceEpoch;
      s.applyOfflineDecay();
      expect(s.hunger, 0);
      expect(s.happy, 5);
    });
  });
}
