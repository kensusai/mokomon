import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mokomon/main.dart';

/// 同梱フォント(M PLUS Rounded 1c)の OFL 文面が配布物に入ること
/// (docs/review-findings.md #74)。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the bundled font license is registered with its full text', () async {
    registerBundledLicenses();
    final entries = await LicenseRegistry.licenses
        .where((e) => e.packages.contains(bundledFontName))
        .toList();
    expect(entries, hasLength(1));
    final text = entries.single.paragraphs.map((p) => p.text).join('\n');
    expect(text, contains('The M+ FONTS Project Authors'));
    expect(text, contains('SIL Open Font License'));
    expect(text, contains('PERMISSION & CONDITIONS'));
  });
}
