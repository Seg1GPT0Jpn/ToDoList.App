/// つづり（学校生活アプリ）を、つづりクエストの中で開く入口
library;

import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/router.dart';
import 'planner_firebase.dart';

export 'planner_firebase.dart';

/// つづりを開いているアプリ（つづりクエスト）から、つづりを閉じる方法
class PlannerHost extends InheritedWidget {
  const PlannerHost({super.key, required this.onExit, required super.child});

  final VoidCallback onExit;

  static PlannerHost? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PlannerHost>();

  @override
  bool updateShouldNotify(PlannerHost old) => old.onExit != onExit;
}

/// つづりクエストの中で動く、つづり全体
class TsuzuriPlannerApp extends StatefulWidget {
  const TsuzuriPlannerApp({super.key, required this.app, required this.onExit});

  /// つづりの Firebase（クエストの Firebase とは別の、2つ目のアプリ）
  final FirebaseApp? app;
  final VoidCallback onExit;

  @override
  State<TsuzuriPlannerApp> createState() => _TsuzuriPlannerAppState();
}

class _TsuzuriPlannerAppState extends State<TsuzuriPlannerApp> {
  late final GoRouter _router;
  StreamSubscription<User?>? _auth;
  bool _loggedIn = false;

  @override
  void initState() {
    super.initState();
    PlannerFirebase.app = widget.app;
    _router = buildAppRouter();
    if (!kIsWeb) unawaited(_setUpAudioContext());
    _loggedIn = PlannerFirebase.auth.currentUser != null;
    _auth = PlannerFirebase.auth.authStateChanges().listen((u) {
      if (mounted) setState(() => _loggedIn = u != null);
    });
  }

  @override
  void dispose() {
    _auth?.cancel();
    _router.dispose();
    super.dispose();
  }

  /// 戻るボタン：つづりの中で戻れるところがあれば戻り、なければクエストへ
  Future<void> _back() async {
    final handled = await _router.routerDelegate.popRoute();
    if (!handled && mounted) widget.onExit();
  }

  @override
  Widget build(BuildContext context) {
    return PlannerHost(
      onExit: widget.onExit,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _back();
        },
        child: Stack(
          children: [
            App(router: _router),
            // ログインする前の画面には、クエストへ戻るボタンがないので重ねて出す
            if (!_loggedIn)
              Positioned(
                top: 0,
                left: 0,
                child: SafeArea(
                  child: Material(
                    type: MaterialType.transparency,
                    child: IconButton(
                      key: const ValueKey('planner-exit'),
                      tooltip: 'つづりクエストに戻る',
                      icon: const Icon(Icons.close),
                      onPressed: widget.onExit,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// メトロノーム・ドローン・ピアノなどで、音を重ねて鳴らせるようにする（つづりの main と同じ）
Future<void> _setUpAudioContext() async {
  try {
    await AudioPlayer.global
        .setAudioContext(
          AudioContext(
            android: const AudioContextAndroid(
              isSpeakerphoneOn: false,
              stayAwake: false,
              contentType: AndroidContentType.sonification,
              usageType: AndroidUsageType.assistanceSonification,
              audioFocus: AndroidAudioFocus.none,
            ),
            iOS: AudioContextIOS(
              category: AVAudioSessionCategory.ambient,
              options: const {AVAudioSessionOptions.mixWithOthers},
            ),
          ),
        )
        .timeout(const Duration(seconds: 5));
  } catch (_) {
    // 失敗しても、音が1つずつしか鳴らないだけ
  }
}

/// つづりクエストに戻るボタン（つづりのホームの右上）
class PlannerExitButton extends StatelessWidget {
  const PlannerExitButton({super.key});

  @override
  Widget build(BuildContext context) {
    final host = PlannerHost.maybeOf(context);
    if (host == null) return const SizedBox.shrink();
    return IconButton(
      key: const ValueKey('planner-exit-home'),
      icon: const Icon(Icons.sports_esports_outlined),
      tooltip: 'つづりクエストに戻る',
      onPressed: host.onExit,
    );
  }
}
