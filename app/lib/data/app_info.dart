/// アプリの情報(おとなのかたへ の画面とストアの申請で使う)。
library;

/// アプリの版。pubspec.yaml の version(+ より前)と同じにする
/// (test/parents_test.dart が確かめる)。
const appVersion = '2.0.0';

/// プライバシーポリシーの公開ページ(Web 版と一緒に GitHub Pages へ出る
/// `app/web/privacy.html`)。
const privacyPolicyUrl = 'https://kensusai.github.io/mokomon/privacy.html';

/// 問い合わせ先。個人の連絡先は公開せず、リポジトリの Issues を使う。
const supportUrl = 'https://github.com/kensusai/mokomon/issues';
