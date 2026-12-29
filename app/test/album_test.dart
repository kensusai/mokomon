import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mokomon/data/album_store.dart';
import 'package:mokomon/data/save_store.dart';
import 'package:mokomon/logic/game_controller.dart';
import 'package:mokomon/models/album.dart';
import 'package:mokomon/models/game_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// さくひんアルバム(docs/game-design.md §15)。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // 中身は問わないので、ちがう base64 文字列を模様のかわりにする
  String pattern(int n) => base64Encode([n, n, n]);
  AlbumEntry entry(int n) => AlbumEntry(
    pattern: pattern(n),
    species: 0,
    stage: 2,
    color: 0xFF7ED9A7,
    savedAtMs: 1000 + n,
  );

  group('Album', () {
    test('keeps the newest work first', () {
      final album = Album()
        ..add(entry(1))
        ..add(entry(2));
      expect(album.entries.map((e) => e.pattern), [pattern(2), pattern(1)]);
    });

    test('saving the same picture twice in a row adds it once', () {
      final album = Album()..add(entry(1));
      expect(album.add(entry(1)), isFalse);
      expect(album.entries, hasLength(1));
      // あいだに別の絵をはさめば、同じ絵もまた入る
      album.add(entry(2));
      expect(album.add(entry(1)), isTrue);
      expect(album.entries, hasLength(3));
    });

    test('drops the oldest work once it is full', () {
      final album = Album();
      for (var n = 0; n < Album.maxEntries + 3; n++) {
        album.add(entry(n));
      }
      expect(album.entries, hasLength(Album.maxEntries));
      expect(album.entries.first.pattern, pattern(Album.maxEntries + 2));
      expect(album.entries.last.pattern, pattern(3), reason: '0〜2 が おしだされる');
    });

    test('round-trips through JSON', () {
      final album = Album()
        ..add(entry(1))
        ..add(entry(2));
      final back = Album.fromJson(
        jsonDecode(jsonEncode(album.toJson())) as Map<String, dynamic>,
      );
      expect(back.entries, hasLength(2));
      expect(back.entries.first.pattern, pattern(2));
      expect(back.entries.first.species, 0);
      expect(back.entries.first.stage, 2);
      expect(back.entries.first.color, 0xFF7ED9A7);
      expect(back.entries.first.savedAtMs, 1002);
    });

    test('broken entries are skipped and broken values are clamped', () {
      final back = Album.fromJson({
        'entries': [
          {'pattern': '!!not base64!!', 'species': 0, 'stage': 2},
          'not a map',
          {'pattern': pattern(5), 'species': 999, 'stage': -4},
        ],
      });
      expect(back.entries, hasLength(1));
      expect(back.entries.single.pattern, pattern(5));
      expect(back.entries.single.stage, 1, reason: 'たまご(0)には もようが ない');
      expect(back.entries.single.species, lessThan(999));
    });
  });

  group('AlbumStore', () {
    test('saves under its own key and loads it back', () async {
      final store = AlbumStore();
      await store.save(Album()..add(entry(7)));
      final loaded = await store.load();
      expect(loaded.entries.single.pattern, pattern(7));
    });

    test('a missing or corrupt album loads as empty', () async {
      expect((await AlbumStore().load()).entries, isEmpty);
      SharedPreferences.setMockInitialValues({AlbumStore.prefsKey: '{broken'});
      expect((await AlbumStore().load()).entries, isEmpty);
    });
  });

  group('GameController album', () {
    GameController controller({Album? album}) => GameController(
      GameState()
        ..stage = 2
        ..species = 3,
      SaveStore(),
      album: album,
    );

    test('saving a painting adds it to the album with who wore it', () async {
      final c = controller();
      c.savePaint(pattern(1));
      final e = c.album.entries.single;
      expect(e.pattern, pattern(1));
      expect(e.species, 3);
      expect(e.stage, 2);
      expect(e.color, c.state.color);
      // アルバムは べつの キーに ほぞんされる(メインのセーブを ふとらせない)
      await Future<void>.delayed(Duration.zero);
      expect((await AlbumStore().load()).entries.single.pattern, pattern(1));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(AlbumStore.prefsKey), isNotNull);
    });

    test('wearing a work puts its pattern on the current creature', () {
      final c = controller(
        album: Album()
          ..add(entry(1))
          ..add(entry(2)),
      );
      final xp = c.state.xp;
      c.wearAlbum(1);
      expect(c.state.pattern, pattern(1));
      expect(c.state.xp, xp, reason: 'きせかえるだけでは そだたない');
      expect(c.album.entries, hasLength(2), reason: 'アルバムは へらない');
    });

    test('deleting a work removes only that one', () async {
      final c = controller(
        album: Album()
          ..add(entry(1))
          ..add(entry(2)),
      );
      c.state.pattern = pattern(2);
      c.deleteAlbum(0);
      expect(c.album.entries.single.pattern, pattern(1));
      expect(c.state.pattern, pattern(2), reason: 'きている もようは そのまま');
      await Future<void>.delayed(Duration.zero);
      expect((await AlbumStore().load()).entries, hasLength(1));
    });

    test('an out-of-range index is ignored', () {
      final c = controller(album: Album()..add(entry(1)));
      c.wearAlbum(5);
      c.deleteAlbum(-1);
      expect(c.state.pattern, isNull);
      expect(c.album.entries, hasLength(1));
    });
  });
}
