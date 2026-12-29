import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../audio/sfx_player.dart';
import '../audio/sound_synth.dart';
import '../data/album_store.dart';
import '../data/backgrounds.dart';
import '../data/badges.dart';
import '../data/foods.dart';
import '../data/items.dart';
import '../data/save_store.dart';
import '../data/species.dart';
import '../models/album.dart';
import '../models/coloring.dart';
import '../models/game_state.dart';
import 'badges.dart';

/// たまごタップの結果。3タップ目で孵化する(docs/game-design.md §4)。
enum EggTapOutcome { crack, hatched }

/// いきもの(またはたまご)をタップした結果。UIは演出だけを担当する。
enum CreatureTapOutcome { crack, hatched, petted, puffed }

/// ショップのセルをタップした結果(docs/game-design.md §7)。
enum ShopTapOutcome { bought, equipped, unequipped, notEnoughCoins }

/// ごはんの結果。失敗理由を UI 側で区別できるよう enum で返す
/// (docs/review-findings.md #52)。
enum FeedOutcome { fed, full, notEnoughCoins }

/// 背景セルをタップした結果(docs/game-design.md §13)。
enum BgTapOutcome { selected, bought, notEnoughCoins }

/// キングのおみやげ(docs/game-design.md §14)。
/// [stamp] があれば限定スタンプ解放、なければ [coins] をもらう。
class KingGift {
  final String? stamp;
  final int coins;
  const KingGift({this.stamp, this.coins = 0});
}

/// おみやげで順に解放される限定スタンプ。
const kingGiftStamps = ['👑', '🎆', '🦄'];

/// ミニゲームで「すごいスコア」とみなすコイン数(勝利曲が流れる)。
const bigScoreCoins = 20;

/// ユースケース層: ゲーム操作とその副作用(通知・保存)をまとめる。
/// UI は本クラス経由でのみ状態を変更する。
class GameController extends ChangeNotifier {
  /// [sfx] はテスト専用: 偽 AudioPlayer を仕込んだ [SfxPlayer] を注入して
  /// 再生内容を検証できる(docs/review-findings.md #22)。
  /// [album] は起動時に `AlbumStore.load()` で読んだものを渡す(省略時は空)。
  GameController(
    this.state,
    this._store, {
    Random? rng,
    SfxPlayer? sfx,
    Album? album,
    AlbumStore? albumStore,
  }) : _rng = rng ?? Random(),
       _sfxOverride = sfx,
       album = album ?? Album(),
       _albumStore = albumStore ?? AlbumStore();

  final GameState state;
  final SaveStore _store;

  /// さくひんアルバム(docs/game-design.md §15)。メインのセーブとは別に保存する。
  final Album album;
  final AlbumStore _albumStore;
  final Random _rng;
  final SfxPlayer? _sfxOverride;
  Timer? _decayTimer;

  /// 効果音(ミュート・BGM選択は state を参照)。
  late final SfxPlayer sfx =
      _sfxOverride ??
      SfxPlayer(enabled: () => state.sound, bgmTrack: () => state.bgmTrack);

  /// アプリ起動中の減衰(10秒ごと)。docs/game-design.md §3。
  void startDecayTimer() {
    _decayTimer ??= Timer.periodic(
      const Duration(seconds: 10),
      (_) => decayTick(),
    );
  }

  void decayTick() {
    if (state.stage == 0) return; // たまご中は減衰なし
    state.hunger = max(0, state.hunger - 0.6);
    state.happy = max(0, state.happy - 0.35);
    _commit();
  }

  /// たまごをタップ。2回まではヒビ、3回目で孵化(xp=5で開始)。
  EggTapOutcome tapEgg() {
    state.eggTaps++;
    if (state.eggTaps >= 3) {
      state.stage = 1;
      state.xp = 5;
      _commit();
      return EggTapOutcome.hatched;
    }
    sfx.play(Sfx.tap);
    _commit();
    return EggTapOutcome.crack;
  }

  /// なでなで: happy +3 / xp +1。タップすると種族の声でしゃべる。
  void pet() {
    state.happy = min(100, state.happy + 3);
    state.xp += 1;
    state.stats.pets++;
    _addSparkle(2);
    sfx.playBabble(state.species);
    _commit();
  }

  /// いきものタップの一次判定。たまごなら孵化進行、
  /// 下部30%へのタップは25%、それ以外は6%の確率で💨、
  /// 外れたらなでなで(docs/game-design.md §3, §9)。
  CreatureTapOutcome tapCreature({required bool lowerBody}) {
    if (state.stage == 0) {
      return tapEgg() == EggTapOutcome.hatched
          ? CreatureTapOutcome.hatched
          : CreatureTapOutcome.crack;
    }
    // 下部は約25%で💨、それ以外は6%で暴発(こどもFB「おならしすぎ」で
    // 下部の毎回発動を確率に変更。docs/game-design.md §9)
    if (_rng.nextDouble() < (lowerBody ? 0.25 : 0.06)) {
      puff();
      return CreatureTapOutcome.puffed;
    }
    pet();
    return CreatureTapOutcome.petted;
  }

  /// 💨(隠し機能・名前を付けない)。happy +2。docs/game-design.md §9。
  void puff() {
    state.happy = min(100, state.happy + 2);
    _addSparkle(1);
    sfx.play(Sfx.puff);
    _commit();
  }

  /// BGMを次の曲へ切り替える(選択は保存)。現在のトラック番号を返す。
  int cycleBgm() {
    state.bgmTrack = (state.bgmTrack + 1) % SfxPlayer.bgmTracks.length;
    sfx.restartBgm();
    _commit();
    return state.bgmTrack;
  }

  /// サウンドのミュートトグル(設定は保存される)。BGMも連動する。
  void toggleSound() {
    state.sound = !state.sound;
    sfx.play(Sfx.tap);
    sfx.syncBgm();
    _commit();
  }

  /// hunger≧98 は給餌不可(「おなかいっぱい」)。
  bool get isFull => state.hunger >= 98;

  /// ごはん。コイン不足・満腹なら何も変更せず理由を返す。
  /// 満腹ルールは UI(home_screen のヒント表示)に頼らずここでも強制する
  /// (docs/review-findings.md #38, #52)。
  FeedOutcome feed(Food food) {
    if (isFull) return FeedOutcome.full;
    if (state.coins < food.cost) return FeedOutcome.notEnoughCoins;
    state.coins -= food.cost;
    state.hunger = min(100, state.hunger + food.hunger);
    state.happy = min(100, state.happy + food.happy);
    state.xp += food.xp;
    state.stats.feeds++;
    _addSparkle(3);
    sfx.play(Sfx.munch);
    _commit();
    return FeedOutcome.fed;
  }

  /// ミニゲームクリアの共通報酬: コイン+獲得分、happy+12、xp+10。
  /// docs/game-design.md §5。
  ///
  /// [coins] が 0 以下なら何も与えない(音も鳴らさない)。0コインは「クリア」
  /// ではなく、なにもせずに終えても育ってしまうため(docs/review-findings.md #104)。
  void finishMinigame(int coins) {
    if (coins <= 0) return;
    state.coins += coins;
    state.happy = min(100, state.happy + 12);
    state.xp += 10;
    _addSparkle(6);
    if (coins >= bigScoreCoins) {
      state.stats.bigScore = true;
      // すごいスコア! 勝利曲でお祝い(終わると元のBGMへ)
      sfx.playOverrideBgm(Sfx.victoryTune, loop: false);
    } else {
      sfx.playJingle(Sfx.rewardJingle); // 派手に(BGMは一時停止)
    }
    _commit();
  }

  /// ミニゲームでミスしすぎてゲームオーバーになったとき、コインを払って続行する。
  /// 払えたら true(呼び出し側でゲームのミス数をリセットすること)。
  bool payToContinue(int cost) {
    if (state.coins < cost) return false;
    state.coins -= cost;
    sfx.play(Sfx.coin);
    _commit();
    return true;
  }

  /// 進化を確定する。カットシーンのリビール時点で呼ぶこと
  /// (判定は state.evolveCheck())。キング到達でずかん登録。
  void applyEvolution(int newStage) {
    state.stage = newStage;
    if (newStage == kingStage) state.collection[state.species] = true;
    _commit();
  }

  /// 新しいたまごを迎える(抽選は docs/game-design.md §4)。
  /// いまの子は名簿(roster)に個体として追加され、あとで図鑑から呼び戻せる。
  int newEgg() {
    state.roster.add(_snapshotCurrent());
    final next = state.nextEggSpecies(_rng);
    _startEgg(next);
    return next;
  }

  /// おわかれ入れ替え(docs/game-design.md §4)。抽選できる種族が残っていない
  /// とき、名簿の1匹とおわかれして同じ種族のたまごを迎える。
  /// 範囲外の index なら何もしない(null)。
  int? newEggReplacing(int rosterIndex) {
    if (rosterIndex < 0 || rosterIndex >= state.roster.length) return null;
    final released = state.roster.removeAt(rosterIndex);
    state.roster.add(_snapshotCurrent());
    _startEgg(released.species);
    return released.species;
  }

  void _startEgg(int next) {
    state
      ..species = next
      ..stage = 0
      ..eggTaps = 0
      ..xp = 0
      ..hunger = 80
      ..happy = 80
      ..pattern = null
      ..nickname = null
      ..bg = null
      ..kingSparkle = 0
      // 装備は個体ごと(前の子の分は名簿のスナップショットが持つ)。
      // docs/review-findings.md #67。
      ..equipHead = null
      ..equipFace = null
      ..color = speciesList[next].color.toARGB32();
    _commit();
  }

  /// 背景セルをタップ: 未購入(有料)なら購入して選択、
  /// 所持ずみ(無料テーマ含む)なら選択のみ。null で種族デフォルトに戻す(常に無料)。
  BgTapOutcome tapBackground(int? index) {
    if (index == null) {
      state.bg = null;
      sfx.play(Sfx.happy);
      _commit();
      return BgTapOutcome.selected;
    }
    final theme = bgThemes[index];
    if (!state.ownsBg(index)) {
      if (state.coins < theme.cost) {
        sfx.play(Sfx.wrong);
        return BgTapOutcome.notEnoughCoins;
      }
      state.coins -= theme.cost;
      state.ownedBg.add(theme.key);
      state.bg = index;
      sfx.play(Sfx.coin);
      sfx.playJingle(Sfx.dressUp); // きせかえと同じく派手に
      _commit();
      return BgTapOutcome.bought;
    }
    state.bg = index;
    sfx.play(Sfx.happy);
    _commit();
    return BgTapOutcome.selected;
  }

  CreatureSnapshot _snapshotCurrent() => CreatureSnapshot(
    species: state.species,
    stage: state.stage,
    xp: state.xp,
    eggTaps: state.eggTaps,
    hunger: state.hunger,
    happy: state.happy,
    color: state.color,
    pattern: state.pattern,
    equipHead: state.equipHead,
    equipFace: state.equipFace,
    nickname: state.nickname,
    bg: state.bg,
    kingSparkle: state.kingSparkle,
  );

  /// 図鑑から名簿の個体と交代する(docs/game-design.md §12)。
  /// いまの子は名簿へ個体として退避。同じ種族どうしの交代もできる。
  bool switchToRoster(int rosterIndex) {
    if (rosterIndex < 0 || rosterIndex >= state.roster.length) return false;
    final snap = state.roster.removeAt(rosterIndex);
    state.roster.add(_snapshotCurrent());
    state
      ..species = snap.species
      ..stage = snap.stage
      ..xp = snap.xp
      ..eggTaps = snap.eggTaps
      ..hunger = snap.hunger
      ..happy = snap.happy
      ..color = snap.color
      ..pattern = snap.pattern
      ..equipHead = snap.equipHead
      ..equipFace = snap.equipFace
      ..nickname = snap.nickname
      ..bg = snap.bg
      ..kingSparkle = snap.kingSparkle;
    sfx.playBabble(snap.species); // ただいまのごあいさつ
    _commit();
    return true;
  }

  /// ずかん登録ずみだが名簿に個体がいない種族(旧セーブ・あいことば復元後)を
  /// キング姿の初期状態で迎える。個体がいる種族は [switchToRoster] を使う。
  bool adoptKing(int speciesIndex) {
    if (speciesIndex == state.species) return false;
    if (!state.collection[speciesIndex]) return false;
    if (state.roster.any((r) => r.species == speciesIndex)) return false;

    state.roster.add(_snapshotCurrent());
    state
      ..species = speciesIndex
      ..stage = kingStage
      ..xp = 0
      ..eggTaps = 0
      ..hunger = 80
      ..happy = 80
      ..pattern = null
      ..nickname = null
      ..bg = null
      ..kingSparkle = 0
      // 装備は個体ごと(docs/review-findings.md #67)
      ..equipHead = null
      ..equipFace = null
      ..color = speciesList[speciesIndex].color.toARGB32();
    sfx.playBabble(speciesIndex); // ただいまのごあいさつ
    _commit();
    return true;
  }

  /// ニックネームを付ける(空なら種族名に戻す・最大10文字)。
  /// 絵文字(サロゲートペア)を途中で分割しないよう Unicode コードポイント単位で数える。
  void rename(String name) {
    final t = name.trim();
    state.nickname = t.isEmpty
        ? null
        : (t.runes.length > 10 ? String.fromCharCodes(t.runes.take(10)) : t);
    sfx.play(Sfx.happy);
    _commit();
  }

  /// ショップのセルをタップ: 未所持なら購入(即装備)、
  /// 所持済みなら着脱トグル。所持アイテムは全個体で共有だが、
  /// 装備は個体ごと(名簿・たまごに引き継がない。docs/review-findings.md #67)。
  ShopTapOutcome tapShopItem(ShopItem item) {
    final outcome = _tapShopItem(item);
    switch (outcome) {
      case ShopTapOutcome.bought:
        sfx.play(Sfx.coin);
        sfx.playJingle(Sfx.dressUp); // きせかえは派手に
      case ShopTapOutcome.equipped:
        sfx.play(Sfx.dressUp);
      case ShopTapOutcome.unequipped:
        sfx.play(Sfx.tap);
      case ShopTapOutcome.notEnoughCoins:
        sfx.play(Sfx.wrong);
        return outcome; // 状態は変わっていないので保存しない
    }
    _commit();
    return outcome;
  }

  ShopTapOutcome _tapShopItem(ShopItem item) {
    if (!state.owned.contains(item.key)) {
      if (state.coins < item.cost) return ShopTapOutcome.notEnoughCoins;
      state.coins -= item.cost;
      state.owned.add(item.key);
      _setSlot(item.slot, item.key);
      return ShopTapOutcome.bought;
    }
    final current = item.slot == ItemSlot.head
        ? state.equipHead
        : state.equipFace;
    if (current == item.key) {
      _setSlot(item.slot, null);
      return ShopTapOutcome.unequipped;
    }
    _setSlot(item.slot, item.key);
    return ShopTapOutcome.equipped;
  }

  void _setSlot(ItemSlot slot, String? key) {
    if (slot == ItemSlot.head) {
      state.equipHead = key;
    } else {
      state.equipFace = key;
    }
  }

  /// おえかき: 体色の変更(即時反映・保存)。
  void setBodyColor(int argb) {
    state.color = argb;
    _commit();
  }

  /// おえかき: 模様を保存して happy+8 / xp+4(docs/game-design.md §6)。
  /// 同じ絵をアルバムにも足す(§15)。
  void savePaint(String patternBase64) {
    state.pattern = patternBase64;
    state.stats.paints++;
    final added = album.add(
      AlbumEntry(
        pattern: patternBase64,
        species: state.species,
        stage: state.stage,
        color: state.color,
        savedAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    if (added) _saveAlbum();
    state.happy = min(100, state.happy + 8);
    state.xp += 4;
    _addSparkle(5);
    sfx.play(Sfx.happy);
    _commit();
  }

  /// アルバムの [index] の模様を、いまの子に着せる(報酬なし。着せかえる
  /// だけで育つ抜け道にしない)。範囲外は何もしない。
  void wearAlbum(int index) {
    if (index < 0 || index >= album.entries.length) return;
    state.pattern = album.entries[index].pattern;
    sfx.play(Sfx.happy);
    _commit();
  }

  /// アルバムの [index] の絵を消す。いま着ている模様はそのまま残る。
  void deleteAlbum(int index) {
    if (!album.removeAt(index)) return;
    sfx.play(Sfx.pop);
    notifyListeners();
    _saveAlbum();
  }

  /// ぬりえを保存する(docs/game-design.md §16)。アルバムに足し、ぜんぶ塗って
  /// あれば おえかきと同じ happy+8 / xp+4。直前と同じ塗り方なら何もしない
  /// (「できた!」の押し直しで何度も報酬を取れないように)。
  void saveColoring(ColoringWork work) {
    if (!album.addPicture(work)) return;
    if (work.complete) {
      state.stats.coloredPages.add(work.pageKey);
      state.happy = min(100, state.happy + 8);
      state.xp += 4;
      _addSparkle(5);
    }
    sfx.play(Sfx.happy);
    _commit();
    _saveAlbum();
  }

  /// アルバムの [index] のぬりえを、ホームに かざる。範囲外は何もしない。
  /// かざった絵はメインのセーブに写しを持つので、アルバムから捨てても残る。
  void framePicture(int index) {
    if (index < 0 || index >= album.pictures.length) return;
    state.framed = album.pictures[index];
    state.stats.framed = true;
    sfx.play(Sfx.happy);
    _commit();
  }

  /// ホームの かざりを はずす。
  void unframePicture() {
    if (state.framed == null) return;
    state.framed = null;
    sfx.play(Sfx.pop);
    _commit();
  }

  /// アルバムの [index] のぬりえを消す。
  void deletePicture(int index) {
    if (!album.removePictureAt(index)) return;
    sfx.play(Sfx.pop);
    notifyListeners();
    _saveAlbum();
  }

  void _saveAlbum() {
    // メインの保存と同じく、失敗してもアプリは止めない。
    _albumStore.save(album).catchError((Object e) {
      debugPrint('album save failed: $e');
    });
  }

  /// おえかき: 模様を消す(報酬なし)。
  void clearPattern() {
    state.pattern = null;
    _commit();
  }

  /// あいことばを適用する。成功時のみ状態が置き換わる。
  bool applyCode(String input) {
    if (!state.loadCode(input)) {
      sfx.play(Sfx.wrong);
      return false;
    }
    sfx.play(Sfx.fanfare);
    _commit();
    return true;
  }

  KingGift? _pendingGift;

  /// たまっていたおみやげを受け取る(1回だけ返す)。UI側で演出する。
  KingGift? takePendingGift() {
    final g = _pendingGift;
    _pendingGift = null;
    return g;
  }

  /// きらきらゲージ(キングのみ)。満タンでおみやげ発生(docs §14)。
  void _addSparkle(double amount) {
    if (state.stage != kingStage) return;
    state.kingSparkle = min(100, state.kingSparkle + amount);
    if (state.kingSparkle < 100) return;
    state.kingSparkle = 0;
    final locked = kingGiftStamps.where(
      (e) => !state.unlockedStamps.contains(e),
    );
    if (locked.isNotEmpty) {
      final stamp = locked.first;
      state.unlockedStamps.add(stamp);
      _pendingGift = KingGift(stamp: stamp, coins: 10);
      state.coins += 10;
    } else {
      final coins = 20 + _rng.nextInt(21);
      state.coins += coins;
      _pendingGift = KingGift(coins: coins);
    }
  }

  /// 変更を通知し保存する。書き込みは操作のたび(仕様)。
  /// あそぶ一覧からゲームを開いた(バッジの記録。docs/game-design.md §17)。
  /// [gameKey] は あそぶ一覧の key。
  void recordGameOpened(String gameKey) {
    state.stats.games++;
    state.stats.playedGames.add(gameKey);
    _commit();
  }

  /// ひらがな [kana] を じょうずに(★2 以上で)なぞれた(バッジの記録)。
  void recordKanaTraced(String kana) {
    if (!state.stats.tracedKana.add(kana)) return;
    _commit();
  }

  /// 条件を満たしたのに まだ渡していないバッジを渡し、渡したものを返す。
  /// 1つにつき [badgeRewardCoins] コイン。
  ///
  /// 操作のたびではなく、ホームが前に出ているときに画面から呼ぶ(渡した
  /// その場で知らせられるように。ゲームやお店の途中でコインが急に増えない)。
  /// コインが増えて別のバッジ(おかねもち)の条件を満たすことがあるので、
  /// 増えなくなるまで見る。
  List<BadgeDef> awardNewBadges() {
    final awarded = <BadgeDef>[];
    while (true) {
      final fresh = earnedBadgeKeys(state).difference(state.badges);
      if (fresh.isEmpty) break;
      for (final key in fresh) {
        state.badges.add(key);
        state.coins += badgeRewardCoins;
        final badge = badgeByKey(key);
        if (badge != null) awarded.add(badge);
      }
    }
    if (awarded.isNotEmpty) {
      sfx.play(Sfx.happy);
      _commit();
    }
    return awarded;
  }

  void _commit() {
    notifyListeners();
    // 保存失敗でアプリを止めない。未処理の Future エラーにもしない
    // (docs/review-findings.md #16)。
    _store.save(state).catchError((Object e) {
      debugPrint('save failed: $e');
    });
  }

  @override
  void dispose() {
    _decayTimer?.cancel();
    sfx.dispose();
    super.dispose();
  }
}
