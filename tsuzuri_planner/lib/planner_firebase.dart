import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

/// つづりのデータを置く Firebase（school-planner-30628）。
///
/// つづりクエストの中で動かすときは、クエストの Firebase とは別の
/// 「2つ目のアプリ」として初期化したものを [app] に入れる。
/// null のときは、いつもの（1つ目の）アプリを使う。
/// つづりの Firebase の Web 版の設定（公開してよい値。データは Firestore のルールで本人だけに守られる）
const tsuzuriWebOptions = FirebaseOptions(
  apiKey: 'AIzaSyCiNJNzTVEwj9sbgWB4kQ3xIrHTT7vAPyo',
  appId: '1:1033493674765:web:4c18a5093c438be2b64e44',
  messagingSenderId: '1033493674765',
  projectId: 'school-planner-30628',
  authDomain: 'school-planner-30628.firebaseapp.com',
  storageBucket: 'school-planner-30628.firebasestorage.app',
);

class PlannerFirebase {
  PlannerFirebase._();

  static FirebaseApp? app;

  static FirebaseFirestore get db => app == null
      ? FirebaseFirestore.instance
      : FirebaseFirestore.instanceFor(app: app!);

  static FirebaseAuth get auth =>
      app == null ? FirebaseAuth.instance : FirebaseAuth.instanceFor(app: app!);
}
