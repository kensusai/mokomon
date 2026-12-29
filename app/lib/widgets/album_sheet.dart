import 'dart:convert';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../logic/game_controller.dart';
import '../data/coloring_pages.dart';
import '../models/album.dart';
import '../models/coloring.dart';
import 'coloring_painter.dart';
import 'creature_painter.dart';
import 'ui_kit.dart';

/// さくひんアルバム(docs/game-design.md §15)。
///
/// 「もよう」と「ぬりえ」の2つのタブ。もようは えらんで「きせる」と いまの子が
/// 着る(着せたら true を返して閉じる。ホームが喜ぶ演出を出す)。ぬりえは
/// えらんで「かざる」と ホームの がくぶちに入る(§16)。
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

enum _AlbumTab { patterns, pictures }

class _AlbumDialogState extends State<_AlbumDialog> {
  var _tab = _AlbumTab.patterns;

  /// えらんでいる ぬりえ。
  ColoringWork? _selectedPicture;

  /// えらんでいる絵。けす・ふえるで番号がずれるので、番号ではなく絵そのもので持つ。
  AlbumEntry? _selected;

  /// 「すてる」を1回おした(もう1回おすと消える)。うっかり消さないための2段階。
  var _confirmingDelete = false;

  GameController get _c => widget.controller;

  void _select(AlbumEntry entry) => setState(() {
    _selected = entry;
    _confirmingDelete = false;
  });

  void _showTab(_AlbumTab tab) => setState(() {
    _tab = tab;
    _confirmingDelete = false;
  });

  void _selectPicture(ColoringWork work) => setState(() {
    _selectedPicture = work;
    _confirmingDelete = false;
  });

  /// えらんだ ぬりえが いま かざってある絵か。
  bool _isFramed(ColoringWork work) =>
      _c.state.framed?.sameArtAs(work) ?? false;

  void _toggleFrame() {
    final work = _selectedPicture!;
    if (_isFramed(work)) {
      _c.unframePicture();
      setState(() {});
      return;
    }
    _c.framePicture(_c.album.pictures.indexOf(work));
    Navigator.of(context).pop();
  }

  void _deletePicture() {
    if (!_confirmingDelete) {
      setState(() => _confirmingDelete = true);
      return;
    }
    _c.deletePicture(_c.album.pictures.indexOf(_selectedPicture!));
    setState(() {
      _selectedPicture = null;
      _confirmingDelete = false;
    });
  }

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
        final patterns = _tab == _AlbumTab.patterns;
        return MokoModalShell(
          header: [
            const ModalTitle('🖼️ さくひん アルバム'),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _TabButton(
                    key: const ValueKey('album-tab-patterns'),
                    label: '🎨 もよう',
                    selected: patterns,
                    onTap: () => _showTab(_AlbumTab.patterns),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _TabButton(
                    key: const ValueKey('album-tab-pictures'),
                    label: '🖍️ ぬりえ',
                    selected: !patterns,
                    onTap: () => _showTab(_AlbumTab.pictures),
                  ),
                ),
              ],
            ),
          ],
          body: patterns ? _patternBody() : _pictureBody(),
          footer: [
            ...(patterns ? _patternActions() : _pictureActions()),
            ModalCloseButton(
              label: 'とじる',
              onTap: () => Navigator.of(context).pop(),
            ),
          ],
        );
      },
    );
  }

  Widget _emptyNote(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: ink2Color,
        height: 1.6,
      ),
    ),
  );

  Widget _grid(List<Widget> cells) => GridView.count(
    crossAxisCount: 3,
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    mainAxisSpacing: 8,
    crossAxisSpacing: 8,
    children: cells,
  );

  /// えらんだ絵にできること(左)と「すてる」(右)。すてるは2回おして消える。
  List<Widget> _actionRow({
    required Key actionKey,
    required String actionLabel,
    required VoidCallback onAction,
    required Key deleteKey,
    required VoidCallback onDelete,
  }) => [
    Row(
      children: [
        Expanded(
          child: _FooterButton(
            key: actionKey,
            label: actionLabel,
            colors: greenGradient,
            onTap: onAction,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _FooterButton(
            key: deleteKey,
            label: _confirmingDelete ? 'ほんとに すてる?' : '🗑️ すてる',
            colors: _confirmingDelete ? pinkGradient : _grayGradient,
            onTap: onDelete,
          ),
        ),
      ],
    ),
    const SizedBox(height: 8),
  ];

  // ---------- もよう ----------

  AlbumEntry? get _currentPattern =>
      _c.album.entries.contains(_selected) ? _selected : null;

  List<Widget> _patternBody() {
    final entries = _c.album.entries;
    if (entries.isEmpty) {
      return [_emptyNote('まだ さくひんが ないよ。\nおえかきで「できた!」を おすと\nここに たまるよ🎨')];
    }
    return [
      _grid([
        for (var i = 0; i < entries.length; i++)
          _AlbumCell(
            // 絵ごとに State(デコードした画像)を持つので、絵で見分ける
            key: ObjectKey(entries[i]),
            index: i,
            entry: entries[i],
            selected: identical(entries[i], _currentPattern),
            onTap: () => _select(entries[i]),
          ),
      ]),
    ];
  }

  List<Widget> _patternActions() => _currentPattern == null
      ? const []
      : _actionRow(
          actionKey: const ValueKey('album-wear'),
          actionLabel: '👕 きせる',
          onAction: _wear,
          deleteKey: const ValueKey('album-delete'),
          onDelete: _delete,
        );

  // ---------- ぬりえ ----------

  ColoringWork? get _currentPicture =>
      _c.album.pictures.contains(_selectedPicture) ? _selectedPicture : null;

  List<Widget> _pictureBody() {
    final pictures = _c.album.pictures;
    if (pictures.isEmpty) {
      return [_emptyNote('まだ ぬりえが ないよ。\n「おえかき」から ぬりえを えらんで\nぬってみよう🖍️')];
    }
    return [
      _grid([
        for (var i = 0; i < pictures.length; i++)
          _PictureCell(
            key: ValueKey('picture-$i'),
            work: pictures[i],
            selected: identical(pictures[i], _currentPicture),
            framed: _isFramed(pictures[i]),
            onTap: () => _selectPicture(pictures[i]),
          ),
      ]),
    ];
  }

  List<Widget> _pictureActions() {
    final work = _currentPicture;
    if (work == null) return const [];
    return _actionRow(
      actionKey: const ValueKey('picture-frame'),
      actionLabel: _isFramed(work) ? 'かざりを はずす' : '🖼️ かざる',
      onAction: _toggleFrame,
      deleteKey: const ValueKey('picture-delete'),
      onDelete: _deletePicture,
    );
  }
}

/// アルバムのタブ(もよう / ぬりえ)。
class _TabButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _TabButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => ChoiceCard(
    radius: 14,
    elevation: selected ? 0 : 2,
    color: selected ? accentGreen : Colors.white,
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: selected ? Colors.white : ink2Color,
          ),
        ),
      ),
    ),
  );
}

/// アルバムの ぬりえ1マス。かざってある絵には ⭐ を付ける。
class _PictureCell extends StatelessWidget {
  final ColoringWork work;
  final bool selected;
  final bool framed;
  final VoidCallback onTap;
  const _PictureCell({
    super.key,
    required this.work,
    required this.selected,
    required this.framed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final page = coloringPageByKey(work.pageKey);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selected ? accentGreen : Colors.transparent,
          width: 3,
        ),
      ),
      child: ChoiceCard(
        radius: 15,
        elevation: 2,
        color: selected ? ownedTint : Colors.white,
        onTap: onTap,
        child: Stack(
          children: [
            if (page != null)
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: CustomPaint(
                    painter: ColoringPainter(page: page, colors: work.colors),
                  ),
                ),
              ),
            if (framed)
              const Positioned(
                top: 2,
                right: 4,
                child: Text('⭐', style: TextStyle(fontSize: 14)),
              ),
          ],
        ),
      ),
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
