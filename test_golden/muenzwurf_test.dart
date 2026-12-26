// Vorschaubilder Münzwurf. Läuft nur mit --update-goldens.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/ui/muenzwurf_screen.dart';

import '../test/widget_test.dart' show pumpApp;
import 'screens_test.dart' show loadFonts;

void main() => testWidgets('Münzwurf', (tester) async {
      await tester.runAsync(loadFonts);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await pumpApp(tester, const Size(393, 852), screen: const MuenzwurfScreen(seed: 4));
      Future<void> snap(String n) => expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$n.png'));
      await snap('muenze_start');
      final seiten = <String>{};
      for (var i = 0; i < 12 && seiten.length < 2; i++) {
        await tester.tap(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is MuenzePainter));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 330));
        if (i == 0) await snap('muenze_flug');
        await tester.pump(const Duration(seconds: 2));
        await tester.pump();
        final n = find.text('Kopf').evaluate().isNotEmpty ? 'kopf' : 'zahl';
        if (seiten.add(n)) await snap('muenze_$n');
      }
    });
