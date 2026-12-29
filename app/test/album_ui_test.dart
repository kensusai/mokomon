import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokomon/models/album.dart';
import 'package:mokomon/models/game_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// さくひんアルバムの画面フロー(docs/game-design.md §15)。
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // 1x1 の本物の PNG(デコードできる模様)。2まいは中身がちがう。
  const patternA =
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==';
  const patternB =
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

  Album twoWorks() => Album()
    ..add(
      const AlbumEntry(
        pattern: patternA,
        species: 0,
        stage: 2,
        color: 0xFF7ED9A7,
        savedAtMs: 1,
      ),
    )
    ..add(
      const AlbumEntry(
        pattern: patternB,
        species: 0,
        stage: 2,
        color: 0xFFFF9CC2,
        savedAtMs: 2,
      ),
    );

  Future<void> openAlbum(WidgetTester tester) async {
    await tester.tap(find.text('🖼️'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('an empty album tells how to fill it', (tester) async {
    await bootApp(tester, state: GameState()..stage = 1);
    await openAlbum(tester);
    expect(find.text('🖼️ さくひん アルバム'), findsOneWidget);
    expect(find.textContaining('まだ さくひんが ないよ'), findsOneWidget);
    expect(find.byKey(const ValueKey('album-wear')), findsNothing);
    await tester.tap(find.text('とじる'));
    await drainTimers(tester);
  });

  testWidgets('choosing a work and wearing it changes the pattern', (
    tester,
  ) async {
    final c = await bootApp(
      tester,
      state: GameState()..stage = 2,
      album: twoWorks(),
    );
    await openAlbum(tester);
    // えらぶまでは「きせる」「すてる」は出ない
    expect(find.byKey(const ValueKey('album-wear')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('album-1'))); // ふるい方(A)
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('album-wear')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(c.state.pattern, patternA);
    expect(find.text('🖼️ さくひん アルバム'), findsNothing, reason: 'きせたら とじる');
    expect(c.album.entries, hasLength(2));
    await drainTimers(tester);
  });

  testWidgets('throwing a work away needs a second tap', (tester) async {
    final c = await bootApp(
      tester,
      state: GameState()..stage = 2,
      album: twoWorks(),
    );
    await openAlbum(tester);

    await tester.tap(find.byKey(const ValueKey('album-0'))); // あたらしい方(B)
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('album-delete')));
    await tester.pump();
    expect(c.album.entries, hasLength(2), reason: '1かいめでは きえない');
    expect(find.text('ほんとに すてる?'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('album-delete')));
    await tester.pump();
    expect(c.album.entries.single.pattern, patternA);
    expect(find.byKey(const ValueKey('album-wear')), findsNothing);
    await tester.tap(find.text('とじる'));
    await drainTimers(tester);
  });

  testWidgets('choosing another work cancels the pending throw-away', (
    tester,
  ) async {
    final c = await bootApp(
      tester,
      state: GameState()..stage = 2,
      album: twoWorks(),
    );
    await openAlbum(tester);
    await tester.tap(find.byKey(const ValueKey('album-0')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('album-delete')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('album-1')));
    await tester.pump();
    expect(find.text('🗑️ すてる'), findsOneWidget);
    expect(c.album.entries, hasLength(2));
    await tester.tap(find.text('とじる'));
    await drainTimers(tester);
  });
}
