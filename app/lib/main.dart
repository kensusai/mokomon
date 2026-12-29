import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'data/album_store.dart';
import 'data/save_store.dart';
import 'logic/game_controller.dart';
import 'screens/home_screen.dart';
import 'widgets/ui_kit.dart';

/// 同梱フォントの名前(ライセンス一覧での見出し)。
const bundledFontName = 'M PLUS Rounded 1c';

/// 同梱フォントのライセンス文(SIL OFL 1.1)を Flutter のライセンス一覧に足す。
///
/// OFL はフォントの再配布時に著作権表示とライセンス文の同梱を求める。登録して
/// おくと、ビルド時に集められる依存パッケージのライセンスと同じ一覧に入る
/// (docs/review-findings.md #74)。文面は一覧が読まれたときにだけ読み込む。
void registerBundledLicenses() {
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks([bundledFontName], text);
  });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerBundledLicenses();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final store = SaveStore();
  final state = await store.load();
  final album = await AlbumStore().load();
  final controller = GameController(state, store, album: album)
    ..startDecayTimer();
  await controller.sfx.configureAudioSession();
  controller.sfx.startBgm();
  runApp(MokomonApp(controller: controller));
}

class MokomonApp extends StatefulWidget {
  final GameController controller;
  const MokomonApp({super.key, required this.controller});

  @override
  State<MokomonApp> createState() => _MokomonAppState();
}

class _MokomonAppState extends State<MokomonApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// バックグラウンドではBGMを止める(復帰で再開)。
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    widget.controller.sfx.syncBgm(suspend: state != AppLifecycleState.resumed);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'もこもん',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'MPLUSRounded1c',
        colorSchemeSeed: accentGreen,
      ),
      home: HomeScreen(controller: widget.controller),
    );
  }
}
