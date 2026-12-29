# AGENTS.md

OpenAI Codex をはじめ、`AGENTS.md` を読み取るAIコーディングエージェント向けのガイドです。

## プロジェクト概要

**mokomon** — 6〜7歳向けいきもの育成ゲーム。Flutter / Dart のアプリ本体は `app/`。仕様の正は `docs/game-design.md` と `prototype/mokomon.html`。

## 設計の決まり(docs/frontend.md・docs/game-design.md の要約)

- 依存方向: `models` ← `logic` ← `screens` / `widgets`。`models` は Flutter・プラグインを import しない(永続化は `data/save_store.dart`)。
- 状態の変更は `GameController`(`logic/game_controller.dart`)を通す。
- 種族・きせかえ・背景のマスタは末尾にだけ追加する(あいことばとセーブの互換のため)。
- 進化に関わる数値(xp・しきい値)は UI に出さない。
- 見た目の正は `prototype/mokomon.html`。差分が出るときは黙って寄せず、報告する。

## 実装ルール

- 再利用可能なタスク手順書は `skills/` にあります。該当する SKILL.md があれば従ってください。
- 作業中に気づいた範囲外の問題(別のバグ・重複・古いパターン)は、その場で直さず `docs/review-findings.md` に追記する(`skills/codebase-review/SKILL.md` の手順がこの一覧を読んで1件ずつ解消するため。形式は同スキルの「指摘一覧の形式」)。
- 秘密情報はコミットしない(履歴に残ると取り消せない)。lockファイルは手で編集しない(パッケージマネージャが上書きする)。テストや Lint の失敗は無効化せず原因を直す(無効化すると問題が見えないまま残る)。
- **このリポジトリを古いまま放置しない。** `docs/plans/modernize/PLAN.md` があればそれに従って最新化タスクを1つずつ消化する。無い場合、EOL間近のランタイムや大きく遅れた依存に気づいたら最新化のプラン作成を提案する。更新は必ず検証とセットで、メジャー更新は切り戻せる単位で行う。

## 開発ワークフロー

このプロジェクトでは、以下の順序で開発を進めます。

1. **技術選定** — 言語・フレームワーク・DB等の選定理由と不採用案を docs/tech-stack.md に明文化する(手順: `skills/tech-selection/SKILL.md` / 成果物: `docs/tech-stack.md`)
2. **CI構築** — lint・テスト・ビルドを自動実行するCIパイプラインを構築し、方針を docs/ci.md に整理する(手順: `skills/ci-construction/SKILL.md` / 成果物: `docs/ci.md`)
3. **フロントエンド開発** — 画面設計・コンポーネント・state管理・a11yなどフロントエンド実装ルールに沿って開発する(手順: `skills/frontend-development/SKILL.md` / 成果物: `docs/frontend.md`)

実装に着手する前に、該当フェーズの docs と `skills/` の手順書を確認してください(前のフェーズで決めたことが実装の前提になります)。成果物ドキュメントが存在しない場合は、該当フェーズの SKILL.md に従って先に作成してください。

## テスト

```bash
cd app && flutter test
```

- ロジック(GameState/GameController/minigames)はテストファースト。UIフローは widget test で固定
- widget test では `pumpAndSettle` を使わない(常時アニメーションがあるため)。固定時間の `pump` を使う

## 開発コマンド

```bash
cd app
flutter pub get       # 依存取得
flutter run           # 起動(-d macos / -d chrome / -d iphone(シミュレータ) / 実機)
flutter analyze       # 静的解析
```

変更を終える前に、CI と同じ3つを通す: `dart format --output=none --set-exit-if-changed .` / `flutter analyze` / `flutter test`。
