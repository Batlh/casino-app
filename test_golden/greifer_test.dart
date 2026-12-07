// Vorschaubilder Greifautomat (Zielhilfe, herausfallender Preis) und Greifautomat 3D. Läuft nur mit --update-goldens.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/core/settings.dart';
import 'package:gluckspfennig/core/sfx.dart';
import 'package:gluckspfennig/core/wallet.dart';
import 'package:gluckspfennig/games/claw/claw3d_screen.dart';
import 'package:gluckspfennig/games/claw/claw_screen.dart';
import 'package:gluckspfennig/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show loadFonts;

void main() {
  Future<void> start(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    SharedPreferences.setMockInitialValues({'settings.clawAimHelp': true});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(GluckspfennigApp(wallet: Wallet(prefs), sfx: Sfx(prefs, silent: true), settings: Settings(prefs)));
    await tester.pump();
    tester.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute<void>(builder: (_) => screen));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> snap(String name) => expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));

  Future<void> frames(WidgetTester tester, double seconds) async {
    for (var t = 0.0; t < seconds; t += 0.05) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('Greifautomat mit Zielhilfe und Herausfallen', (tester) async {
    await tester.runAsync(loadFonts);
    await start(tester, const ClawScreen(seed: 8));
    await snap('greifer_start');
    for (var round = 0; round < 4; round++) {
      await tester.tap(find.textContaining('Einsatz:'));
      await tester.pump();
      final g = await tester.startGesture(tester.getCenter(find.text('Fahren')));
      await frames(tester, 1.0 + round * 0.6);
      await snap('greifer_r${round}_zielen');
      await g.up();
      // Absenken, Greifen, Hochfahren, Rückfahrt: Bildfolge
      for (var i = 0; i < 16; i++) {
        await frames(tester, 0.4);
        await snap('greifer_r${round}_t${(i + 1) * 4}');
      }
      await frames(tester, 3);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('Greifautomat 3D', (tester) async {
    await tester.runAsync(loadFonts);
    await start(tester, const Claw3dScreen(seed: 5));
    await snap('greifer3d_start_vorn');
    await tester.tap(find.textContaining('Einsatz:'));
    await tester.pump();
    final g = await tester.startGesture(tester.getCenter(find.text('rechts ▶')));
    await frames(tester, 2.2);
    await g.up();
    await frames(tester, 0.2);
    await snap('greifer3d_zielen_vorn');
    await tester.tap(find.text('Ansicht: Seite'));
    await tester.pump();
    await snap('greifer3d_zielen_seite');
    final g2 = await tester.startGesture(tester.getCenter(find.text('hinten ▶')));
    await frames(tester, 1.0);
    await g2.up();
    await frames(tester, 0.2);
    await snap('greifer3d_korrigiert_seite');
    await tester.tap(find.text('Ansicht: vorn'));
    await tester.pump();
    await snap('greifer3d_korrigiert_vorn');
    await tester.tap(find.text('Absenken'));
    for (var i = 0; i < 14; i++) {
      await frames(tester, 0.5);
      await snap('greifer3d_t${(i + 1) * 5}');
    }
    await frames(tester, 4);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
