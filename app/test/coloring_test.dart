import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mokomon/data/album_store.dart';
import 'package:mokomon/data/coloring_pages.dart';
import 'package:mokomon/data/save_store.dart';
import 'package:mokomon/logic/coloring_game.dart';
import 'package:mokomon/logic/game_controller.dart';
import 'package:mokomon/models/album.dart';
import 'package:mokomon/models/coloring.dart';
import 'package:mokomon/models/game_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ぬりえ(docs/game-design.md §16)。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const pink = 0xFFFF6EA6, blue = 0xFF54B9FF;
  final page = coloringPages.first;

  /// 部分 [i] の中の、ほかの部分に隠れていない点。
  Offset pointIn(ColoringPage page, int i) {
    final bounds = page.regions[i].getBounds();
    for (var y = bounds.top + 2; y < bounds.bottom; y += 3) {
      for (var x = bounds.left + 2; x < bounds.right; x += 3) {
        if (page.regionAt(Offset(x, y)) == i) return Offset(x, y);
      }
    }
    fail('${page.key}: region $i is completely hidden');
  }

  group('coloring pages', () {
    test('there are 8 pages plus 12 secret ones, with unique keys', () {
      expect(coloringPages, hasLength(20));
      expect(coloringPages.map((p) => p.key).toSet(), hasLength(20));
      expect(coloringPages.map((p) => p.name).toSet(), hasLength(20));
    });

    test(
      'every region can be reached by a tap and stays inside the canvas',
      () {
        for (final page in coloringPages) {
          expect(
            page.regions.length,
            greaterThanOrEqualTo(6),
            reason: page.key,
          );
          for (var i = 0; i < page.regions.length; i++) {
            pointIn(page, i); // かくれて ぬれない部分が ないこと
            final b = page.regions[i].getBounds();
            expect(
              b.left >= 0 && b.top >= 0 && b.right <= 300 && b.bottom <= 300,
              isTrue,
              reason: '${page.key}: region $i = $b',
            );
          }
        }
      },
    );

    test('a tap outside the picture hits nothing', () {
      expect(page.regionAt(const Offset(2, 2)), isNull);
    });
  });

  group('ColoringSession', () {
    test('painting fills the region under the finger', () {
      final s = ColoringSession(page);
      expect(s.isEmpty, isTrue);
      expect(s.paintAt(pointIn(page, 0), pink), 0);
      expect(s.colors[0], pink);
      expect(s.isEmpty, isFalse);
      expect(s.paintAt(const Offset(2, 2), pink), isNull, reason: 'そとは ぬれない');
    });

    test('undo steps back one fill at a time, also over a repaint', () {
      final s = ColoringSession(page);
      s.paintAt(pointIn(page, 0), pink);
      s.paintAt(pointIn(page, 0), blue);
      s.paintAt(pointIn(page, 1), pink);
      expect(s.undo(), isTrue);
      expect(s.colors[1], isNull);
      expect(s.undo(), isTrue);
      expect(s.colors[0], pink);
      expect(s.undo(), isTrue);
      expect(s.colors[0], isNull);
      expect(s.canUndo, isFalse);
      expect(s.undo(), isFalse);
    });

    test('painting the same color again is not an undo step', () {
      final s = ColoringSession(page);
      s.paintAt(pointIn(page, 0), pink);
      s.paintAt(pointIn(page, 0), pink);
      s.undo();
      expect(s.colors[0], isNull);
    });

    test('is complete once every region has a color', () {
      final s = ColoringSession(page);
      for (var i = 0; i < page.regions.length; i++) {
        expect(s.complete, isFalse);
        s.paintAt(pointIn(page, i), pink);
      }
      expect(s.complete, isTrue);
      final work = s.toWork(savedAtMs: 5);
      expect(work.pageKey, page.key);
      expect(work.complete, isTrue);
      expect(work.colors, everyElement(pink));
    });
  });

  group('ColoringWork', () {
    test('round-trips through JSON, keeping unpainted regions', () {
      final work = ColoringWork(
        pageKey: page.key,
        colors: [
          pink,
          null,
          blue,
          ...List.filled(page.regions.length - 3, null),
        ],
        savedAtMs: 9,
      );
      final back = ColoringWork.tryParse(jsonDecode(jsonEncode(work.toJson())));
      expect(back!.pageKey, page.key);
      expect(back.colors.take(3), [pink, null, blue]);
      expect(back.savedAtMs, 9);
      expect(back.complete, isFalse);
    });

    test(
      'an unknown page is dropped; a wrong color list is fitted to the page',
      () {
        expect(
          ColoringWork.tryParse({'page': 'no-such-page', 'colors': <int>[]}),
          isNull,
        );
        expect(ColoringWork.tryParse('nope'), isNull);
        final short = ColoringWork.tryParse({
          'page': page.key,
          'colors': [pink, 'x'],
        });
        expect(short!.colors, hasLength(page.regions.length));
        expect(short.colors[0], pink);
        expect(short.colors[1], isNull);
      },
    );
  });

  group('Album pictures', () {
    ColoringWork work(int color, {int at = 0}) => ColoringWork(
      pageKey: page.key,
      colors: List.filled(page.regions.length, color),
      savedAtMs: at,
    );

    test('pictures pile up newest first, apart from the patterns', () {
      final album = Album()
        ..addPicture(work(pink))
        ..addPicture(work(blue));
      expect(album.pictures.first.colors.first, blue);
      expect(album.entries, isEmpty);
      expect(album.addPicture(work(blue)), isFalse, reason: 'おなじ絵は つづけて入れない');
    });

    test('pictures are capped and survive a JSON round trip', () {
      final album = Album();
      for (var n = 0; n < Album.maxEntries + 2; n++) {
        album.addPicture(work(0xFF000000 + n));
      }
      expect(album.pictures, hasLength(Album.maxEntries));
      final back = Album.fromJson(
        jsonDecode(jsonEncode(album.toJson())) as Map<String, dynamic>,
      );
      expect(back.pictures, hasLength(Album.maxEntries));
      expect(
        back.pictures.first.colors.first,
        0xFF000000 + Album.maxEntries + 1,
      );
    });
  });

  group('GameController coloring', () {
    GameController controller() =>
        GameController(GameState()..stage = 1, SaveStore());
    ColoringWork full(int color) => ColoringWork(
      pageKey: page.key,
      colors: List.filled(page.regions.length, color),
      savedAtMs: 0,
    );
    ColoringWork partial() => ColoringWork(
      pageKey: page.key,
      colors: [pink, ...List.filled(page.regions.length - 1, null)],
      savedAtMs: 0,
    );

    test('a finished picture is filed and rewarded like a painting', () async {
      final c = controller();
      final happy = c.state.happy;
      c.saveColoring(full(pink));
      expect(c.album.pictures, hasLength(1));
      expect(c.state.happy, happy + 8);
      expect(c.state.xp, 4);
      await Future<void>.delayed(Duration.zero);
      expect((await AlbumStore().load()).pictures, hasLength(1));
    });

    test('an unfinished picture is filed without a reward', () {
      final c = controller();
      final happy = c.state.happy;
      c.saveColoring(partial());
      expect(c.album.pictures, hasLength(1));
      expect(c.state.happy, happy);
      expect(c.state.xp, 0);
    });

    test('saving the same finished picture twice rewards once', () {
      final c = controller();
      c.saveColoring(full(pink));
      c.saveColoring(full(pink));
      expect(c.album.pictures, hasLength(1));
      expect(c.state.xp, 4);
    });

    test('a picture can be hung on the home screen and taken down', () {
      final c = controller();
      c.saveColoring(full(pink));
      c.saveColoring(full(blue));
      c.framePicture(1);
      expect(c.state.framed!.colors.first, pink);
      // かざった絵は アルバムから すてても のこる
      c.deletePicture(1);
      expect(c.album.pictures, hasLength(1));
      expect(c.state.framed!.colors.first, pink);
      c.unframePicture();
      expect(c.state.framed, isNull);
      c.framePicture(7); // はんいがい
      expect(c.state.framed, isNull);
    });

    test('the hung picture is part of the main save', () {
      final s = GameState()
        ..stage = 1
        ..framed = full(pink);
      final back = GameState()
        ..loadJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);
      expect(back.framed!.pageKey, page.key);
      expect(back.framed!.colors.first, pink);
      // こわれた値は「かざっていない」に落とす
      final broken = GameState()
        ..loadJson({
          ...s.toJson(),
          'framed': {'page': 'gone'},
        });
      expect(broken.framed, isNull);
    });
  });
}
