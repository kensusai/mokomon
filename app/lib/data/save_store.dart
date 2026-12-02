import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/game_state.dart';

/// インフラ層: GameState の永続化(shared_preferences)。
/// ドメイン(GameState)は本クラスに依存しない。docs/game-design.md §2。
class SaveStore {
  static const _prefsKey = 'mokomon-v1';

  Future<void> save(GameState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(state.toJson()));
  }

  /// 保存データから復元し、オフライン減衰を適用する。
  /// データが無い/壊れている場合は初期状態を返す。
  Future<GameState> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null) return GameState();
    try {
      return GameState()
        ..loadJson(jsonDecode(raw) as Map<String, dynamic>)
        ..applyOfflineDecay();
    } catch (_) {
      // loadJson は読めたところまで書き換えてから投げるので、半端な状態を
      // 返さず作り直す(返すと次の保存で元データを上書きしてしまう。#76)。
      return GameState();
    }
  }
}
