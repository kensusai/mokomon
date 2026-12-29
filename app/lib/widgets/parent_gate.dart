import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'ui_kit.dart';

/// おとなの確認に出す かけ算の問題(docs/game-design.md §18)。
///
/// 6〜9 どうしの かけ算で、答えは2けた。対象年齢(6〜7さい)には まだ難しく、
/// おとなには すぐ解ける。
class ParentGateQuestion {
  final int a;
  final int b;
  const ParentGateQuestion(this.a, this.b);

  factory ParentGateQuestion.random(Random rng) =>
      ParentGateQuestion(6 + rng.nextInt(4), 6 + rng.nextInt(4));

  int get answer => a * b;

  bool isCorrect(String input) => int.tryParse(input) == answer;
}

/// おとなの確認(ペアレンタルゲート)。正しく答えたら true。
///
/// こども向けストアの規約で、外部への案内や おとな向けの情報は「おとなしか
/// 解けない操作」の後ろに置く必要がある。
Future<bool> showParentGate(BuildContext context, {Random? rng}) async {
  final passed = await showDialog<bool>(
    context: context,
    builder: (_) =>
        _ParentGateDialog(question: ParentGateQuestion.random(rng ?? Random())),
  );
  return passed ?? false;
}

class _ParentGateDialog extends StatefulWidget {
  final ParentGateQuestion question;
  const _ParentGateDialog({required this.question});

  @override
  State<_ParentGateDialog> createState() => _ParentGateDialogState();
}

class _ParentGateDialogState extends State<_ParentGateDialog> {
  var _input = '';
  var _wrong = false;

  void _press(String digit) => setState(() {
    if (_input.length < 3) _input += digit;
    _wrong = false;
  });

  void _erase() => setState(() {
    if (_input.isNotEmpty) _input = _input.substring(0, _input.length - 1);
    _wrong = false;
  });

  void _submit() {
    if (widget.question.isCorrect(_input)) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _input = '';
      _wrong = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.question;
    return MokoModalShell(
      header: const [ModalTitle('おとなのかたへ')],
      body: [
        const Text(
          'ここから先は おとな向けです。\nこたえを 入力してください。',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            height: 1.6,
            fontWeight: FontWeight.w700,
            color: ink2Color,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '${q.a} × ${q.b} = ${_input.isEmpty ? '?' : _input}',
          key: const ValueKey('gate-question'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            color: inkColor,
          ),
        ),
        SizedBox(
          height: 24,
          child: Center(
            child: Text(
              _wrong ? 'こたえが ちがうみたい' : '',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Color(0xFFE8532F),
              ),
            ),
          ),
        ),
        GridView.count(
          crossAxisCount: 5,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          childAspectRatio: 1.15,
          children: [
            for (final digit in '1234567890'.split(''))
              ChoiceCard(
                key: ValueKey('gate-$digit'),
                radius: 12,
                elevation: 2,
                onTap: () => _press(digit),
                child: Center(
                  child: Text(
                    digit,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: inkColor,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
      footer: [
        Row(
          children: [
            Expanded(
              child: ModalCloseButton(label: '⌫ けす', onTap: _erase),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PressableGradient(
                key: const ValueKey('gate-ok'),
                colors: greenGradient,
                radius: 16,
                onTap: _submit,
                child: const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    'OK',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ModalCloseButton(
          label: 'とじる',
          onTap: () => Navigator.of(context).pop(false),
        ),
      ],
    );
  }
}
