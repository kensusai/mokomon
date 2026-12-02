# もこもん Flutter版

Flutter アプリ本体。プラットフォームファイル(android / ios / macos / web)はコミット済みなので `flutter create` は不要。

```bash
flutter pub get
flutter run        # -d macos / -d chrome / -d iphone(シミュレータ) / 実機
flutter analyze && flutter test
```

- 仕様の正: [`../docs/game-design.md`](../docs/game-design.md)
- 層構成・共通部品・実装ルール: [`../docs/frontend.md`](../docs/frontend.md)
- CI・配布・iOS の動作確認: [`../docs/ci.md`](../docs/ci.md)

ディレクトリ構成や種族・ゲームの数はここには書かない(コードと `docs/` を正とし、二重管理で古くなるのを避ける)。
