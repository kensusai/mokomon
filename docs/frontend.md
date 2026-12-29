# フロントエンド実装ルール(Flutter)

対象: `app/`(Flutter アプリ)。仕様の正は `docs/game-design.md` と `prototype/mokomon.html`。

## 画面設計

デザインソースはHTMLプロトタイプ(`prototype/mokomon.html`)。CSSの数値(色・角丸・座標・アニメーション時間)をそのまま移植する。デザインとの差分が出る場合は無断でどちらかに寄せず、差分を報告する。

主なデザイントークン(プロトタイプ `:root` に対応):

| 用途 | 値 |
|---|---|
| インク(文字・線) | `#3A3F52` / 補助 `#8A90A8` |
| 背景グラデ | `#BFE9FF → #E8F9EF` |
| 緑ボタン | `#34C98E → #1FAE76` |
| カード角丸 | 24〜28px |
| フォント | M PLUS Rounded 1c(w700/w800、`assets/fonts/`) |

## 画面遷移図

```mermaid
graph TD
  Home[ホーム screen-home] -->|あそぶ→選択| Game[ミニゲーム各種 gameRegistry]
  Home -->|おえかき→もようがえ| Paint[おえかき]
  Home -->|おえかき→ぬりえ| Coloring[ぬりえ]
  Home -.モーダル.-> Album[さくひんアルバム]
  Home -.モーダル.-> Badges[バッジちょう]
  Home -.モーダル.-> Food[ごはん]
  Home -.モーダル.-> Shop[きせかえショップ]
  Home -.モーダル.-> Book[ずかん/新しいたまご]
  Home -.モーダル.-> Code[あいことば]
  Home -.オーバーレイ.-> Evo[進化カットシーン]
  Home -.オーバーレイ.-> Celebrate[お祝い]
```

ミニゲーム・おえかきは `Navigator.push`(フル画面)、それ以外は `showDialog`(最大幅360px)。ゲーム/おえかき/各モーダルから戻ったら必ず進化チェック(`_checkEvolve`)を行う。進化カットシーン・おみやげ・ひとりごとは**ホームが最前面のときだけ**出す(`home_screen.dart` の `_isFront`。別画面の上に被せない。docs/review-findings.md #51, #82, #101)。

## ディレクトリ構成(クリーンアーキテクチャ)

```
lib/
  models/    ドメイン。GameState・進化判定・あいことばcodec・Album(さくひんアルバム)・PlayStats(あそんだ記録)。パッケージを import しない(data のマスタは読む)
  data/      静的マスタ(species/foods/items/backgrounds/coloring_pages/palette/badges。色は dart:ui の Color)+ SaveStore / AlbumStore(shared_preferences)
  logic/     GameController(ChangeNotifier・全状態変更の唯一の入口)+ ミニゲームのロジック(dart:ui の Offset / Path などの値型は使う)
  audio/     SoundSynth(WAV実行時合成)+ SfxPlayer(audioplayers)
  screens/   home / paint / ミニゲーム各画面(*_screen.dart)/ game_registry(あそぶ一覧)/ 画面用 mixin(timer_bag・mistake_game_over・timed_arcade_game)
  widgets/   描画(painter)・演出(particles/confetti/evolution)・モーダル(sheet/dialog)
```

依存方向: `models` ← `logic` ← `screens/widgets`。実際の決まりは次の3つで、`app/test/layer_rules_test.dart` が import を調べて確かめる(破るとテストが落ちる):

- `models` / `data` / `logic` は UI(`screens/`・`widgets/`・Flutter のウィジェット)を import しない。
- `models` はパッケージを import しない。静的マスタ(`data/` の species / items / backgrounds)は読んでよく、マスタの色は `dart:ui` の `Color`(値型)で持つ。
- プラグインを import するのは、それを包む1ファイルだけ: `shared_preferences` は `data/save_store.dart` と `data/album_store.dart`、`audioplayers` は `audio/sfx_player.dart`。

`GameController` は `SaveStore` と `SfxPlayer` の具象クラスを直接使う(抽象は挟まない)。テストでは `SfxPlayer(playerFactory: …)` と `SharedPreferences.setMockInitialValues` で差し替えられるので、利用箇所が1つずつの抽象は置いていない。

## state管理方針

- ゲーム状態は `GameState`(ドメイン)+ `GameController extends ChangeNotifier`(ユースケース)。UI は `ListenableBuilder` で購読する。外部パッケージ(riverpod等)は使わない。
- 状態変更は必ず GameController のメソッド経由。変更のたびに `notifyListeners()` + `SaveStore.save()`(書き込みは操作のたび、仕様)。
- 画面ローカルの演出状態(アニメーション・タイマー)は各 `StatefulWidget` に閉じる。タイマーは必ず `dispose()` でキャンセルする。
- ミニゲームは純Dartの状態機械(`logic/minigames.dart`)にロジックを分離し、画面は描画と入力変換に徹する。

## 共通コンポーネント(新規作成前にここを確認)

| ウィジェット | 場所 | 用途 |
|---|---|---|
| デザイントークン(`inkColor`/`ink2Color`/各グラデ)・`StatPill`・`CircleIconButton`・`PressableGradient`・`ModalCloseButton`・`MokoModalShell`・`ModalTitle` | widgets/ui_kit.dart | 色・ピル・丸ボタン・押し込みグラデボタン・モーダル外枠の共通部品。**色リテラルや独自ボタンを作る前に必ずここを使う** |
| `MokoModalShell(header:, body:, footer:)` | widgets/ui_kit.dart | 全ダイアログ共通の外枠。`header`/`footer` は常に画面内に固定表示、`body` だけが画面高さ(`MediaQuery`)に応じて必要な時にスクロールする。新しいダイアログは必ずこの3引数の形で組み立て、操作ボタンは `footer` に置く(こどもFB「ボタンまでスクロールせず見えるように」) |
| `showAlbumModal` | widgets/album_sheet.dart | さくひんアルバム(docs/game-design.md §15)。マスは保存時の姿の `CreaturePainter` に模様を重ねて描く。模様のデコード画像(`ui.Image`)はマスごとの State が持ち、dispose で解放する。王冠やとげは体の枠の外まで描かれるので、小さめに置いて `ClipRect` で切る |
| `showColoringChooser` / `ColoringScreen` / `ColoringPainter` / `FramedPicture` | widgets/coloring_chooser.dart, screens/coloring_screen.dart, widgets/coloring_painter.dart, widgets/framed_picture.dart | ぬりえ(docs/game-design.md §16)。入口のえらぶ画面・塗る画面・絵の描画・ホームのがくぶち。塗る操作(どの部分か・もどす)は `logic/coloring_game.dart` の `ColoringSession` が持ち、画面はタップ位置を 300x300 の座標に直して渡すだけ |
| `ColorSwatches` | widgets/ui_kit.dart | まるい色見本の列(おえかき・ぬりえ共通)。色は `data/palette.dart` の `paintPalette` |
| `showBadgeModal` | widgets/badge_sheet.dart | バッジちょう(docs/game-design.md §17)。一覧は `data/badges.dart`、条件は `logic/badges.dart` の `earnedBadgeKeys`(いま満たしているものを返す純粋な関数)。渡すのは `GameController.awardNewBadges()` で、ホームが前に出ているときに画面から呼ぶ |
| `showParentGate` / `ParentsScreen` | widgets/parent_gate.dart, screens/parents_screen.dart | おとなのかたへ(docs/game-design.md §18)。おとな向けの情報や外部への案内を足すときは、必ずこの確認の後ろに置く |
| `CreaturePainter` / `EggPainter` | widgets/ | いきもの・たまご描画(300x300座標系) |
| `CreatureView` | widgets/creature_view.dart | 浮遊・グロー・オーラ・タップアニメ込みの表示 |
| `CreatureWanderer` | widgets/creature_wanderer.dart | ホームのステージ内回遊(種族ごとの軌道は logic/creature_motion.dart が計算)。たまごは固定表示 |
| `bgDecor(themeKey)` | widgets/bg_decor.dart | 背景テーマごとの飾り(雲・月・あわ・木など)を `Positioned` のリストで返す。ホームの `Stack` に spread して使う。背景テーマを追加したら `case` を1つ足す(docs/game-design.md §13)。足し忘れるとデバッグビルドの assert と `test/bg_decor_test.dart` が落ちる |
| `ParticleField` | widgets/particles.dart | 絵文字パーティクル(上昇/💨ドリフト) |
| `ConfettiBurst` | widgets/confetti.dart | 紙吹雪 |
| `showToast` | widgets/toast.dart | 下部トースト(2.2秒) |
| `showCelebrate` | widgets/celebrate_overlay.dart | お祝いオーバーレイ |
| `StartButton` | widgets/ui_kit.dart | 緑大ボタン(オーバーレイ共通) |
| `GameStartOverlay` / `GameEndOverlay` / `GameOverOverlay` / `GameCountdown` / `BackIconButton` / `GameHeaderBar` / `RoundProgressDots` | widgets/game_overlays.dart | ミニゲーム共通UI。`GameEndOverlay` はボタンで画面を自分で閉じる(閉じ方は渡さない)。報酬ゼロで終わりうるゲームは `GameEndOverlay.reward(reward:, emoji:, zeroEmoji:)` を使い、「ざんねん」文言を画面側に書かない(docs/review-findings.md #73)。`RoundProgressDots`(ラウンド進捗ドット)は、ラウンド制(10ラウンド以下)の新しいミニゲーム画面でも必ず使う。ビートが20あるリズムタッチのように数が多い画面は、ドットが並びきらないので `StatPill` の「のこり」表示でよい。`GameHeaderBar` は通常 `MinigameScaffold` 経由で使う |
| `MinigameScaffold(title:, topColor:, bottomColor:, children:, overlays:)` | widgets/minigame_scaffold.dart | ミニゲーム画面の外枠(縦グラデ背景+`SafeArea`+ヘッダー行)。`children` がヘッダー下の本体、`overlays` が全面に重ねるオーバーレイ。**新しいミニゲーム画面は `Scaffold` を直接書かずこれを使う**(catch/balloon/whack のアーケード系は `TimedArcadeGameMixin` 側の独自レイアウト) |
| `MistakeGameOverMixin` / `RoundGuessScreenMixin` | screens/mistake_game_over.dart | 正誤判定つきミニゲームの「ミス上限→ゲームオーバー→コインで続行」配線と、正誤ラウンド系画面の共通配線(`ended`・`choose()`・`buildRoundGuessOverlays()`)。**新しい正誤ラウンド系画面は `with TimerBagMixin<X>, MistakeGameOverMixin<X>, RoundGuessScreenMixin<X>` で作り、`game` を返して選択肢のタップで `choose(i)` を呼ぶだけにする**(docs/review-findings.md #66) |
| `BigActionButton` | widgets/ui_kit.dart | 絵文字+ラベル(+サブ)のグラデ大ボタン。ホームの4ボタンやミニゲームの主操作に使う(`dense:` で低い画面用に詰める) |
| `ShrinkToFit` | widgets/ui_kit.dart | グリッドセルの中身を、セルに収まらない時だけ全体を縮めて収める。**絵文字+文字を縦に積むセルは必ずこれで包む**(セル高さは幅で決まるのに中身の高さは幅に依存しないため、狭い端末ではみ出す。docs/review-findings.md #80。`test/narrow_layout_test.dart` が幅320/360/393で固定) |
| `shadowInk` / `borderGray` / `ownedTint` / `fieldGray` / `accentGreen` | widgets/ui_kit.dart | UI の影・枠・「所持/選択ずみ」地色のトークン。同じ値の `Color(0x…)` を画面側に書かない |
| `showNotEnoughCoinsToast` | widgets/toast.dart | コイン不足の共通トースト(文言はここ1箇所) |
| `TimedArcadeGameMixin` | screens/timed_arcade_game.dart | 時間制アーケード(キャッチ/ふうせん/もぐら)の Ticker・フェーズ・カウントダウン/開始/終了オーバーレイ・スコアヘッダ |
| `ChoiceCard` | widgets/ui_kit.dart | 選択カード(3択ボタン・グリッドセル)。既定は白で、`color` / `shadowColor` で色を変えられる(押し終わったセル・色つきパッド)。ミニゲームの選択肢は独自の Material+InkWell を書かずこれを使う(docs/review-findings.md #70, #108) |
| `gameRegistry` / `GameEntry` | screens/game_registry.dart, widgets/game_chooser.dart | あそぶの全ゲーム一覧(表示+画面生成。件数は `gameRegistry.length`)。**ゲーム追加は registry に1行足すだけ**(選択モーダルと home の遷移が同じ定義を使う。docs/review-findings.md #69) |
| `TimerBagMixin` | screens/timer_bag.dart | 遅延処理の `Timer` をまとめて持ち `dispose()` で自動キャンセルする mixin。`later(Duration, VoidCallback)` を使う(コールバックは `mounted` が false なら発火しない)。前のを取り消して張り直す遅延は、`later` の戻り値を持っておき `cancelLater(timer)` で取り消す(ホームの吹き出し・ひとりごと)。**画面で `Timer` を直接 new しない**(繰り返し発火する `Timer.periodic` のみ例外) |

## UI実装ルール

- タップターゲットは44px以上。テキストは最小限・絵文字アイコンを多用(ターゲットは6〜7歳)。
- 進化関連の数値(xp・しきい値)は**絶対にUIに出さない**(docs/game-design.md §3)。
- モーダルは `ConstrainedBox(maxWidth: 360)`。縦に伸びるものは `SingleChildScrollView` で小画面に耐える。
- 全画面 Stack でオーバーレイを条件表示する場合は `fit: StackFit.expand` を指定する(非positioned子だけになると Stack が収縮するバグを踏んだ)。
- `pumpAndSettle` はテストで使わない(浮遊・グロー等の無限アニメーションがあるため)。固定時間の `pump` を使う。
- **ホームは低い画面でもいきものがパネルに隠れない。** 高さ 740pt 未満(iPhone SE〜8 Plus、Safari 内の Web 版)では下パネルを compact(余白と `BigActionButton(dense: true)` を詰める)にし、さらにいきものの大きさをステージの高さで上限する(`home_screen.dart` の `_compact` / `_stage`)。`test/home_layout_test.dart` が SE と iPhone 16 の両サイズで固定している。
- **アプリアイコンは画像ファイルを手で描かない。** `test/render_app_icon_test.dart` が CreaturePainter で「もこもん」(moko ステージ2)を「そら」背景に描き、`cd app && tool/gen_icons.sh` が Web / Android / iOS / macOS の全サイズへ配置する(macOS 標準の `sips` のみ使用)。いきものの見た目を変えたら再実行してアイコンも追随させる。元絵は3枚: 全面の絵(アルファなし。App Store Connect はアルファつきの 1024px を受け付けない)と、Android 8 以降の adaptive icon 用の背景・前景(`res/mipmap-anydpi-v26/ic_launcher.xml` が2枚を重ねる。全面の絵を中央 72/108 に縮めて描くので、ほかのプラットフォームと同じ見た目になる)。

## エラーメッセージ

すべてひらがな・カタカナで、やさしく、次の行動を示す。例:
- コイン不足 → 「コインが たりないよ! 「あそぶ」で あつめよう🎮」
- あいことば失敗 → 「あいことばが ちがうみたい…🤔」

## ローディング表示

起動時のセーブ読込は `main()` で await(スプラッシュ内)。模様PNGのデコードは非同期だが小さいため専用UIは出さない。

## アクセシビリティ

- 対象年齢の特性上、文字より形・色・音で伝える。効果音はミュート可能(🔊トグル・設定保存)。
- コントラスト: インク `#3A3F52` を白背景で使用(WCAG AA 相当)。
- 縦持ち固定(`portraitUp`)。

## テスト方針(TDD)

- ロジック(GameState / GameController / minigames)は先にテストを書く。UIフローは widget test で固定(たまご孵化・給餌・進化・ショップ・ずかん・あいことば・💨)。
- テストは実行のたび `flutter analyze && flutter test`(件数は実行結果を参照。ここには書かない)。
- 効果音はテスト環境(FLUTTER_TEST)で自動的に無効化される(`audio/sfx_player.dart`)。
- 経過時間で点が変わる画面(リズムタッチ / ぴかっとタッチ / じゅんばんタッチ)は `stopwatch:` に `FakeStopwatch`(`test/helpers.dart`)を渡してテストする。本物の `Stopwatch` は widget test の仮想時間に従わず、経過がほぼ 0ms のままになる。
- 層の依存方向は `test/layer_rules_test.dart` が import を調べて確かめる。
- ホームを起動するテスト(`bootApp`)は、開始時点で条件を満たしているバッジを「もう もらってある」ことにして始める。そうしないと、どのテストでも起動直後にバッジのトーストとコインが入る。バッジをもらうところを見るテストだけ `freshBadges: true` を渡す
- 見た目を目で確かめたいときは、開発用のプレビューを PNG に書き出す: `cd app && MOKOMON_PREVIEW_DIR=/tmp flutter test test/render_preview_test.dart`(種族・表情・きせかえの一覧)、`test/render_album_preview_test.dart`(アルバムの画面)、`test/render_coloring_preview_test.dart`(ぬりえの絵の一覧)、`test/render_coloring_screens_preview_test.dart`(ぬりえまわりの画面)。環境変数が無いとスキップされるので CI では走らない。テスト環境に絵文字フォントは無いので、絵文字は出ない(配置の確認用)
- ホーム上部のボタン列は、入りきらないときだけ全体が縮む(`FittedBox`)。幅 320 の端末やコインの桁が多いときに右へはみ出さないため。ボタンを足したら `test/narrow_layout_test.dart` で確かめる

## パフォーマンス

- パーティクル・紙吹雪は絵文字 `Text` + 単一 `AnimationController`(画像アセット・per-frame アロケーションなし)。
- フルーツキャッチは `Ticker` 駆動で dt 上限 0.05s。アイテムは画面外で即除去。
- 効果音は初回再生時に WAV を合成しメモリキャッシュ(`SoundSynth`)。アセット不要。
- 模様(お絵かき)は保存時のみ PNG エンコードし、表示は `ui.Image` をキャッシュ。
