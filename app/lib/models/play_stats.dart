/// あそんだ記録(バッジちょうの判定に使う。docs/game-design.md §17)。
///
/// 数える対象は バッジの目標にあるものだけ。端末ローカルで、あいことばには含めない。
class PlayStats {
  /// ゲームを開いた回数。
  int games = 0;

  /// なでなでした回数。
  int pets = 0;

  /// ごはんをあげた回数。
  int feeds = 0;

  /// もよう(おえかき)を保存した回数。
  int paints = 0;

  /// あそんだことのあるゲーム(あそぶ一覧の key)。
  Set<String> playedGames = {};

  /// ぜんぶ塗って保存したことのある ぬりえ(絵の key)。
  Set<String> coloredPages = {};

  /// ★2 以上でなぞれた ひらがな。
  Set<String> tracedKana = {};

  /// ゲームで「だいせいこう」(20コイン以上)を取ったことがある。
  bool bigScore = false;

  /// ぬりえを ホームに かざったことがある。
  bool framed = false;

  Map<String, dynamic> toJson() => {
    'games': games,
    'pets': pets,
    'feeds': feeds,
    'paints': paints,
    'playedGames': playedGames.toList(),
    'coloredPages': coloredPages.toList(),
    'tracedKana': tracedKana.toList(),
    'bigScore': bigScore,
    'framed': framed,
  };

  /// 保存データから読む。無い・壊れている値は 0 / 空 / false にする
  /// (記録が読めなくても、ほかのセーブデータは失わない)。
  static PlayStats parse(Object? json) {
    final stats = PlayStats();
    if (json is! Map<String, dynamic>) return stats;
    int count(String key) {
      final v = json[key];
      return v is int && v > 0 ? v : 0;
    }

    Set<String> names(String key) {
      final v = json[key];
      return v is List ? v.whereType<String>().toSet() : {};
    }

    return stats
      ..games = count('games')
      ..pets = count('pets')
      ..feeds = count('feeds')
      ..paints = count('paints')
      ..playedGames = names('playedGames')
      ..coloredPages = names('coloredPages')
      ..tracedKana = names('tracedKana')
      ..bigScore = json['bigScore'] == true
      ..framed = json['framed'] == true;
  }
}
