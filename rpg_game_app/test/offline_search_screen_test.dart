import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_game_app/search/offline_pack.dart';
import 'package:rpg_game_app/search/offline_search_screen.dart';
import 'package:rpg_game_app/search/pack_storage.dart';

import 'harness.dart';

const _wiki =
    '光合成\t\tこうごうせい\t光合成は、植物などが光エネルギーを使って、二酸化炭素と水から有機物をつくる反応である。'
    '\t植物生理学\t理科\ten=Photosynthesis\x1ffr=Photosynthèse\x1fzh=光合作用\x1fko=광합성'
    '\thttps://example.org/source\n'
    '葉緑体\t\tようりょくたい\t葉緑体は、光合成を行う細胞小器官である。\t\t理科\t\t\n';
const _wikt =
    'はしる\tja\t\t動詞\t人が足をすばやく動かして移動する。\ten:run\x1ffr:courir\x1fit:correre\x1fzh:跑\x1fko:달리다\t走る\n'
    '光合成\tja\tこうごうせい\t名詞\t植物が光を使って養分をつくること。\ten:photosynthesis\t\n';
const _dict = 'run\t《動》走る\n';
const _docs =
    '日本国憲法\t第九条（第二章　戦争の放棄）\t憲法9条\x1f第9条\t'
    '日本国民は、正義と秩序を基調とする国際平和を誠実に希求し、\x1f前項の目的を達するため、'
    '\te-Gov 法令検索（デジタル庁）\thttps://laws.e-gov.go.jp/law/321CONSTITUTION\t社会\n';

Uint8List _b(String s) => Uint8List.fromList(utf8.encode(s));

MemoryPackStorage _storage() {
  final files = {
    'docs-00.tsv.gz': _docs,
    'wiki-00.tsv.gz': _wiki,
    'wikt-00.tsv.gz': _wikt,
    'ejdict.tsv.gz': _dict,
  };
  final manifest = {
    'version': 1,
    'built': '2026-12-18',
    'basic': [
      for (final e in files.entries)
        {
          'name': e.key,
          'kind': e.key.startsWith('docs')
              ? 'docs'
              : e.key.startsWith('wikt')
              ? 'wikt'
              : e.key.startsWith('wiki')
              ? 'wiki'
              : 'dict',
          'bytes': _b(e.value).length,
        },
    ],
    'full': <Object>[],
    'counts': {'wiki': 2, 'wikt': 2, 'dict': 1},
    'sources': <String>[],
  };
  return MemoryPackStorage(
    remote: {
      'manifest.json': _b(jsonEncode(manifest)),
      for (final e in files.entries) e.key: _b(e.value),
    },
  );
}

Future<void> _frames(WidgetTester t, [int n = 10]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(OfflinePack.forget);

  testWidgets('ダウンロード → 検索（教科・出典つき）→ 翻訳', (t) async {
    final storage = _storage();
    final pack = OfflinePack(storage: storage, bases: ['https://example.com/']);
    await openScreen(
      t,
      OfflineSearchScreen(pack: pack),
      size: const Size(420, 1600),
    );
    await _frames(t);
    await t.tap(find.byKey(const ValueKey('search-download')));
    await _frames(t, 20);
    expect(storage.downloaded, contains('wiki-00.tsv.gz'));
    expect(find.byKey(const ValueKey('search-counts')), findsOneWidget);

    // 検索
    await t.enterText(find.byKey(const ValueKey('search-field')), '光合成');
    await _frames(t, 6);
    expect(find.text('辞書'), findsOneWidget);
    expect(find.text('百科事典'), findsOneWidget);
    expect(find.text('理科'), findsWidgets);
    expect(find.text('葉緑体'), findsOneWidget);
    // 記事を開く：教科・外国語・出典（一次情報）
    await t.tap(find.text('光合成').last);
    await _frames(t, 6);
    expect(find.byKey(const ValueKey('wiki-lead')), findsOneWidget);
    await t.ensureVisible(find.text('出典（一次情報）'));
    expect(find.text('https://example.org/source'), findsOneWidget);
    expect(find.textContaining('CC BY-SA 4.0'), findsWidgets);
    await t.pageBack();
    await _frames(t, 4);

    // 一次資料（憲法の条文）
    await t.enterText(find.byKey(const ValueKey('search-field')), '憲法9条');
    await _frames(t, 6);
    expect(find.text('一次資料（公的な機関のデータ）'), findsOneWidget);
    await t.tap(find.textContaining('第九条'));
    await _frames(t, 6);
    expect(find.byKey(const ValueKey('doc-line')), findsNWidgets(2));
    expect(find.textContaining('出典（一次情報）：e-Gov'), findsOneWidget);
    await t.pageBack();
    await _frames(t, 4);
    await t.enterText(find.byKey(const ValueKey('search-field')), '光合成');
    await _frames(t, 6);

    // 教科でしぼる
    await t.ensureVisible(find.byKey(const ValueKey('search-subject-社会')));
    await t.tap(find.byKey(const ValueKey('search-subject-社会')));
    await _frames(t, 4);
    expect(find.byKey(const ValueKey('search-none')), findsOneWidget);
    await t.ensureVisible(find.byKey(const ValueKey('search-subject-all')));
    await t.tap(find.byKey(const ValueKey('search-subject-all')));
    await _frames(t, 4);

    // 翻訳
    await t.tap(find.text('翻訳'));
    await t.enterText(find.byKey(const ValueKey('search-field')), 'はしる');
    await _frames(t, 8);
    expect(find.text('run'), findsWidgets);
    expect(find.text('courir'), findsOneWidget);
    expect(find.text('correre'), findsOneWidget);
    expect(find.text('跑'), findsOneWidget);
    expect(find.text('달리다'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('ネットにつながらず、データもないときは、つながる場所での準備を案内する', (t) async {
    final pack = OfflinePack(
      storage: MemoryPackStorage(),
      bases: ['https://example.com/'],
    );
    await openScreen(t, OfflineSearchScreen(pack: pack));
    await _frames(t);
    expect(find.byKey(const ValueKey('search-error')), findsOneWidget);
    expect(find.byKey(const ValueKey('search-download')), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('一度入れたら、ネットがなくても使える', (t) async {
    final storage = _storage();
    final pack = OfflinePack(storage: storage, bases: ['https://example.com/']);
    await pack.install(await pack.remoteManifest());
    OfflinePack.forget();
    // ネットを切る
    final offline = MemoryPackStorage()..files.addAll(storage.files);
    await openScreen(
      t,
      OfflineSearchScreen(
        pack: OfflinePack(storage: offline, bases: ['https://example.com/']),
      ),
    );
    await _frames(t);
    await t.enterText(find.byKey(const ValueKey('search-field')), 'こうごうせい');
    await _frames(t, 6);
    expect(find.text('光合成'), findsWidgets);
    expect(offline.downloaded, isEmpty);
    expect(t.takeException(), isNull);
  });
}
