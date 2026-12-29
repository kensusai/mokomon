/// バッジちょう(docs/game-design.md §17)の判定。
library;

import '../data/badges.dart';
import '../data/coloring_pages.dart';
import '../data/species.dart';
import '../models/game_state.dart';
import 'trace_game.dart';

/// いまの状態で条件を満たしているバッジの key。
///
/// 「もらったことがある」は [GameState.badges] に残す(コインを使って条件を
/// 外れても、もらったバッジは消えない)。ここは「いま満たしているか」だけを見る。
Set<String> earnedBadgeKeys(GameState s) {
  final stats = s.stats;
  final kings = s.collection.where((owned) => owned).length;
  final hatched = s.stage >= 1 || s.roster.isNotEmpty || kings > 0;
  // ひみつの絵は数えない(バッジで開く絵を、バッジの条件にしない)
  final basePages = [
    for (final page in coloringPages)
      if (page.unlockBadges == 0) page.key,
  ];
  final rules = <String, bool>{
    'hatch': hatched,
    'king1': kings >= 1,
    'king3': kings >= 3,
    'king8': kings >= 8,
    'kingAll': kings >= speciesList.length,
    'paint1': stats.paints >= 1,
    'paint10': stats.paints >= 10,
    'color1': stats.coloredPages.isNotEmpty,
    'colorAll': basePages.every(stats.coloredPages.contains),
    'frame': stats.framed,
    'game1': stats.games >= 1,
    'game30': stats.games >= 30,
    'gameAll': stats.playedGames.length >= badgeAllGamesCount,
    'bigScore': stats.bigScore,
    'kanaAll': stats.tracedKana.length >= TraceShape.kanas.length,
    'pet100': stats.pets >= 100,
    'feed30': stats.feeds >= 30,
    'coin500': s.coins >= 500,
    'item10': s.owned.length >= 10,
    'bg5': s.ownedBg.length >= 5,
  };
  assert(
    rules.length == badgeDefs.length &&
        badgeDefs.every((b) => rules.containsKey(b.key)),
    'every badge in data/badges.dart needs a rule here',
  );
  return {
    for (final entry in rules.entries)
      if (entry.value) entry.key,
  };
}
