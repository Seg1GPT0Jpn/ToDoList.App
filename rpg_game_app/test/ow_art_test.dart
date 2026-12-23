import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_game/rpg_game.dart';
import 'package:rpg_game_app/overworld/ow_art.dart';

void main() {
  test('どの場所の絵も、エラーなく描ける', () async {
    final out = Platform.environment['OW_SHOTS'];
    for (final a in [...Overworld.areas, for (final c in CaveDef.all) c.area]) {
      final art = OverworldArt(Overworld.mapOf(a.id));
      await art.prepare();
      final rec = ui.PictureRecorder();
      final c = ui.Canvas(rec);
      art.paintGround(c, null);
      art.paintObjects(c, null);
      final pic = rec.endRecording();
      if (out != null) {
        final img = await pic.toImage(art.w * 32, art.h * 32);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('$out/${a.id}.png').writeAsBytesSync(png!.buffer.asUint8List());
        img.dispose();
      }
      pic.dispose();
      expect(art.ground, isNotNull);
      art.dispose();
    }
  });
}
