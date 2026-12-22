// 便利グッズの「つづり」。スマホのアプリ版はつづりクエストの中で開き、
// Web 版は同じサイトの /planner/ を開く（つづりのプログラムを Web 版の本体に入れず、軽くするため）
export 'planner_screen_io.dart' if (dart.library.js_interop) 'planner_screen_web.dart';
