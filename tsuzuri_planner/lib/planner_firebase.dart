import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

/// つづりのデータを置く Firebase（school-planner-30628）。
///
/// つづりクエストの中で動かすときは、クエストの Firebase とは別の
/// 「2つ目のアプリ」として初期化したものを [app] に入れる。
/// null のときは、いつもの（1つ目の）アプリを使う。
class PlannerFirebase {
  PlannerFirebase._();

  static FirebaseApp? app;

  static FirebaseFirestore get db => app == null
      ? PlannerFirebase.db
      : FirebaseFirestore.instanceFor(app: app!);

  static FirebaseAuth get auth =>
      app == null ? PlannerFirebase.auth : FirebaseAuth.instanceFor(app: app!);
}
