import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../cloud/tsuzuri_firebase_backend.dart';
import 'maps_script.dart' if (dart.library.js_interop) 'maps_script_web.dart';

// つづりの画面はたくさんあるので、開いたときにはじめて読みこむ（Web 版のホームを軽く）
import 'package:tsuzuri_planner/tsuzuri_planner.dart' deferred as planner;

/// 便利グッズの「つづり」：つづり（時間割・予定・テスト・目標…）を、そのまま開く。
///
/// データは、これまでのつづりと同じ場所（つづりの Firebase の、本人の場所）に
/// 置くので、つづりで入れた予定や時間割がそのまま出る。
class TsuzuriPlannerScreen extends StatefulWidget {
  const TsuzuriPlannerScreen({super.key});

  @override
  State<TsuzuriPlannerScreen> createState() => _TsuzuriPlannerScreenState();
}

class _TsuzuriPlannerScreenState extends State<TsuzuriPlannerScreen> {
  FirebaseApp? _app;
  String? _error;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _ready = false;
    });
    if (!FirebaseTsuzuriBackend.supported) {
      setState(() => _error = 'この端末では、まだつづりを開けません（Web 版と Android 版で使えます）');
      return;
    }
    try {
      await planner.loadLibrary();
      final app = await FirebaseTsuzuriBackend.ensureApp();
      await loadMapsScript();
      if (!mounted) return;
      setState(() {
        _app = app;
        _ready = true;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'つづりを開けませんでした。通信のよいところで、もう一度ためしてください');
      }
    }
  }

  void _exit() {
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) {
      return planner.TsuzuriPlannerApp(
        app: _app,
        onExit: () => Navigator.of(context).pop(),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text('つづり', style: serif(18))),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: _error == null
              ? const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 12),
                    Text('つづりを準備しています…'),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    if (FirebaseTsuzuriBackend.supported)
                      FilledButton(onPressed: _load, child: const Text('もう一度')),
                    TextButton(onPressed: _exit, child: const Text('もどる')),
                  ],
                ),
        ),
      ),
    );
  }
}
