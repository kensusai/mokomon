import 'dart:convert';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../logic/game_controller.dart';
import '../models/album.dart';
import 'creature_painter.dart';
import 'ui_kit.dart';

/// さくひんアルバム(docs/game-design.md §15)。
///
/// おえかきで「できた!」した模様が新しい順に並ぶ。えらんで「きせる」と
/// いまの子がその模様を着る。着せたら true を返して閉じる(ホームが喜ぶ演出を出す)。
Future<bool?> showAlbumModal(BuildContext context, GameController controller) {
  return showDialog<bool>(
    context: context,
    builder: (_) => _AlbumDialog(controller: controller),
  );
}

class _AlbumDialog extends StatefulWidget {
  final GameController controller;
  const _AlbumDialog({required this.controller});

  @override
  State<_AlbumDialog> createState() => _AlbumDialogState();
}

class _AlbumDialogState extends State<_AlbumDialog> {
  /// えらんでいる絵。けす・ふえるで番号がずれるので、番号ではなく絵そのもので持つ。
  AlbumEntry? _selected;

  /// 「すてる」を1回おした(もう1回おすと消える)。うっかり消さないための2段階。
  var _confirmingDelete = false;

  GameController get _c => widget.controller;

  void _select(AlbumEntry entry) => setState(() {
    _selected = entry;
    _confirmingDelete = false;
  });

  void _wear() {
    final index = _c.album.entries.indexOf(_selected!);
    _c.wearAlbum(index);
    Navigator.of(context).pop(true);
  }

  void _delete() {
    if (!_confirmingDelete) {
      setState(() => _confirmingDelete = true);
      return;
    }
    _c.deleteAlbum(_c.album.entries.indexOf(_selected!));
    setState(() {
      _selected = null;
      _confirmingDelete = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final entries = _c.album.entries;
        final selected = entries.contains(_selected) ? _selected : null;
        return MokoModalShell(
          header: const [ModalTitle('🖼️ さくひん アルバム')],
          body: [
            if (entries.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'まだ さくひんが ないよ。\nおえかきで「できた!」を おすと\nここに たまるよ🎨',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: ink2Color,
                    height: 1.6,
                  ),
                ),
              )
            else
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                children: [
                  for (var i = 0; i < entries.length; i++)
                    _AlbumCell(
                      // 絵ごとに State(デコードした画像)を持つので、絵で見分ける
                      key: ObjectKey(entries[i]),
                      index: i,
                      entry: entries[i],
                      selected: identical(entries[i], selected),
                      onTap: () => _select(entries[i]),
                    ),
                ],
              ),
          ],
          footer: [
            if (selected != null) ...[
              Row(
                children: [
                  Expanded(
                    child: _FooterButton(
                      key: const ValueKey('album-wear'),
                      label: '👕 きせる',
                      colors: greenGradient,
                      onTap: _wear,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _FooterButton(
                      key: const ValueKey('album-delete'),
                      label: _confirmingDelete ? 'ほんとに すてる?' : '🗑️ すてる',
                      colors: _confirmingDelete ? pinkGradient : _grayGradient,
                      onTap: _delete,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            ModalCloseButton(
              label: 'とじる',
              onTap: () => Navigator.of(context).pop(),
            ),
          ],
        );
      },
    );
  }
}

const _grayGradient = [Color(0xFFB9C2D0), Color(0xFF98A2B3)];

class _FooterButton extends StatelessWidget {
  final String label;
  final List<Color> colors;
  final VoidCallback onTap;
  const _FooterButton({
    super.key,
    required this.label,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => PressableGradient(
    colors: colors,
    radius: 16,
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
    ),
  );
}

/// アルバムの1マス: 保存したときの姿(種族・段階・体の色)で、その模様を着た子。
class _AlbumCell extends StatefulWidget {
  final int index;
  final AlbumEntry entry;
  final bool selected;
  final VoidCallback onTap;
  const _AlbumCell({
    super.key,
    required this.index,
    required this.entry,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_AlbumCell> createState() => _AlbumCellState();
}

class _AlbumCellState extends State<_AlbumCell> {
  /// 模様をデコードした画像。ネイティブ側のメモリを持つので dispose で解放する。
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    decodeImageFromList(base64Decode(widget.entry.pattern))
        .then((image) {
          if (mounted) {
            setState(() => _image = image);
          } else {
            image.dispose();
          }
        })
        .catchError((Object _) {
          // 画像として壊れた模様は、模様なしの姿で出す
        });
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: widget.selected ? accentGreen : Colors.transparent,
          width: 3,
        ),
      ),
      child: ChoiceCard(
        key: ValueKey('album-${widget.index}'),
        radius: 15,
        elevation: 2,
        color: widget.selected ? ownedTint : Colors.white,
        onTap: widget.onTap,
        // 王冠・マント・とげなどは体の枠(300x300)の外まで描かれるので、
        // 小さめに置いたうえでマスからはみ出す分は切る。
        child: ClipRect(
          child: FractionallySizedBox(
            widthFactor: 0.62,
            heightFactor: 0.62,
            child: CustomPaint(
              painter: CreaturePainter(
                speciesIndex: entry.species,
                stage: entry.stage,
                sad: false,
                bodyColor: Color(entry.color),
                pattern: _image,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
  }
}
