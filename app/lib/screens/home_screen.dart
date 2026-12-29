import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../audio/sound_synth.dart';
import '../data/badges.dart';
import '../data/backgrounds.dart';
import '../data/foods.dart';
import '../data/species.dart';
import '../logic/game_controller.dart';
import '../models/game_state.dart';
import '../data/coloring_pages.dart';
import '../widgets/album_sheet.dart';
import '../widgets/badge_sheet.dart';
import '../widgets/framed_picture.dart';
import '../widgets/coloring_chooser.dart';
import 'coloring_screen.dart';
import '../widgets/bg_decor.dart';
import '../widgets/book_sheet.dart';
import '../widgets/celebrate_overlay.dart';
import '../widgets/creature_faces.dart';
import '../widgets/code_dialog.dart';
import '../widgets/creature_view.dart';
import '../widgets/creature_wanderer.dart';
import '../widgets/evolution_overlay.dart';
import '../widgets/food_sheet.dart';
import '../widgets/game_chooser.dart';
import '../widgets/particles.dart';
import '../widgets/rename_dialog.dart';
import '../widgets/shop_sheet.dart';
import '../widgets/stat_meter.dart';
import '../widgets/toast.dart';
import '../widgets/ui_kit.dart';
import 'game_registry.dart';
import 'paint_screen.dart';
import 'timer_bag.dart';

/// 💨の吹き出し(docs/game-design.md §9)。UIに説明は一切出さない。
const _puffLines = [
  '……いまの なあに?',
  'あれ? へんな おとが した!',
  '……なにも してないよ?',
  'ぷぅ♪',
  'きこえなかった ことに しよう…',
  'だ、だれかな? いまのは…',
];

/// なでなでのタップ位置ゾーン(下部30%は💨なのでここには来ない)。
enum _PetZone { head, belly, side, feet }

/// ゾーンごとの反応(セリフ・パーティクル・鳴き声・動き)。docs/game-design.md §3。
const _petLines = {
  _PetZone.head: ['えへへ〜', 'あたま なでなで すき!', 'もっと なでて〜', 'きもちいい〜'],
  _PetZone.belly: ['くすぐったい〜!', 'ぽんぽん だいすき', 'ぷにぷに でしょ?', 'ぽかぽか する〜'],
  _PetZone.side: ['ひゃっ!', 'そこ そこ〜!', 'わきわき くすぐったい!', 'なになに〜?'],
  _PetZone.feet: ['てちてち♪', 'あんよ こちょこちょ?', 'あしもと くすぐったい!', 'ぴょこぴょこ!'],
};

const _petParticles = {
  _PetZone.head: ['✨', '💛', '🌟'],
  _PetZone.belly: ['💖', '💗', '💕'],
  _PetZone.side: ['🎵', '⭐', '💫'],
  _PetZone.feet: ['🐾', '✨', '💫'],
};

const _petAnims = {
  _PetZone.head: CreatureAnim.wiggle,
  _PetZone.belly: CreatureAnim.bounce,
  _PetZone.side: CreatureAnim.wiggle,
  _PetZone.feet: CreatureAnim.bounce,
};

/// ゾーンごとのタッチ音(docs/game-design.md §3。こどもFBで追加)。
const _petSfx = {
  _PetZone.head: Sfx.petHead,
  _PetZone.belly: Sfx.petBelly,
  _PetZone.side: Sfx.petCheek,
  _PetZone.feet: Sfx.petFeet,
};

/// BGMの曲名(🎵ボタンで切替。SfxPlayer.bgmTracks と対応)。
const _bgmNames = ['そよかぜ', 'わくわく', 'ぽかぽか'];

/// ひとりごと(放置中に勝手にしゃべる。docs/game-design.md §3)。
const _idleLines = [
  'ねえねえ、あそぼ〜!',
  'なでなで して〜',
  'おなか すいたかも…',
  'ふんふんふ〜ん♪',
  'きょうも いい てんき!',
  'ひまだな〜',
  'こっち みて〜!',
  'だいすきだよ♪',
];

/// お絵かきを保存したときの褒めセリフ(docs/game-design.md §6)。
const _paintPraiseLines = [
  'わあ! すてきな もよう!',
  'かわいく なっちゃった!',
  'みてみて〜!',
  'あたらしい もよう だいすき!',
];

/// ホーム画面。プロトタイプの screen-home に対応。
class HomeScreen extends StatefulWidget {
  final GameController controller;
  const HomeScreen({super.key, required this.controller});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with TimerBagMixin<HomeScreen> {
  GameController get c => widget.controller;
  GameState get s => c.state;

  final _creatureKey = GlobalKey<CreatureViewState>();
  final _creatureBoxKey = GlobalKey();
  final _stageKey = GlobalKey();
  final _particleKey = GlobalKey<ParticleFieldState>();
  final _rng = Random();

  /// 「あそぶ」「おえかき」の連打で画面が二重に積まれないためのガード。
  /// docs/review-findings.md #15。
  bool _navigating = false;

  String _hintMsg = '';
  bool _hintVisible = false;
  int _hintSeq = 0; // 変わるたびに吹き出しのポップ演出をやり直す
  Timer? _hintTimer;
  Timer? _sparkleTimer;
  Timer? _idleTimer;
  bool _glowHinted = false;
  bool _evoBusy = false;

  // 模様(base64 PNG)のデコード結果キャッシュ
  ui.Image? _patternImage;
  String? _patternSource;

  @override
  void initState() {
    super.initState();
    c.addListener(_onStateChanged);
    _lastSparkle = s.kingSparkle;
    _syncPattern();
    // 進化予兆のキラキラ(数値は出さない)。プロトタイプは2.2秒間隔。
    _sparkleTimer = Timer.periodic(
      const Duration(milliseconds: 2200),
      (_) => _spawnSparkle(),
    );
    if (s.stage == 0) {
      later(const Duration(milliseconds: 800), () => _hint('たまごを タッチしてみて! 👆'));
    }
    // 既にしきい値を超えていた場合の追いつき進化
    later(const Duration(milliseconds: 1200), _checkEvolve);
    // 起動時にすでに条件を満たしているバッジ(版を上げた直後など)を渡す
    later(const Duration(milliseconds: 1600), _maybeShowBadges);
    _scheduleIdleChatter();
  }

  /// ホームが最前面か(ミニゲーム・おみせ・ダイアログ等が上に無い)。
  /// 見えていない間に演出や音を出さないための共通ガード(#51, #82, #101)。
  bool get _isFront => mounted && ModalRoute.of(context)?.isCurrent == true;

  /// 放置中のひとりごと(最後の操作から20〜32秒ごと)。単調さ対策(こどもFB)。
  /// ホームへのタッチのたびに呼び直して「放置」を数え直す(#101)。
  void _scheduleIdleChatter() {
    cancelLater(_idleTimer);
    _idleTimer = later(Duration(milliseconds: 20000 + _rng.nextInt(12000)), () {
      if (!_isFront) {
        // 別画面の最中は鳴かない(リズムタッチ中に鳴き声が混ざる等)
      } else if (s.stage == 0) {
        // たまごがときどき ゆれる
        _creatureKey.currentState?.play(CreatureAnim.wiggle);
        _hint('たまごが ゆれた…!?');
      } else {
        c.sfx.playBabble(s.species);
        _creatureKey.currentState?.play(CreatureAnim.wiggle);
        _hint(_idleLines[_rng.nextInt(_idleLines.length)]);
      }
      _scheduleIdleChatter();
    });
  }

  @override
  void dispose() {
    c.removeListener(_onStateChanged);
    _sparkleTimer?.cancel(); // 繰り返しの Timer.periodic。一発の遅延は TimerBagMixin が止める
    _patternImage?.dispose();
    super.dispose();
  }

  /// 前回見たきらきらゲージ。initState で起動時の値に合わせる(0 のままだと、
  /// 50%超で起動した最初の状態変化を「またいだ」と誤判定する。#83)。
  double _lastSparkle = 0;

  /// まだ見せていない、きらきら進捗のセリフ。
  String? _pendingSparkleLine;

  /// きらきらゲージの途中経過を吹き出しで知らせる(進捗の手ごたえ)。
  ///
  /// ここは状態変化の通知の中で、直後に呼び出し元がなでなで等のセリフを
  /// 出す。すぐ [_hint] すると同じフレームで上書きされて一度も見えない
  /// ので、いったん保留して次のセリフの代わりに出す(#83。メーターを
  /// 廃止したいま、これが唯一の進捗表示)。
  void _sparkleProgressHint() {
    final v = s.kingSparkle;
    if (s.stage == kingStage) {
      if (_lastSparkle < 50 && v >= 50) {
        _pendingSparkleLine = 'きらきらが たまってきた…!';
      }
      if (_lastSparkle < 85 && v >= 85) {
        _pendingSparkleLine = 'もうすこしで なにか おこりそう…!';
      }
      // 後続のセリフが無い経路(ごはん等)でも出るように、自分でも出しにいく
      if (_pendingSparkleLine != null) later(Duration.zero, _flushSparkleLine);
    }
    _lastSparkle = v;
  }

  void _flushSparkleLine() {
    final line = _pendingSparkleLine;
    // 別画面の最中は持ち越し、ホームに戻って最初のセリフの代わりに出す
    if (line != null && _isFront) _hint(line);
  }

  /// おみやげが発生していたら受け取ってお祝いする(docs §14)。
  /// ミニゲーム等がホームの上に積まれている間は消費せず、復帰後に受け取る
  /// (見えない画面の上にダイアログが被るのを防ぐ。docs/review-findings.md #51)。
  /// 条件を満たしたバッジを渡して、お祝いの画面で知らせる
  /// (docs/game-design.md §17)。知らせを出したら true。
  /// ホームが前に出ているときだけ(ゲームやお店の途中でコインを増やさない)。
  /// はじめはトーストだったが、気づきにくかったので進化と同じ出し方にした。
  bool _maybeShowBadges() {
    if (!_isFront) return false;
    _badgeNotice.addAll(c.awardNewBadges());
    if (_badgeNotice.isEmpty) return false;
    WidgetsBinding.instance.addPostFrameCallback((_) => _showBadgeNotice());
    return true;
  }

  /// まだ知らせていないバッジ。渡した直後に別の画面が開いたとき
  /// (「あそぶ」でゲームを開いた瞬間など)は、ホームに戻るまで持ち越す。
  final _badgeNotice = <BadgeDef>[];

  Future<void> _showBadgeNotice() async {
    if (!_isFront || _badgeNotice.isEmpty) return;
    final fresh = [..._badgeNotice];
    _badgeNotice.clear();
    final before = s.badges.length - fresh.length;
    final opened = [
      for (final page in coloringPages)
        if (page.unlockBadges > before && page.unlockBadges <= s.badges.length)
          page,
    ];
    final lines = [
      if (fresh.length > 1)
        // 多いときは名前を並べすぎない(版を上げた直後は まとめて入る)
        [
          for (final b in fresh.take(4)) '${b.emoji} ${b.name}',
          if (fresh.length > 4) 'ほか ${fresh.length - 4}こ',
        ].join('\n'),
      '+${fresh.length * badgeRewardCoins} コイン!',
      if (opened.isNotEmpty) '🖍️ ひみつの ぬりえが ひらいたよ!',
    ];
    await showCelebrate(
      context,
      sfx: c.sfx,
      emoji: fresh.length == 1 ? fresh.single.emoji : '🏅',
      title: fresh.length == 1
          ? 'バッジ げっと!\n「${fresh.single.name}」'
          : 'バッジを ${fresh.length}こ げっと!',
      desc: lines.join('\n'),
    );
    if (!mounted) return;
    // 知らせの間 待たせていた 進化・おみやげを つづけて出す
    await _checkEvolve();
    _maybeShowGift();
  }

  void _maybeShowGift() {
    // バッジの知らせを出すときは、閉じてから おみやげを見る(重ねない)
    if (_maybeShowBadges()) return;
    if (!_isFront) return;
    final gift = c.takePendingGift();
    if (gift == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _creatureKey.currentState?.play(CreatureAnim.spin);
      showCelebrate(
        context,
        sfx: c.sfx,
        emoji: '🎆',
        title: 'おうさまの おみやげ!',
        desc: gift.stamp != null
            ? 'あたらしい スタンプ「${gift.stamp}」が つかえるように なったよ!(+${gift.coins}コインも!)'
            : 'コインを ${gift.coins}まい もらったよ!',
      );
    });
  }

  /// 予兆に入った瞬間に一度だけ吹き出しを出す(プロトタイプ glowHinted)。
  void _onStateChanged() {
    final near = s.nearEvolve;
    if (near && !_glowHinted) {
      _glowHinted = true;
      later(
        const Duration(milliseconds: 600),
        () => _hint('なんだか からだが ひかってる…!'),
      );
    }
    if (!near) _glowHinted = false;
    _sparkleProgressHint();
    _maybeShowGift();
    _syncPattern();
  }

  /// state.pattern (base64 PNG) を ui.Image にデコードして表示に反映する。
  void _syncPattern() {
    final p = s.pattern;
    if (p == _patternSource) return;
    _patternSource = p;
    if (p == null) {
      setState(() => _setPatternImage(null));
      return;
    }
    decodeImageFromList(base64Decode(p))
        .then((img) {
          if (mounted && _patternSource == p) {
            setState(() => _setPatternImage(img));
          } else {
            // 画面破棄後・デコード中に模様が変わった場合は表示されないまま捨てる
            img.dispose();
          }
        })
        .catchError((Object _) {
          // 画像として壊れたデータは模様なしとして無視(docs/review-findings.md #43)
        });
  }

  /// `_patternImage` の差し替え。`ui.Image` はネイティブ側メモリを持つため、
  /// 古い参照は明示的に dispose する(docs/review-findings.md #18)。
  void _setPatternImage(ui.Image? img) {
    _patternImage?.dispose();
    _patternImage = img;
  }

  /// セリフの表示位置: 回遊中のいきものの頭の少し上(docs/review-findings.md #71)。
  /// 表示中は追従させず、ヒント発生時点の位置に固定する(ゆっくり回遊なので
  /// 2.6秒の表示中に大きくは離れない)。
  Alignment _speechAlign() {
    final stage = _stageKey.currentContext?.findRenderObject() as RenderBox?;
    final box =
        _creatureBoxKey.currentContext?.findRenderObject() as RenderBox?;
    if (stage == null || box == null || !stage.hasSize) {
      return const Alignment(0, -1);
    }
    final center = stage.globalToLocal(
      box.localToGlobal(box.size.center(Offset.zero)),
    );
    final headY = center.dy - box.size.height * 0.62;
    return Alignment(
      ((center.dx / stage.size.width) * 2 - 1).clamp(-0.85, 0.85),
      ((headY / stage.size.height) * 2 - 1).clamp(-1.0, 0.6),
    );
  }

  Alignment _hintAlign = const Alignment(0, -1);

  void _hint(String msg) {
    if (!mounted) return;
    // 保留中のきらきら進捗があれば、それを優先して見せる(#83)
    final line = _pendingSparkleLine ?? msg;
    _pendingSparkleLine = null;
    setState(() {
      _hintMsg = line;
      _hintVisible = true;
      _hintSeq++;
      _hintAlign = _speechAlign();
    });
    cancelLater(_hintTimer);
    _hintTimer = later(
      const Duration(milliseconds: 2600),
      () => setState(() => _hintVisible = false),
    );
  }

  // ---------- interactions ----------

  /// タップ位置から反応ゾーンを決める
  /// (上34%=あたま/下30%=あんよ/左右30%=ほっぺ/残り=おなか)。
  _PetZone _zoneOf(Offset local, Size size) {
    final y = local.dy / size.height;
    if (y < 0.34) return _PetZone.head;
    if (y > 0.70) return _PetZone.feet;
    final x = local.dx / size.width;
    if (x < 0.30 || x > 0.70) return _PetZone.side;
    return _PetZone.belly;
  }

  void _onCreatureTap(TapDownDetails d) {
    final box =
        _creatureBoxKey.currentContext?.findRenderObject() as RenderBox?;
    final lowerBody = box != null && d.localPosition.dy / box.size.height > 0.7;
    final zone = box == null
        ? _PetZone.belly
        : _zoneOf(d.localPosition, box.size);

    switch (c.tapCreature(lowerBody: lowerBody)) {
      case CreatureTapOutcome.crack:
        _creatureKey.currentState?.play(CreatureAnim.wiggle);
        _hint(s.eggTaps == 1 ? 'あれ? なにか きこえる…' : 'ヒビが はいった! もういっかい!');
      case CreatureTapOutcome.hatched:
        _creatureKey.currentState?.play(CreatureAnim.wiggle);
        // 進化リビールと同じ路線の効果音(BGMを一時停止して主役にする)
        showCelebrate(
          context,
          sfx: c.sfx,
          sound: Sfx.megaFanfare,
          duckBgm: true,
          emoji: '🐣',
          title: 'うまれた!',
          desc: '「${s.currentSpecies.names[1]}」が うまれたよ! ごはんを あげて そだてよう!',
        );
      case CreatureTapOutcome.puffed:
        _creatureKey.currentState?.flashMood(CreatureMood.surprised);
        _showPuffEffects(box);
      case CreatureTapOutcome.petted:
        // ゾーンごとに音・動き・パーティクル・セリフを変える(反応バリエーション)
        c.sfx.play(_petSfx[zone]!);
        _creatureKey.currentState?.flashMood(CreatureMood.happy);
        _creatureKey.currentState?.play(_petAnims[zone]!);
        final particles = _petParticles[zone]!;
        _spawnParticleAtGlobal(
          particles[_rng.nextInt(particles.length)],
          d.globalPosition,
        );
        final lines = _petLines[zone]!;
        _hint(lines[_rng.nextInt(lines.length)]);
        _checkEvolve();
    }
  }

  /// 💨の演出(状態変更は controller.tapCreature 側で済んでいる)。
  void _showPuffEffects(RenderBox? creatureBox) {
    _creatureKey.currentState?.play(CreatureAnim.wiggle);
    _hint(_puffLines[_rng.nextInt(_puffLines.length)]);
    if (creatureBox == null) return;
    // おなら感アップ: もくもく5連・大きめ・遠くまで(こどもFB)
    const emojis = ['💨', '💨', '💨', '🌫️', '🌫️'];
    final field = _particleKey.currentContext?.findRenderObject() as RenderBox?;
    if (field == null) return;
    for (var i = 0; i < emojis.length; i++) {
      final local = Offset(
        creatureBox.size.width * (0.22 + _rng.nextDouble() * 0.56),
        creatureBox.size.height * (0.78 + _rng.nextDouble() * 0.1),
      );
      _particleKey.currentState?.spawnPuff(
        emojis[i],
        field.globalToLocal(creatureBox.localToGlobal(local)),
        driftX: (_rng.nextBool() ? -1 : 1) * (34 + _rng.nextDouble() * 56),
        delay: Duration(milliseconds: i * 100),
      );
    }
  }

  void _onFeedPressed() {
    if (s.stage == 0) {
      _hint('まずは たまごを タッチしてみて!');
      return;
    }
    if (c.isFull) {
      _hint('おなか いっぱい みたい!');
      return;
    }
    showFoodModal(context, c, onFed: _onFed).then((_) => _checkEvolve());
  }

  Future<void> _onPlayPressed() async {
    if (s.stage == 0) {
      _hint('まずは たまごを タッチしてみて!');
      return;
    }
    if (_navigating) return;
    _navigating = true;
    try {
      final entry = await showGameChooser(context, gameRegistry);
      if (entry == null || !mounted) return;
      c.recordGameOpened(entry.key); // バッジの記録(§17)
      // ゲーム中は専用BGM(2曲からランダムでメリハリ)
      c.sfx.playOverrideBgm(_rng.nextBool() ? Sfx.bgmGame : Sfx.bgmGame2);
      await Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => entry.build(c)));
      c.sfx.clearOverrideBgm(); // ホームBGMへ戻す(勝利曲中なら曲側が戻す)
      if (!mounted) return;
      c.sfx.playBabble(s.species);
      _hint('たのしかった〜!');
      await _checkEvolve();
      _maybeShowGift(); // ゲーム中に発生したおみやげは戻ってから受け取る(#51)
    } finally {
      _navigating = false;
    }
  }

  /// 「ぬりえ」: 絵をえらんで塗る(docs/game-design.md §16)。
  Future<void> _onColoringPressed() async {
    if (_navigating) return;
    final page = await showColoringChooser(
      context,
      badgeCount: s.badges.length,
    );
    if (page == null || !mounted) return;
    await _openColoring(page);
  }

  /// ぬりえ。たまごの間も遊べる。保存したら褒めて、進化を確かめる。
  Future<void> _openColoring(ColoringPage page) async {
    if (_navigating) return;
    _navigating = true;
    try {
      c.sfx.playOverrideBgm(Sfx.bgmPaint);
      final saved = await Navigator.of(context).push(
        MaterialPageRoute<bool>(
          builder: (_) => ColoringScreen(controller: c, page: page),
        ),
      );
      c.sfx.clearOverrideBgm();
      if (saved == true && mounted) {
        _hint('じょうずに ぬれたね!');
        _showAlbumNotice();
        await _checkEvolve();
        _maybeShowGift();
      }
    } finally {
      _navigating = false;
    }
  }

  /// 「おえかき」: いまの子の体に模様を描く(docs/game-design.md §8)。
  Future<void> _onPaintPressed() async {
    if (s.stage == 0) {
      _hint('うまれてから おえかき できるよ!');
      return;
    }
    if (_navigating) return;
    _navigating = true;
    try {
      c.sfx.playOverrideBgm(Sfx.bgmPaint); // おえかき中はまったり曲
      final saved = await Navigator.of(context).push(
        MaterialPageRoute<bool>(builder: (_) => PaintScreen(controller: c)),
      );
      c.sfx.clearOverrideBgm();
      if (saved == true && mounted) {
        _celebratePaint();
        _showAlbumNotice();
        await _checkEvolve();
        _maybeShowGift(); // おえかき中に発生したおみやげも同様(#51)
      }
    } finally {
      _navigating = false;
    }
  }

  /// 保存した絵の行き先を知らせる(絵が消えたように見えないため)。
  void _showAlbumNotice() => showToast(context, '🖼️ アルバムに はいったよ!');

  /// さくひんアルバム。模様を着せたら、おえかき保存と同じ喜ぶ演出を出す。
  Future<void> _onAlbumPressed() async {
    final worn = await showAlbumModal(context, c);
    if (worn == true && mounted) _celebratePaint();
  }

  /// お絵かき保存の褒め演出: くるっと回る+キラキラ+褒めセリフ。
  void _celebratePaint() {
    _creatureKey.currentState?.flashMood(
      CreatureMood.happy,
      duration: const Duration(milliseconds: 1600),
    );
    _creatureKey.currentState?.play(CreatureAnim.spin);
    _hint(_paintPraiseLines[_rng.nextInt(_paintPraiseLines.length)]);
    final box =
        _creatureBoxKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    const sparkles = ['✨', '🌸', '💖', '✨', '⭐', '🌸'];
    for (var i = 0; i < sparkles.length; i++) {
      final local = Offset(
        box.size.width * (0.15 + _rng.nextDouble() * 0.7),
        box.size.height * (0.1 + _rng.nextDouble() * 0.6),
      );
      _spawnParticleAtGlobal(sparkles[i], box.localToGlobal(local));
    }
  }

  Future<void> _onRenamePressed() async {
    if (s.stage == 0) {
      _hint('うまれたら なまえを つけられるよ!');
      return;
    }
    final name = await showRenameDialog(context, current: s.nickname);
    _checkEvolve(); // ダイアログ中に保留された進化(#82)
    if (name == null || !mounted) return;
    c.rename(name);
    _creatureKey.currentState?.flashMood(CreatureMood.happy);
    _creatureKey.currentState?.play(CreatureAnim.bounce);
    _hint(s.nickname == null ? 'なまえを もとに もどしたよ!' : '「${s.nickname}」って よんでね!');
  }

  Future<void> _onBookPressed() async {
    final result = await showBookModal(context, c);
    _checkEvolve(); // ずかん表示中に保留された進化(#82)
    if (result == null || !mounted) return;
    switch (result) {
      case BookNewEgg(species: final sp):
        if (sp == secretSpeciesIndex) {
          await showCelebrate(
            context,
            sfx: c.sfx,
            emoji: '🌟',
            title: 'なにこれ!?',
            desc: 'きんいろに かがやく たまごが とどいた…!',
          );
        } else {
          c.sfx.play(Sfx.happy);
          _hint('あたらしい たまごが きたよ! タッチしてみて! 👆');
        }
      case BookFarewell(name: final name):
        await showCelebrate(
          context,
          sfx: c.sfx,
          emoji: '👋',
          title: 'ばいばい! またね!',
          desc: '「$name」は たびに でたよ。おなじ しゅぞくの たまごが とどいた!',
        );
        _hint('あたらしい たまごを タッチしてみて! 👆');
      case BookSwitchRoster(rosterIndex: final ri):
        if (c.switchToRoster(ri)) _greetSwitchedCreature();
      case BookAdoptKing(species: final sp):
        if (c.adoptKing(sp)) _greetSwitchedCreature();
    }
  }

  /// 交代してきた子の登場演出(ずかんの [BookSwitchRoster] / [BookAdoptKing] 共通)。
  void _greetSwitchedCreature() {
    final s = widget.controller.state;
    _creatureKey.currentState?.flashMood(CreatureMood.happy);
    _creatureKey.currentState?.play(CreatureAnim.spin);
    _hint('「${s.nickname ?? s.currentSpecies.names[s.stage]}」が あそびに きたよ!');
  }

  void _onFed(Food food) {
    _creatureKey.currentState?.flashMood(
      CreatureMood.yum,
      duration: const Duration(milliseconds: 1400),
    );
    _creatureKey.currentState?.play(CreatureAnim.munch);
    final box =
        _creatureBoxKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null) {
      _spawnParticleAtGlobal(
        food.emoji,
        box.localToGlobal(box.size.center(Offset.zero)),
      );
    }
    later(const Duration(milliseconds: 900), _checkEvolve);
  }

  /// しきい値を超えていたら進化カットシーンを出す。
  ///
  /// 遅延タイマーからも呼ばれるので、ホームが最前面のときだけ始める
  /// (開いたばかりのおみせやミニゲームの上に被せない。#82)。そのとき
  /// 保留になった進化は、各モーダル・画面から戻った時の再チェックで拾う。
  Future<void> _checkEvolve() async {
    if (_evoBusy || !_isFront) return;
    final next = s.evolveCheck();
    if (next == null) return;
    _evoBusy = true;
    await showEvolution(context, c, next);
    _evoBusy = false;
    // 予告した段階ではなく、実際にキングになったかで判定する(#95)
    if (s.stage == kingStage && next == kingStage && mounted) {
      showToast(context, 'ずかんに とうろくされたよ! 📖から あたらしい たまごを むかえられるよ!');
    }
  }

  // ---------- particles ----------

  void _spawnParticleAtGlobal(String emoji, Offset globalPos) {
    final field = _particleKey.currentContext?.findRenderObject() as RenderBox?;
    if (field == null) return;
    _particleKey.currentState?.spawn(emoji, field.globalToLocal(globalPos));
  }

  void _spawnSparkle() {
    if (!mounted || !s.nearEvolve) return;
    final box =
        _creatureBoxKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final local = Offset(
      20 + _rng.nextDouble() * (box.size.width - 40),
      10 + _rng.nextDouble() * box.size.height * 0.7,
    );
    _spawnParticleAtGlobal('✨', box.localToGlobal(local));
  }

  // ---------- build ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // どこをさわっても「放置」を数え直す(#101)
      body: Listener(
        onPointerDown: (_) => _scheduleIdleChatter(),
        // 空のグラデーションも状態(背景テーマ)に依存するので builder の中に
        // 置く。外に出すと、おみせで背景を変えても飾りだけ先に変わる(#100)。
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            final bg = bgThemes[s.effectiveBg];
            return Container(
              key: const ValueKey('home-sky'),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [bg.top, bg.bottom],
                ),
              ),
              child: SafeArea(
                child: Column(
                  children: [
                    _topBar(),
                    Expanded(child: _stage()),
                    _bottomCard(),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _topBar() => Padding(
    padding: const EdgeInsets.all(12),
    child: Row(
      children: [
        // バッジちょう(§17)は左上、その右にコイン
        _BadgeButton(
          count: s.badges.length,
          onTap: () => showBadgeModal(context, c),
        ),
        const SizedBox(width: 8),
        StatPill('🪙 ${s.coins}'),
        const SizedBox(width: 8),
        // ボタンの列は、入りきらないときだけ全体を縮める。幅 320 の端末や
        // コインの桁が増えたときに、右へはみ出さないようにするため。
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _iconButton('📖', _onBookPressed),
                const SizedBox(width: 8),
                _iconButton('💾', () => showCodeDialog(context, c)),
                const SizedBox(width: 8),
                _iconButton('🎵', () {
                  final track = c.cycleBgm();
                  _hint('♪ ${_bgmNames[track]}');
                }),
                const SizedBox(width: 8),
                _iconButton(s.sound ? '🔊' : '🔇', c.toggleSound),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _iconButton(String emoji, VoidCallback onTap) => CircleIconButton(
    onTap: onTap,
    child: Text(emoji, style: const TextStyle(fontSize: 24)),
  );

  Widget _stage() => LayoutBuilder(
    builder: (context, constraints) {
      // 幅基準の大きさを、ステージの高さでも上限する。画面が低い端末
      // (iPhone SE 等)でいきものが下のパネルにかぶらないための保険で、
      // 通常は _compact のパネルで高さが足りるので効かない。
      final creatureSize = min(
        min(constraints.maxWidth * 0.64, 300.0),
        constraints.maxHeight,
      );
      return _stageStack(creatureSize);
    },
  );

  Widget _stageStack(double creatureSize) {
    return Stack(
      key: _stageKey,
      clipBehavior: Clip.none,
      children: [
        ...bgDecor(bgThemes[s.effectiveBg].key),
        // かざった ぬりえ(§16)。タッチは下(いきもの)に通す。
        if (s.framed case final framed?)
          Positioned(
            left: 14,
            top: 8,
            child: IgnorePointer(child: FramedPicture(work: framed)),
          ),
        // 地面の影は描かない(こどもFB「いきものの下にうすいゲージが
        // 出てる」: 横長ピルが空のメーターに見えていた)
        // ステージ全体をふわふわ回遊する(こどもFB「全然動かない」)。
        // 軌道は種族ごとに違う(logic/creature_motion.dart)。たまごは
        // 従来のホームポジション(下寄せ: 耳や王冠が上のボタン列に
        // かぶらない位置)に固定される。
        CreatureWanderer(
          species: s.species,
          enabled: s.stage > 0,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: _onCreatureTap,
            child: SizedBox(
              key: _creatureBoxKey,
              width: creatureSize,
              height: creatureSize,
              child: CreatureView(
                key: _creatureKey,
                state: s,
                pattern: _patternImage,
              ),
            ),
          ),
        ),
        Positioned.fill(child: ParticleField(key: _particleKey)),

        // セリフ(枠なしカラフル文字・上/左/右に出る)
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _hintVisible ? 1 : 0,
                duration: const Duration(milliseconds: 250),
                child: _SpeechText(
                  message: _hintMsg,
                  seed: _hintSeq,
                  align: _hintAlign,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 画面が低い端末(iPhone SE: 667pt)ではパネルの余白とボタンを詰めて、
  /// ステージにいきものの全身が収まる高さを残す(こどもFB: SE でたまごの
  /// 下がパネルにかぶる)。iPhone 8 Plus(736pt)まで compact、それ以上は従来。
  bool get _compact => MediaQuery.sizeOf(context).height < 740;

  Widget _bottomCard() {
    final compact = _compact;
    final gap = SizedBox(height: compact ? 6 : 10);
    return Container(
      key: const ValueKey('home-card'),
      margin: EdgeInsets.all(compact ? 8 : 12),
      padding: EdgeInsets.all(compact ? 10 : 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          // なまえ(タップで改名)
          GestureDetector(
            onTap: _onRenamePressed,
            child: StatPill(s.displayName),
          ),
          gap,
          // きらきらゲージのメーターは出さない(こどもFB「増えないゲージが
          // 気になる」。進化と同じサプライズ重視で、進捗は50%/85%の吹き出し
          // だけで見せる。docs/game-design.md §14)
          StatMeter(
            icon: '🍖',
            value: s.hunger,
            colors: const [Color(0xFFFFC46B), Color(0xFFFF9A3D)],
          ),
          gap,
          StatMeter(
            icon: '💖',
            value: s.happy,
            colors: const [Color(0xFFFF9CC2), Color(0xFFFF6EA6)],
          ),
          SizedBox(height: compact ? 8 : 12),
          Row(
            children: [
              Expanded(
                child: BigActionButton(
                  icon: '🍎',
                  label: 'ごはん',
                  sub: '3しゅるい',
                  colors: orangeGradient,
                  dense: compact,
                  onTap: _onFeedPressed,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: BigActionButton(
                  icon: '🎮',
                  label: 'あそぶ',
                  sub: 'コインげっと',
                  colors: greenGradient,
                  dense: compact,
                  onTap: _onPlayPressed,
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 8 : 10),
          // 2段め: 小さいボタンを4つ(入口を分けても高さを増やさないため)
          Row(
            children: [
              Expanded(
                child: BigActionButton(
                  icon: '🎨',
                  label: 'おえかき',
                  colors: purpleGradient,
                  dense: compact,
                  small: true,
                  onTap: _onPaintPressed,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: BigActionButton(
                  icon: '🖍️',
                  label: 'ぬりえ',
                  colors: pinkGradient,
                  dense: compact,
                  small: true,
                  onTap: _onColoringPressed,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: BigActionButton(
                  icon: '🛍️',
                  label: 'おみせ',
                  colors: blueGradient,
                  dense: compact,
                  small: true,
                  onTap: () =>
                      showShopModal(context, c).then((_) => _checkEvolve()),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: BigActionButton(
                  key: const ValueKey('album-button'),
                  icon: '🖼️',
                  label: 'アルバム',
                  colors: orangeGradient,
                  dense: compact,
                  small: true,
                  onTap: _onAlbumPressed,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 画面左上の「バッジちょう」ボタン。もらった数をそえる。
class _BadgeButton extends StatelessWidget {
  final int count;
  final VoidCallback onTap;
  const _BadgeButton({required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) => CircleIconButton(
    key: const ValueKey('badge-button'),
    onTap: onTap,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('🏅', style: TextStyle(fontSize: 20, height: 1.1)),
        Text(
          '$count',
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: inkColor,
            height: 1,
          ),
        ),
      ],
    ),
  );
}

/// 枠なしのカラフルなセリフ表示。seed ごとに色(6色)と
/// 位置(上・左・右)が入れ替わり、ぽよんと弾んで登場する。
class _SpeechText extends StatelessWidget {
  final String message;
  final int seed;

  /// 表示位置(回遊中のいきものの頭上。docs/review-findings.md #71)。
  final Alignment align;

  const _SpeechText({
    required this.message,
    required this.seed,
    required this.align,
  });

  static const _colors = [
    Color(0xFFFF4F96), // ピンク
    Color(0xFFFF8F1F), // オレンジ
    Color(0xFFFFB300), // きいろ
    Color(0xFF1FAE76), // みどり
    Color(0xFF3BA4EC), // そら
    Color(0xFF8A78F5), // むらさき
  ];

  @override
  Widget build(BuildContext context) {
    final color = _colors[(seed * 5) % _colors.length];
    final angle = ((seed * 37) % 9 - 4) * pi / 180; // -4°〜+4°

    const style = TextStyle(
      fontSize: 30,
      fontWeight: FontWeight.w800,
      height: 1.2,
    );

    return Align(
      alignment: align,
      child: TweenAnimationBuilder<double>(
        key: ValueKey(seed),
        tween: Tween(begin: 0.3, end: 1),
        duration: const Duration(milliseconds: 500),
        curve: Curves.elasticOut,
        builder: (context, t, child) => Transform.rotate(
          angle: angle,
          child: Transform.scale(scale: t, child: child),
        ),
        // 長いセリフは自動で縮めてはみ出さない
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Stack(
            children: [
              // 白フチ(空色背景でも読めるように)+うっすら影
              Text(
                message,
                style: style.copyWith(
                  foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = 8
                    ..strokeJoin = StrokeJoin.round
                    ..color = Colors.white,
                  shadows: const [
                    Shadow(
                      color: Color(0x553A3F52),
                      blurRadius: 10,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
              ),
              Text(message, style: style.copyWith(color: color)),
            ],
          ),
        ),
      ),
    );
  }
}
