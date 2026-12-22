import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'tsuzuri_planner.dart';

/// つづりクエストの Web 版から開く「つづり」（同じサイトの /planner/）。
///
/// つづりクエスト本体のプログラムを軽くするため、Web 版ではつづりを別のページにしている
/// （スマホのアプリ版は、つづりクエストの中で開く）。データはこれまでのつづりと同じ場所を使う。
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: tsuzuriWebOptions);
  runApp(
    TsuzuriPlannerApp(
      app: null,
      // つづりクエストのホームへ戻る
      onExit: () =>
          launchUrl(Uri.base.resolve('/'), webOnlyWindowName: '_self'),
    ),
  );
}
