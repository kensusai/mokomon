import '../data/species.dart';
import 'coloring.dart';
import 'game_state.dart';

/// アルバムの1まい: おえかきで「できた!」した模様と、そのとき着ていた子の姿。
///
/// 模様は体の形に切り抜いて描いた絵なので、見返すときに同じ姿で出せるよう
/// 種族・段階・体の色も一緒に持つ(docs/game-design.md §15)。
class AlbumEntry {
  /// 模様(PNG の base64)。
  final String pattern;
  final int species;

  /// 1〜[kingStage]。たまご(0)は おえかき できないので入らない。
  final int stage;

  /// 体の色(ARGB)。
  final int color;

  /// 保存した時刻(エポックミリ秒)。
  final int savedAtMs;

  const AlbumEntry({
    required this.pattern,
    required this.species,
    required this.stage,
    required this.color,
    required this.savedAtMs,
  });

  Map<String, dynamic> toJson() => {
    'pattern': pattern,
    'species': species,
    'stage': stage,
    'color': color,
    'savedAt': savedAtMs,
  };

  /// 保存データから読む。模様が壊れていれば null(その1まいを捨てる)。
  /// それ以外の壊れた値は範囲内へ寄せる。
  static AlbumEntry? tryParse(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final pattern = validPatternOrNull(json['pattern']);
    if (pattern == null) return null;
    final species = json['species'];
    final stage = json['stage'];
    final color = json['color'];
    final savedAt = json['savedAt'];
    final speciesIndex = (species is int ? species : 0).clamp(
      0,
      speciesList.length - 1,
    );
    return AlbumEntry(
      pattern: pattern,
      species: speciesIndex,
      stage: (stage is int ? stage : 1).clamp(1, kingStage),
      color: color is int ? color : speciesList[speciesIndex].color.toARGB32(),
      savedAtMs: savedAt is int ? savedAt : 0,
    );
  }
}

/// さくひんアルバム: おえかきの模様と、ぬりえの絵を、それぞれ新しい順にためる
/// (docs/game-design.md §15, §16)。
///
/// メインのセーブ([GameState])とは別に保存する。模様は1まい数十KBあり、
/// メインのセーブは操作のたびに全体を書き出すので、一緒にすると重くなるため
/// (永続化は data/album_store.dart)。端末ローカルのみで、あいことばには含めない。
class Album {
  /// ためておける枚数(模様・ぬりえ それぞれ)。こえると古い絵から消える。
  static const maxEntries = 24;

  final List<AlbumEntry> _entries = [];

  /// 新しい順。
  List<AlbumEntry> get entries => List.unmodifiable(_entries);

  /// 先頭に足す。足したら true。いちばん新しい絵と同じ模様なら何もしない
  /// (描き足さずに「できた!」を押しただけで同じ絵が並ばないように)。
  bool add(AlbumEntry entry) {
    if (_entries.isNotEmpty && _entries.first.pattern == entry.pattern) {
      return false;
    }
    _entries.insert(0, entry);
    if (_entries.length > maxEntries) {
      _entries.removeRange(maxEntries, _entries.length);
    }
    return true;
  }

  /// [index] の絵を消す。範囲外は何もせず false。
  bool removeAt(int index) {
    if (index < 0 || index >= _entries.length) return false;
    _entries.removeAt(index);
    return true;
  }

  final List<ColoringWork> _pictures = [];

  /// ぬりえの絵。新しい順。
  List<ColoringWork> get pictures => List.unmodifiable(_pictures);

  /// ぬりえを先頭に足す。足したら true。いちばん新しい絵と同じ塗り方なら何もしない。
  bool addPicture(ColoringWork work) {
    if (_pictures.isNotEmpty && _pictures.first.sameArtAs(work)) return false;
    _pictures.insert(0, work);
    if (_pictures.length > maxEntries) {
      _pictures.removeRange(maxEntries, _pictures.length);
    }
    return true;
  }

  /// [index] のぬりえを消す。範囲外は何もせず false。
  bool removePictureAt(int index) {
    if (index < 0 || index >= _pictures.length) return false;
    _pictures.removeAt(index);
    return true;
  }

  Map<String, dynamic> toJson() => {
    'v': 1,
    'entries': [for (final e in _entries) e.toJson()],
    'pictures': [for (final p in _pictures) p.toJson()],
  };

  /// 保存データから読む。壊れた1まいがあっても、ほかの絵は失わない。
  factory Album.fromJson(Map<String, dynamic> json) {
    final album = Album();
    final raw = json['entries'];
    if (raw is List) {
      for (final item in raw) {
        final entry = AlbumEntry.tryParse(item);
        if (entry != null && album._entries.length < maxEntries) {
          album._entries.add(entry);
        }
      }
    }
    final rawPictures = json['pictures'];
    if (rawPictures is List) {
      for (final item in rawPictures) {
        final work = ColoringWork.tryParse(item);
        if (work != null && album._pictures.length < maxEntries) {
          album._pictures.add(work);
        }
      }
    }
    return album;
  }

  Album();
}
