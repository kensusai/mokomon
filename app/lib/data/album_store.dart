import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/album.dart';

/// インフラ層: さくひんアルバムの永続化(shared_preferences)。
///
/// メインのセーブ(`SaveStore`)とは別のキーに書く。アルバムが変わったとき
/// (絵を足す・消す)だけ書けばよく、操作のたびに走るメインの保存を太らせない。
class AlbumStore {
  static const prefsKey = 'mokomon-album-v1';

  Future<void> save(Album album) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(prefsKey, jsonEncode(album.toJson()));
  }

  /// 保存データから復元する。無い・壊れているときは空のアルバムを返す。
  Future<Album> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(prefsKey);
    if (raw == null) return Album();
    try {
      return Album.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return Album();
    }
  }
}
