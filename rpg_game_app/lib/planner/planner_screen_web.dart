import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/theme.dart';

/// 便利グッズの「つづり」（Web 版）：同じサイトの /planner/ に切りかえる。
///
/// つづりは画面がとても多いので、Web 版ではつづりクエスト本体のプログラムに入れず、
/// 別のページにしている（ホームの読みこみを軽くするため）。データはこれまでのつづりと同じ場所を使う。
class TsuzuriPlannerScreen extends StatefulWidget {
  const TsuzuriPlannerScreen({super.key});

  @override
  State<TsuzuriPlannerScreen> createState() => _TsuzuriPlannerScreenState();
}

class _TsuzuriPlannerScreenState extends State<TsuzuriPlannerScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  Future<void> _open() async {
    await launchUrl(Uri.base.resolve('/planner/'), webOnlyWindowName: '_self');
    // 戻ってきたとき（ブラウザの戻る）に、この画面が残らないようにする
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('つづり', style: serif(18))),
    body: const Center(child: CircularProgressIndicator()),
  );
}
