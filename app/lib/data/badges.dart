/// バッジちょう(docs/game-design.md §17)の一覧。
///
/// セーブには [BadgeDef.key] で残るので、key は変えない。足すときは末尾に。
library;

/// バッジ1つ。
class BadgeDef {
  final String key;
  final String emoji;

  /// バッジの名前(ひらがな・カタカナ)。
  final String name;

  /// どうすれば もらえるか(こども向けの ひとこと)。
  final String howTo;

  const BadgeDef(this.key, this.emoji, this.name, this.howTo);
}

/// バッジ1つで もらえるコイン。
const badgeRewardCoins = 20;

/// 「ぜんぶの ゲーム」の目標数。あそぶ一覧(screens/game_registry.dart)の数と
/// 同じでなければならない(test/badges_test.dart が確かめる)。
const badgeAllGamesCount = 21;

const badgeDefs = [
  // そだてる
  BadgeDef('hatch', '🐣', 'たまごが かえった', 'たまごを タッチして かえそう'),
  BadgeDef('king1', '👑', 'はじめての キング', 'キングまで そだてよう'),
  BadgeDef('king3', '🏰', 'キング 3たい', '3しゅるいを キングに しよう'),
  BadgeDef('king8', '🌟', 'キング 8たい', '8しゅるいを キングに しよう'),
  BadgeDef('kingAll', '🏆', 'ずかん コンプリート', 'ぜんぶの いきものを キングに しよう'),
  // かく・ぬる
  BadgeDef('paint1', '🎨', 'はじめての もよう', 'おえかきで もようを かこう'),
  BadgeDef('paint10', '🖌️', 'もよう 10まい', 'もようを 10かい かこう'),
  BadgeDef('color1', '🖍️', 'はじめての ぬりえ', 'ぬりえを 1まい ぜんぶ ぬろう'),
  BadgeDef('colorAll', '🌈', 'ぬりえ マスター', 'さいしょの 8まいを ぜんぶ ぬろう'),
  BadgeDef('frame', '🖼️', 'おへやに かざった', 'ぬりえを ホームに かざろう'),
  // あそぶ
  BadgeDef('game1', '🎮', 'はじめての ゲーム', 'ゲームで あそぼう'),
  BadgeDef('game30', '🕹️', 'ゲーム 30かい', 'ゲームで 30かい あそぼう'),
  BadgeDef('gameAll', '🎪', 'ぜんぶの ゲーム', 'ぜんぶの ゲームで あそぼう'),
  BadgeDef('bigScore', '💯', 'だいせいこう', 'ゲームで 20コイン いじょう とろう'),
  BadgeDef('kanaAll', '✏️', 'なぞり めいじん', 'ひらがな 11もじを うまく なぞろう'),
  // おせわ・おかいもの
  BadgeDef('pet100', '🤚', 'なでなで 100かい', '100かい なでなで しよう'),
  BadgeDef('feed30', '🍙', 'ごはん 30かい', 'ごはんを 30かい あげよう'),
  BadgeDef('coin500', '🪙', 'おかねもち', 'コインを 500まい ためよう'),
  BadgeDef('item10', '🎩', 'おしゃれさん', 'きせかえを 10こ あつめよう'),
  BadgeDef('bg5', '🏞️', 'はいけい コレクター', 'はいけいを 5まい あつめよう'),
];

/// [key] のバッジ。無ければ null(消した版のセーブ)。
BadgeDef? badgeByKey(String key) {
  for (final badge in badgeDefs) {
    if (badge.key == key) return badge;
  }
  return null;
}
