import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 層の依存方向(docs/frontend.md「ディレクトリ構成」)を機械で確かめる。
/// 文書に書くだけの決まりは破られても気づけないため(docs/review-findings.md #107)。
void main() {
  /// [dir] 直下の Dart ファイルの import 先を「ファイル → import 文字列」で返す。
  Map<String, List<String>> importsOf(String dir) {
    final importLine = RegExp(
      r'''^import\s+['"]([^'"]+)['"]''',
      multiLine: true,
    );
    return {
      for (final file in Directory(dir).listSync().whereType<File>())
        if (file.path.endsWith('.dart'))
          file.path: [
            for (final m in importLine.allMatches(file.readAsStringSync()))
              m.group(1)!,
          ],
    };
  }

  void expectNoImport(String dir, bool Function(String) forbidden, String why) {
    for (final entry in importsOf(dir).entries) {
      final bad = entry.value.where(forbidden).toList();
      expect(bad, isEmpty, reason: '${entry.key}: $why');
    }
  }

  bool isUi(String i) =>
      i.contains('/screens/') ||
      i.contains('/widgets/') ||
      i.startsWith('package:material_ui/') ||
      i.startsWith('package:cupertino_ui/') ||
      i.startsWith('package:flutter/material.dart') ||
      i.startsWith('package:flutter/widgets.dart') ||
      i.startsWith('package:flutter/cupertino.dart');

  test('models / data / logic do not depend on the UI', () {
    for (final dir in ['lib/models', 'lib/data', 'lib/logic']) {
      expectNoImport(
        dir,
        isUi,
        'UI(screens / widgets / Flutter のウィジェット)に依存しない',
      );
    }
  });

  test('models import no package (pure Dart plus the static masters)', () {
    expectNoImport(
      'lib/models',
      (i) => i.startsWith('package:'),
      'models は Flutter・プラグインを import しない',
    );
    expectNoImport(
      'lib/models',
      (i) => i.contains('/logic/') || i.contains('/audio/'),
      'models は logic / audio に依存しない',
    );
  });

  test('plugins are imported only where they are wrapped', () {
    final users = <String>[];
    for (final dir in Directory('lib').listSync().whereType<Directory>()) {
      for (final entry in importsOf(dir.path).entries) {
        if (entry.value.any(
          (i) =>
              i.startsWith('package:shared_preferences/') ||
              i.startsWith('package:audioplayers/'),
        )) {
          users.add(entry.key);
        }
      }
    }
    expect(users..sort(), [
      'lib/audio/sfx_player.dart',
      'lib/data/album_store.dart',
      'lib/data/save_store.dart',
    ]);
  });
}
