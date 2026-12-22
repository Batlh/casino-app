// Vorschaubilder der Spiele aus lobby_extra.dart und ihrer Lobbybilder. Läuft nur mit --update-goldens.
// Auswahl über --name, z. B. --name Sudoku

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/core/settings.dart';
import 'package:gluckspfennig/core/sfx.dart';
import 'package:gluckspfennig/core/wallet.dart';
import 'package:gluckspfennig/games/extra/kit.dart';
import 'package:gluckspfennig/main.dart';
import 'package:gluckspfennig/ui/lobby_extra.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show loadFonts;

String datei(String n) => n.replaceAll(RegExp('[^A-Za-z0-9ÄÖÜäöüß]'), '_');

/// Knöpfe, die nach dem Öffnen gedrückt werden, damit man das Spiel in Aktion sieht.
const druecken = ['Karten geben', 'Setzen: 3 × 50', 'Zufallstipp', 'Kugel fallen lassen', 'Leicht', 'Ein Gegner', 'Los geht’s', 'Würfeln', 'Start'];

void main() {
  final bereiche = {'casino': casinoExtra, 'karten': kartenExtra, 'brett': brettExtra, 'wuerfel': wuerfelExtra, 'kirmes': kirmesExtra, 'raetsel': raetselExtra};
  bereiche.forEach((b, liste) {
    testWidgets('Lobbybilder $b', (tester) async {
      if (liste.isEmpty) return;
      await tester.runAsync(loadFonts);
      tester.view.physicalSize = Size(1200, 220.0 * (liste.length / 4).ceil());
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Wrap(children: [
          for (final e in liste)
            Container(width: 290, height: 210, margin: const EdgeInsets.all(5), color: e.color, child: CustomPaint(painter: ArtPaint(e.art))),
        ]),
      ));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/x_lobby_$b.png'));
    });
    for (final e in liste) {
      testWidgets('Bild $b ${e.name}', (tester) async {
        await tester.runAsync(loadFonts);
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        await tester.pumpWidget(GluckspfennigApp(wallet: Wallet(prefs), sfx: Sfx(prefs, silent: true), settings: Settings(prefs)));
        await tester.pump();
        tester.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute<void>(builder: (_) => e.build()));
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
        for (final d in druecken) {
          final f = find.textContaining(d);
          if (f.evaluate().isEmpty) continue;
          await tester.tap(f.first, warnIfMissed: false);
          for (var i = 0; i < 5; i++) {
            await tester.pump(const Duration(milliseconds: 200));
          }
        }
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/x_${b}_${datei(e.name)}.png'));
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 6));
      });
    }
  });
}
