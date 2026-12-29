import 'package:material_ui/material_ui.dart';

import '../data/app_info.dart';
import '../widgets/minigame_scaffold.dart';
import '../widgets/ui_kit.dart';

/// おとなのかたへ(docs/game-design.md §18)。おとなの確認を通った先の画面。
/// アプリの版、データの扱い、プライバシーポリシー、ライセンスをまとめる。
///
/// 外部のページは開かない(ブラウザを開く依存を足さない・こどもを外へ出さない)。
/// アドレスは選んでコピーできる文字で出す。
class ParentsScreen extends StatelessWidget {
  const ParentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return MinigameScaffold(
      title: 'おとなのかたへ',
      topColor: const Color(0xFFEFF3FA),
      bottomColor: const Color(0xFFFFFFFF),
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(top: 10, bottom: 20),
            children: [
              const _Section(
                title: 'このアプリについて',
                body: 'もこもん 〜ふしぎないきもの〜\nバージョン $appVersion',
              ),
              const _Section(
                title: 'データの扱い',
                body:
                    '・広告・アクセス解析・課金はありません。\n'
                    '・アプリ版(Android / iOS)は通信をしません。ブラウザ版は、表示に必要な'
                    'ファイルとフォントを配信元(GitHub・Google)から読み込みます。\n'
                    '・あそんだ記録(いきもの、コイン、おえかき、ぬりえ、バッジなど)は、'
                    'この端末の中だけに保存されます。外部には送りません。\n'
                    '・「あいことば」は、いきものの状態を文字にしたものです。'
                    '別の端末で入力すると続きから遊べます(おえかき・ぬりえ・バッジは引き継がれません)。\n'
                    '・アプリを削除すると、保存した記録も消えます。',
              ),
              const _Section(
                title: 'プライバシーポリシー',
                body: '全文は次のページにあります。\n$privacyPolicyUrl',
              ),
              const _Section(
                title: 'お問い合わせ',
                body: '不具合やご意見は、次のページからお知らせください。\n$supportUrl',
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: ModalCloseButton(
                  label: 'ライセンスを みる',
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: 'もこもん',
                    applicationVersion: appVersion,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final String body;
  const _Section({required this.title, required this.body});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: borderGray, width: 2),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: inkColor,
          ),
        ),
        const SizedBox(height: 6),
        SelectableText(
          body,
          style: const TextStyle(
            fontSize: 13,
            height: 1.7,
            fontWeight: FontWeight.w700,
            color: ink2Color,
          ),
        ),
      ],
    ),
  );
}
