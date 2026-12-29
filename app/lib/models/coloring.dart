import '../data/coloring_pages.dart';

/// ぬりえの1まい: どの絵を、部分ごとに何色で塗ったか(docs/game-design.md §16)。
///
/// 画像ではなく色の並びだけを持つ(1まい数百バイト)。絵の形は
/// data/coloring_pages.dart にあり、[pageKey] で引く。
class ColoringWork {
  final String pageKey;

  /// 部分ごとの色(ARGB)。null はまだ塗っていない。長さは絵の部分の数と同じ。
  final List<int?> colors;

  /// 保存した時刻(エポックミリ秒)。
  final int savedAtMs;

  const ColoringWork({
    required this.pageKey,
    required this.colors,
    required this.savedAtMs,
  });

  /// ぜんぶの部分を塗ってある。
  bool get complete => colors.every((c) => c != null);

  /// 絵と塗り方が同じ(保存した時刻は見ない)。
  bool sameArtAs(ColoringWork other) {
    if (pageKey != other.pageKey || colors.length != other.colors.length) {
      return false;
    }
    for (var i = 0; i < colors.length; i++) {
      if (colors[i] != other.colors[i]) return false;
    }
    return true;
  }

  Map<String, dynamic> toJson() => {
    'page': pageKey,
    'colors': colors,
    'savedAt': savedAtMs,
  };

  /// 保存データから読む。絵が無い(消した・名前を変えた)ものは null。
  /// 色の並びは絵の部分の数に合わせ、色でない値は「塗っていない」にする。
  static ColoringWork? tryParse(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final key = json['page'];
    final page = key is String ? coloringPageByKey(key) : null;
    if (page == null) return null;
    final raw = json['colors'];
    final savedAt = json['savedAt'];
    return ColoringWork(
      pageKey: page.key,
      colors: [
        for (var i = 0; i < page.regions.length; i++)
          if (raw is List && i < raw.length && raw[i] is int)
            raw[i] as int
          else
            null,
      ],
      savedAtMs: savedAt is int ? savedAt : 0,
    );
  }
}
