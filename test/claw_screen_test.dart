import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/claw/claw3d_screen.dart';
import 'package:gluckspfennig/games/claw/claw_screen.dart';

import 'widget_test.dart' show pumpApp, sizes;

Future<void> tapText(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump();
}

Future<TestGesture> hold(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pump();
  return tester.startGesture(tester.getCenter(find.text(text)));
}

Future<void> frames(WidgetTester tester, double seconds) async {
  for (var t = 0.0; t < seconds; t += 0.05) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  for (final size in ['Handy klein', 'Handy', 'Desktop']) {
    testWidgets('Greifautomat 3D: zielen in beiden Ansichten, erst „Absenken“ senkt ab ($size)', (tester) async {
      await pumpApp(tester, sizes[size]!, screen: const Claw3dScreen(seed: 5));
      await tapText(tester, find.byType(Switch));
      await tapText(tester, find.textContaining('Einsatz:'));
      expect(find.text('Absenken'), findsOneWidget);
      // Rechts fahren (gedrückt halten)
      final g = await hold(tester, 'rechts ▶');
      await frames(tester, 1.2);
      await g.up();
      // Ohne „Absenken“ passiert nichts, auch nach mehreren Sekunden
      await frames(tester, 3);
      expect(find.text('Absenken'), findsOneWidget);
      expect(find.textContaining('Zielhilfe'), findsWidgets);
      // Seitenansicht, nach hinten korrigieren
      await tapText(tester, find.text('Ansicht: Seite'));
      expect(find.text('hinten ▶'), findsOneWidget);
      final g2 = await hold(tester, 'hinten ▶');
      await frames(tester, 0.8);
      await g2.up();
      await tapText(tester, find.text('Ansicht: vorn'));
      await tapText(tester, find.text('Absenken'));
      await frames(tester, 14);
      expect(tester.takeException(), isNull);
      expect(find.textContaining(RegExp('Daneben|herausgerutscht|abgerutscht|\\+')), findsOneWidget);
      expect(find.textContaining('Einsatz:'), findsOneWidget, reason: 'Runde beendet');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('Greifautomat: viele Runden mit Herausfallen ohne Fehler ($size)', (tester) async {
      await pumpApp(tester, sizes[size]!, screen: const ClawScreen(seed: 8));
      await tapText(tester, find.byType(Switch));
      for (var round = 0; round < 8; round++) {
        await tapText(tester, find.textContaining('Einsatz:'));
        final g = await hold(tester, 'Fahren');
        await frames(tester, 0.6 + (round % 4) * 0.7);
        await g.up();
        await frames(tester, 9);
        expect(tester.takeException(), isNull, reason: 'Runde $round');
        expect(find.textContaining('Einsatz:'), findsOneWidget, reason: 'Runde $round beendet');
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });
  }
}
