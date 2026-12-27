import 'package:rpg_game/rpg_game.dart';
import 'package:test/test.dart';

void main() {
  final t0 = DateTime(2026, 12, 27, 9);

  test('お気に入りを登録・解除でき、登録した順に並ぶ', () {
    final p = BookProgress();
    p.setFavorite('3', true, t0);
    p.setFavorite('1', true, t0.add(const Duration(minutes: 1)));
    expect(p.favoriteIds, ['3', '1']);
    expect(p.isFavorite('3'), isTrue);
    p.setFavorite('3', false, t0.add(const Duration(minutes: 2)));
    expect(p.isFavorite('3'), isFalse);
    expect(p.favoriteIds, ['1']);
  });

  test('保存して読みこんでも残る（お気に入りがなければ JSON は前と同じ）', () {
    expect(BookProgress().toJson().containsKey('fav'), isFalse);
    final p = BookProgress()..setFavorite('7', true, t0);
    final back = BookProgress.fromJson(p.toJson());
    expect(back.favoriteIds, ['7']);
  });

  test('ほかの端末とまぜると、あとから操作したほうが勝つ（解除も伝わる）', () {
    final a = BookProgress()..setFavorite('1', true, t0);
    final b = BookProgress()
      ..setFavorite('1', false, t0.add(const Duration(hours: 1)))
      ..setFavorite('2', true, t0);
    expect(a.merge(b), isTrue);
    expect(a.isFavorite('1'), isFalse);
    expect(a.isFavorite('2'), isTrue);
    // もう一度まぜても変わらない
    expect(a.merge(b), isFalse);
    // 古い登録では、新しい解除をくつがえさない
    final old = BookProgress()..setFavorite('1', true, t0);
    expect(a.merge(old), isFalse);
    expect(a.isFavorite('1'), isFalse);
  });
}
