// Vorschaubilder der Farbhilfe. Läuft nur mit --update-goldens.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/core/stil.dart';
import 'package:gluckspfennig/games/board/seats.dart';
import 'package:gluckspfennig/games/eins/eins_card.dart';
import 'package:gluckspfennig/games/eins/eins_engine.dart';
import 'package:gluckspfennig/games/extra/kit.dart';
import 'package:gluckspfennig/games/quatro/quatro_engine.dart';
import 'package:gluckspfennig/games/quatro/quatro_screen.dart';

import 'screens_test.dart' show loadFonts;

void main() {
  testWidgets('farbhilfe', (t) async {
    await t.runAsync(loadFonts);
    farbzeichen.value = true;
    addTearDown(() => farbzeichen.value = false);
    t.view.physicalSize = const Size(760, 620);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final karten = <(EinsFace, bool)>[
      for (final c in lightColors) (EinsFace(EinsKind.number, color: c, number: 6), false),
      for (final c in darkColors) (EinsFace(EinsKind.number, color: c, number: 4), true),
      (const EinsFace(EinsKind.drawTwo, color: EinsColor.red), false),
      (const EinsFace(EinsKind.reverse, color: EinsColor.blue), false),
      (const EinsFace(EinsKind.wild), false),
      (const EinsFace(EinsKind.wildDrawFour), false),
      (const EinsFace(EinsKind.number, color: EinsColor.green, number: 2, flexColor: EinsColor.red), false),
      (const EinsFace(EinsKind.number, color: EinsColor.yellow, number: 9, flexColor: EinsColor.blue), false),
      (const EinsFace(EinsKind.wild), true),
    ];
    await t.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: ColoredBox(
        color: const Color(0xFF1F5C46),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            Wrap(spacing: 8, runSpacing: 8, children: [for (final (f, d) in karten) CustomPaint(size: const Size(84, 126), painter: ArtPaint((c, s) => paintEinsCard(c, Offset.zero & s, f, dark: d)))]),
            const SizedBox(height: 16),
            Wrap(spacing: 8, children: [
              for (final c in lightColors) TileView(tile: QTile(0, c, 5), size: 60),
              for (final c in lightColors) TileView(tile: QTile(0, c, 3, TileKind.swap), size: 44),
            ]),
            const SizedBox(height: 16),
            Row(children: [
              for (var i = 0; i < 6; i++)
                CustomPaint(size: const Size(60, 60), painter: ArtPaint((c, s) {
                  c.drawCircle(s.center(Offset.zero), 24, Paint()..color = seatColors[i]);
                  malFarbzeichen(c, s.center(Offset.zero), 14, i);
                })),
              for (var i = 0; i < 6; i++) Padding(padding: const EdgeInsets.all(6), child: CircleAvatar(radius: 8, backgroundColor: seatColors[i], child: Farbzeichen(i, size: 13))),
            ]),
          ]),
        ),
      ),
    ));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/f_farbhilfe.png'));
  });
}
