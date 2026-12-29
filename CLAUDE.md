# CLAUDE.md

このファイルは、Claude Code (claude.ai/code) がこのリポジトリで作業する際のガイドです。

## プロジェクト概要

**mokomon** — 6〜7歳向けいきもの育成ゲーム。HTMLプロトタイプ(`prototype/mokomon.html`)で検証済みの仕様を Flutter でストア版として実装する。仕様の正は `docs/game-design.md` とプロトタイプ。

## 設計の決まり(docs/frontend.md・docs/game-design.md の要約)

- 依存方向: `models` ← `logic` ← `screens` / `widgets`。`models` は Flutter・プラグインを import しない(永続化は `data/save_store.dart`)。
- 状態の変更は `GameController`(`logic/game_controller.dart`)を通す。
- 種族・きせかえ・背景のマスタは末尾にだけ追加する(あいことばとセーブの互換のため)。
- 進化に関わる数値(xp・しきい値)は UI に出さない。
- 見た目の正は `prototype/mokomon.html`。差分が出るときは黙って寄せず、報告する。

## 技術スタック

- Flutter / Dart(SDK ^3.8.0)。依存は `shared_preferences`(セーブ)と `audioplayers`(効果音)のみ
- 効果音は実行時にWAV合成(`app/lib/audio/`)、フォントは M PLUS Rounded 1c(`app/assets/fonts/`、OFL)

## ディレクトリ構成

- `app/` — Flutter アプリ本体(層構成は `docs/frontend.md` 参照: models=ドメイン / data=マスタ+永続化 / logic=ユースケース / screens・widgets=UI / audio=効果音)
- `docs/` — 設計書(game-design.md が仕様の正)
- `prototype/` — 検証済みHTMLプロトタイプ(仕様の原本)

## 開発コマンド

```bash
cd app
flutter pub get       # 依存取得
flutter run           # 起動(-d macos / -d chrome / -d iphone(シミュレータ) / 実機)
flutter analyze       # 静的解析
```

変更を終える前に、CI と同じ3つを通す: `dart format --output=none --set-exit-if-changed .` / `flutter analyze` / `flutter test`。

## テスト

```bash
cd app && flutter test
```

- ロジック(GameState/GameController/minigames)はテストファースト。UIフローは widget test で固定
- widget test では `pumpAndSettle` を使わない(常時アニメーションがあるため)。固定時間の `pump` を使う

## 開発ワークフロー

このプロジェクトでは、以下の順序で開発を進めます。

1. **技術選定** — 言語・フレームワーク・DB等の選定理由と不採用案を docs/tech-stack.md に明文化する(手順: `skills/tech-selection/SKILL.md` / 成果物: `docs/tech-stack.md`)
2. **CI構築** — lint・テスト・ビルドを自動実行するCIパイプラインを構築し、方針を docs/ci.md に整理する(手順: `skills/ci-construction/SKILL.md` / 成果物: `docs/ci.md`)
3. **フロントエンド開発** — 画面設計・コンポーネント・state管理・a11yなどフロントエンド実装ルールに沿って開発する(手順: `skills/frontend-development/SKILL.md` / 成果物: `docs/frontend.md`)

実装に着手する前に、該当フェーズの docs と `skills/` の手順書を確認してください(前のフェーズで決めたことが実装の前提になります)。成果物ドキュメントが存在しない場合は、該当フェーズの SKILL.md に従って先に作成してください。

## AIエージェントへの注意事項

- 再利用可能なタスク手順書は `skills/` にあります。該当する SKILL.md があれば従ってください。
- 作業中に気づいた範囲外の問題(別のバグ・重複・古いパターン)は、その場で直さず `docs/review-findings.md` に追記する(`skills/codebase-review/SKILL.md` の手順がこの一覧を読んで1件ずつ解消するため。形式は同スキルの「指摘一覧の形式」)。
- スラッシュコマンドは `.claude/commands/` にあります(`/guide`, `/review`, `/codebase-review`, `/test`)。コマンドの無いスキルは `.claude/skills/` の入口から使えます(`/refactor` など)。入口に迷ったら `/guide`。
- **このリポジトリを古いまま放置しない。** 依存ライブラリ・言語/ランタイムのバージョン・古いパターンの最新化は、`docs/plans/modernize/PLAN.md` があればそれに従って1タスクずつ進める。無い場合、EOL間近のランタイムや大きく遅れた依存に気づいたら最新化のプラン作成を提案する。更新は必ず検証とセットで行い、破壊的変更を含むメジャー更新は1つずつ切り戻せる単位で行う。

## 禁止事項

- 秘密情報・認証情報・`.env` ファイルはコミットしない(履歴に残ると取り消せない)。
- lockファイルと生成物は手で編集しない(次のインストールや生成で上書きされる)。パッケージマネージャやジェネレータ経由で更新する。
- テストや Lint の失敗は、無効化・スキップせず原因を直す(無効化すると問題が見えないまま残る)。ルール自体が不要だと考えるなら、理由を添えて提案する。
- 新しい依存を足すときは、必要な理由を示す(保守の負担と供給網のリスクが増えるため)。
