export 'package:rpg_game/rpg_game.dart' show juniorEdition;

/// つづりクエストLight としてビルドしているか（`--dart-define=TSUZURI_LIGHT=true`）。
/// const なので、Light で使わない画面（冒険のマップなど）のプログラムはビルドに入らない
const bool lightEdition = bool.fromEnvironment('TSUZURI_LIGHT');

/// Web 版のビルドで、本文のフォントを pubspec の `fonts:` に登録した名前（`--dart-define=TSUZURI_WEB_FONT=Roboto`）。
/// 描画エンジンが起動時に読むので、google_fonts で読みなおさず、エンジンが Roboto を別に取りに行くこともない。
/// （pubspec の `fonts:` は、Web 版を公開するときだけ足す：deploy-web.yml。Light に入れないため）
const String webBodyFont = String.fromEnvironment('TSUZURI_WEB_FONT');
