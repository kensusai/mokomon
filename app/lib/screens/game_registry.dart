import 'package:material_ui/material_ui.dart';

import '../logic/trace_game.dart' show TraceKind;
import '../widgets/game_chooser.dart';
import '../widgets/ui_kit.dart';
import 'balloon_screen.dart';
import 'catch_screen.dart';
import 'clock_screen.dart';
import 'compare_screen.dart';
import 'count_screen.dart';
import 'first_kana_screen.dart';
import 'kana_find_screen.dart';
import 'kata_match_screen.dart';
import 'make_ten_screen.dart';
import 'math_screen.dart';
import 'memory_screen.dart';
import 'odd_one_screen.dart';
import 'opposite_screen.dart';
import 'order_screen.dart';
import 'pika_screen.dart';
import 'puzzle_screen.dart';
import 'rhythm_screen.dart';
import 'shiritori_screen.dart';
import 'shop_screen.dart';
import 'simon_screen.dart';
import 'stop_screen.dart';
import 'stroop_screen.dart';
import 'trace_screen.dart';
import 'whack_screen.dart';
import 'word_build_screen.dart';

/// あそぶ29種の一覧(表示順)。docs/game-design.md §5。
/// もじ・かずのゲームには `group: GameGroup.study` を付ける(えらぶ画面で
/// 「もじ・かず」のタブに入る。付けなければ「あそび」)。
/// ゲームを追加するときはここに1行足すだけでよい(選択モーダルの表示と
/// 画面生成の両方がこの定義を使う。docs/review-findings.md #69)。
final gameRegistry = <GameEntry>[
  GameEntry(
    'catch',
    '🍎',
    'フルーツキャッチ',
    blueGradient,
    (c) => CatchScreen(controller: c),
  ),
  GameEntry(
    'balloon',
    '🎈',
    'ふうせんわり',
    pinkGradient,
    (c) => BalloonScreen(controller: c),
  ),
  GameEntry(
    'whack',
    '🔨',
    'もぐらたたき',
    greenGradient,
    (c) => WhackScreen(controller: c),
  ),
  GameEntry(
    'trace',
    '✏️',
    'なぞってかこう',
    orangeGradient,
    (c) => TraceScreen(controller: c),
  ),
  // 「なぞってかこう」の ひらがな版(同じ画面。字を10こ なぞる)
  GameEntry(
    'kanaTrace',
    '✍️',
    'なぞって ひらがな',
    [Color(0xFFFFA98F), Color(0xFFE8704F)],
    (c) => TraceScreen(controller: c, kind: TraceKind.hiragana),
    group: GameGroup.study,
  ),
  GameEntry(
    'kataTrace',
    '🖋️',
    'なぞって カタカナ',
    [Color(0xFF8FC7F5), Color(0xFF4F8FD6)],
    (c) => TraceScreen(controller: c, kind: TraceKind.katakana),
    group: GameGroup.study,
  ),
  GameEntry(
    'digitTrace',
    '🔟',
    'なぞって すうじ',
    [Color(0xFF9ADBA0), Color(0xFF55A862)],
    (c) => TraceScreen(controller: c, kind: TraceKind.digit),
    group: GameGroup.study,
  ),
  GameEntry(
    'puzzle',
    '🧩',
    'おなじの どれ?',
    purpleGradient,
    (c) => PuzzleScreen(controller: c),
  ),
  GameEntry('odd', '👀', 'ちがうの どっち?', [
    Color(0xFF5BC8E8),
    Color(0xFF2E9BC0),
  ], (c) => OddOneScreen(controller: c)),
  GameEntry('memory', '🃏', 'ペアさがし', [
    Color(0xFF9B8CFF),
    Color(0xFF6B5BD6),
  ], (c) => MemoryScreen(controller: c)),
  GameEntry('order', '🔢', 'じゅんばんタッチ', [
    Color(0xFF7ED6A5),
    Color(0xFF4CAF7D),
  ], (c) => OrderScreen(controller: c)),
  GameEntry(
    'count',
    '🧮',
    'かぞえてタッチ',
    [Color(0xFFFFB65C), Color(0xFFE8892A)],
    (c) => CountScreen(controller: c),
    group: GameGroup.study,
  ),
  GameEntry('simon', '💡', 'おぼえてタッチ', [
    Color(0xFFB78CFF),
    Color(0xFF7E5BD6),
  ], (c) => SimonScreen(controller: c)),
  GameEntry(
    'compare',
    '⚖️',
    'どっちが おおい?',
    [Color(0xFF8FD48A), Color(0xFF4C9F55)],
    (c) => CompareScreen(controller: c),
    group: GameGroup.study,
  ),
  GameEntry('pika', '🔆', 'ぴかっとタッチ', [
    Color(0xFFFFD26B),
    Color(0xFFE8A02A),
  ], (c) => PikaScreen(controller: c)),
  GameEntry(
    'math',
    '➕',
    'けいさんタッチ',
    [Color(0xFF7FB8F0), Color(0xFF3D7BC8)],
    (c) => MathScreen(controller: c),
    group: GameGroup.study,
  ),
  GameEntry('reverse', '🔁', 'さかさまタッチ', [
    Color(0xFFDA8FDE),
    Color(0xFFA84BB0),
  ], (c) => SimonScreen(controller: c, reversed: true)),
  GameEntry('stop', '🎯', 'ぴったりストップ', [
    Color(0xFFE8837A),
    Color(0xFFC24B42),
  ], (c) => StopScreen(controller: c)),
  GameEntry('stroop', '🌈', 'いろタッチ', [
    Color(0xFF64C8B4),
    Color(0xFF2E9B85),
  ], (c) => StroopScreen(controller: c)),
  GameEntry(
    'kana',
    '🔤',
    'もじさがし',
    [Color(0xFF9FCE63), Color(0xFF6B9E2E)],
    (c) => KanaFindScreen(controller: c),
    group: GameGroup.study,
  ),
  GameEntry(
    'kata',
    '🔠',
    'ペアもじ',
    [Color(0xFFE8A0B4), Color(0xFFC2607E)],
    (c) => KataMatchScreen(controller: c),
    group: GameGroup.study,
  ),
  GameEntry(
    'word',
    '💬',
    'ことばづくり',
    [Color(0xFF8FA8E8), Color(0xFF5B6BC2)],
    (c) => WordBuildScreen(controller: c),
    group: GameGroup.study,
  ),
  GameEntry(
    'firstKana',
    '💬',
    'さいしょの もじ',
    [Color(0xFFFFC46B), Color(0xFFE89A2E)],
    (c) => FirstKanaScreen(controller: c),
    group: GameGroup.study,
  ),
  GameEntry(
    'shiritori',
    '🔗',
    'しりとり',
    [Color(0xFF7FD6B0), Color(0xFF3FA57C)],
    (c) => ShiritoriScreen(controller: c),
    group: GameGroup.study,
  ),
  GameEntry(
    'opposite',
    '↔️',
    'はんたいことば',
    [Color(0xFFB9A0F0), Color(0xFF8464CF)],
    (c) => OppositeScreen(controller: c),
    group: GameGroup.study,
  ),
  GameEntry(
    'clock',
    '🕒',
    'とけい なんじ?',
    [Color(0xFF7CC4F2), Color(0xFF3E8FCB)],
    (c) => ClockScreen(controller: c),
    group: GameGroup.study,
  ),
  GameEntry(
    'makeTen',
    '🙌',
    '10を つくろう',
    [Color(0xFFFFA27A), Color(0xFFE36D45)],
    (c) => MakeTenScreen(controller: c),
    group: GameGroup.study,
  ),
  GameEntry(
    'shop',
    '🛒',
    'おかいもの',
    [Color(0xFFF0B86A), Color(0xFFC98530)],
    (c) => ShopScreen(controller: c),
    group: GameGroup.study,
  ),
  GameEntry('rhythm', '🎵', 'リズムタッチ', [
    Color(0xFFED87C8),
    Color(0xFFB84A96),
  ], (c) => RhythmScreen(controller: c)),
];
