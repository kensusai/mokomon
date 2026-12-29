# 技術選定

実装済みの選定を記録する(選定プロセスの詳細は各節)。

## アプリ本体

| 項目 | 選定 | 理由 | 不採用案 |
|---|---|---|---|
| フレームワーク | Flutter / Dart (SDK ^3.8.0) | 検証済みHTMLプロトタイプを単一コードベースで iOS/Android/Web に展開できる。子ども向けのリッチな描画・アニメーションが CustomPainter で実装しやすい | React Native(SVG描画の移植コスト大)、ネイティブ2本(工数2倍) |
| 状態管理 | ChangeNotifier + ListenableBuilder(標準のみ) | 画面数が少なく単一の GameState で足りる。依存を増やさない(YAGNI) | riverpod / bloc(現規模では過剰) |
| UI 部品 | material_ui(Flutter 公式) | Material のウィジェット。Flutter 3.47 で本体から別パッケージに分かれ、`package:flutter/material.dart` は非推奨になった(公式の `dart fix --apply --code=migrate_design_widgets` で移行) | 本体内の旧 import(非推奨・いずれ削除) |
| 永続化 | shared_preferences | セーブデータはJSON1件のみ。プラットフォーム横断で最小 | sqlite / hive(構造化データが無い) |
| 効果音 | audioplayers + 実行時WAV合成(自作 SoundSynth) | プロトタイプが WebAudio 合成音のため、同じ波形をPCM合成すれば音源アセット不要 | 音源ファイル同梱(アセット管理・容量増) |
| 音の出し方 | Android は audioplayers の既定(メディア音量。マナーモードでも鳴る)。iPhone は `soloAmbient`(消音スイッチがオンなら鳴らさない) | ゲームの音は消音スイッチに従うのが iPhone の慣習で、親が扱いやすい。設定は `SfxPlayer.audioContext`、起動時に `configureAudioSession()` で適用 | audioplayers の既定 `playback`(消音スイッチを無視して鳴る) |
| フォント | M PLUS Rounded 1c(OFL・同梱) | プロトタイプ指定の丸ゴシック。ライセンス同梱で配布可 | google_fonts パッケージ(実行時DL・オフライン不可) |

## CI

| 項目 | 選定 | 理由 |
|---|---|---|
| CI基盤 | GitHub Actions | リポジトリのホストに合わせる。Flutter 公式アクションとキャッシュが揃っている。詳細は docs/ci.md |
