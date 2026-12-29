import 'package:flutter/material.dart';
import 'package:rpg_game/rpg_game.dart' show SearchLang;

import '../search/offline_pack.dart';

// 便利ツールは開いたときにはじめて読みこむ（はじめの読みこみを軽くする）
import 'package:tsuzuri_tools/tsuzuri_tools.dart' deferred as tools;

/// 便利グッズの道具（天気・地図・電卓・翻訳・文書・表計算・プレゼン）
enum ToolKind {
  weather('天気', '今の天気・1時間ごと・7日間。場所をいくつも登録できる', Icons.wb_sunny_outlined),
  map('地図', '住所や駅を探す・現在地・場所を保存・Google マップで道順', Icons.map_outlined),
  calculator('電卓', 'ふつうの計算と関数電卓（sin・log・√ など）。履歴つき', Icons.calculate_outlined),
  translator(
    '翻訳',
    '日本語・英語・中国語・韓国語・フランス語・イタリア語・ポルトガル語・スペイン語 ほか30言語',
    Icons.translate,
  ),
  doc(
    '文書（Word）',
    '見出し・箇条書きで書いて、Word ファイル（.docx）に書き出せる',
    Icons.description_outlined,
  ),
  sheet(
    '表計算（Excel）',
    'SUM・AVERAGE などの式が使える表。Excel ファイル（.xlsx）に書き出せる',
    Icons.grid_on,
  ),
  slides(
    'プレゼン（PowerPoint）',
    'スライドを作ってそのまま発表。PowerPoint ファイル（.pptx）に書き出せる',
    Icons.slideshow_outlined,
  );

  const ToolKind(this.label, this.description, this.icon);
  final String label;
  final String description;
  final IconData icon;
}

/// 道具を読みこんでから開く
class ToolScreen extends StatefulWidget {
  const ToolScreen(this.kind, {super.key});

  final ToolKind kind;

  @override
  State<ToolScreen> createState() => _ToolScreenState();
}

class _ToolScreenState extends State<ToolScreen> {
  late final Future<void> _load = tools.loadLibrary();

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _load,
    builder: (context, snap) {
      if (snap.hasError) {
        return Scaffold(
          appBar: AppBar(title: Text(widget.kind.label)),
          body: const Center(child: Text('読みこめませんでした。ネットにつながっているか確かめてください。')),
        );
      }
      if (snap.connectionState != ConnectionState.done) {
        return Scaffold(
          appBar: AppBar(title: Text(widget.kind.label)),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
      return switch (widget.kind) {
        ToolKind.weather => tools.WeatherToolPage(),
        ToolKind.map => tools.MapToolPage(),
        ToolKind.calculator => tools.CalculatorPage(),
        ToolKind.translator => tools.TranslatorPage(offline: offlineTranslate),
        ToolKind.doc => tools.OfficeListPage(kind: tools.OfficeKind.doc),
        ToolKind.sheet => tools.OfficeListPage(kind: tools.OfficeKind.sheet),
        ToolKind.slides => tools.OfficeListPage(kind: tools.OfficeKind.slides),
      };
    },
  );
}

/// ネットがないとき：オフライン検索のデータ（辞書・英和辞典・言語間リンク）で単語を訳す。
/// データを入れていない・見つからないときは null
Future<String?> offlineTranslate(String text, String from, String to) async {
  final target = SearchLang.byCode(to.startsWith('zh') ? 'zh' : to);
  if (target == null) return null;
  final index = await OfflinePack().load();
  if (index == null) return null;
  final hits = <String>{
    for (final t in await index.translate(text.trim()))
      if (t.lang == target) t.text,
  };
  return hits.isEmpty ? null : hits.take(5).join(' ／ ');
}
