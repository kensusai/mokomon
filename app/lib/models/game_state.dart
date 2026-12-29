import 'dart:convert';
import 'dart:math';

import '../data/backgrounds.dart';
import '../data/items.dart';
import '../data/species.dart';
import 'coloring.dart';
import 'play_stats.dart';

/// 進化しきい値(隠しパラメータ)。docs/game-design.md §3。
/// こどもFB「進化が早すぎる」で 30/80 → 45/120、5段階化で 240(キング)を追加。
const evolveXp = [0, 45, 120, 240];

/// 保存データ由来の背景 index。範囲外は null(=種族デフォルト)に落とす。
/// 素通しすると `bgThemes[effectiveBg]` が毎フレーム RangeError になる
/// (docs/review-findings.md #17)。
int? _validBg(Object? v) =>
    v is int && v >= 0 && v < bgThemes.length ? v : null;

/// 保存データ由来の模様(base64 PNG)。base64 として不正なら null(=模様なし)
/// に落とす。素通しするとホーム/おえかきの `base64Decode` が起動のたびに
/// 同期例外を投げる(docs/review-findings.md #43)。
String? validPatternOrNull(Object? v) {
  if (v is! String) return null;
  try {
    base64Decode(v);
    return v;
  } catch (_) {
    return null;
  }
}

/// ずかんの「名簿」に保存する個体スナップショット(docs/game-design.md §12)。
/// 交代・新しいたまごの際に、見た目ときせかえ・なまえを保持する。
/// 同じ種族の個体を複数持てる(こどもFB: だぶり卵で古い子が消えないように)。
class CreatureSnapshot {
  int species;
  int stage;
  double xp;
  int eggTaps;
  double hunger;
  double happy;
  int color;
  String? pattern;
  String? equipHead;
  String? equipFace;
  String? nickname;
  int? bg;
  double kingSparkle;

  CreatureSnapshot({
    required this.species,
    required this.stage,
    required this.xp,
    required this.eggTaps,
    required this.hunger,
    required this.happy,
    required this.color,
    this.pattern,
    this.equipHead,
    this.equipFace,
    this.nickname,
    this.bg,
    this.kingSparkle = 0,
  });

  Map<String, dynamic> toJson() => {
    'species': species,
    'stage': stage,
    'xp': xp,
    'eggTaps': eggTaps,
    'hunger': hunger,
    'happy': happy,
    'color': color,
    'pattern': pattern,
    'equipHead': equipHead,
    'equipFace': equipFace,
    'nickname': nickname,
    'bg': bg,
    'kingSparkle': kingSparkle,
  };

  /// 壊れた値は範囲内へ正規化する。`switchCreature` がスナップショットを
  /// そのまま state に流すため、ここが最後の防波堤(docs/review-findings.md #17)。
  factory CreatureSnapshot.fromJson(Map<String, dynamic> j) => CreatureSnapshot(
    species: ((j['species'] ?? 0) as int).clamp(0, speciesList.length - 1),
    stage: ((j['stage'] ?? kingStage) as int).clamp(0, kingStage),
    xp: max(0, ((j['xp'] ?? 0) as num).toDouble()),
    eggTaps: max(0, (j['eggTaps'] ?? 0) as int),
    hunger: ((j['hunger'] ?? 80) as num).toDouble().clamp(0, 100).toDouble(),
    happy: ((j['happy'] ?? 80) as num).toDouble().clamp(0, 100).toDouble(),
    color: (j['color'] ?? 0) as int,
    pattern: validPatternOrNull(j['pattern']),
    equipHead: j['equipHead'] as String?,
    equipFace: j['equipFace'] as String?,
    nickname: j['nickname'] as String?,
    bg: _validBg(j['bg']),
    kingSparkle: ((j['kingSparkle'] ?? 0) as num)
        .toDouble()
        .clamp(0, 100)
        .toDouble(),
  );
}

/// ゲーム状態。プロトタイプの `S` オブジェクトに対応。
class GameState {
  int stage = 0; // 0=たまご 1=ベビー 2=中間 3=新段階 4=キング(kingStage)
  double xp = 0;
  int coins = 10;
  double hunger = 80;
  double happy = 80;
  int eggTaps = 0;
  int species = 0;
  List<bool> collection = List.filled(speciesList.length, false);
  Set<String> owned = {};
  String? equipHead;
  String? equipFace;
  bool sound = true;

  /// 選択中のBGMトラック(端末ローカル設定・あいことばに含めない)。
  int bgmTrack = 0;
  int lastSavedMs = 0;

  /// 体色(ARGB)。おえかき画面で変更でき、種族と独立に保持する。
  int color = speciesList[0].color.toARGB32();

  /// いまの子のニックネーム(なければ種族名)。端末ローカルのみ。
  String? nickname;

  /// 背景テーマ(bgThemes index)。null は種族デフォルト。端末ローカルのみ。
  int? bg;

  /// 購入ずみの背景テーマ(bgThemes の key、無料テーマは含めない)。
  /// 端末ローカル・全個体共通(あいことばには含めない)。
  Set<String> ownedBg = {};

  /// キングのきらきらゲージ(0-100)。満タンでおみやげ。docs §14。
  double kingSparkle = 0;

  /// おみやげで解放された限定スタンプ(端末ローカル・全個体共通)。
  Set<String> unlockedStamps = {};

  /// 実際に表示する背景(選択がなければ種族デフォルト)。
  int get effectiveBg => bg ?? speciesDefaultBg[species];

  /// その背景テーマを選べる状態か(無料、または購入ずみ)。
  bool ownsBg(int index) =>
      bgThemes[index].free || ownedBg.contains(bgThemes[index].key);

  /// 過去に育てた子の名簿(個体のリスト)。同じ種族の個体を複数持てる。
  /// 端末ローカルのみ(あいことばには含めない)。
  List<CreatureSnapshot> roster = [];

  /// お絵かき模様(PNG の base64)。端末ローカルのみ・あいことばに含めない。
  String? pattern;

  /// ホームに かざっている ぬりえ(docs/game-design.md §16)。かざっていなければ
  /// null。いきものごとではなく端末でひとつ。あいことばには含めない。
  ColoringWork? framed;

  /// あそんだ記録と、もらったバッジ(docs/game-design.md §17)。
  /// 端末ローカルのみ・あいことばに含めない。
  PlayStats stats = PlayStats();
  Set<String> badges = {};

  Species get currentSpecies => speciesList[species];
  String get displayName =>
      '${currentSpecies.emojis[stage]} ${nickname ?? currentSpecies.names[stage]}';

  bool get isSad => hunger < 30 || happy < 30;

  /// 進化予兆(金色グロー)。数値は絶対にUIに出さないこと。
  bool get nearEvolve =>
      (stage == 1 && xp >= evolveXp[1] - 8) ||
      (stage == 2 && xp >= evolveXp[2] - 12) ||
      (stage == 3 && xp >= evolveXp[3] - 16);

  /// 進化可能なら次のstageを返す(演出はUI側で)。
  int? evolveCheck() {
    if (stage == 1 && xp >= evolveXp[1]) return 2;
    if (stage == 2 && xp >= evolveXp[2]) return 3;
    if (stage == 3 && xp >= evolveXp[3]) return kingStage;
    return null;
  }

  List<int> get _normalSpecies => [
    for (var i = 0; i < speciesList.length; i++)
      if (i != secretSpeciesIndex) i,
  ];

  /// いまの子か名簿で続きを待っている子の種族(たまご抽選で避ける)。
  bool _inProgress(int i) => i == species || roster.any((r) => r.species == i);

  /// 金のたまご(通常種3体キングで最優先)が控えているか。
  /// ぴかを育成中・名簿で待たせている間は届かない(ぴかがキングになるまで
  /// たまごのたびにぴかが増え続けてしまうため。docs/review-findings.md #77)。
  bool get _goldenEggPending =>
      !collection[secretSpeciesIndex] &&
      !_inProgress(secretSpeciesIndex) &&
      _normalSpecies.where((i) => collection[i]).length >= 3;

  /// 未入手で手元(いまの子・名簿)にもいない、抽選できる通常種。
  List<int> get _drawableUnowned =>
      _normalSpecies.where((i) => !collection[i] && !_inProgress(i)).toList();

  /// あたらしいたまごの前に「どの子と おわかれする?」が必要か
  /// (未入手の通常種も金のたまごも残っていない)。docs/game-design.md §4。
  /// おわかれする相手がいない(名簿が空)ときは不要 — 選択肢の無い画面で
  /// 詰まないよう、[nextEggSpecies] の全種族抽選に任せる(#93)。
  bool get needsFarewell =>
      !_goldenEggPending && _drawableUnowned.isEmpty && roster.isNotEmpty;

  /// 新しいたまごの種族を決める。docs/game-design.md §4。
  int nextEggSpecies(Random rng) {
    if (_goldenEggPending) return secretSpeciesIndex; // 金のたまご(最優先)
    // いまの子と、名簿で続きを待っている子の種族はなるべく引かない
    // (名簿が個体別になったので消える事故はないが、種族のばらつきを優先)。
    final unowned = _drawableUnowned;
    if (unowned.isNotEmpty) return unowned[rng.nextInt(unowned.length)];
    final pool = [
      for (var i = 0; i < speciesList.length; i++)
        if (!_inProgress(i)) i,
    ];
    // 全種族が育成中/名簿という極端な状況では現在種以外から選ぶ
    final candidates = pool.isNotEmpty
        ? pool
        : [
            for (var i = 0; i < speciesList.length; i++)
              if (i != species) i,
          ];
    return candidates[rng.nextInt(candidates.length)];
  }

  /// オフライン減衰。復帰時に一度だけ呼ぶ。
  void applyOfflineDecay() {
    if (lastSavedMs == 0) return;
    // 端末の時計が巻き戻っていても増加側には振れないようにする
    final mins = max(
      0.0,
      (DateTime.now().millisecondsSinceEpoch - lastSavedMs) / 60000.0,
    );
    // 下限(15/20)は「ここまでしか下げない」であって「ここまで戻す」ではない。
    // 起動中の減衰で下限未満になった値を、再起動だけで回復させない(#94)。
    hunger = min(hunger, max(15.0, hunger - min(50, mins / 3))).clamp(0, 100);
    happy = min(happy, max(20.0, happy - min(40, mins / 4))).clamp(0, 100);
  }

  // ---------- 直列化(保存自体は data/save_store.dart) ----------

  Map<String, dynamic> toJson() => {
    // セーブ形式のバージョン。v2 で5段階化(v1 の stage 3=キングは
    // 読み込み時に kingStage へ引き上げる)。
    'v': 2,
    'stage': stage,
    'xp': xp,
    'coins': coins,
    'hunger': hunger,
    'happy': happy,
    'eggTaps': eggTaps,
    'species': species,
    'collection': collection,
    'owned': owned.toList(),
    'equipHead': equipHead,
    'equipFace': equipFace,
    'sound': sound,
    'bgmTrack': bgmTrack,
    'color': color,
    'pattern': pattern,
    'nickname': nickname,
    'bg': bg,
    'ownedBg': ownedBg.toList(),
    'kingSparkle': kingSparkle,
    'unlockedStamps': unlockedStamps.toList(),
    'roster': [for (final r in roster) r.toJson()],
    'framed': framed?.toJson(),
    'stats': stats.toJson(),
    'badges': badges.toList(),
    'last': DateTime.now().millisecondsSinceEpoch,
  };

  void loadJson(Map<String, dynamic> j) {
    final legacy = ((j['v'] ?? 1) as int) < 2;
    stage = ((j['stage'] ?? 0) as int).clamp(0, kingStage);
    if (legacy && stage == 3) stage = kingStage; // 旧キングを降格させない
    xp = max(0, ((j['xp'] ?? 0) as num).toDouble());
    coins = max(0, (j['coins'] ?? 10) as int);
    hunger = ((j['hunger'] ?? 80) as num).toDouble().clamp(0, 100).toDouble();
    happy = ((j['happy'] ?? 80) as num).toDouble().clamp(0, 100).toDouble();
    eggTaps = max(0, (j['eggTaps'] ?? 0) as int);
    // 範囲外の species は後続の speciesList[species] が投げ、SaveStore.load()
    // の catch でセーブ全体が初期化されてしまう(docs/review-findings.md #17)
    species = ((j['species'] ?? 0) as int).clamp(0, speciesList.length - 1);
    final col = (j['collection'] as List?)?.cast<bool>() ?? [];
    collection = List.generate(
      speciesList.length,
      (i) => i < col.length ? col[i] : false,
    );
    owned = ((j['owned'] as List?)?.cast<String>() ?? []).toSet();
    equipHead = j['equipHead'] as String?;
    equipFace = j['equipFace'] as String?;
    sound = (j['sound'] ?? true) as bool;
    bgmTrack = (j['bgmTrack'] ?? 0) as int;
    color = (j['color'] ?? speciesList[species].color.toARGB32()) as int;
    pattern = validPatternOrNull(j['pattern']);
    nickname = j['nickname'] as String?;
    bg = _validBg(j['bg']);
    ownedBg = ((j['ownedBg'] as List?)?.cast<String>() ?? []).toSet();
    kingSparkle = ((j['kingSparkle'] ?? 0) as num)
        .toDouble()
        .clamp(0, 100)
        .toDouble();
    unlockedStamps = ((j['unlockedStamps'] as List?)?.cast<String>() ?? [])
        .toSet();
    framed = ColoringWork.tryParse(j['framed']);
    stats = PlayStats.parse(j['stats']);
    final rawBadges = j['badges'];
    badges = rawBadges is List ? rawBadges.whereType<String>().toSet() : {};
    // 壊れたエントリが1つあっても、他のセーブデータは失わない
    // (docs/review-findings.md #1)。
    roster = [];
    final rosterJson = j['roster'];
    if (rosterJson is Map) {
      // 旧形式(種族ごとに1枠の Map)。種族はキーから復元する。
      for (final e in rosterJson.entries) {
        try {
          final snap = CreatureSnapshot.fromJson(
            (e.value as Map).cast<String, dynamic>(),
          );
          snap.species = int.parse(
            e.key as String,
          ).clamp(0, speciesList.length - 1);
          roster.add(snap);
        } catch (_) {
          // このエントリだけスキップする
        }
      }
    } else if (rosterJson is List) {
      for (final e in rosterJson) {
        try {
          roster.add(
            CreatureSnapshot.fromJson((e as Map).cast<String, dynamic>()),
          );
        } catch (_) {
          // このエントリだけスキップする
        }
      }
    }
    if (legacy) {
      for (final snap in roster) {
        if (snap.stage == 3) snap.stage = kingStage; // 名簿の旧キングも同様
      }
    }
    lastSavedMs = (j['last'] ?? 0) as int;
  }

  // ---------- あいことば(パスワード)。docs/game-design.md §8 ----------

  String makeCode() {
    // ビット列は BigInt で組む。dart2js は int のビット演算を32bitに切り詰める
    // ため、int のままだと index 32 以降の図鑑/所持品が Web で壊れる
    // (docs/review-findings.md #21)。10進文字列になるので形式は従来と同一。
    var colBits = BigInt.zero;
    for (var i = 0; i < collection.length; i++) {
      if (collection[i]) colBits |= BigInt.one << i;
    }
    var ownBits = BigInt.zero;
    for (var i = 0; i < shopItems.length; i++) {
      if (owned.contains(shopItems[i].key)) ownBits |= BigInt.one << i;
    }
    final eqH = shopItems.indexWhere((it) => it.key == equipHead);
    final eqF = shopItems.indexWhere((it) => it.key == equipFace);
    final body = [
      2, // v2: 5段階化(stage 0..4)。v1 は stage 3=キング
      stage,
      xp.round(),
      coins,
      hunger.round(),
      happy.round(),
      species,
      colBits,
      ownBits,
      eqH,
      eqF,
    ].join(',');
    var sum = 0;
    for (final c in body.codeUnits) {
      sum = (sum + c) % 97;
    }
    final b64 = base64Encode(
      utf8.encode('$body;$sum'),
    ).replaceAll(RegExp(r'=+$'), '');
    return 'MOKO-$b64';
  }

  bool loadCode(String input) {
    try {
      var s = input.trim().replaceAll(RegExp(r'\s'), '');
      if (s.toUpperCase().startsWith('MOKO-')) s = s.substring(5);
      while (s.length % 4 != 0) {
        s += '=';
      }
      final raw = utf8.decode(base64Decode(s));
      final parts = raw.split(';');
      if (parts.length != 2) return false;
      var sum = 0;
      for (final c in parts[0].codeUnits) {
        sum = (sum + c) % 97;
      }
      if ('$sum' != parts[1]) return false;
      final f = parts[0].split(',');
      final version = int.parse(f[0]);
      if (f.length < 11 || (version != 1 && version != 2)) return false;
      final a = [for (final x in f.take(7)) int.parse(x)];
      // ビット列は makeCode と同じ理由で BigInt として読む。int.parse だと
      // Web では 2^53 超で精度が落ち、ビット演算は32bitに切り詰められる。
      final colBits = BigInt.parse(f[7]);
      final ownBits = BigInt.parse(f[8]);
      final eqH = int.parse(f[9]);
      final eqF = int.parse(f[10]);
      // ここから下は例外を投げない。パースを全部済ませてから代入することで、
      // 失敗したコードが状態を途中まで書き換えるのを防ぐ(#75)。
      stage = a[1].clamp(0, kingStage);
      if (version == 1 && stage == 3) stage = kingStage; // 旧キングを維持
      xp = max(0, a[2]).toDouble();
      coins = max(0, a[3]);
      hunger = a[4].clamp(0, 100).toDouble();
      happy = a[5].clamp(0, 100).toDouble();
      species = a[6].clamp(0, speciesList.length - 1);
      collection = List.generate(
        speciesList.length,
        (i) => (colBits >> i).isOdd,
      );
      owned = {
        for (var i = 0; i < shopItems.length; i++)
          if ((ownBits >> i).isOdd) shopItems[i].key,
      };
      equipHead =
          (eqH >= 0 &&
              eqH < shopItems.length &&
              owned.contains(shopItems[eqH].key))
          ? shopItems[eqH].key
          : null;
      equipFace =
          (eqF >= 0 &&
              eqF < shopItems.length &&
              owned.contains(shopItems[eqF].key))
          ? shopItems[eqF].key
          : null;
      eggTaps = 0;
      // 模様・なまえ・背景・ゲージはあいことばに含まれない(仕様§8)
      pattern = null;
      nickname = null;
      bg = null;
      kingSparkle = 0;
      color = speciesList[species].color.toARGB32();
      return true;
    } catch (_) {
      return false;
    }
  }
}
