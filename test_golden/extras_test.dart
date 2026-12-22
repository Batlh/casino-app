// Vorschaubilder von Laden, Vitrine, Spieleabend und Lobby. Läuft nur mit --update-goldens.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/core/settings.dart';
import 'package:gluckspfennig/core/sfx.dart';
import 'package:gluckspfennig/core/wallet.dart';
import 'package:gluckspfennig/main.dart';
import 'package:gluckspfennig/ui/extras_screens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show loadFonts;

void main() {
  for (final (name, screen, size) in [
    ('laden', const LadenScreen(), const Size(393, 1000)),
    ('vitrine', const VitrineScreen(), const Size(393, 852)),
    ('spieleabend', const SpieleabendScreen(), const Size(393, 1000)),
    ('lobby', null, const Size(393, 852)),
    ('lobby_kinder', null, const Size(393, 1000)),
  ]) {
    testWidgets(name, (t) async {
      await t.runAsync(loadFonts);
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({
        'save.vitrine': '{"anzahl":[9,3,1,2,0]}',
        'save.spieleabend': '{"leute":["Anna","Ben","Cem"],"runden":[{"spiel":"Kniffel","punkte":{"Ben":3,"Cem":1,"Anna":0}}]}',
        if (name == 'lobby_kinder') 'settings.kinderModus': true,
      });
      final prefs = await SharedPreferences.getInstance();
      await t.pumpWidget(GluckspfennigApp(wallet: Wallet(prefs), sfx: Sfx(prefs, silent: true), settings: Settings(prefs)));
      await t.pump();
      if (screen != null) t.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute<void>(builder: (_) => screen));
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/y_$name.png'));
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 4));
    });
  }
}
