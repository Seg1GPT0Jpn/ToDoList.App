import 'package:material_ui/material_ui.dart';
import 'package:tsuzuri_tools/tsuzuri_tools.dart';

import '../weather/weather_page.dart';
import 'gemini_translate.dart';

/// ホームのいちばん下の「ツール」（天気・地図・電卓・翻訳・文書・表計算・プレゼン）
class ToolsCard extends StatelessWidget {
  const ToolsCard({super.key, required this.isSchoolDay});

  /// その日が登校日か（天気の画面の自宅待機の予測に使う）
  final bool Function(DateTime day) isSchoolDay;

  void _push(BuildContext context, Widget page) => Navigator.of(
    context,
    rootNavigator: true,
  ).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final items = <(String, IconData, Color, VoidCallback)>[
      (
        '天気',
        Icons.wb_sunny_outlined,
        const Color(0xFFF59E0B),
        () => openWeather(context, isSchoolDay: isSchoolDay),
      ),
      (
        '地図',
        Icons.map_outlined,
        const Color(0xFF10B981),
        () => _push(context, const MapToolPage()),
      ),
      (
        '電卓',
        Icons.calculate_outlined,
        const Color(0xFF6366F1),
        () => _push(context, const CalculatorPage()),
      ),
      (
        '翻訳',
        Icons.translate,
        const Color(0xFF0EA5E9),
        () => _push(
          context,
          TranslatorPage(
            engine: FallbackEngine(GeminiTranslateEngine(), MyMemoryEngine()),
          ),
        ),
      ),
      (
        '文書',
        Icons.description_outlined,
        const Color(0xFF2B579A),
        () => _push(context, const OfficeListPage(kind: OfficeKind.doc)),
      ),
      (
        '表計算',
        Icons.grid_on,
        const Color(0xFF217346),
        () => _push(context, const OfficeListPage(kind: OfficeKind.sheet)),
      ),
      (
        'プレゼン',
        Icons.slideshow_outlined,
        const Color(0xFFD24726),
        () => _push(context, const OfficeListPage(kind: OfficeKind.slides)),
      ),
    ];
    return Card(
      key: const ValueKey('home-tools'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.handyman_outlined, size: 20, color: cs.primary),
                const SizedBox(width: 8),
                Text('ツール', style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, c) {
                final perRow = c.maxWidth >= 480 ? 7 : 4;
                final w = (c.maxWidth - (perRow - 1) * 8) / perRow;
                return Wrap(
                  spacing: 8,
                  runSpacing: 10,
                  children: [
                    for (final (label, icon, color, onTap) in items)
                      SizedBox(
                        width: w,
                        child: InkWell(
                          key: ValueKey('home-tool-$label'),
                          borderRadius: BorderRadius.circular(12),
                          onTap: onTap,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Column(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(icon, color: color),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  label,
                                  style: const TextStyle(fontSize: 12),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
