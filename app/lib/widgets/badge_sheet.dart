import 'package:material_ui/material_ui.dart';

import '../data/badges.dart';
import '../data/coloring_pages.dart';
import '../logic/game_controller.dart';
import 'ui_kit.dart';

/// バッジちょう(docs/game-design.md §17)。もらったバッジは色つき、まだのものは
/// うすく出る。えらぶと、どうすれば もらえるかが下に出る。
Future<void> showBadgeModal(BuildContext context, GameController controller) {
  return showDialog<void>(
    context: context,
    builder: (_) => _BadgeDialog(controller: controller),
  );
}

/// つぎに開く ひみつの ぬりえまで、あと何こか。もう ぜんぶ開いていれば null。
int? badgesToNextSecretPage(int badgeCount) {
  final thresholds = [
    for (final page in coloringPages)
      if (page.unlockBadges > badgeCount) page.unlockBadges,
  ]..sort();
  return thresholds.isEmpty ? null : thresholds.first - badgeCount;
}

class _BadgeDialog extends StatefulWidget {
  final GameController controller;
  const _BadgeDialog({required this.controller});

  @override
  State<_BadgeDialog> createState() => _BadgeDialogState();
}

class _BadgeDialogState extends State<_BadgeDialog> {
  BadgeDef? _selected;

  @override
  Widget build(BuildContext context) {
    final owned = widget.controller.state.badges;
    final count = badgeDefs.where((b) => owned.contains(b.key)).length;
    final toNext = badgesToNextSecretPage(count);
    final selected = _selected;
    return MokoModalShell(
      header: [
        ModalTitle('🏅 バッジちょう  $count / ${badgeDefs.length}'),
        const SizedBox(height: 4),
        Text(
          toNext == null
              ? 'ひみつの ぬりえは ぜんぶ ひらいたよ!'
              : 'あと $toNextこで ひみつの ぬりえが ひらくよ',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: ink2Color,
          ),
        ),
      ],
      body: [
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          childAspectRatio: 0.82,
          children: [
            for (final badge in badgeDefs)
              _BadgeCell(
                key: ValueKey('badge-${badge.key}'),
                badge: badge,
                earned: owned.contains(badge.key),
                selected: badge == selected,
                onTap: () => setState(() => _selected = badge),
              ),
          ],
        ),
      ],
      footer: [
        if (selected != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
            decoration: BoxDecoration(
              color: ownedTint,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              owned.contains(selected.key)
                  ? '${selected.emoji} ${selected.name}\nもう もらったよ!'
                  : '${selected.emoji} ${selected.name}\n${selected.howTo}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: inkColor,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        ModalCloseButton(
          label: 'とじる',
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

class _BadgeCell extends StatelessWidget {
  final BadgeDef badge;
  final bool earned;
  final bool selected;
  final VoidCallback onTap;
  const _BadgeCell({
    super.key,
    required this.badge,
    required this.earned,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => ChoiceCard(
    radius: 14,
    elevation: earned ? 2 : 0,
    color: selected ? ownedTint : (earned ? Colors.white : fieldGray),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Opacity(
            opacity: earned ? 1 : 0.25,
            child: Text(badge.emoji, style: const TextStyle(fontSize: 26)),
          ),
          const SizedBox(height: 2),
          Expanded(
            // 名前は空白のところで2行に分け、入りきらなければ全体を縮める
            // (字の途中で折り返さない)
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                badge.name.replaceFirst(' ', '\n'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: earned ? inkColor : ink2Color,
                  height: 1.2,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
