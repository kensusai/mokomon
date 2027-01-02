import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../logic/game_controller.dart';
import 'ui_kit.dart';

/// ミニゲーム1件の定義(docs/review-findings.md #69)。
/// 選択モーダルの表示(絵文字・名前・グラデ)と画面生成を1箇所で持ち、
/// キー文字列の二重管理(chooser の一覧と home の switch)をなくす。
/// 一覧の実体は screens/game_registry.dart。
class GameEntry {
  /// テスト・識別用のキー(保存はしない)。
  final String key;
  final String emoji;
  final String title;
  final List<Color> colors;

  /// このゲームの画面を作る。
  final Widget Function(GameController controller) build;

  /// えらぶ画面で どのタブに出すか。
  final GameGroup group;

  const GameEntry(
    this.key,
    this.emoji,
    this.title,
    this.colors,
    this.build, {
    this.group = GameGroup.play,
  });
}

/// えらぶ画面のタブ。29種を1まいに並べると小さい端末でスクロールが要るので、
/// 2つに分けた(docs/game-design.md §6「UI方針」)。「べんきょう」とは呼ばない。
enum GameGroup {
  /// はんしゃ・きおく・かんさつ など。
  play('🎮 あそび'),

  /// もじ・ことば・かず。
  study('✏️ もじ・かず');

  const GameGroup(this.label);
  final String label;
}

/// ミニゲーム選択モーダル。「あそび」「もじ・かず」の2つのタブに分けた
/// 3列グリッド(多いほうで6行)。
/// [games] には screens/game_registry.dart の一覧をそのまま渡す。
/// 先頭の「おまかせ🎲」をタップすると、開いているタブのゲームからランダムに
/// 1つ選んで返す([rng] はテストで抽選を固定するためのフック)。
/// 開くたびに「あそび」のタブから始まる。
Future<GameEntry?> showGameChooser(
  BuildContext context,
  List<GameEntry> games, {
  Random? rng,
}) => showDialog<GameEntry>(
  context: context,
  builder: (_) => _GameChooserDialog(games: games, rng: rng),
);

class _GameChooserDialog extends StatefulWidget {
  final List<GameEntry> games;
  final Random? rng;
  const _GameChooserDialog({required this.games, this.rng});

  @override
  State<_GameChooserDialog> createState() => _GameChooserDialogState();
}

class _GameChooserDialogState extends State<_GameChooserDialog> {
  var _group = GameGroup.play;

  Widget _tile({
    required String emoji,
    required String title,
    required List<Color> colors,
    required GameEntry Function() pick,
  }) => PressableGradient(
    colors: colors,
    radius: 18,
    onTap: () => Navigator.of(context).pop(pick()),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      // 3列のタイルは幅320の端末だと中身より低くなる(#80)
      child: Center(
        child: ShrinkToFit(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(emoji, style: const TextStyle(fontSize: 22)),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final g in widget.games)
        if (g.group == _group) g,
    ];
    return MokoModalShell(
      header: [
        const ModalTitle('どれで あそぶ?'),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final group in GameGroup.values) ...[
              if (group != GameGroup.values.first) const SizedBox(width: 8),
              Expanded(
                child: ModalTabButton(
                  key: ValueKey('games-tab-${group.name}'),
                  label: group.label,
                  selected: group == _group,
                  onTap: () => setState(() => _group = group),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
      ],
      body: [
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.45,
          children: [
            _tile(
              emoji: '🎲',
              title: 'おまかせ',
              colors: const [Color(0xFF8C9BFF), Color(0xFFFF8FB2)],
              pick: () => shown[(widget.rng ?? Random()).nextInt(shown.length)],
            ),
            for (final g in shown)
              _tile(
                emoji: g.emoji,
                title: g.title,
                colors: g.colors,
                pick: () => g,
              ),
          ],
        ),
      ],
      footer: [
        ModalCloseButton(
          label: 'やめる',
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
