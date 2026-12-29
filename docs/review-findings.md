# コードレビュー指摘一覧

最終レビュー: 2026-12-01 / 対象: app/lib 配下 全体 + app/test + docs/ + pubspec / CI ワークフロー(#74 以降が 2026-12-01 の全面再レビュー分。それ以前は 2026-08-01 までのラウンド)

自動チェックは事前にクリーン(`dart format --set-exit-if-changed .` 差分なし、`flutter analyze` 指摘なし、`flutter test` 184件全パス)。以下は手動の2パスレビュー(正しさ→品質)で見つけ、実際のコードを読んで裏取りした指摘のみ。

#1〜#16 は 2026-07-20 の初回レビュー、#17〜#42 は 2026-07-21 の第2ラウンド(いずれも全件対応済み)。#43 以降は 2026-07-21 の第3ラウンド(第2ラウンドの修正で入った変更の検証を重点)で追加。#66 以降は 2026-08-01 の第4ラウンド(7/21以降に追加されたミニゲーム11種・おえかき拡張・回遊・名簿/おみやげを重点。自動チェックは `dart analyze --fatal-infos` / `dart format` / `flutter test` 297件すべてクリーン)。

## 1. 壊れたセーブデータで名簿エントリが1件でも読めないと、全セーブデータが失われる
- 重大度: 高
- 種別: バグ
- 場所: `app/lib/data/save_store.dart:24-27`, `app/lib/models/game_state.dart:225`
- 問題: `SaveStore.load()` は `loadJson()` 全体を1つの `try/catch` で囲んでいる。`loadJson()` 内の名簿(roster)復元は `int.parse(e.key as String)` を素通しで呼んでおり、名簿のキーが1つでも不正だと例外を投げる。その例外は `load()` の catch で握りつぶされ、**コイン・図鑑・所持アイテムを含む保存データ全体が初期状態に巻き戻る**。
- 根拠: 該当コードを実読。`loadJson()` の他フィールド(hunger/happy/xp等)はデフォルト値へのフォールバックがあるが、roster の `int.parse` だけは無防備。
- 提案: roster の各エントリを個別に try/catch し、壊れたエントリだけスキップする(他のフィールドは復元を継続)。
- ステータス: 対応済み(roster を1件ずつ try/catch でパースし、壊れたエントリだけスキップするよう変更)

## 2. ミュート中にゲームBGMへ切り替えると、後で解除しても音が鳴らなくなる
- 重大度: 中
- 種別: バグ
- 場所: `app/lib/audio/sfx_player.dart:87`(`playOverrideBgm`)、`:145-152`(`syncBgm`)
- 問題: `playOverrideBgm()` は `enabled()` (ミュート判定) のチェック**前**に `_bgmStarted = true` を無条件でセットしている(87行目)。ミュート中にミニゲームへ入る(`home_screen.dart` の `_onPlayPressed` が `playOverrideBgm(Sfx.bgmGame)` を呼ぶ)→ `.play()` はスキップされるが `_bgmStarted` は true のまま → あとでミュート解除(`toggleSound()` → `syncBgm()`)すると `_bgmStarted` が true なので `player.resume()` が呼ばれるが、`_bgm` にはまだ音源がセットされていない → 何も鳴らず、例外は catch で握りつぶされる。
- 根拠: `syncBgm()`(140-160行目)は同じロジックを `if (enabled())` の中でのみ `_bgmStarted = true` にしており、対称性が崩れていることを確認。
- 提案: `playOverrideBgm()` でも `_bgmStarted = true` を `if (enabled())` ブロックの中に移動する。
- ステータス: 対応済み(stop() 直後に _bgmStarted=false、再生成功時のみ true に戻すよう修正)

## 3. 端末の時計が巻き戻ると、オフライン減衰で hunger/happy が100を超えて張り付く
- 重大度: 中
- 種別: バグ
- 場所: `app/lib/models/game_state.dart:162-168`(`applyOfflineDecay`)
- 問題: `mins = (now - lastSavedMs) / 60000.0` が負(時計を戻した・NTP補正等)になると、`min(50, mins/3)` は負値をそのまま返し、`hunger - (負値)` で **hunger/happy が増加**する。`max(15, ...)` はあるが上限クランプが無いため、理論上100を大きく超えたまま張り付く。
- 根拠: 該当コードを実読。`decayTick()` 側も `max(0, ...)` のみで上限クランプが無く、一度超過すると自然には戻らない。
- 提案: `mins` を `max(0, mins)` にする、かつ `hunger`/`happy` の代入結果を `.clamp(0, 100)` する。
- ステータス: 対応済み(mins を0以上にクランプし、結果も0〜100にクランプ)

## 4. `loadJson` が復元値を一切クランプしない(あいことば経由の `loadCode` は行っている)
- 重大度: 中
- 種別: バグ
- 場所: `app/lib/models/game_state.dart:199-224`(`loadJson`)
- 問題: `loadCode()` は stage/xp/hunger/happy/species を範囲内にクランプするが、`loadJson()`(通常のセーブ復元)は同じフィールドを無条件に信頼する。指摘3のバグと組み合わさると、一度壊れた値が通常のセーブ/ロードを通じて永続化され続ける。
- 根拠: 両メソッドを読み比べて確認。
- 提案: `loadJson()` でも hunger/happy/xp/coins/stage を同様にクランプする。
- ステータス: 対応済み(loadCode と同様のクランプを loadJson にも追加)

## 5. おえかき画面で `ui.Image` が dispose されず、繰り返すほどネイティブメモリが漏れる
- 重大度: 中
- 種別: バグ
- 場所: `app/lib/screens/paint_screen.dart:101,113,219,238`(`_baseImage` の代入箇所)、State クラスに `dispose()` オーバーライドが存在しない
- 問題: `_baseImage`(`decodeImageFromList`/`ui.decodeImageFromPixels` で生成される `dart:ui` の `Image`)は、バケツぬりつぶしのたびに古い参照を破棄せず新しいインスタンスで上書きされる(219行目)。`_clear()` でも同様(238行目)。画面を閉じるときに最後の1枚を解放する `dispose()` も無い。`ui.Image` はネイティブ/GPU側のメモリを保持するため、繰り返すほど解放されないバッファが積み上がる。
- 根拠: 該当コードを実読し、`State<PaintScreen>` に `dispose()` オーバーライドが無いことを grep で確認。
- 提案: 代入前に `_baseImage?.dispose()` を呼ぶ。`dispose()` オーバーライドを追加し、最後の `_baseImage` を解放する。
- ステータス: 対応済み(_setBaseImage() で差し替え前に dispose、State に dispose() を追加)

## 6. もぐらたたきの種族数がハードコードされ、種族追加時に無言で壊れる
- 重大度: 中
- 種別: リファクタ
- 場所: `app/lib/logic/minigames.dart:297`(`WhackMole(..., speciesIndex: _rng.nextInt(15), ...)`)
- 問題: `minigames.dart` は `species.dart` を import しておらず、`15` は `speciesList.length` と現状たまたま一致しているだけ。種族は「末尾に追加する」運用(このセッションだけで何度も種族を追加している)なので、次に追加したときコンパイルエラーにならないまま新種族がもぐらたたきに出現しなくなる。
- 根拠: `speciesList` の実データを数え15件であることを確認。`minigames.dart` に `species.dart` の import が無いことも確認。
- 提案: `WhackGame` にコンストラクタ引数で `speciesCount` を渡す(呼び出し側で `speciesList.length` を渡す)。
- ステータス: 対応済み(speciesCount パラメータ追加、既定値は speciesList.length)

## 7. フルーツキャッチ/ふうせんわり/もぐらたたきの画面が、ほぼ丸ごと重複している
- 重大度: 中
- 種別: リファクタ
- 場所: `app/lib/screens/catch_screen.dart:28-70`, `app/lib/screens/balloon_screen.dart:28-70`, `app/lib/screens/whack_screen.dart:29-63`
- 問題: `_Phase` enum・State フィールド(`_phase`/`_game`/`_ticker`/`_lastTick`等)・`dispose()`・`_start()`・`_onTick()` の骨格が、ゲーム型名以外ほぼ同一(`diff` でほぼ差分なしを確認)。もぐらたたきは `RenderBox` 取得の有無など既にわずかにドリフトしている。
- 根拠: `diff <(catch_screen.dart) <(balloon_screen.dart)` の該当範囲を実行し、型名以外の差分がほぼ無いことを確認。
- 提案: 「時間制で降下/上昇するアイテムをタップする」共通の土台(mixin または汎用 State クラス)を切り出す。今回の `MistakeGameOverMixin` と同じ発想。
- ステータス: 対応済み(TimedArcadeGameMixin を切り出し3画面に適用。balloon/whackの画面テストも新規追加)

## 8. `failed`/`continueAfterFail` が4クラスへ一字一句コピペされている
- 重大度: 中
- 種別: リファクタ
- 場所: `app/lib/logic/minigames.dart:142,176`(`PuzzleGame`)/`350,381`(`OddOneGame`)/`482,501`(`OrderGame`)/`535,567`(`CountGame`)
- 問題: `bool get failed => mistakes >= minigameMaxMistakes;` と `void continueAfterFail() => mistakes = 0;` が4クラスに同一実装でコピペされている(直前のセッションで追加した機能がそのまま重複した状態)。
- 根拠: 4箇所を grep で特定し、実装が完全に同一であることを確認。
- 提案: `mixin MistakeTracker { var mistakes = 0; bool get failed => ...; void continueAfterFail() => ...; }` を切り出し、4クラスに `with` させる。
- ステータス: 対応済み(MistakeTracker mixin を切り出し4クラスに適用)

## 9. パズル/ちがうのどっち/かぞえての `_choose()` が3画面で同じ骨格をコピペしている
- 重大度: 中
- 種別: リファクタ
- 場所: `app/lib/screens/count_screen.dart:45-61`, `app/lib/screens/odd_one_screen.dart:45-61`, `app/lib/screens/puzzle_screen.dart:58-85`(パズルはロック/シェイク演出が追加されているのみ)
- 問題: 「正解→sfx.happy→finishedなら400ms Timer待って`finishMinigame`+`_ended=true`/不正解→sfx.wrong→`_game.failed`なら`failGame()`」という骨格が3画面で同一。指摘8と根は同じで、`MistakeGameOverMixin` が「ゲームオーバー後」の配線しか吸収できておらず、「正誤判定そのもの」の配線は依然コピペされている。
- 根拠: 3ファイルの `_choose` を読み比べ、分岐構造が同一であることを確認。
- 提案: `MistakeGameOverMixin` に `handleGuess(bool correct, {required bool finished, required int reward})` のようなヘルパーを追加し、3画面から呼ぶ形に寄せる。
- ステータス: 対応済み(count/odd_one は handleGuess() に統一。puzzle はロック/シェイク演出のため意図的に据え置き)

## 10. `home_screen.dart` の `_bgDecor()` が250行の巨大switchで、テーマごとに同じループを再実装している
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/screens/home_screen.dart:546-797`(`_bgDecor`)
- 問題: 11テーマ分の `switch` で、よぞら/ゆき/うちゅう/かざん等が `for (final q in const [...]) _dot(...)` という同じイディオムをテーマごとに再実装しており、座標・色以外はほぼ重複。ファイルサイズ(1000行超)の主な要因の一つ。
- 根拠: 該当範囲を実読(直接執筆したコードでもあり、パターンの重複を確認)。
- 提案: テーマごとの座標・色を `List<(double,double,double,Color)>` のデータテーブルにまとめ、共通ループで描画する。挙動を変えない純粋な抽出のみ。
- ステータス: 対応済み(範囲を縮小: umi のバブルループのみ共有の _dot() を再利用。他10テーマは実際にはテーマ固有の装飾でありデータテーブル化の価値が低いと判断し据え置き)

## 11. `creature_painter.dart` のめがね系アイテム8種が「2つの図形+橋渡し線」を毎回手書きしている
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/widgets/creature_painter.dart:413`(glasses),`418`(sunglass),`557`(heartglass),`566`(starglass),`575`(groucho),`596`(monocle),`818`(goggles),`907`(rainbowglass)
- 問題: `(112,150)`/`(188,150)` を中心にした左右の図形+橋渡し線、という同じ構造を8ケースが個別に描画している。`monocle` のように意図的に片目だけのケースもあり、流し読みでは気づきにくい。
- 根拠: 8ケースを実読し、座標・構造が共通していることを確認。
- 提案: 必須ではないが、`_drawEyewear(canvas, {leftEye, rightEye, bridgeColor})` のような小さなヘルパーで橋渡し線部分だけでも共通化すると重複が減る。優先度は低い(挙動に影響なし・アイテム追加のたびに触る箇所でもない)。
- ステータス: 対応済み(_eyeBridge() ヘルパーを追加し5ケースに適用。あわせて腕/足の描画もループ形式に統一)

## 12. `sound_synth.dart` の `_victoryTuneTones()` が `_megaFanfareTones()` のローカル `chord()` ヘルパーを再実装している
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/audio/sound_synth.dart:363-367`(`chord()` はこの関数内のローカル関数)、`_victoryTuneTones()` 内の和音生成ループ
- 問題: `chord(freqs, at, dur, vol)` は `_megaFanfareTones()` 内のローカル関数として定義され2回使われているが、同じ「和音=複数周波数に同じ `_Tone` を追加する」処理を `_victoryTuneTones()` は独自の `for` ループで再実装している。BGMトラック群は既に共通の `_song()` ヘルパーを使っており、良い前例がある。
- 根拠: 両関数を実読して比較。
- 提案: `chord()` をトップレベル関数に昇格し、`_victoryTuneTones()` からも呼ぶ。
- ステータス: 対応済み(_addChord() をトップレベルに昇格し両関数から呼ぶよう変更)

## 13. `trace_screen.dart` だけキャンセルできない `Future.delayed` を使っている
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/screens/trace_screen.dart:39`(`_judge()`)
- 問題: 他の全ミニゲーム画面(count/odd_one/puzzle/memory/simon)は `Timer` を `_timers` リストで管理し `dispose()` でキャンセルするパターンに統一されているが、`_judge()` だけ生の `Future.delayed` を使っている。`if (!mounted) return` で守られてはいるため今はクラッシュしないが、パターンが不統一で今後の変更で崩れやすい。
- 根拠: 該当コードと他画面の `dispose()` パターンを比較。
- 提案: `Timer` に置き換え、`dispose()` でキャンセルする(現状 `trace_screen.dart` に `dispose()` オーバーライド自体が無い)。
- ステータス: 対応済み(Timer化+dispose()追加。画面テストが無かったので新規追加)

## 14. なまえの10文字トリムがサロゲートペアを分割する可能性がある
- 重大度: 低
- 種別: バグ
- 場所: `app/lib/logic/game_controller.dart:294`(`rename()` 内の `t.substring(0, 10)`)
- 問題: `substring` はUTF-16コード単位で切るため、10文字目が絵文字(サロゲートペア)だと片方だけ切り取られ、不正な文字列になる可能性がある。
- 根拠: 該当行を実読。発生頻度は低い(絵文字がちょうど境界に来る入力が必要)。
- 提案: 優先度は低いが、気になる場合は `characters` パッケージ等で書記素単位のトリムに置き換える。
- ステータス: 対応済み(依存追加なしで済むよう String.runes でコードポイント単位にトリムするよう変更)

## 15. 「あそぶ」「おえかき」ボタンの連打ガードが無い
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/screens/home_screen.dart:334`(`_onPlayPressed`),`363`(`_onPaintPressed`)
- 問題: どちらも `async` でモーダル→画面遷移を行うが、連打ガードが無いため理論上は連続タップで画面が二重に積まれる可能性がある。
- 根拠: 該当メソッドを実読。子ども向けアプリで実際に踏む可能性は低いが、モーダルが挟まるため実害は限定的。
- 提案: 優先度は低い。気になる場合は `bool _navigating` のようなガードを追加する。
- ステータス: 対応済み(bool _navigating ガードを追加)

## 16. `GameController._commit()` の保存が fire-and-forget で、失敗しても検知できない
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/logic/game_controller.dart:408-411`(`_commit`)
- 問題: `_store.save(state)` の `Future` を await も `catchError` もしていない。`SharedPreferences` の書き込みが失敗した場合、未処理の Future エラーになる。なでなで連打などで `_commit()` が高頻度に呼ばれても書き込みの順序保証やデバウンスも無い。
- 根拠: 該当コードと `SaveStore.save()` を実読。
- 提案: 優先度は低い(実運用でほぼ失敗しない書き込み)。気になる場合はエラーログの追加、あるいは高頻度呼び出しのデバウンスを検討。
- ステータス: 対応済み(catchError でログ出力するよう変更。デバウンスは見送り)

## 17. `loadJson` が species/bg を無検証で受け入れ、壊れ方次第でセーブ全損またはクラッシュループになる
- 重大度: 中
- 種別: バグ
- 場所: `app/lib/models/game_state.dart:207,216,219`(`loadJson`)、`:57-70`(`CreatureSnapshot.fromJson`)
- 問題: #4 の対応で hunger/happy/xp/coins/stage はクランプされたが、`species = j['species'] ?? 0` と `bg = j['bg']` は範囲外インデックスを素通しする。species 範囲外 + `color` 欠落だと `loadJson` 内の `speciesList[species]` が投げ、`SaveStore.load()` の catch で**セーブ全体が初期化**される(#1 と同型の全損経路)。color があっても範囲外 species は `currentSpecies` 等の参照で起動のたび RangeError(クラッシュループ)、範囲外 bg は `bgThemes[effectiveBg]` で毎フレーム RangeError。`CreatureSnapshot.fromJson` も stage/hunger/happy を一切クランプせず、`switchCreature` 経由で範囲外 stage が `emojis[stage]` に到達する。
- 根拠: 該当コードを実読。`loadCode()` は species を `clamp(0, speciesList.length - 1)` しており非対称。`game_state_test.dart` のクランプテストにも species/bg/snapshot は含まれていない。
- 提案: `loadCode` と同様に species をクランプ、bg は範囲外なら null に落とす。snapshot も stage を `clamp(0, 3)`、hunger/happy を `clamp(0, 100)` する(リグレッションテスト追加)。
- ステータス: 対応済み(loadJson の species をクランプ・bg は `_validBg()` で範囲外を null に。`CreatureSnapshot.fromJson` も stage/xp/hunger/happy/bg を正規化。再現テスト3件を追加)

## 18. ホーム画面の模様画像(`_patternImage`)が差し替え時に dispose されず、おえかき保存のたびにネイティブメモリが漏れる
- 重大度: 中
- 種別: バグ
- 場所: `app/lib/screens/home_screen.dart:129,229-233`(`_syncPattern`)、`:167-173`(`dispose`)
- 問題: `_syncPattern()` は `decodeImageFromList` の結果で `_patternImage` を上書きするとき古い `ui.Image` を dispose せず、`p == null` 分岐の null 代入も同様。`dispose()` にも解放が無い。HomeScreen はアプリ生存期間ずっと生きるため、おえかき保存のたびに確実に漏れる。#5 の修正(paint_screen の `_setBaseImage()`)が home_screen 側に適用されておらず非対称。
- 根拠: 該当コードを実読。`dispose()` はリスナーとタイマーのみ解放している。
- 提案: paint_screen と同じ「差し替え前に旧参照を dispose するヘルパー」を導入し、`dispose()` で最後の1枚も解放する(直前フレームで CreatureView が参照している点に注意)。
- ステータス: 対応済み(`_setPatternImage()` で差し替え前に dispose、`dispose()` で最後の1枚を解放、デコード完了時に画面破棄済み/模様変更済みなら即 dispose。`FlutterMemoryAllocations` で ui.Image の生存数を数える再現テストを新規追加)

## 19. おえかきの「できた!」に再入ガードが無く、連打で `Navigator.pop` が二重に走る
- 重大度: 中
- 種別: バグ
- 場所: `app/lib/screens/paint_screen.dart:244-250`(`_save`)
- 問題: `_save()` は `_renderImage()` + PNG エンコードの await 中(複数フレーム)に再タップされると二重実行され、`pop(true)` が2回呼ばれてホーム画面まで pop され得る(pop アニメーション中は `mounted` が true のため `!mounted` ガードをすり抜ける)。
- 根拠: 同ファイルの `_bucketFill` には `_filling` ガードがあるのに `_save` には無いことを実読で確認。#15(ホームの連打ガード)と同種だが paint_screen は対象外だった。
- 提案: `_saving` フラグで早期 return する。
- ステータス: 対応済み(`_saving` ガードを追加。成功時は画面が閉じるので立てたまま、失敗時のみ戻して再試行可能に。連打で保存1回・pop 1回を固定する widget test を追加)

## 20. コイン不足時の「🪙Nコインで つづける」ボタンが、ラベルと逆の「あきらめる」動作をする
- 重大度: 中
- 種別: バグ
- 場所: `app/lib/widgets/game_overlays.dart:134`(`GameOverOverlay`)
- 問題: `onPressed: canAfford ? onContinue : onGiveUp` のため、コイン不足時に半透明表示の「つづける」ボタンをタップすると警告なしで `onGiveUp`(=報酬なしで画面 pop)が実行される。6〜7歳が対象のアプリで、ラベルと実動作が逆。
- 根拠: `mistake_game_over.dart:33` の `onGiveUp: () => Navigator.of(context).pop()` を実読。プロトタイプに続行機能は無く(Flutter 版で追加)、プロトタイプのコイン不足時の既存パターンは「トースト表示 + no-op」(`mokomon.html:872,1167`)であることを確認。
- 提案: 不足時は `onPressed: null`(または トースト+wrong音)にし、終了は「あきらめる」ボタンだけに限定する。
- ステータス: 対応済み(不足時は `IgnorePointer` でタップ無効化し `onGiveUp` フォールバックを削除。終了は「あきらめる」のみに。コイン不足でタップしても画面が閉じないことを固定する widget test を追加)

## 21. あいことばの所持品ビットが Web ビルド(dart2js)で32bitに折り返し、index 32 以降のアイテムが壊れる
- 重大度: 中
- 種別: バグ
- 場所: `app/lib/models/game_state.dart:246-247`(`makeCode` の ownBits)、`:298-301`(`loadCode`)
- 問題: `ownBits |= 1 << i` / `a[8] & (1 << i)` を `shopItems` 全40件に対して行っているが、dart2js ではビット演算・シフトが32bitに切り詰められるため、index 32 以降の8件は `1 << (i - 32)` に折り返す。Web で生成したあいことばは壊れ、ネイティブで生成したコードを Web で読むと所持品が化ける。種族コレクション(colBits)も32種到達時に同じ罠を踏む(現在15種)。
- 根拠: `items.dart` を実数え(40件)。CLAUDE.md が `-d chrome` を実行ターゲットに挙げている。dart2js のビット演算32bit化は言語仕様の文書化された挙動。
- 提案: あいことば v2 として ownBits を30bit単位の複数フィールドに分割する(`a[0]` にバージョンがあるので互換移行可能)。Web を出荷しない判断ならコードコメントで制約を明記する。
- ステータス: 対応済み(v2 移行は不要と判明: ビット列の組み立て/読み出しを BigInt 化。10進文字列のコード形式は不変で既存あいことばと完全互換、ネイティブ生成の v1 コードも Web で正しく読めるようになる。`flutter test --platform chrome` で実際に32bit折り返しを再現→修正後グリーンを確認、リグレッションテスト追加)

## 22. `SfxPlayer` の BGM 状態機械にテストがゼロで、現構造ではテスト不能
- 重大度: 中
- 種別: 設計
- 場所: `app/lib/audio/sfx_player.dart`(全体、特に `:12-13` の `_isFlutterTest` ガード)
- 問題: `_bgmStarted` / `_overrideTrack` / duck タイマー / ミュート同期という非自明な状態機械を持ち、実際に既知バグ(#2)を出した箇所なのにテストがゼロ。モジュールレベルの `_isFlutterTest` ガードにより flutter test 下では全メソッドが no-op になるため、現構造ではテストを書けない。
- 根拠: `grep "SfxPlayer" test/` ヒットなし。`SoundSynth` 側は polish_test.dart で網羅されているのと対照的。
- 提案: AudioPlayer 生成をコンストラクタ注入にして `_isFlutterTest` ガードを外せるようにし、override→clear→toggle の状態遷移をユニットテストで固定する。
- ステータス: 対応済み(選択肢A/B/Cを提示しユーザーが案A=ファクトリ注入を選択。`playerFactory` を追加し、注入時のみ `_isFlutterTest` ガードをバイパス。FakeAudioPlayer で #2 回帰含む状態遷移4ケースを test/sfx_player_test.dart に固定。既存 widget test は無変更)

## 23. かぞえて/ちがうのどっちで、最終ラウンド正解後の勝利待ち400ms中にタップすると不正解音が鳴る
- 重大度: 低
- 種別: バグ
- 場所: `app/lib/screens/count_screen.dart:35-44`, `app/lib/screens/odd_one_screen.dart:35-44`, `app/lib/screens/mistake_game_over.dart:40-61`(`handleGuess`)
- 問題: `_choose` のガードは `_ended || gameOver` のみで、`_ended` は 400ms 後にしか立たない。その間のタップは `guess()` が `if (finished) return false` で false を返し、`handleGuess` の不正解パスが `Sfx.wrong` を鳴らす(ミス加算は無く実害は音のみ)。全問正解直後にブブー音が鳴るのは子ども向けとして体験が悪い。puzzle_screen は `_locked` で同じ窓を塞いでいる。
- 根拠: 3ファイルの該当コードと `minigames.dart:377,551` の `guess()` を実読。
- 提案: `handleGuess` の正解&finished パスで mixin にロックフラグ(例: `finishing`)を立て、`_choose` 冒頭で見る。
- ステータス: 対応済み(`MistakeGameOverMixin` に `finishing` フラグを追加し、count/odd_one の `_choose` ガードに組み込み。#22 のファクトリ注入を使い「不正解音が実際に鳴らないこと」を両画面の widget test で固定。あわせて `FakeAudioPlayer` を test/helpers.dart へ共有化し、`GameController` に sfx 注入引数を追加)

## 24. おえかきの一時 `ui.Image`(probe/layer/保存時 image)が dispose されない
- 重大度: 低
- 種別: バグ
- 場所: `app/lib/screens/paint_screen.dart:208-217`(`_bucketFill`)、`:245`(`_save`)
- 問題: バケツぬりつぶしのたびに生成される `probe` / `layer` と保存時の `image` が `toByteData` 後に dispose されず GC 任せになり、ネイティブ側バッファの解放が遅れる。#5 は `_baseImage` のみの対応だった。
- 根拠: 該当コードを実読。3箇所とも `dispose()` 呼び出し無し。
- 提案: バイト列取得後に `probe.dispose(); layer.dispose();`、`_save` でも `image.dispose()` を呼ぶ。
- ステータス: 対応済み(probe/layer/保存時 image に加え `_maskBytes` の一時イメージも dispose。#18 と同じ FlutterMemoryAllocations 観測テストで「ぬりつぶし後・保存後は _baseImage の1枚だけ生存、画面破棄でゼロ」を固定。修正前は4枚生存していた)

## 25. なまえ変更ダイアログの `TextEditingController` が dispose されない
- 重大度: 低
- 種別: バグ
- 場所: `app/lib/widgets/rename_dialog.dart:8`
- 問題: `showRenameDialog()` が関数スコープで `TextEditingController` を生成し、誰も dispose しない。ダイアログを開くたびに ChangeNotifier が未破棄で残る。
- 根拠: 同種の `code_dialog.dart` は StatefulWidget 化して `dispose()` で解放しており、パターンが不統一であることを実読で確認。
- 提案: code_dialog と同様に State を持つボディに変えて dispose する(実害は小さいがパターン統一の意味が大きい)。
- ステータス: 対応済み(code_dialog と同型の `_RenameDialogBody`(StatefulWidget)に変換し State が dispose。FlutterMemoryAllocations で TextEditingController の破棄を検証するテストを追加)

## 26. パズル/ちがうのどっち/かぞえての `guess()` 本体が3クラスに同型コピペされている
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/logic/minigames.dart:172-182`(`PuzzleGame.guess`)、`:377-387`(`OddOneGame.guess`)、`:551-561`(`CountGame.guess`)
- 問題: 「finished なら false → 不正解なら mistakes++ → reward += X → round++ → 未終了なら `_newRound()`」の骨格が3クラスで同一(三度目の法則)。#8/#9 は failed/画面側のみの対応で、`guess()` 本体は未対応だった。
- 根拠: 3メソッドを読み比べ、報酬定数とラウンド生成以外が同一であることを確認。
- 提案: `MistakeTracker` を拡張して共通実装に寄せる(round/reward/`_newRound` をフックで渡す)。
- ステータス: 対応済み(`RoundGuessGame` mixin を新設し round/reward/finished/採点処理を共通化。3クラスの `guess()` は正誤判定1行のみに。既存テスト全パスで挙動保存を確認)

## 27. 時間制3ゲームのカウントダウン骨格(`timeLeft`/`_timerAcc`/`speedFactor`)がロジック側で三重化している
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/logic/minigames.dart:60-79`(CatchGame)、`:274-291`(WhackGame)、`:425-439`(BalloonGame)
- 問題: 「`_timerAcc += dt; >= 1 で timeLeft--`」の1秒カウントダウンと `speedFactor` 加速式が3クラスに同型で存在する。画面側は #7 で `TimedArcadeGameMixin` に統合済みだが、ロジック側は未統合。
- 根拠: grep + 実読で3クラスの該当コードが定数(制限時間・加速係数)以外同一であることを確認。
- 提案: `mixin CountdownGame` のような小さな共通 mixin に集約する。
- ステータス: 対応済み(`CountdownGame` mixin を新設し timeLeft/_timerAcc/finished/speedFactor/1秒tickを共通化。各ゲームは durationSec と加速増分 accel のみ持つ。既存テスト全パスで挙動保存を確認)

## 28. 時間制3画面の build 側オーバーレイ3点セット(カウントダウン/開始/終了)がコピペのまま
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/screens/catch_screen.dart:106-122`, `app/lib/screens/balloon_screen.dart:111-127`, `app/lib/screens/whack_screen.dart:109-125`
- 問題: #7 で Ticker/フェーズは mixin 化されたが、「countdown → `GameCountdown` / intro → `GameStartOverlay` / ended → `GameEndOverlay('+${score} コイン げっと!')`」の3点セットはタイトル・説明文以外一字一句同一のまま3画面に残っている。
- 根拠: 3ファイルの該当ブロックを読み比べて確認。
- 提案: `TimedArcadeGameMixin` に `buildArcadeOverlays({required String title, required String desc})` のようなヘルパーを足す。
- ステータス: 対応済み(提案どおり `buildArcadeOverlays()` を mixin に追加し、3画面はタイトル・説明文を渡して spread するだけに。timed_arcade_screens_test / minigame_screens_test の既存テストが3画面のオーバーレイフローを固定済みで、全パスにより挙動保存を確認)

## 29. `TimerBagMixin` の発火済み Timer がリストから除去されず、常駐する HomeScreen で伸び続ける
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/screens/timer_bag.dart:18-23`(`later`)
- 問題: `later()` は `_timers.add(...)` のみで削除パスが無い。短命なミニゲーム画面では無害だが、アプリ生存期間ずっと生きる HomeScreen も同 mixin を使い、ごはん・進化チェック等のたびに `later()` を呼ぶため、発火済み Timer の参照が無制限に溜まる。
- 根拠: mixin 実装と `home_screen.dart:141,144,211,455` の呼び出しを実読。
- 提案: コールバック実行時に自分自身を `_timers` から remove する。
- ステータス: 対応済み(発火時に自身をリストから remove。`@visibleForTesting` の `pendingTimers` を追加し、発火後にゼロへ戻ること・dispose でキャンセルされることを test/timer_bag_test.dart で固定)

## 30. `creature_painter.dart` の `_paintItem` 40ケース580行 switch がファイルの6割を占める
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/widgets/creature_painter.dart:335-914`(`_paintItem` + アイテム用ヘルパー)
- 問題: 969行のうち約620行がきせかえアイテム描画で、体・種族アクセサリ・王冠・きせかえの関心が1ファイルに同居している。顔は既に `creature_faces.dart` へ分離済みという前例があり、アイテム追加のたびにこの巨大ファイルを触ることになる。
- 根拠: 全文実読。`_paintItem` はインスタンス状態(bodyColor/stage 等)を参照しておらず(canvas と key のみ)、そのまま関数として切り出せることを確認。
- 提案: `creature_faces.dart` と同型で `creature_items.dart` にトップレベル関数として抽出する(挙動不変の移動のみ)。
- ステータス: 対応済み(`paintEquipItem()` + アイテム用ヘルパー(_eyeBridge/_star/_heart)を `creature_items.dart`(630行)へ移動。creature_painter.dart は 969→349行に。全アイテムを描画する render_preview_test 含め全テストパスで挙動保存を確認)

## 31. ゲームオーバーレイのグレー二次ボタンとスクリム骨格が3重複している
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/widgets/game_overlays.dart:45-58,146-159`、`app/lib/widgets/ui_kit.dart:155-178`(`ModalCloseButton`)
- 問題: 「もどる」「あきらめる」の `TextButton.styleFrom(backgroundColor: fieldGray, ...)` + 同一 TextStyle が一字一句同一でコピペされ、`ModalCloseButton` が同じ見た目の3つ目の実装(Material+InkWell 版)。さらに白スクリム+中央 Column の骨格が GameStart/GameEnd/GameOver の3クラスで重複。
- 根拠: 3箇所を実読・grep で確認。
- 提案: グレーボタンは `ModalCloseButton` に統一(または共通ウィジェット化)、スクリムは小さな共通ウィジェットに抽出する。
- ステータス: 対応済み(`_OverlayScrim` と `_GrayButton` を game_overlays.dart 内に抽出し3オーバーレイへ適用。`ModalCloseButton` への統一は余白が異なり見た目が変わるため見送り、理由をコメントに明記。既存テスト全パスで挙動保存を確認)

## 32. π が手書きリテラル(3.14159 / 3.14159265)で13箇所に散布されている
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/widgets/creature_painter.dart:127,340,514,762,797,933`、`app/lib/widgets/creature_faces.dart:172,254,450,452,497,499` ほか
- 問題: `dart:math` の `pi` を使わず精度の違う2種類のリテラルが混在。creature_view / evolution_overlay は正しく `pi` を使っており、同ディレクトリ内で不統一。
- 根拠: grep で widgets/ 配下13箇所を確認。creature_painter は `dart:math` import 済み。
- 提案: 全箇所を `pi` に置換する(挙動不変)。
- ステータス: 対応済み(lib 配下の 3.14159/3.14159265 全13箇所を `dart:math` の `pi` に置換。#30 の分割で一部は creature_items.dart 側での置換になった。角度差は最大1e-8ラジアンで描画結果への影響なし、全テストパス)

## 33. 金色種族のインデックスが2画面でマジックナンバー `3` のまま
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/screens/whack_screen.dart:150`(`mole.golden ? 3 : ...`)、`app/lib/screens/home_screen.dart:425`(`if (sp == 3)`)
- 問題: `data/species.dart:120` に `secretSpeciesIndex = 3` が定義され `game_state.dart` では一貫使用されているのに、screens/ の2箇所だけ生リテラル。種族の並びに関わる前提が散っている。
- 根拠: grep で定数と生リテラルの使用箇所を確認。
- 提案: 両箇所を `secretSpeciesIndex` に置き換える。
- ステータス: 対応済み(両画面に species.dart の import を追加し、生リテラル `3` を `secretSpeciesIndex` に置換。全テストパス)

## 34. `_bgmTones()` だけが共通ヘルパー `_song()` を使わず同一ロジックを手書きしている
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/audio/sound_synth.dart:500-525`(`_bgmTones`)
- 問題: 他の BGM 5曲はすべて `_song()` を使うが、`_bgmTones()` だけ同一ロジック(0=休符スキップ、dur=beat×0.9、ベース配置)を手書きで再実装している。
- 根拠: 実読比較。`_song(melodyBeat: _beat, melodyWave: triangle, melodyVol: 0.045, bassBeat: _beat * 4, bassVol: 0.05)` と出力が完全一致することを確認(bass の dur `_beat*3.6 = (4*_beat)*0.9`)。
- 提案: `_song()` 呼び出しに書き換える(挙動不変)。
- ステータス: 対応済み(`_song(bassBeat: _beat * 4)` 呼び出しに置換。リファクタ前後で生成WAVのバイト長・ハッシュが完全一致することを確認済み)

## 35. WAV 再生秒数の計算式がマジックナンバー(44バイト/22050Hz)ごと2箇所にコピペされている
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/audio/sfx_player.dart:67,98`、`app/lib/audio/sound_synth.dart:527`(`_sampleRate`)
- 問題: `(length - 44) / 2 / 22050` が2箇所に重複し、`_sampleRate` が private のため数値がハードコードされている。サンプルレート変更時にジングル復帰・override 解除のタイマーが無言でずれる。
- 根拠: grep で3箇所(定数1+式2)を確認。
- 提案: `SoundSynth` に `Duration durationFor(Sfx)` を公開して2箇所から呼ぶ。
- ステータス: 対応済み(`durationFor()` を追加し `_sampleRate` 定数を参照。playJingle/playOverrideBgm の手計算2箇所を置換し、wav長との一致テストを追加)

## 36. `Sfx.coo` / `Sfx.giggle` がどこからも再生されないデッドコード
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/audio/sound_synth.dart:17-18,97-106`(enum 値とレシピ)、`:5`(doc コメント)
- 問題: なでなでの鳴き声は `playBabble()`(種族別)に置き換わっており、`Sfx.coo` / `Sfx.giggle` は lib 全体でどこからも再生されていない。enum の doc コメントも現状と矛盾した説明のまま。
- 根拠: `grep -rn "Sfx.coo\|Sfx.giggle" lib/` で audio 層外の使用ゼロを確認。
- 提案: 2つの enum 値とレシピを削除し、doc コメントを更新する(履歴は VCS にある)。
- ステータス: 対応済み(enum 値2つとレシピを削除、enum の doc コメントを現状(babble が鳴き声を担う)に更新。docs/game-design.md §10 の coo/giggle 記載も同時に修正。全テストパス)

## 37. `evolution_overlay.dart` の `_silhouette(dynamic s)` / `_revealCreature(dynamic s)` が型安全を捨てている
- 重大度: 低
- 種別: 設計
- 場所: `app/lib/widgets/evolution_overlay.dart:185,214`
- 問題: 引数は実際には `GameState` なのに `dynamic` 宣言のため、`s.species` 等のタイポがコンパイル時に検出されない。プロジェクトの型安全重視原則に反する。
- 根拠: 両メソッドと呼び出し箇所を実読。`models/game_state.dart` の import を足せば済む。
- 提案: import を追加して `GameState s` に変更する。
- ステータス: 対応済み(ユーザー承認のうえ `GameState` 型に変更、import 追加。analyze/全テストパス)

## 38. 「hunger≧98 は給餌不可」ルールが UI 層でしか強制されていない
- 重大度: 低
- 種別: 設計
- 場所: `app/lib/logic/game_controller.dart:133,136-146`(`isFull` / `feed`)
- 問題: `isFull` getter が定義されているのに `feed()` 自身は検査せず、強制は `home_screen.dart:324` のみ。ユースケース層でルールが強制されておらず、新しい呼び出し口が満腹制限を素通りできる。
- 根拠: `feed()` 実装と grep(`isFull` の使用は home_screen のみ)で確認。
- 提案: `feed()` 冒頭で `if (isFull) return false;` を追加し、UI 側チェックは表示用に残す。
- ステータス: 対応済み(ユーザー承認のうえ提案どおり実装。満腹時に state が一切変化しないことをテストで固定。UI 側の isFull チェック(ヒント表示)は据え置き)

## 39. analyzer の strict モードが未設定で、型安全重視原則と乖離している
- 重大度: 低
- 種別: 設計
- 場所: `app/analysis_options.yaml:1-5`
- 問題: `strict-casts` / `strict-inference` / `strict-raw-types` が未設定(flutter_lints include + `prefer_single_quotes` のみ)。CLAUDE.md の「言語が提供する最も厳格な型チェックを使う」原則に対して緩い。#37 のような `dynamic` の混入を機械検出できない。
- 根拠: ファイル全文を実読。
- 提案: `analyzer: language:` ブロックで3フラグを有効化し、出た指摘を解消する。
- ステータス: 対応済み(ユーザー承認のうえ3フラグを有効化。出た21件はすべて JSON 境界の暗黙 dynamic(save_store/game_state)と MaterialPageRoute の型引数省略で、明示キャスト・型引数を付けて解消。analyze クリーン・全テストパス)

## 40. `flutter_lints` がメジャー1つ遅れ(^5.0.0 → 6.x)
- 重大度: 低
- 種別: リファクタ
- 場所: `app/pubspec.yaml:18`
- 問題: dev 依存の `flutter_lints` が最新メジャーから1つ遅れ。CLAUDE.md「リポジトリを古いまま放置しない」方針に該当。direct 依存(shared_preferences / audioplayers)は最新であることを確認済み。
- 根拠: `flutter pub outdated` を実行して確認。
- 提案: `^6.0.0` へ更新し、新規 lint 指摘の解消とセットで1コミットにする。
- ステータス: 対応済み(`^6.0.0` へ更新、flutter_lints/lints とも 6.0.0 に解決。新規 lint 指摘はゼロ(#39 の strict 化を先に済ませていたため)。analyze クリーン・全テストパス)

## 41. `PuzzleGame` の doc コメントがミス制導入前の記述のまま実装と矛盾している
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/logic/minigames.dart:141`
- 問題: 「不正解ペナルティなし(再挑戦可)」と書いているが、実装は `MistakeTracker` により3ミスでゲームオーバー。コードと矛盾するドキュメントは修正する原則に該当。
- 根拠: コメントと `finished` / `mistakes++` の実装を突き合わせて確認。
- 提案: 「不正解はミス+1、3ミスでゲームオーバー(コインで続行可)」に更新する。
- ステータス: 対応済み(minigames.dart のクラスコメントに加え、同じ矛盾が残っていた puzzle_screen.dart:15 と docs/game-design.md の「ペナルティなし」2箇所(パズル/かぞえて)もまとめて現状に更新)

## 42. `MemoryScreen` の doc コメントが「3×4=6ペア」のままで実装(4×5=10ペア)と矛盾している
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/screens/memory_screen.dart:12`
- 問題: 実装と仕様(game-design.md「4×5=20枚(10ペア)」)は10ペアだが、コメントが増量前の記述のまま。
- 根拠: `memoryEmoji` 10種(minigames.dart)と grid 実装、仕様書を突き合わせて確認。
- 提案: コメントを「4×5=10ペア」に修正する。
- ステータス: 対応済み(「4×5=10ペア(こどもFBで増量)」に更新)

## 43. セーブ由来の `pattern`(base64 PNG)が無検証で、壊れているとホーム/おえかきが起動のたびにクラッシュする
- 重大度: 中
- 種別: バグ
- 場所: `app/lib/screens/home_screen.dart:230-231`(`_syncPattern`)、`app/lib/screens/paint_screen.dart:113`(`initState`)、`app/lib/models/game_state.dart:228`(`loadJson` の pattern 素通し)
- 問題: #17 で species/bg は境界で正規化されたが、`pattern` は `as String?` の素通しのまま。不正な base64 だと `base64Decode(p)` が**同期的に** FormatException を投げ、`initState` 経由なので起動のたびに例外(クラッシュループ)。base64 として正しいが PNG として壊れている場合は `decodeImageFromList(...).then(...)` に onError が無く未処理の非同期例外になる。
- 根拠: 両画面のデコード経路と `loadJson` を実読。既存テスト(home_pattern_image_test)は正常な PNG のみ。
- 提案: 「パースは境界で」原則どおり `loadJson` で base64 検証し不正なら null に落とす。加えて両画面のデコードを try/catch + onError で包み、失敗時は模様なしにフォールバック(壊れた pattern のリグレッションテスト追加)。
- ステータス: 対応済み(`_validPattern()` を追加し loadJson / fromJson の両境界で検証、不正 base64 は null に。両画面のデコードにも catchError を追加し「base64 は正しいが PNG として壊れている」場合は模様なしにフォールバック。再現テスト3件追加。既存の roundtrip テストのフィクスチャ 'abc' は不正 base64 だったため正しい base64 に更新)

## 44. `home_pattern_image_test` が固定50msの実時間待ちでデコード完了を仮定しており、CI でフレークし得る
- 重大度: 中
- 種別: リファクタ
- 場所: `app/test/home_pattern_image_test.dart:55,62,74`
- 問題: `runAsync(() => Future.delayed(50ms))` 一発で `decodeImageFromList` の完了を仮定している。負荷の高いCIで50msを超えると `expect(live.length, 1)` が落ちる。既存テスト群(collection_flows ほか)は「最大20回×50msのポーリング」パターンを確立しており、この新規テストだけが弱い形。
- 根拠: 両ファイルの該当箇所を実読・比較。
- 提案: 既存と同じポーリング形式(条件は live 集合の状態)に揃える。
- ステータス: 対応済み(waitFor ヘルパー(最大40回×50msのポーリング)に置換し、差し替え検証は「旧イメージが集合から消えたこと」を条件に。3回連続実行で安定を確認)

## 45. おえかき `_save()` の `_saving` ガードが例外パスで戻らず、ボタンが永久に無反応になり得る
- 重大度: 低
- 種別: バグ
- 場所: `app/lib/screens/paint_screen.dart:249-263`(`_save`)
- 問題: #19 で追加した `_saving` ガードに try/finally が無く、`_renderImage()` / `toByteData()` が例外を投げるとフラグが true のまま残り、「できた!」が以後無反応になる。同ファイルの `_bucketFill` は `_filling` を try/finally で守っており非対称。
- 根拠: 両メソッドを読み比べて確認。
- 提案: try/finally 化する(成功して pop した場合のみ立てたままにする)。
- ステータス: 対応済み(`popped` フラグ+try/finally で「pop 成功時のみ立てたまま、それ以外は必ず戻す」構造に。例外の注入にはテスト専用シームが必要で過剰なため再現テストは無し — #19 の連打テストが成功経路の semantics を担保し、例外経路は `_bucketFill` と対称の構造で保証)

## 46. ぬりつぶし完了前に画面を閉じると `newLayer` が dispose されない
- 重大度: 低
- 種別: バグ
- 場所: `app/lib/screens/paint_screen.dart:237-238`(`_bucketFill`)
- 問題: `final newLayer = await completer.future; if (!mounted) return;` の早期 return で、生成済みの `ui.Image` が dispose されず漏れる。#24 の対応(probe/layer/保存時 image)から漏れた経路。`initState` のデコード経路は `!mounted` 時に dispose しており非対称。
- 根拠: 該当2行と initState を実読。
- 提案: `if (!mounted) { newLayer.dispose(); return; }` に変更(観測テストにケース追加)。
- ステータス: 対応済み(提案どおり修正。fill 開始直後に画面を破棄する観測テストを追加 — 修正前は 300×300 のレイヤーが1枚残留することを確認)

## 47. ぬりつぶしの await 中にふで・スタンプ・「ぜんぶけす」を受け付け、完了時に黙って巻き戻す
- 重大度: 低
- 種別: バグ
- 場所: `app/lib/screens/paint_screen.dart:206-247`(`_bucketFill`)、`:139`(`_onPanStart`)、`:265`(`_clear`)
- 問題: `_filling` はバケツの再入だけを防ぎ、fill の複数 await の間に描いたストロークは完了時の `_ops.clear()` で黙って消える。「ぜんぶけす」した場合は消したはずの絵が fill 結果ごと復活し、保存状態(`clearPattern()` 済み)とも不整合になる。
- 根拠: `_onPanStart` / `_clear` に `_filling` チェックが無いこと、`_bucketFill` が終了時に無条件で `_ops.clear()` することを実読で確認。
- 提案: `_filling` 中は `_onPanStart` / `_clear` / `_save` も早期 return する。
- ステータス: 対応済み(提案どおり3箇所にガードを追加。「fill 中の ぜんぶけす で保存済み pattern が消える」経路を再現テストで固定 — 修正前は pattern が null に巻き戻ることを確認)

## 48. `kingSparkle` / `eggTaps` だけが復元時のクランプから漏れている
- 重大度: 低
- 種別: バグ
- 場所: `app/lib/models/game_state.dart:232`(`loadJson`)、`:78`(`fromJson`)、`:215`・`:68`(eggTaps)
- 問題: #4/#17 のクランプ方針から2フィールドだけ漏れている。負の大きい `kingSparkle` はおみやげを実質封印し、100超は次の1タップで即発生。負の `eggTaps` は孵化に必要なタップ数が増える。表示側(StatMeter)はクランプするため画面では気づけない。
- 根拠: 同メソッド内の他フィールドはクランプ済みであること、クランプテストに2フィールドが無いことを確認。
- 提案: `kingSparkle` を `.clamp(0, 100)`、`eggTaps` を `max(0, ...)` に(両メソッド、テスト追加)。
- ステータス: 対応済み(提案どおり loadJson / fromJson の両方をクランプ。範囲外値の素通しを再現するテスト2件を追加してから修正)

## 49. BGM の `play()` 失敗時に `_bgmStarted` が true のまま残り、無音が固定化する(#2 の失敗経路が未修正)
- 重大度: 低
- 種別: バグ
- 場所: `app/lib/audio/sfx_player.dart:100-104`(`playOverrideBgm`)、`:159-163`(`syncBgm`)
- 問題: インラインコメントは「再生に失敗した場合に備えて false にする」と説明しているが、実装は `_bgmStarted = true` を `await play(...)` の**前**に立てている。`play()` が投げると true のまま catch に落ち、以降 `syncBgm()` は音源の無いプレイヤーを `resume()` し続けて無音が固定化する。#2 はミュート経路のみの修正だった。
- 根拠: 両メソッドを実読。sfx_player_test の #2 回帰テストはミュート経路のみ。
- 提案: `_bgmStarted = true` を `play()` 成功後に移す(2箇所)。FakeAudioPlayer に「play が投げるモード」を足して回帰テスト化。
- ステータス: 対応済み(提案どおり2箇所とも成功後に移動し、コメントも実装と一致する記述に更新。FakeAudioPlayer に throwOnPlay を追加し「失敗後の次の同期で resume ではなく play で載せ直す」回帰テストを追加 — 修正前は resume が選ばれることを確認)

## 50. ミニゲームから戻ると勝利曲が途中で切られるが、コメントは「曲側が戻す」と主張している
- 重大度: 低
- 種別: バグ
- 場所: `app/lib/screens/home_screen.dart:369`、`app/lib/audio/sfx_player.dart:118-126`(`clearOverrideBgm`)
- 問題: `// ホームBGMへ戻す(勝利曲中なら曲側が戻す)` というコメントに反し、`clearOverrideBgm()` は非ループの勝利曲(約6.9秒)再生中でも無条件に stop→ホームBGM再生する。ハイスコア(20コイン以上)直後に「もどる」を押すと勝利曲が数秒で切られる。
- 根拠: victoryTune 経路(game_controller)と `_overrideTimer` の予約(sfx_player)を実読。
- 提案: 非ループのオーバーライド再生中(`_overrideTimer` 生存中)はスキップしてタイマーに任せる(evolution_overlay の意図的な切断への影響を確認)、またはコメントを実挙動に合わせる。
- ステータス: 対応済み(前者を採用: `_overrideTimer` 生存中の clear はスキップし自動復帰に任せる。evolution_overlay の dispose も「勝利曲を最後まで流してからホームBGMへ」となり演出意図と整合、タイマー発火時の自己呼び出しは isActive=false のため正常動作。実時間で自動復帰まで検証する回帰テストを追加)

## 51. おうさまのおみやげのお祝いが、ミニゲーム画面の上に被さって出ることがある
- 重大度: 低
- 種別: 設計
- 場所: `app/lib/screens/home_screen.dart:190-206`(`_maybeShowGift`)
- 問題: HomeScreen はミニゲーム中もスタック下で生きて listener が動くため、`finishMinigame` の sparkle+30 でゲージが満タンになると、ゲーム終了オーバーレイの上に「おうさまの おみやげ!」ダイアログが重なる(spin 演出は見えない画面に空振り)。
- 根拠: `_addSparkle` の呼び出し箇所、`takePendingGift()` の消費タイミング、`showDialog` の積まれ先を実読。
- 提案: `ModalRoute.of(context)?.isCurrent != true` の間は消費を遅らせ、ホーム復帰後に受け取る。
- ステータス: 対応済み(ユーザー承認のうえ提案どおり実装: isCurrent ガード+あそぶ/おえかき復帰時に `_maybeShowGift()` を明示呼び出し。「別画面が上にある間は出ず、復帰後に受け取れる」widget test を追加 — 修正前はゲーム画面の上にダイアログが出ることを確認)

## 52. `feed()` の false が「満腹」と「コイン不足」を区別できず、food_sheet が誤メッセージを出す構造
- 重大度: 低
- 種別: 設計
- 場所: `app/lib/logic/game_controller.dart:142-147`(`feed`)、`app/lib/widgets/food_sheet.dart:45-46`
- 問題: #38 のガード追加で false が2つの失敗理由を持つようになったが、food_sheet は false を常に「コインが たりないよ!」と表示する。現状は UI ゲートで到達不能だが、同クラスの `tapShopItem` 等は enum で失敗理由を返しており「判別可能な enum でモデル化」原則と不整合。
- 根拠: 呼び出し経路(home の isFull ゲート)を実読し現状は到達不能であることも確認。
- 提案: `FeedOutcome { fed, full, notEnoughCoins }` を返すよう変更し、food_sheet で分岐する(既存テストの期待値も更新)。
- ステータス: 対応済み(ユーザー承認のうえ提案どおり enum 化。food_sheet は網羅的 switch で分岐し満腹時は専用トースト(ホームのヒントと同文言)。既存テスト3件の期待値を enum に更新してから実装)

## 53. 汎用部品 `StartButton` が celebrate_overlay.dart に同居し、ボタン目的だけの import を生んでいる
- 重大度: 低
- 種別: 設計
- 場所: `app/lib/widgets/celebrate_overlay.dart:101-122`(定義)、`game_overlays.dart:5`・`evolution_overlay.dart:9`(import)
- 問題: 「共通利用」とコメントされた汎用ボタンが、共通部品置き場と明文化された ui_kit.dart ではなくお祝いオーバーレイのファイルにある。game_overlays は celebrate_overlay から StartButton 以外何も使っていない。
- 根拠: grep で使用状況を確認。
- 提案: `StartButton` を ui_kit.dart へ移動(挙動不変の移動のみ)。
- ステータス: 対応済み(ユーザー承認のうえ ui_kit.dart へ移設。game_overlays / evolution_overlay の celebrate_overlay import を除去(evolution は ui_kit import を追加)。全テストパスで挙動保存を確認)

## 54. `sfx_player_test` が今回タイマー計算を変えた2経路(ジングルのダック復帰・非ループ曲の自動復帰)を未カバー
- 重大度: 低
- 種別: 設計
- 場所: `app/test/sfx_player_test.dart`(全体)、`lib/audio/sfx_player.dart:73-82,104-109`
- 問題: #35 で `durationFor()` ベースに書き換えた「ジングル後の `syncBgm` 復帰」「非ループ曲終了で `clearOverrideBgm`」が、注入基盤(#22)で検証可能になったのにテストが無い。`playBabble` / `dispose` も未カバー。
- 根拠: テスト5件と実装を突き合わせ。
- 提案: 仮想時間でタイマー発火を検証する2ケースを追加(#49 の失敗経路テストとセットで)。
- ステータス: 対応済み(ユーザー承認のうえ「ジングルのダック→復帰」「playBabble のバリエーション再生」「dispose の全プレイヤー破棄」の3ケースを追加。非ループ自動復帰は #50、失敗経路は #49 のテストで既にカバー済み。短い音源+実時間待ちで3回連続実行の安定を確認)

## 55. 時間制3画面の「⏰/スコア」StatPill ヘッダ行がコピペのまま
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/screens/catch_screen.dart:93-104`、`balloon_screen.dart:98-108`、`whack_screen.dart:80-86`
- 問題: #28 のオーバーレイ抽出の対象外だったヘッダ行(スコア絵文字以外同一)が3画面に残っている(三度目の法則)。
- 根拠: 3ファイルを読み比べ。
- 提案: `TimedArcadeGameMixin` に `buildScoreHeader(String scoreEmoji)` を足す(挙動不変)。
- ステータス: 対応済み(提案どおり `buildScoreHeader()` を追加(mixin に `gameTimeLeft` getter を新設)。3画面はスコア絵文字を渡す1行に。timed_arcade 系の既存テストが timeLeft/スコア表示を固定しており全パスで挙動保存を確認)

## 56. スポーンタイマーの骨格が時間制3ゲームに同型で残っている
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/logic/minigames.dart:121,133-135`(Catch)、`:318,338-340`(Whack)、`:457,468-470`(Balloon)
- 問題: `_spawnT -= dt; if (_spawnT <= 0) { _spawnT = (base + jitter*rng) / speedFactor; …spawn }` が3クラスで同型(#27 のカウントダウン抽出の対象外だった)。差分は基準値・ジッタ幅と whack の同時数上限のみ。
- 根拠: 3箇所を grep+実読で比較。
- 提案: `CountdownGame` にスポーン判定の小ヘルパーを足して3クラスから呼ぶ(挙動不変)。
- ステータス: 対応済み(`spawnDue(dt, rng, base:, jitter:, allowed:)` を mixin に追加し3クラスへ適用。whack の同時数上限は allowed 引数で表現。乱数の消費順を原実装と同一に保ち、シード付きの既存テスト全パスで挙動保存を確認)

## 57. `Species.secret` フィールドが書き込み専用のデッドコード
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/data/species.dart:13,20,48`
- 問題: pika に `secret: true` が設定されているが読み取り箇所がゼロ。判定はすべて `secretSpeciesIndex` 経由(#33 で統一された結果の取り残し)。
- 根拠: grep で使用ゼロを確認。
- 提案: フィールドと設定を削除する。
- ステータス: 対応済み(`secret` フィールドと pika の `secret: true` を削除。判定は従来どおり `secretSpeciesIndex` に一本化。analyze/全テストパス)

## 58. かぼちゃぼうしの円弧角だけ `1.57` / `3.14` のリテラルが残っている
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/widgets/creature_items.dart:328-329`
- 問題: #32 は `3.14159` 系を grep して置換したため、短い表記のこの1箇所(π/2 と π)だけ検出されず残った。lib 配下の唯一の残存。
- 根拠: grep で確認。
- 提案: `pi / 2, pi` に置換(描画影響なし)。
- ステータス: 対応済み(提案どおり置換。lib 配下の π 系リテラルは grep で残存ゼロを確認)

## 59. コイン不足トーストの文言が3箇所に同一コピペ
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/widgets/shop_sheet.dart:163,239`、`food_sheet.dart:46`
- 問題: `'コインが たりないよ! 「あそぶ」で あつめよう🎮'` が一字一句同一で3箇所(三度目の法則)。文言調整時に同期が必要。
- 根拠: grep で確認。
- 提案: toast.dart に共有ヘルパー/定数を置き3箇所から呼ぶ。
- ステータス: 対応済み(`showNotEnoughCoinsToast()` を toast.dart に追加し3箇所を置換。文言は toast.dart の1箇所のみに。既存のトースト表示テスト含む全テストパス)

## 60. アクセント緑 `Color(0xFF34C98E)` がトークン化されず7箇所に散布
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/widgets/book_sheet.dart:171,191`、`shop_sheet.dart:32,153,229`、`code_dialog.dart:113`、`rename_dialog.dart:60`、`game_overlays.dart:284`
- 問題: ui_kit.dart のデザイントークン群に「選択中/アクセント」を示す緑だけ定義が無く、生リテラルが散っている(`greenGradient` 先頭色と同値)。
- 根拠: grep で使用箇所を確認(creature_items 内の2箇所は描画色でありリテラルのままで妥当)。
- 提案: `accentGreen` を ui_kit に追加して意味的に該当する箇所を置換。
- ステータス: 対応済み(`accentGreen` トークンを追加し `greenGradient` もこれを参照。指摘の7箇所に加え、同じ「選択中」の意味だった paint_screen の選択枠2箇所も置換。パレット定義・テーマシード・描画色のリテラルは色データそのものなので据え置き。全テストパス)

## 61. book_sheet.dart だけ自ディレクトリを `../widgets/` 経由で import している
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/widgets/book_sheet.dart:6`
- 問題: widgets/ 内から `import '../widgets/creature_painter.dart';` と参照しており、他ファイルの相互 import と不統一。
- 根拠: grep で唯一の該当であることを確認。
- 提案: `import 'creature_painter.dart';` に修正。
- ステータス: 対応済み(修正し、widgets/ 内の `../widgets/` 経由 import が残存ゼロであることを確認)

## 62. テスト足場(pumpScreen / FakeAudioPlayer 組み立て / controller ヘルパー)が複数ファイルに同型コピペ
- 重大度: 低
- 種別: リファクタ
- 場所: `pumpScreen` ×4(count_simon/game_over/timed_arcade/trace の各テスト)、FakeAudioPlayer+created+SfxPlayer 組み立て ×3(sfx_player/count_simon/game_over)、`GameController(GameState()..stage=1, SaveStore())` ローカルヘルパー ×5
- 問題: いずれも3回以上の同型重複(三度目の法則)。特に SfxPlayer 注入の組み立ては #22/#23 対応で3箇所目になった。
- 根拠: grep+実読で確認。
- 提案: helpers.dart に `pumpScreen()` と「記録用 SfxPlayer を作って返す」ヘルパーを追加。
- ステータス: 対応済み(helpers.dart に `pumpScreen()` / `stage1Controller()` / `RecordingSfx` を追加し、pumpScreen×5・stage1コントローラ×5・SfxPlayer組み立て×3 の重複を解消。fresh() 系はファイル固有の形(rng/coins/必須state)が異なるため据え置き。全テストパス・analyze クリーン)

## 63. `pumpAndSettle` が4箇所で使われ「使わない」規約と矛盾している
- 重大度: 低
- 種別: リファクタ
- 場所: `app/test/game_over_screens_test.dart:82,105`、`trace_screen_test.dart:55`、`collection_flows_test.dart:332`
- 問題: CLAUDE.md / docs/frontend.md の規約は固定時間の pump。現状はアニメーションの無い局面なので通るが、対象画面に常時アニメーションを足した瞬間にタイムアウトする地雷。helpers.dart 自身が規約を明記しているのと不整合。
- 根拠: 4箇所を実読(いずれも固定 pump で置換可能)。
- 提案: 固定時間の `pump` に置き換える。
- ステータス: 対応済み(4箇所すべて固定時間の pump に置換(pop 遷移は 400ms×2、画面破棄後は 1秒)。test/ から pumpAndSettle の使用が消え、規約(helpers.dart / docs/frontend.md)と整合。全テストパス)

## 64. #23 回帰テストの `pump(5s)` がジングル種別の閾値(`bigScoreCoins`)に暗黙依存している
- 重大度: 低
- 種別: リファクタ
- 場所: `app/test/count_simon_screens_test.dart:83-84`、`game_over_screens_test.dart:169-170`
- 問題: 現在の報酬(count=18/odd=16 < 20)は rewardJingle 経路(タイマー約1.2秒)なので5秒で足りるが、報酬バランスを変えて `bigScoreCoins` を超えると victoryTune 経路(約7.1秒)になり、「A Timer is still pending」という原因の分かりにくい失敗になる。
- 根拠: 閾値・曲長・pump 合計を突き合わせ。
- 提案: 流す時間を `SoundSynth().durationFor(...) + マージン` から導出する。
- ステータス: 対応済み(helpers.dart に `drainRewardJingle()` を追加 — 最長の victoryTune 実長+1秒の仮想時間を流すため、報酬バランスが bigScoreCoins を跨いでも壊れない。2テストを置換、全テストパス)

## 65. `environment: sdk ^3.5.0` が実態と乖離(flutter_lints ^6.0.0 は Dart ^3.8.0 要求)
- 重大度: 低
- 種別: リファクタ
- 場所: `app/pubspec.yaml:7`、CLAUDE.md の技術スタック記載
- 問題: #40 の flutter_lints 更新で下限宣言が嘘になった(3.5〜3.7 のツールチェーンでは resolve 不能)。CLAUDE.md の「SDK ^3.5.0」も同様に古い。
- 根拠: pubspec / pubspec.lock / pub cache 内の flutter_lints 6.0.0 の environment を確認。
- 提案: `environment: sdk` を実際の下限(最低 ^3.8.0)へ上げ、CLAUDE.md も同じ変更で更新する。
- ステータス: 対応済み(pubspec の `sdk: ^3.8.0` へ更新、CLAUDE.md / docs/tech-stack.md の記載も同時修正。言語バージョン 3.7+ で Dart の新フォーマッタ(tall style)が有効になるため全ファイルを一括整形(別コミット)し、あわせて lint 指摘(ワイルドカード引数)2件を解消。全テストパス・analyze クリーン)

## 66. 正誤ラウンド系8画面が同じ配線(_ended/_choose/終了オーバーレイ/進捗ドット)をコピペしている
- 重大度: 中
- 種別: リファクタ
- 場所: `app/lib/screens/{puzzle,odd_one,count,compare,math,stroop,kana_find,kata_match}_screen.dart`
- 問題: 8画面すべてが `_ended` フラグ+`_choose()`(handleGuess呼び出し)+`GameEndOverlay`+`RoundProgressDots`+`resetMistakes` override の同型コードを持つ。count/math/stroop/kana/kata は文字列以外ほぼ同一。ゲーム追加のたびに約40行の複製が増えている(#26 で採点ロジック側は集約済みだが、画面側が未集約)。
- 根拠: 8ファイルの `_choose` を grep し、count/math/stroop/kana_find/kata_match の本体が同一であることを実読で確認。
- 提案: `MistakeGameOverMixin` の上に「_ended 管理+_choose+終了/ゲームオーバーオーバーレイ組み立て」を持つ画面用 mixin(または共通スキャフォールド)を1枚足し、各画面は出題ウィジェットと文言だけを持つ。
- ステータス: 対応済み(RoundGuessScreenMixin を新設し、7画面の _ended/_choose/resetMistakes/終了オーバーレイを集約。おなじのどれ?は独自演出を保ったまま ended とオーバーレイだけ共有。RoundGuessGame に guess(int) を抽象化)

## 67. きせかえ装備の引き継ぎ規則が「新しいたまご」と「名簿交代」で食い違っている
- 重大度: 低
- 種別: 設計
- 場所: `app/lib/logic/game_controller.dart:218-232`(`_startEgg`)、`:281-302`(`switchToRoster`)
- 問題: `_startEgg` は pattern/nickname/bg/kingSparkle をリセットするが `equipHead/equipFace` は残す(新しいたまごが前の子の帽子をかぶったまま)。一方 `switchToRoster` はスナップショットの装備で上書きする(いま装備中の帽子が交代で外れる)。「装備は種族をまたいで維持される」(§7、名簿導入前の記述)と個体別スナップショットのどちらの意図も中途半端に混ざっている。
- 根拠: `_startEgg` のカスケードに equip が無いこと、`CreatureSnapshot`/`switchToRoster` が equip を保存・復元することを実読で確認。
- 提案: 判断が必要: A) 個体別に統一(たまごでも装備をリセット) B) グローバルに統一(交代でも現在の装備を維持し、スナップショットから外す) C) 現状維持を仕様として docs に明記。おすすめは A(名簿=個体の記憶、という現行モデルに一致)。
- ステータス: 対応済み(ユーザーが案Aを選択: _startEgg と adoptKing で equipHead/equipFace をリセット。旧仕様を固定していた collection_economy_test を新ルールへ更新し、roster_test に個体別テスト2件追加。docs §12 に明文化)

## 68. 孵化・交代の直後、いきものが軌道の初期位置へ瞬間移動する
- 重大度: 低
- 種別: バグ
- 場所: `app/lib/widgets/creature_wanderer.dart:36-50`、`app/lib/logic/creature_motion.dart:70-`
- 問題: たまご(固定 Alignment(0, 0.85))から孵化すると `enabled` が true になり Ticker が t=0 から始まるが、`at(0)` はホームポジションと無関係(例: 種族0は (0, 0.25))。孵化演出から戻った瞬間、いきものが空中へテレポートする。名簿交代(種族変更)でも軌道が切り替わり同様に跳ぶ。
- 根拠: `CreatureMotion(0).at(0)` を式で確認(x=0, y=0.25)。`didUpdateWidget` に位置ブレンドが無いことを実読で確認。
- 提案: ticker (再)開始から約2秒は `Alignment(0, 0.85)`(または直前位置)から軌道位置へ easeIn で補間する。
- ステータス: 対応済み(CreatureWanderer に2秒の easeInOut ブレンドを追加。孵化はホームポジションから、種族交代は直前の表示位置から軌道へ合流。再現widget test 2件を先に追加して確認)

## 69. ゲーム追加のたびに chooser の一覧と home の switch の2箇所を触る構造になっている
- 重大度: 低
- 種別: リファクタ
- 場所: `app/lib/widgets/game_chooser.dart:6-`(`_games` 19件)、`app/lib/screens/home_screen.dart:394-`(19分岐の switch)
- 問題: ゲームのキーが chooser の表示リストと home の画面生成 switch に二重管理されている。追加漏れはコンパイルエラーにならず、キーのタイポは既定の `MemoryScreen` に落ちて気づきにくい(網羅性チェックが効かない裸の String マッチ)。
- 根拠: 両ファイルを実読。'reverse' 等のキーは文字列としてのみ結ばれていることを確認。
- 提案: `(key, emoji, title, gradient, builder)` を1つのレジストリ(リスト)に統合し、chooser と home が同じ定義を参照する。enum 化すれば switch の網羅性チェックも効く。
- ステータス: 対応済み(GameEntry+screens/game_registry.dart に一覧を統合。chooser は List<GameEntry> を受け取り GameEntry を返し、home は entry.build(c) で画面生成。19分岐の switch と画面 import 18件を削除)

## 70. 3択ボタン・グリッドセルのウィジェットが5画面で重複(三度目の法則超え)
- 重大度: 低
- 種別: リファクタ
- 場所: `count_screen.dart:101-`、`math_screen.dart:104-`、`odd_one_screen.dart:104-`、`kana_find_screen.dart:95-`、`kata_match_screen.dart:106-`
- 問題: 白い Material+InkWell+中央テキストの選択ボタン/セルがほぼ同一実装で5箇所にある(角丸・elevation・shadowColor まで同値)。
- 根拠: 各ファイルを実読し、差分がキー名とフォントサイズ程度であることを確認。
- 提案: `ui_kit.dart` に `ChoiceCard(key, label/child, onTap)` を1つ切り出して置き換える(#66 と同時にやると差分が小さい)。
- ステータス: 対応済み(ui_kit に ChoiceCard を新設し、count/math/odd/kana/kata/compare/puzzle の7箇所を置換。radius/elevation だけ引数化)

## 71. セリフの吹き出しが回遊中のいきものの位置と無関係な場所に出る
- 重大度: 低
- 種別: 設計
- 場所: `app/lib/screens/home_screen.dart:765-`(`_SpeechText._aligns`: 上/左/右の3固定)、回遊は `creature_wanderer.dart`
- 問題: 吹き出しの表示位置は seed による3固定位置で、いきものが固定表示だった前提の設計。回遊導入後は、画面下にいる子のセリフが画面上端に出るなど「誰のセリフか」が分かりにくくなり得る。
- 根拠: `_aligns` が const 3種でいきもの位置を参照していないことを実読で確認。
- 提案: 判断が必要: A) `_creatureBoxKey` の現在位置の近く(上側)に出す B) 現状維持(6〜7歳には気にならない可能性もある。実機でこどもの反応を見てから決める)。
- ステータス: 対応済み(ユーザーが案Aを選択: _hint 時点のいきものの頭上に表示する _speechAlign() を追加し、_SpeechText の固定3位置を廃止。縦長ビューポートのwidget testで位置を固定)

## 72. さかさまタッチ/ぴったりストップの「報酬ゼロ終了」分岐が widget test で未検証
- 重大度: 低
- 種別: リファクタ(テスト不足)
- 場所: `app/test/hard_game_screens_test.dart`
- 問題: reversed Simon とぴったりストップの画面テストは報酬ありの終了(やったー!)のみ通しており、報酬ゼロの「ざんねん!/つぎは がんばる!」分岐(simon_screen/stop_screen の GameEndOverlay 分岐)は順方向サイモンのテストでしか固定されていない。
- 根拠: hard_game_screens_test.dart を実読(reverse は +4、stop は +20 で終了)。ゼロ報酬分岐は count_simon_screens_test の forward simon のみ。
- 提案: reverse で初手ミス(reward 0)、stop で5回はずして終える各1ケースを追加し、励ましボタンのラベルを固定する。
- ステータス: 対応済み(さかさまタッチ初手ミスと ぴったりストップ全はずれの2ケースを追加し、ざんねん文言と励ましボタン・コイン不変を固定)

## 73. 「報酬ゼロなら ざんねん」の終了オーバーレイが4画面でコピペ、`onDone` の pop も全11箇所で同一
- 重大度: 低
- 種別: リファクタ
- 場所: app/lib/screens/simon_screen.dart:129, pika_screen.dart:108, stop_screen.dart:106, rhythm_screen.dart:103(+ `GameEndOverlay` の全呼び出し11箇所)
- 問題: リズムタッチ追加で、絵文字以外一字一句同じ「報酬>0 なら『+N コイン げっと!/やったー!』、0 なら『ざんねん! また ちょうせんしてね/つぎは がんばる!』」の分岐が4画面に達した(三度目の法則超え)。また `onDone: () => Navigator.of(context).pop()` は全11箇所で同一で、引数である意味が無い。
- 根拠: `grep -n -A8 'GameEndOverlay(' app/lib/screens/*.dart` で4画面の同型分岐と11箇所の同一 `onDone` を確認(2026-12-01)。
- 提案: `GameEndOverlay.reward(reward:, emoji:, zeroEmoji:)` を追加して4画面を置換し、`onDone` 引数を廃止してオーバーレイ自身が pop する。
- ステータス: 対応済み(提案どおり実装。4画面の報酬ゼロ分岐は既存 widget test(count_simon / compare_pika / hard_game ×2 / rhythm)が文言を固定しており、全テストパスで挙動保存を確認。あわせて docs/frontend.md の `StartButton` の所在が #53 移設前のままだったのを修正)

## 74. 同梱フォントの OFL 文面が配布物に入っておらず、リポジトリの LICENSE も無い
- 重大度: 高
- 種別: 設計
- 場所: app/pubspec.yaml:20-27, app/lib/main.dart, リポジトリ直下
- 問題: OFL 1.1 はフォント再配布時に著作権表示とライセンス文の同梱を求めるが、`assets/fonts/OFL.txt` はアセットにも `LicenseRegistry` にも登録されていない。同じビルドが GitHub Pages と APK Releases で公開されている。リポジトリ自体の LICENSE も未決のまま。
- 根拠: `grep -n OFL app/pubspec.yaml` 0件、`grep -rn LicenseRegistry app/lib` 0件。ローカル build/web の `assets/NOTICES` に M PLUS / Open Font のエントリ無し。`gh api repos/<owner>/mokomon` は `"license":null, "visibility":"public"`。
- 提案: `main()` で `LicenseRegistry.addLicense` に OFL.txt を登録し(OFL.txt を assets に追加)、ライセンス表示への導線を用意する。リポジトリの LICENSE は方針を決めて追加する。
- ステータス: 対応済み(OFL.txt を assets に入れ、`registerBundledLicenses` で LicenseRegistry に登録。テスト追加。リポジトリの LICENSE とアプリ内のライセンス表示への導線は、ストア公開準備で決める — 2026-12-29 ユーザー判断。docs/store-release.md のチェックリストに追記)

## 75. `loadCode` が失敗時にも状態を途中まで書き換える
- 重大度: 中
- 種別: バグ
- 場所: app/lib/models/game_state.dart:391-402, app/lib/logic/game_controller.dart:418-427
- 問題: stage/xp/coins/hunger/happy/species を代入した後で `BigInt.parse(f[7])` や `int.parse(f[9])` が例外を投げ得る。catch で false を返すが代入済みの値は戻らず、`applyCode` の doc「成功時のみ状態が置き換わる」と矛盾する。次の `_commit()` で不整合状態が保存される。
- 根拠: チェックサムの合う `2,4,0,99999,100,100,5,x,0,-1,-1` を使い捨てテストで渡すと `ok=false` なのに `stage=4 coins=99999 species=5`(色は旧種族、ずかん未更新)。チェックサムは mod 97 なので打ち間違いでも約 1/97 で通過する。既存テストはチェックサム不一致しか見ていない。
- 提案: 全フィールドをローカル変数へパースし終えてから一括代入する。失敗後に状態が不変であることを回帰テストで固定する。
- ステータス: 対応済み(全フィールドをパースし終えてから代入する順に変更。失敗後に状態が不変であることを test/state_integrity_test.dart で固定 — 修正前は stage/coins/species が書き換わることを確認)

## 76. `SaveStore.load()` が壊れたセーブで「初期状態」ではなく半分読み込んだ状態を返す
- 重大度: 中
- 種別: バグ
- 場所: app/lib/data/save_store.dart:19-31, app/lib/models/game_state.dart:261-330
- 問題: `loadJson` は同じ `state` を逐次書き換えるため、途中の型不一致で例外が出ると catch 後に部分適用済みの state がそのまま返る。doc「壊れている場合は初期状態を返す」と矛盾し、次の保存で元データを上書きする。
- 根拠: 使い捨てテストで `{v:2, stage:4, xp:300, coins:777, species:5, owned:5}`(owned が配列でない)を保存して load すると `stage=4 coins=777 species=5`、色は初期種族のまま・`collection[5]=false`。
- 提案: catch で新しい `GameState()` を返す(または別インスタンスへパースして成功時のみ採用)。回帰テストを追加する。
- ステータス: 対応済み(成功時だけ読み込んだ状態を返し、例外時は新しい GameState を返す。再現テストを追加 — 修正前は stage=4 が残ることを確認)

## 77. 金のたまごが、ぴかを育成中・名簿にいる間も何度でも届く
- 重大度: 中
- 種別: バグ
- 場所: app/lib/models/game_state.dart:184-186, 199
- 問題: `_goldenEggPending` は `collection[secretSpeciesIndex]` だけを見て、いまの子や名簿にぴかがいるかを見ない。ぴかがキングになるまで、たまごを迎えるたびに種族3が出て名簿にぴかが増え続け、その間 `needsFarewell` も常に false になる。
- 根拠: 使い捨てテストで「通常種キング3体+いまの子=ぴか stage1」「ぴかが名簿・いまの子=別種族」の両方で `nextEggSpecies == 3`。docs/game-design.md §4 ルール2「育成中・名簿の種族は引かない」の意図に反する(ルール1の文面はこのケースを規定していない)。
- 提案: `_goldenEggPending` に `&& !_inProgress(secretSpeciesIndex)` を足し、テストと §4 を更新する。
- ステータス: 対応済み(`_goldenEggPending` に育成中・名簿の判定を追加。再現テスト2件、docs/game-design.md §4 を更新)

## 78. BGM の suspend が状態として保持されず、内部タイマーが一時停止中の BGM を鳴らし直す
- 重大度: 中
- 種別: バグ
- 場所: app/lib/audio/sfx_player.dart:87-90, 115-120, 166(呼び出し側: app/lib/main.dart:42, app/lib/widgets/evolution_overlay.dart:69)
- 問題: `suspend` は `syncBgm` の引数で渡されるだけ。`_duckTimer` / `_overrideTimer` は引数なしの `syncBgm()` を呼ぶため、(A) 勝利曲・報酬ジングル中にアプリをバックグラウンドへ送ると数秒後に BGM が鳴り出す、(B) 報酬ジングル直後に進化カットシーンへ入ると無音のはずの演出に BGM が重なる。
- 根拠: 偽プレイヤー+fakeAsync で再現: ジングル→suspend→3秒で `[release, play, pause, pause, resume]`、勝利曲→suspend→12秒で `[..., pause, release, stop, play]`。既存の sfx_player_test は suspend→明示的な resume しか見ていない。バックグラウンド時のタイマー発火は OS 依存で実機未確認(iOS は遅延し得る)。
- 提案: `_suspended` フラグを持ち `syncBgm({bool? suspend})` で更新、`!_suspended && enabled()` で判定する。上の2シーケンスを回帰テストにする。
- ステータス: 対応済み(`_suspended` を状態として保持。`syncBgm({bool? suspend})` は省略時に停止状態を変えない。一時曲の開始と進化カットシーンの終了で停止を解く。ジングル/勝利曲の2シーケンスを回帰テスト化。引数なしの `syncBgm()` で復帰していた既存テスト1件は新しい呼び方に更新。バックグラウンド時の実機挙動は未確認)

## 79. 有料背景8テーマに飾りの case が無く、「そら」の雲と鳥が出る
- 重大度: 中
- 種別: バグ
- 場所: app/lib/widgets/bg_decor.dart:408(`default: // sora`), app/lib/data/backgrounds.dart:41-55
- 問題: `bgThemes` 23件のうち fukaiumi / janguru / candy / oshiro / aurora / onsen / yoichi / hanabatake に case が無い。「ふかいうみ」「よいちまつり」「オーロラ」などの背景に白い雲2つと🐦が出る。追加漏れを検出するテストも無い。
- 根拠: backgrounds.dart のキー23件と bg_decor.dart の case 14件を突き合わせて確認。docs/frontend.md:67 は「背景テーマを追加したら case を1つ足す」。`bgDecor` を参照するテストは0件。
- 提案: 8テーマの case を足す。`case 'sora':` を明示して default を assert にし、全キーを回すテストを1本追加する。
- ステータス: 対応済み(8テーマの飾りを追加。未知キーは assert に落とし、全テーマを回す test/bg_decor_test.dart を追加。飾りの絵柄は既存テーマの作法に合わせた新規デザインなので要目視確認)

## 80. ショップ・ずかん・あそぶのグリッドセルが狭い端末で下にはみ出す
- 重大度: 中
- 種別: バグ
- 場所: app/lib/widgets/shop_sheet.dart:186, 208, 261, app/lib/widgets/book_sheet.dart:441, app/lib/widgets/game_chooser.dart:47-63, 79
- 問題: セルの高さは「幅÷固定アスペクト比」で決まるが、中身の高さは幅に依存しない。はいけいセルのラベル `'${theme.name} 🪙${theme.cost}'` は maxLines も FittedBox も無く長い名前が3〜4行に折り返す。既存テストは 800x600+テスト用フォントなので検出できない。
- 根拠: 実フォントを読み込んだ使い捨て widget test の実測: 幅393でずかん「そだてちゅう」セル 9.5px・はいけい 6.2px、幅360ではいけい最大31px・きせかえ 8.6〜16px、幅320であそぶタイル 5.7px(RenderFlex overflow)。幅430では発生せず。絵文字の行高は Apple Color Emoji で計測(Android の Noto では数px変わり得る)。
- 提案: セル高さを中身から決める(`mainAxisExtent`)。はいけいのラベルは `FittedBox(scaleDown)`+`maxLines: 1` にする。幅360/393の widget test を実フォントで追加する。
- ステータス: 対応済み(`ShrinkToFit` を ui_kit に追加し、きせかえ/はいけい/ずかん/あそぶのセルに適用。はいけいは なまえ と ねだん を別の行に分けて各1行に。アプリのフォントを読み込んだ幅320/360/393のテストを追加 — 修正前は最大45pxのはみ出しを確認。絵文字フォントはテストで再現できないため実機確認が望ましい)

## 81. おえかきの「ぜんぶけす」を5回連打すると、消した絵が「もどす」で戻せなくなる
- 重大度: 中
- 種別: バグ
- 場所: app/lib/screens/paint_screen.dart:345-353(`_clear`), 163-170(`_pushUndoSnapshot`)
- 問題: `_clear()` は空のキャンバスでも毎回スナップショットを積む。`_undoDepth = 4` なので空スナップショットが本物の世代を押し出して dispose する。同時に `clearPattern()` で保存済み模様も消えるため絵が完全に失われる。
- 根拠: 使い捨て widget test: 線を1本描く→「ぜんぶけす」×5→「もどす」×6→「できた!」で保存画像の中心アルファが 0。1回だけなら戻る(既存テストが固定)。
- 提案: `_baseImage == null && _ops.isEmpty` なら `_clear()` を何もせず返す。連打の回帰テストを足す。
- ステータス: 対応済み(空のキャンバスでは `_clear()` が何もしない。5連打→もどす で線が戻る回帰テストを追加)

## 82. 給餌後の遅延進化チェックが、上に積まれた別画面の上にカットシーンを出す(#51 と同型の取り残し)
- 重大度: 中
- 種別: バグ
- 場所: app/lib/screens/home_screen.dart:528(900ms), 151(起動時1200ms), 531-541
- 問題: `_checkEvolve()` は `_evoBusy` と `mounted` しか見ず、ホームが最前面かを確認しない。給餌でしきい値を超えてから 900ms 以内におみせやミニゲームを開くと、その上に進化演出が出る。Timer 駆動のゲームは裏で進み続ける。
- 根拠: 使い捨て widget test: xp=44 でりんご給餌(47)→直後に別ルートを push→900ms 後に「すごい!!」が最前面に出た。おみやげ側は `_maybeShowGift` で `isCurrent` を見ている(#51)。
- 提案: `_checkEvolve` 冒頭に `ModalRoute.of(context)?.isCurrent != true` の return を入れ、モーダルやゲームから戻った後にも再チェックを呼ぶ。
- ステータス: 対応済み(`_checkEvolve` はホームが最前面のときだけ開始。ごはん/なまえ/ずかん/おみせを閉じた時にも再チェック。別画面の上に出ないこと・戻ってから進化することをテストで固定)

## 83. きらきらゲージの 50%/85% 吹き出しが、ほとんどの経路で表示されない
- 重大度: 中
- 種別: バグ
- 場所: app/lib/screens/home_screen.dart:183-193(`_sparkleProgressHint`), 341-350, 358
- 問題: 進捗ヒントは `_onStateChanged` の中で出るが、直後に呼び出し元がなで・💨のセリフで `_hint()` を上書きする。ミニゲーム・おえかき経由ではホームが隠れている間に消える。メーター廃止後はこれが唯一の進捗表示。また `_lastSparkle` が初期値0のままで、`kingSparkle≥50` で起動すると最初の状態変化で「またいだ」と誤判定する。
- 根拠: 使い捨て widget test: キング・kingSparkle=49 でなでる→51 になるが「きらきらが たまってきた…!」は0件。きらきら進捗ヒントのテストは既存スイートにゼロ。
- 提案: 進捗ヒントを保留フラグにして他のセリフより優先して出す。`_lastSparkle` は initState で `s.kingSparkle` に合わせる。
- ステータス: 対応済み(進捗セリフを保留し、直後のセリフの代わりに出す。別画面中にまたいだ分は戻って最初のセリフで出す。`_lastSparkle` は initState で初期化。テスト2件を追加)

## 84. かぞえてタッチ/けいさんタッチの正解が、常に3択の真ん中の数になる
- 重大度: 中
- 種別: 設計
- 場所: app/lib/logic/minigames.dart:604-605(CountGame), 806-807(MathGame)
- 問題: `choices = [answer-1, answer, answer+1]` を並べ替えるだけなので、数えたり計算したりしなくても「まんなかの数」を選べば全問正解できる。学習ゲームとして成立しない。
- 根拠: コードを読んで確認。使い捨てテストで seed 0〜299×6ラウンドを回し、両ゲームとも正解は例外なくソート後の中央値だった。
- 提案: 正解の位置を乱数でずらす(`base = answer - rng.nextInt(3)` を下限でクランプ)。「正解が最小/最大にもなる」テストを追加する。プロトタイプ・仕様との差分になるため要確認。
- ステータス: 対応済み(3択を `_threeChoicesAround` に共通化し、正解が小さい・まんなか・大きいのどれにもなるよう乱数でずらした。両ゲームにテスト追加)

## 85. `docs/ci.md` がワークフローの実態と矛盾している
- 重大度: 中
- 種別: リファクタ
- 場所: docs/ci.md:13-20, 37, 46-50, 83-87, 101, .github/workflows/ci.yml:75, 133
- 問題: 必須チェック名が `build (android debug)`(実ジョブ名は `build (android apk)`)、「現時点で CD なし」(deploy-web / release-apk が main への push ごとに公開)、ジョブ表に release-apk が無い、Xcode 要件が同一文書内で 15+ と 16.2 以上、権限昇格を「release-apk のみ」と記載(deploy-web も pages: write / id-token: write)。ブランチ保護は「直 push 禁止」と書くが未設定。リリースノートは「デバッグ鍵署名」と書くが実際は CI 用固定鍵。
- 根拠: docs/ci.md と ci.yml の該当行を突き合わせて確認。`gh api .../branches/main/protection` は 404(Branch not protected)。
- 提案: ジョブ表・チェック名・CD 節・Xcode 要件・権限・リリースノート文言を現状に合わせる。ブランチ保護は設定するか「一人開発のため未設定」と明記する(要判断)。
- ステータス: 対応済み(範囲縮小: docs/ci.md のジョブ表・チェック名・権限・Xcode 要件・CD 節と、ci.yml のリリースノート文言を修正。ブランチ保護を設定するかどうかと、既存リリース `apk-latest` のノート書き換えは判断が要るため未着手)

## 86. 公開リポジトリの履歴に個人メールアドレスのコミットが2件残っている
- 重大度: 中
- 種別: 設計
- 場所: git 履歴(2026-07-11 の2コミット: 9ddcdea, 899ac52)
- 問題: オーナー規則「公開リポジトリに個人名・秘密情報を含めない」に対し、作者メールが noreply でないコミットが2件ある。
- 根拠: `git log --format=%ae` を集計すると noreply 106件・Gmail 2件。追跡ファイルに氏名・鍵・トークンは無し(.jks / key.properties / .env も未追跡)。
- 提案: 許容するか履歴を書き換えるか決める(書き換えは force push が必要)。GitHub の「Block command line pushes that expose my email」で再発を防ぐ。
- ステータス: 見送り(2026-12-29 ユーザー判断: 履歴は書き換えない。書き換えは全コミットの ID が変わる強制 push が必要で、公開済みの分は消しきれないため。再発防止は GitHub の設定「Block command line pushes that expose my email」)

## 87. Dependabot の PR 5件が最長4か月半放置されている(pub outdated 含む)
- 重大度: 中
- 種別: 設計
- 場所: .github/dependabot.yml, .github/workflows/ci.yml, app/pubspec.lock
- 問題: checkout 4→7、download-artifact 4→8、upload-artifact 4→7、setup-java 4→6、shared_preferences 2.5.5→2.5.6 が未マージ。CLAUDE.md「古いまま放置しない」、docs/ci.md「メジャー更新は1つずつ検証とセットで取り込む」に反する。
- 根拠: `gh pr list` で5件(最古 2026-07-13)。`flutter pub outdated` は直接依存 shared_preferences のみ遅れ、推移的依存14件が upgradable、dev 依存は最新。SDK 制約 ^3.8.0 と CI の Flutter 3.44.6 は整合。
- 提案: 1件ずつ CI を確認してマージする。推移的依存は `flutter pub upgrade` 後にテストを実行する。
- ステータス: 対応済み(GitHub Actions 4件は d7e3dae で最新メジャーへ更新済み。`flutter pub upgrade` で shared_preferences 2.5.6 と推移的依存を更新し、テスト通過を確認。対応する Dependabot の PR は、main に入った時点で不要になる)

## 88. 回帰テストが守るべきものを守れていない(あいことばのクランプ、#6 の種族数)
- 重大度: 中
- 種別: リファクタ
- 場所: app/test/game_state_test.dart:233-245, app/test/new_games_test.dart:10-22
- 問題: `clamps out-of-range values` は範囲内の値の往復しか見ておらず、`loadCode` のクランプを消しても通る。#6 の回帰テスト `defaults to speciesList.length, not a hardcoded number` は `inInclusiveRange(0, length-1)` だけで、元のバグ(9にハードコード)を再導入しても通る。
- 根拠: 両テストの本体を読んで確認。範囲外の値を持つあいことばを作るテストは全ファイルに無い。
- 提案: 範囲外値(stage=9 / species=99 / hunger=500 / coins=-1)のコードを手作りしてクランプ結果を検証する。もぐらは多数回スポーンさせ、旧上限以上の index が出ることを確認する。
- ステータス: 対応済み(範囲外値のあいことばを手作りしてクランプを検証するテストを追加し、名前だけの旧テストは実態どおりに改名。もぐらは全 seed で出現した種族の集合を見て、旧上限9以上が出ることを確認する形に置き換え)

## 89. `gameRegistry` の画面生成と「あそぶ」の遷移・復帰経路が一度もテストで実行されない
- 重大度: 中
- 種別: リファクタ
- 場所: app/test/hard_game_screens_test.dart:177-212, app/lib/screens/game_registry.dart:35-124, app/lib/screens/home_screen.dart:399-410
- 問題: テスト名は `game chooser lists all 20 games` だが確認するのは8タイトルだけ。registry の件数・key 一意性、各 `entry.build(c)`、おまかせ🎲、選択→BGM切替→push→復帰(「たのしかった〜!」・進化チェック・保留おみやげ)がどれも未検証。
- 根拠: `flutter test --coverage` の lcov で registry の builder 20行と `_onPlayPressed` の遷移部分が0ヒット。
- 提案: 「gameRegistry は20件・key 一意」「各 entry.build が例外なく pump できる」「あそぶ→タイル→画面→戻る」の3本を追加する。
- ステータス: 対応済み(test/registry_and_items_test.dart: 20件・key/タイトル一意、全20画面の生成と破棄、あそぶ→タイル→画面→戻るの通しを追加。おまかせ🎲は既存テストがカバー)

## 90. きせかえ40種の描画が CI で一度も実行されない(常にスキップされる4テストの中にしか無い)
- 重大度: 中
- 種別: リファクタ
- 場所: app/test/render_preview_test.dart:19, 68, 107-144, app/test/render_app_icon_test.dart:17, app/lib/widgets/creature_items.dart
- 問題: 全アイテムを描くのは環境変数 `MOKOMON_PREVIEW_DIR` 未設定でスキップされるプレビュー生成テストだけ。`paintEquipItem` は default 無しの文字列 switch で、キー漏れは「何も描かれない」だけなので気づけない。
- 根拠: lcov で creature_items.dart は 21/505 行(4%)。通常テストで描かれるのはリボン1種。スキップ4件の理由は全て同じ環境変数。
- 提案: 「描画する」と「PNG を書く」を分け、描画(全アイテム・全表情・アイコン)は常時実行して例外なし・描画が空でないことを確認する。
- ステータス: 対応済み(範囲縮小: 全40アイテムについて「painter の case が何か描く」「いきものに着せて例外なし」を常時実行するテストを追加。PNG を書き出す4テストは開発用ジェネレータなのでスキップのまま残した)

## 91. おえかき系テストが固定400msの実時間待ちに依存している(#44 の取り残し)
- 重大度: 中
- 種別: リファクタ
- 場所: app/test/collection_flows_test.dart:284, 323, 416, 485, app/test/paint_undo_preview_test.dart:78
- 問題: `runAsync` 内の `Future.delayed(400ms)` でぬりつぶし(実 async の toImage / toByteData)の完了を仮定しており、負荷の高い CI で落ち得る。
- 根拠: 該当行を確認。home_pattern_image_test.dart:66 の `waitFor(cond)` は #44 で条件ポーリング化済み。
- 提案: `waitFor` を helpers.dart に移し、条件ポーリングに置き換える。
- ステータス: 対応済み(`waitFor` を helpers.dart に移し、「もどす」ボタンの有効化を完了条件にして4箇所を置換。連続2回目のぬりつぶしだけは外から完了を観測できないため固定待ちを残し、理由をコメントに明記)

## 92. `docs/frontend.md` と `app/README.md` の数・構成が古い
- 重大度: 中
- 種別: リファクタ
- 場所: docs/frontend.md:23-25, 42, 45, 77, 109, app/README.md:5-39
- 問題: frontend.md: 「あそぶ19種」(実際20)、screens の一覧が5ファイル(実際25)、data に backgrounds が無い、「75+ケース」(実測318)、遷移図がミニゲーム3種のまま、部品表に `BigActionButton` / `showNotEnoughCoinsToast` / `TimedArcadeGameMixin` が無い。app/README.md: 「種族7種・ごはん3種・きせかえ6種・ミニゲーム3種・ホーム画面(骨組み)」と `flutter create` の案内が残る(実際は 16 / 14 / 40 / 20)。
- 根拠: 各記述をコード(game_registry.dart、data/*.dart、テスト実行結果)と突き合わせて確認。
- 提案: 数値は「gameRegistry 参照」などコードを正とする書き方にし、構成・表・図を更新する。app/README.md は削除してルート README へ誘導するか書き直す。
- ステータス: 対応済み(frontend.md: 遷移図・構成・部品表を更新し、ゲーム数とテスト件数はコード参照の書き方に変更。app/README.md は骨組み時代の内容を捨て、コマンドと docs へのリンクだけに)

## 93. 名簿が空のまま `needsFarewell` が true になり、たまごを迎えられない(+到達不能なフォールバック抽選)
- 重大度: 低
- 種別: バグ
- 場所: app/lib/models/game_state.dart:195, 202-216, app/lib/widgets/book_sheet.dart:125-131, 284-305
- 問題: 全種族がずかん登録ずみで名簿が空だと「どの子と おわかれする?」に行が出ず「やめる」しか押せない。あいことばは名簿を運ばないので、全種コンプのコードを別端末で復元するとこの状態になる(ずかんから adoptKing すれば抜けられる)。一方 `nextEggSpecies` の全入手時フォールバックは `needsFarewell` に阻まれて本番から到達せず、委譲するだけのローカル関数 `inProgress` も残っている。
- 根拠: 使い捨てテストで collection 全 true・名簿空のとき `needsFarewell=true`。`_pickFarewell` は名簿の行を作るだけで空の分岐が無い。フォールバックを通るのはテスト `all owned: picks any species different from current` のみ。
- 提案: 名簿が空ならフォールバック抽選に流す(既存コードが生きる)。そうしないならフォールバックとそのテストを削除する。
- ステータス: 対応済み(名簿が空なら `needsFarewell` を false にして全種族抽選へ流す。到達不能だったフォールバックが生き、委譲だけのローカル関数は削除。docs/game-design.md §4 を更新)

## 94. オフライン減衰の「下限」が下限未満の値を引き上げ、たまごにも減衰がかかる
- 重大度: 低
- 種別: バグ
- 場所: app/lib/models/game_state.dart:227-228
- 問題: `max(15, hunger - …)` なので、起動中の減衰(下限0)で15未満まで下がった値が再起動だけで 15/20 に回復する。また stage 判定が無く、起動中は減衰しないたまごにもオフライン減衰がかかる。
- 根拠: 使い捨てテストで hunger=0, happy=0・経過0分→ `hunger=15 happy=20`。プロトタイプ(prototype/mokomon.html:526)も同じ式なので移植由来。
- 提案: `min(現在値, max(15, …))` にする。たまごの扱いは docs/game-design.md §2 に明記する(仕様判断を含む)。
- ステータス: 対応済み(範囲縮小: 下限は「これより下げない」だけにし、下限未満の値を引き上げないよう修正。たまごへのオフライン減衰は仕様判断が要るため未着手)

## 95. Android の戻るボタンで進化カットシーンを抜けられ、未登録なのに登録トーストが出る
- 重大度: 低
- 種別: バグ
- 場所: app/lib/widgets/evolution_overlay.dart:22-30, app/lib/screens/home_screen.dart:536-540
- 問題: カットシーンに `PopScope` が無い。リビール前に戻ると dispose がタイマーを止めて `applyEvolution` が呼ばれないが、`_checkEvolve` は `next == kingStage` だけを見て「ずかんに とうろくされたよ!」を表示する。進化自体は次のチェックでやり直される。
- 根拠: `grep -rn PopScope app/lib` 0件。home_screen.dart:536-540 のトースト条件を確認。コードを追った結果で、実機では未確認。
- 提案: リビール前は `PopScope(canPop: _revealed)` にし、トーストの条件を `s.stage == kingStage` に変える。
- ステータス: 対応済み(リビール前は `PopScope(canPop: false)`。トーストは実際にキングになった時だけ。戻るボタンを押しても進化が完了するテストを追加)

## 96. 非ループ override BGM の再生が失敗すると、勝利曲がラッチされて BGM が戻らない(#49 の残り)
- 重大度: 低
- 種別: バグ
- 場所: app/lib/audio/sfx_player.dart:95-125
- 問題: `_overrideTrack` の代入は try の前、復帰タイマーの生成は try 内の `play()` の後。`play()` が例外を投げるとタイマー無しで勝利曲が設定されたままになり、次の `syncBgm()` が勝利曲を1回鳴らした後は無音になる。
- 根拠: 偽プレイヤーで再現: `[release, play, stop, release, play-failed, play]`(最後は勝利曲)、30秒後も追加の呼び出し無し。
- 提案: catch 内で非ループ失敗時は `_overrideTrack = null` に戻して `restartBgm()` を呼ぶ。回帰テストを追加する。
- ステータス: 対応済み(一発ものの再生失敗時は差し替えを解除してホームBGMへ戻す。回帰テストを追加)

## 97. 終了オーバーレイの結果文と進化リビールの文言が、狭い端末で崩れる
- 重大度: 低
- 種別: バグ
- 場所: app/lib/widgets/game_overlays.dart:135-142, app/lib/widgets/evolution_overlay.dart:152-163
- 問題: `GameEndOverlay` の result に `textAlign` も横パディングも無く、折り返すと画面左端から2行になる。進化リビールは `SizedBox(height: 36)` に fontSize 24 の Text を入れており、折り返すと2行目が切れる。
- 根拠: 実フォントでの実測: 「ざんねん! また ちょうせんしてね」は幅394pxで、幅393以下の端末で2行・左寄せ。「もじゃもじゃまる に しんかした!!」は幅372pxで、幅360以下で「しんかした!!」の行が欠ける。同ファイルの `GameOverOverlay` には `textAlign: center` がある。
- 提案: result に `textAlign: TextAlign.center` と `_OverlayScrim` の横パディングを付ける。進化文言は `FittedBox(scaleDown)` で1行に収める。
- ステータス: 対応済み(結果文は中央寄せ+左右24の余白。進化文言は1行のまま縮めて収める。幅320のテストを追加 — 進化文言は修正前に必要高さ68 > 枠36 を確認)

## 98. おえかきで「少し押してからなぞる」と操作が二重に積まれる
- 重大度: 低
- 種別: バグ
- 場所: app/lib/screens/paint_screen.dart:510-515
- 問題: `onPanStart` と `onTapDown` の両方が `_onPanStart` を呼ぶ。指を置いて約100ms以上たってから動かすと両方が発火し、同じ位置に op が2つ入る(ふで: 点が「もどす」1回で残る/スタンプ: 2個重なる/バケツ: undo 世代を1つ無駄にする)。
- 根拠: 使い捨て widget test: 200ms 押してからドラッグ→「もどす」1回→保存画像の始点アルファが 255。すぐドラッグした対照は 0。
- 提案: `onTapDown` をやめて `onTapUp` で単発の点・スタンプ・バケツを処理する。
- ステータス: 対応済み(`onTapDown` を `onTapUp` に変更。押してからなぞる→もどす1回で消えること、単発タップで点が残ることをテストで固定)

## 99. なぞってかこう: 指を離して描き直すと、前の線の終点と直線でつながる
- 重大度: 低
- 種別: バグ
- 場所: app/lib/screens/trace_screen.dart:107-112, 174-178
- 問題: ストロークの区切りを持たず、全点を1本の Path で `lineTo` している。2画で描くと画の間に余計な直線が引かれる(採点は点集合なので影響なし)。
- 根拠: コードを読んで確認: onPanStart が同じ `_strokePoints` に追加し、描画は first から順に lineTo。
- 提案: `List<List<Offset>>` にして onPanStart で新しい画を始め、`traceCoverage` には平坦化して渡す。
- ステータス: 対応済み(画ごとの点列で持ち、`traceStrokesPath` が画ごとに別の輪郭を作る。輪郭数のユニットテストを追加 — 新設関数のテストなので「修正前に失敗」は確認できていない)

## 100. 背景を変えても、ホームの空グラデーションだけ古いまま残る
- 重大度: 低
- 種別: バグ
- 場所: app/lib/screens/home_screen.dart:567-576
- 問題: `bg` を `ListenableBuilder` の外で読んでいる。飾り(bgDecor)は builder 内なので即時に変わるが、グラデーションは State の再ビルドまで変わらず、おみせで背景を選ぶとモーダルの後ろが「新しい飾り+古い空」になる。
- 根拠: 使い捨て widget test: ダイアログ表示中に背景変更→グラデーションは旧色のまま、閉じると更新(`ModalRoute.of(context)` 依存による偶然の再ビルド)。
- 提案: グラデーションの Container を `ListenableBuilder` の内側へ移す。
- ステータス: 対応済み(グラデーションを ListenableBuilder の内側へ移動。背景変更の直後に色が変わるテストを追加)

## 101. 「ひとりごと」が、ホームが隠れている間や操作の最中にも鳴る
- 重大度: 低
- 種別: バグ
- 場所: app/lib/screens/home_screen.dart:156-171(`_scheduleIdleChatter`)
- 問題: 発火条件が `mounted` のみで、ミニゲーム中・おえかき中も20〜32秒ごとに `playBabble` が鳴る。操作でタイマーをリセットしないため、なでている最中にも「ひまだな〜」が出て表示中のセリフを上書きする。仕様は「放置中、20〜32秒ごと」。
- 根拠: コードを読んで確認。docs/game-design.md:72。
- 提案: 発火時に `isCurrent` を確認し、タップや各ボタン操作で `_scheduleIdleChatter()` を呼び直す。
- ステータス: 対応済み(ホームが最前面のときだけ鳴く。ホームへのタッチでタイマーを数え直す。テスト2件を追加、docs/game-design.md を更新)

## 102. サイモンの連続タップでパッド点灯が早く消える/リズムタッチの終了待ちに「じゅんび…」が出る
- 重大度: 低
- 種別: バグ
- 場所: app/lib/screens/simon_screen.dart:89-90, app/lib/screens/rhythm_screen.dart:68-74, 122-124
- 問題: サイモンの消灯タイマーが「どのタップの分か」を見ず、A の150ms後に B を押すと B の点灯が70msで消える。リズムタッチの `_finish()` は `_Phase.ready` を使い回し、最後のビートの後500msに開始前の文言が出る。どちらも表示のみの不具合。
- 根拠: コードを読んで確認: `_after(220, () => setState(() => _lit = null))`、`_phase == _Phase.ready ? 'じゅんび…'`。
- 提案: サイモンは `if (_lit == pad) _lit = null`。リズムは終了待ち用の phase を足すか `_game.finished` で文言を出し分ける。
- ステータス: 対応済み(サイモンは自分が点けたパッドだけ消灯。リズムは finishing フェーズを追加し、終了待ちの文言を「おしまい!」に — この文言は新規なので要確認。テスト2件を追加)

## 103. ホーム BGM(曲1)のループ長が拍グリッドより 210ms 短い
- 重大度: 低
- 種別: バグ
- 場所: app/lib/audio/sound_synth.dart:732-737(`_render`), 557
- 問題: WAV の長さは「最後に鳴る音の終わり+0.03秒」。`_song` は各音を拍の0.9倍で切り、bgm は末尾が休符なので、ループの継ぎ目が1/3拍ほど前に詰まる。
- 根拠: `durationFor` の実測と拍数×拍長の比較: bgm 18990ms 対 19200ms(−210ms)、bgm3 −50ms、他は±10ms以内。
- 提案: `_song` がループ長を返し、`_render` に最小長として渡す。長さのテストを追加する。
- ステータス: 対応済み(`_song` が無音の1音を置いてループ長を拍グリッドに揃える。bgm が 19200ms になるテストを追加 — 修正前は 18990ms。他の `_song` 製の曲も数十ms長くなる)

## 104. アーケード3ゲームは 0 コインでも「🎉 +0 コイン げっと!/やったー!」を出す(#73 の適用漏れ)。報酬ゼロ終了でも xp・happy・ジングルが付く
- 重大度: 低
- 種別: 設計
- 場所: app/lib/screens/timed_arcade_game.dart:75-76, app/lib/logic/game_controller.dart:167-179
- 問題: docs/frontend.md は「報酬ゼロで終わりうるゲームは `GameEndOverlay.reward` を使う」と定めたが、キャッチ/ふうせん/もぐらは無タップで0になり得るのに通常コンストラクタのまま。また `finishMinigame(0)` は「ざんねん!」表示でも報酬ジングルを鳴らし happy+12・xp+10 を与える(ぴかっとタッチでフライング5回を繰り返すと約5秒ごとに xp を稼げる)。
- 根拠: コードを読んで確認。仕様は「クリアで」(docs/game-design.md:143)で、0報酬終了を含むかは書かれていない。
- 提案: 画面は `GameEndOverlay.reward(reward: gameScore, …)` に置換し0点終了のテストを足す(挙動保存: >0 の文言は同一)。0報酬時の xp・happy・ジングルは仕様を決める(要判断)。
- ステータス: 対応済み(アーケード3ゲームを `GameEndOverlay.reward` に置換。`finishMinigame` は 0 コイン以下なら happy・xp・ジングルを付けない。仕様は game-design.md §5 に追記)

## 105. リズムタッチは4パッド同時連打で必ず満点になる。判定幅の記述「±150ms」も実装と違う
- 重大度: 低
- 種別: 設計
- 場所: app/lib/logic/minigames.dart:1198-1205, docs/game-design.md:236-237
- 問題: `wrongPad` はビートを消費せずペナルティも無いので、毎ビート全パッドを叩けば 20/20(=bigScoreCoins、勝利曲つき)になる。コンストラクタには置きっぱなし連打対策があり意図と矛盾して見える。doc コメントと §5 の「±150ms」は、実装では `msSinceLit <= 150`(光った後の片側のみ)。
- 根拠: コードを読んで確認。使い捨てテストで各ビートに pad 0〜3 を全部 tap して `reward=20`。仕様「まちがいタッチはノーカウント」には沿っている。
- 提案: 誤パッドでそのビートを消費するか、抜け道を許容する旨を §5 に書く(要判断)。「±150ms」は「光ってから150ms以内」に直す。
- ステータス: 対応済み(1ビートで受け付けるのは最初の1タッチだけにし、ちがうパッドはそのビートのミスにした。「光ってから150ms以内」は §5 に明記)

## 106. 時間採点の3画面が `Stopwatch()` を直接持ち、テストから時間分岐に届かない
- 重大度: 低
- 種別: 設計
- 場所: app/lib/screens/rhythm_screen.dart:38, pika_screen.dart:32, order_screen.dart:28
- 問題: `Stopwatch` は widget test の仮想時間に従わず経過が常に約0msになる。リズムの `RhythmTap.hit`、ぴかっとの +2/+1、じゅんばんの 10/6 コインの各分岐が未到達で、既存テストの「+15 コイン」「+16 コイン」は実時間が短いことに依存している。
- 根拠: lcov で rhythm_screen.dart の hit 分岐が0ヒット。compare_pika_screens_test.dart:53-72 はテスト自身が「タップ反応が数ms」と注記。
- 提案: 経過時間の取得元を注入可能にする(3箇所目なので共通化)。そのうえで各分岐を決定的にテストする。
- ステータス: 対応済み(3画面に `stopwatch:` の注入口を足し、テスト用の `FakeStopwatch`(test/helpers.dart)で、リズムの hit / perfect、ぴかっとの +2 / +1、じゅんばんの 10 / 6 コインの各分岐を決定的にテストした)

## 107. レイヤー依存がドキュメントの宣言と食い違っている
- 重大度: 低
- 種別: 設計
- 場所: app/lib/models/game_state.dart:4-6, app/lib/logic/game_controller.dart:6-11, app/lib/logic/trace_game.dart:6, app/lib/logic/creature_motion.dart:7, docs/frontend.md:41-56
- 問題: frontend.md は「models = 純Dart・Flutter非依存、依存方向 models ← logic」と書くが、models は data(species / items / backgrounds)を import し、data は `dart:ui` の Color を使う。GameController は具象の SaveStore(shared_preferences)と SfxPlayer(audioplayers)を直接 import する。logic の trace_game / creature_motion は `dart:ui` の Path / Offset に依存する。
- 根拠: 各ファイルの import 行を確認。CLAUDE.md は「内側の層にポートを定義しインフラ層で実装する」。
- 提案: 最小なら frontend.md を実態(マスタは data、`dart:ui` の値型は許容)に合わせる。厳密にやるならマスタ色を int にして models 側へ寄せ、SaveStore / Sfx の抽象を logic に置く(要判断)。
- ステータス: 対応済み(最小案を採用: docs/frontend.md の層の説明を実態に合わせ、決まりを3つに絞って `app/test/layer_rules_test.dart` で import を検査するようにした。SaveStore / SfxPlayer の抽象化は行わない — 利用箇所が1つずつで、テストは既存の差し替え口で足りるため)

## 108. `docs/frontend.md` の画面規約に合っていない実装が残っている(Timer 直生成・RoundProgressDots・ChoiceCard)
- 重大度: 低
- 種別: 設計
- 場所: app/lib/screens/home_screen.dart:158, 294, app/lib/screens/rhythm_screen.dart:114-118, app/lib/screens/order_screen.dart:107, word_build_screen.dart:126, stroop_screen.dart:97
- 問題: 「画面で Timer を直接 new しない」に対しホームの `_idleTimer` / `_hintTimer` が一発 Timer を直接生成(張り直しが必要で `later()` では書けない)。「新しいミニゲーム画面でも RoundProgressDots を必ず使う」に対しリズムタッチは StatPill で代替。「独自の Material+InkWell を書かず ChoiceCard を使う」に対し order / word_build / stroop が自前実装(#70 の対象外だった)。
- 根拠: 規約(docs/frontend.md)と該当行を突き合わせて確認。
- 提案: `later` がキャンセル可能なハンドルを返すようにするか規約に例外を書く。RoundProgressDots の規約は「ラウンド制の画面」に限定するか使う。`ChoiceCard` に color 引数を足して3画面を置換する。
- ステータス: 対応済み(`later` が取り消し用のハンドルを返し `cancelLater` で取り消せるようにして、ホームの2つの一発 Timer を置換。`ChoiceCard` に color / shadowColor を足して order / word_build / stroop を置換。RoundProgressDots の規約は「10ラウンド以下のラウンド制」に限定し、リズムタッチの StatPill を許容と明記)

## 109. なぞってかこうだけセッション進行のルールが画面にあり、形キーが文字列で未知キーは黙って「まる」になる
- 重大度: 低
- 種別: 設計
- 場所: app/lib/screens/trace_screen.dart:29-66, app/lib/logic/trace_game.dart:15, 57, 63
- 問題: 形の抽選・星とコインの累積・終了判定が State にあり(他の19ゲームは logic の Game クラス)、widget を通さないと検証できない。`traceShapePath(String key)` は `default: // circle` が typo や追加漏れを吸収し、網羅性チェックが効かない。
- 根拠: コードを読んで確認。logic/trace_game.dart は関数だけでセッション状態を持たない。
- 提案: `TraceSession`(shapes / judge / coins / finished)を logic に切り出し、形は `enum TraceShape`+網羅的 switch にする。
- ステータス: 対応済み(`TraceSession` を logic/trace_game.dart に切り出し、形を `enum TraceShape`+網羅的 switch にした。画面は入力と表示だけを持つ。セッションの単体テストを追加)

## 110. コードと矛盾する doc コメント・仕様書の記述(細かいもの)
- 重大度: 低
- 種別: リファクタ
- 場所: app/lib/data/species.dart:8, app/lib/logic/game_controller.dart:105, app/lib/logic/minigames.dart:9-11, app/lib/widgets/creature_bodies.dart:11, docs/game-design.md:19-20, 210, 248, 315
- 問題: species.dart: names の説明が4段階のまま(実データは5要素)。game_controller: 「下部30%タップ or 6% で💨」だが下部でも確率25%。minigames.dart: ミス制対象の列挙にもじさがし/ペアもじ/ことばづくりが無い。creature_bodies: 「stage3=0.5」だが実装は0.7。game-design.md: 「species index (0-14)」「collection[15]」(実際16種)、ぴったりストップ「往復/秒」(実装は片道/秒)、「ごはん/あそぶは3列グリッド」(ごはんは2列)、デフォルト背景の例「ろぼっち→ゆき」(実装はうちゅう)。§2 の状態表に bgmTrack / nickname / bg / ownedBg / kingSparkle / unlockedStamps / roster が無い。
- 根拠: 各記述を該当コードと突き合わせて確認。
- 提案: すべてコード側に合わせて修正する。
- ステータス: 対応済み(doc コメント4箇所と docs/game-design.md の6箇所をコードに合わせて修正。§2 の状態表に不足していたフィールドも追記)

## 111. 過去の修正 #33・#60 が widgets と main.dart に届いていない
- 重大度: 低
- 種別: リファクタ
- 場所: app/lib/widgets/creature_view.dart:85, 91, app/lib/main.dart:53
- 問題: #33 は screens の2箇所だけ `secretSpeciesIndex` にしたが、creature_view.dart の金のたまご判定は生の `species == 3` のまま。#60 の `accentGreen` も `colorSchemeSeed: const Color(0xFF34C98E)` に残っている。
- 根拠: grep で確認。
- 提案: それぞれ定数に置き換える。
- ステータス: 対応済み(creature_view.dart は `secretSpeciesIndex`、main.dart は `accentGreen` に置換)

## 112. デッドコード(`goldColor` / `RoundProgressDots.color` / `Food.desc`)
- 重大度: 低
- 種別: リファクタ
- 場所: app/lib/widgets/ui_kit.dart:12, app/lib/widgets/game_overlays.dart:330, app/lib/data/foods.dart:8
- 問題: `goldColor` は定義のみ。`RoundProgressDots.color` は全呼び出しで既定値。`Food.desc` は14件の文言がどこにも表示されない(#57 と同型。プロトタイプは表示していた)。
- 根拠: grep で参照0件を確認。
- 提案: 上2つは削除する。`desc` は表示するか削除するかを決める。
- ステータス: 対応済み(範囲縮小: `goldColor` と `RoundProgressDots.color` を削除。`Food.desc` は表示するか削除するかの判断が要るため未着手)

## 113. 結果文言・説明テキスト・UI 色の重複(三度目の法則超え)
- 重大度: 低
- 種別: リファクタ
- 場所: app/lib/screens/puzzle_screen.dart:98, compare/count/kata_match/math/stroop_screen.dart:46, app/lib/widgets/book_sheet.dart:110-152, 280-285, 325-330, app/lib/widgets/stat_meter.dart:32, code_dialog.dart:78, 102, 116 ほか
- 問題: `'ぜんぶ せいかい! +${_game.reward} コイン!'` が6画面で一字一句同じ。ヘッダ下の説明行(SizedBox+w800・ink2Color の Text)が12画面で同型。`RoundProgressDots(size: 10, trackColor: Color(0xFFD9DEEA))` の同じ上書きが3画面。book_sheet の説明文 TextStyle が同一ファイルに3回、たまごボタンは `BigActionButton` の手書き再実装。UI の枠・影の色(`0xFFEEF0F7` = fieldGray と同値、`0x1F3A3F52` 約10回、`0xFFE3E6F0` 4回、`0xFFEAFAF1` 6回)がトークンを通っていない。
- 根拠: grep と該当箇所の引数比較で確認。描画・パレットの色ではなく UI の枠・影なので、過去の「色データは据え置き」の決定の対象外と判断。
- 提案: `buildRoundGuessOverlays` の result に既定値を持たせる。説明文は ui_kit の部品にし、たまごボタンは BigActionButton に置換する。`shadowInk` / `borderGray` / `ownedTint` を ui_kit に追加する。
- ステータス: 対応済み(範囲縮小: 「ぜんぶ せいかい!」は `buildRoundGuessOverlays` の既定値にして6画面から削除。UI 色は `shadowInk` / `borderGray` / `ownedTint` / `fieldGray` に置換。説明行12画面・進捗ドットの上書き3画面・book_sheet の説明文とたまごボタンは、まとめると見た目が変わるため未着手)

## 114. テストコードの品質(名前と中身の矛盾・弱いアサート・足場の重複・型検査の回避・実時間 sleep)
- 重大度: 低
- 種別: リファクタ
- 場所: app/test/minigame_screens_test.dart:69, polish_test.dart:251, collection_flows_test.dart:22, minigames_test.dart:145, paint_undo_preview_test.dart:101-107, widget_test.dart:18, game_state_test.dart:437, game_over_screens_test.dart:27-36, sfx_player_test.dart:111, 129
- 問題: テスト名 `pays 12 coins`(検証値は +20)、`renders five tracks`(実際は7曲で2曲は未検証)など名前・コメントが旧仕様のまま。「落ちなければOK」や `find.textContaining('10')`、非null型への `isNotNull` など何も検証しないアサートがある。「できた!」→pattern ポーリング(7回)、FlutterMemoryAllocations の定型(4回)、画面サイズ設定(4回)などが helpers.dart を使わず重複。`runtimeType.toString()` と `as dynamic` で公開クラス ShapePainter の型検査を回避。sfx_player_test は実時間 sleep で計1.6秒待つ。ペアさがしの不一致→伏せる経路、ことばづくりのゲームオーバー、サイモン全クリアなども未検証。
- 根拠: 該当行を読んで確認。`pumpAndSettle` の使用は0件(規約どおり)。
- 提案: 名前・コメントを現行仕様に合わせ、肯定的なアサートに置き換える。`savePaintAndWait` / `trackLive<T>` / `useScreen` などを helpers.dart に抽出し、sfx は fakeAsync にする。
- ステータス: 対応済み(範囲縮小: テスト名・コメント4箇所、何も検証しないアサート3箇所、ShapePainter の dynamic、sfx の実時間 sleep を修正。足場の重複抽出と、未検証分岐(ペアさがしの不一致、ことばづくりのゲームオーバー、サイモン全クリア)のテスト追加は未着手)

## 115. CI: アクションが可動タグ参照のみで、Pages デプロイに concurrency が無い
- 重大度: 低
- 種別: 設計
- 場所: .github/workflows/ci.yml:27, 46, 60-72, 84
- 問題: 第三者アクション `subosito/flutter-action@v2` が、署名鍵(jks / key.properties)を書き出す build-android ジョブで可動タグ参照。Pages デプロイに `concurrency` が無く、連続 push で古い実行が後から完了すると古いビルドが公開され得る。
- 根拠: ci.yml の全 `uses:` を確認、`grep concurrency` 0件。権限のジョブ限定・environment・`--base-href /mokomon/`・PR での format/analyze/test 実行は妥当と確認。
- 提案: 少なくとも第三者アクションはコミット SHA で固定する。`concurrency: { group: pages, cancel-in-progress: false }` を追加する。
- ステータス: 対応済み(`subosito/flutter-action` を v2.24.0 のコミット SHA で固定し、deploy-web に `concurrency: pages` を追加。方針は docs/ci.md に追記)

## 116. 生成アイコン(iOS 1024px)にアルファチャンネルがあり、Android は旧式アイコンのみ
- 重大度: 低
- 種別: 設計
- 場所: app/tool/gen_icons.sh, app/test/render_app_icon_test.dart:62, docs/store-release.md:49
- 問題: App Store Connect はアルファ付きの1024pxアイコンを受け付けない。Android は `mipmap-anydpi-v26`(adaptive icon)が無く、Android 8以降では旧式アイコンが縮小されて枠に入る。store-release.md はアイコンを完了扱いにしている。
- 根拠: `sips -g hasAlpha` で 1024px アイコンが `hasAlpha: yes`。android/app/src/main/res に mipmap-anydpi-v26 無し。
- 提案: 生成時にアルファを落とし、adaptive icon(foreground / background)も生成する。ストア提出前の対応でよい。
- ステータス: 対応済み(元絵をアルファなしの RGB PNG で書き出すようにし、Android の adaptive icon(背景・前景の2レイヤーと mipmap-anydpi-v26/ic_launcher.xml)を生成に追加。全アイコンを再生成)

## 117. その他ドキュメントの古い記述(store-release.md・CLAUDE.md の成果物・README 構成図)
- 重大度: 低
- 種別: リファクタ
- 場所: docs/store-release.md:5, 44, CLAUDE.md:122-133, README.md:10-13, docs/ai-workflow.md:7, 51-54
- 問題: store-release.md は「合成音は wav 化して assets に」「Flutter 移植(推定1〜2か月)」のまま(実行時合成で実装済み)。CLAUDE.md は docs/project-overview.md / domain.md / architecture.md を成果物として挙げ「無ければ先に作成」とするが3つとも存在しない。README の構成図に ci.md / tech-stack.md が無い。ai-workflow.md は「Unknown stack」で番号が 1,2,3,5。
- 根拠: 各ファイルの存在と記述を確認。CLAUDE.md と ai-workflow.md は agent-ready の生成物。
- 提案: store-release.md と README を現状に合わせる。存在しない成果物は作るか「該当なし」と明記する。生成物は `npx agent-ready update` で直す。
- ステータス: 対応済み(範囲縮小: store-release.md と README の構成図を修正。CLAUDE.md が挙げる存在しない成果物と ai-workflow.md は agent-ready の生成物のため未着手)

## 118. 描画ホットパスの再計算(スタンプの TextPainter・体形パスの合成)— 計測上は小さい
- 重大度: 低
- 種別: 設計
- 場所: app/lib/screens/paint_screen.dart:767-774, app/lib/screens/trace_screen.dart:169, app/lib/widgets/creature_painter.dart:77-79, app/lib/widgets/creature_bodies.dart:146
- 問題: おえかきはスタンプ1個ごとに毎フレーム `TextPainter(...)..layout()` を作り dispose しない(キャンバスとプレビューの両方から呼ばれる)。なぞってかこうは paint のたびに `traceTargets(count: 60)` を再計算する。`bodySpecFor` は毎フレーム `Path.combine` を最大17回やり直し、lib 全体に `RepaintBoundary` が無い。
- 根拠: bodySpecFor はホスト機 JIT で計測: 最重の種族で1回 213µs(1フレーム16.6ms に対して小)。TextPainter 側は未計測。低スペック Android の実測は無し。
- 提案: 今すぐの対応は不要。問題が出たら計測のうえ、絵文字ごとの TextPainter キャッシュ、`(species, stage, equipHead)` のメモ化、`RepaintBoundary` を検討する。
- ステータス: 見送り(指摘の提案どおり、今は対応しない。計測上のコストが小さいため。カクつきが出たら計測のうえで再検討する)

## 未確認メモ(2026-12-01、指摘には数えない)

再現・裏取りができなかった疑い。対応する場合は先に再現を試みる。

- `continueGame()`(app/lib/screens/mistake_game_over.dart:27)に `if (!gameOver) return` が無く、同一フレームに2タップ届けば「つづける」を二重に払う可能性がある。
- おえかきの `_clear()` / `_onPanStart()` は `_filling` だけ見て `_saving` を見ないため、保存の await 中(数十ms)に全消しすると消したはずの絵が保存され得る。
- `_commit()` は操作ごとに名簿の全個体の base64 模様を含む全状態を jsonEncode する。名簿が増えると重くなり得る(未計測)。
- `loadCode` は名簿に触れない。既存端末で復元すると名簿は残り現在の子だけ置き換わる。docs/game-design.md §12 の「復元時はリセット」が名簿まで指すのか不明。
- あいことばのビット列に負数を入れると全ずかん・全アイテム解放になる(チェックサムは自作可能なのでチート対策は元々スコープ外と判断)。
- 高さの低い Web ビューポート(約550px)ではペアさがしの最下段が約30px切れる計算になる(実機未確認)。
- `collection_flows_test.dart:412` と `minigame_screens_test.dart:77, 79` の `warnIfMissed: false` は、タップが届いていなくても通る構造の可能性がある。
