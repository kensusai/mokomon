# ストア公開ガイド

## ロードマップ

1. **Flutter移植** — 完了。`docs/game-design.md` を正として全機能を移植済み(実装の詳細は `docs/frontend.md` / `docs/tech-stack.md`)
2. **クローズドテスト** — TestFlight (iOS) / Internal testing (Google Play) で家族・友人配布
3. **ストア申請** — 子ども向けカテゴリ要件を満たして審査へ
4. **リリース後** — 計測を見ながらコンテンツ追加(種族・ミニゲーム・きせかえ)

## アカウント・費用

- Apple Developer Program: $99/年
- Google Play Developer: $25(買い切り)
- 屋号/個人名がストアに公開される点に注意(法人でなくてもOK)

## 子ども向けカテゴリの要点(申請前に必ず最新の公式ガイドラインを確認)

### 共通
- 広告SDK・トラッキングは原則NG(入れるなら子ども向け認証済みネットワークのみ)
- 外部リンク・課金・SNS共有は「ペアレンタルゲート」(大人しか解けない操作)の背後に置く
- 個人情報収集は最小限に。COPPA(米)/各国法令の対象になる

### Apple (Kids Category)
- App Store Review Guidelines 1.3 / 5.1.4 を確認
- サードパーティ広告・分析の制限が厳しい。完全買い切り or IAPが素直

### Google Play (Families Policy)
- 「ファミリー ポリシー」への同意と対象年齢層の申告が必要
- Teacher Approved プログラムに通ると露出が大幅に増える

## 収益化プラン(推奨順)

1. **買い切り(¥300〜500)** — 規約的に最も安全。親も判断しやすい
2. **無料+追加パックIAP** — 「新しいいきもの5種+ミニゲーム2種」パック等。ペアレンタルゲート必須
3. 広告は子ども向けでは制約が多く単価も低いため非推奨

## Flutter移植の技術メモ

- キャラ描画: SVGパスをそのまま `Path.cubicTo` に移植(prototype の座標系は 300x300)
- 進化カットシーン: `AnimationController` + `CustomPaint`。シルエットは `ColorFilter`
- ミニゲーム: ゲームループは `Ticker`。物理は自前(プロトタイプ準拠)。凝るなら Flame 導入
- お絵かき: `CustomPaint` + `Path` クリップ、レイヤーは `ui.Image` に焼き込み
- 保存: `shared_preferences`(あいことば機能もそのまま移植 → 機種変更対応)
- 音: `audioplayers` で再生。音源は実行時にWAV合成するのでアセットは持たない(`app/lib/audio/`、理由は `docs/tech-stack.md`)
- 画面固定: 縦向きロック、`SafeArea` 対応

## 申請チェックリスト

- [x] アプリアイコン(1024px・アルファなし。Android は adaptive icon つき。`app/tool/gen_icons.sh` で全プラットフォーム分を生成済み、docs/frontend.md 参照)
- [ ] スクリーンショット(6.7"/5.5"/iPad, Android各種)
- [ ] リポジトリの LICENSE を決める(未決。フォントの OFL 文面は `LicenseRegistry` に登録済みで配布物に入る — `app/lib/main.dart` の `registerBundledLicenses`)
- [ ] アプリ内からライセンス一覧(`showLicensePage`)を開ける導線を、ペアレンタルゲートの背後に置く
- [ ] プライバシーポリシーURL(収集なしでも必須)
- [ ] 年齢レーティング質問票(IARC / Apple)
- [ ] クラッシュゼロ確認(古めの実機でも)
- [ ] 音量・ミュートの動作、バックグラウンド復帰の状態保持
- [ ] オフライン完全動作(このゲームは通信不要=強み)
