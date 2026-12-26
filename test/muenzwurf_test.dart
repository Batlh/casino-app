import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/core/scope.dart';
import 'package:gluckspfennig/ui/muenzwurf_screen.dart';

import 'widget_test.dart' show pumpApp, sizes;

void main() {
  for (final e in sizes.entries) {
    testWidgets('Münzwurf ohne Layoutfehler, kostet nichts: ${e.key}', (tester) async {
      await pumpApp(tester, e.value, screen: const MuenzwurfScreen(seed: 4));
      final wallet = AppScope.of(tester.element(find.byType(MuenzwurfScreen))).wallet;
      final vorher = wallet.balance;
      expect(find.text('Kopf oder Zahl?'), findsOneWidget);
      var kopf = 0, zahl = 0;
      for (var i = 0; i < 12; i++) {
        await tester.tap(find.byType(ElevatedButton).evaluate().isEmpty ? find.textContaining(RegExp('Münze werfen|Noch einmal')) : find.byType(ElevatedButton));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text('…'), findsOneWidget);
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        find.text('Kopf').evaluate().isNotEmpty ? kopf++ : zahl++;
        expect(find.text('Kopf').evaluate().length + find.text('Zahl').evaluate().length, 1);
      }
      expect(kopf, greaterThan(0));
      expect(zahl, greaterThan(0));
      expect(find.text('Kopf $kopf-mal, Zahl $zahl-mal'), findsOneWidget);
      expect(wallet.balance, vorher);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Münzwurf: Tippen auf die Münze wirft, im Flug passiert nichts, Verlassen im Flug ist erlaubt', (tester) async {
    await pumpApp(tester, const Size(393, 852), screen: const MuenzwurfScreen(seed: 1));
    final muenze = find.byWidgetPredicate((w) => w is CustomPaint && w.painter is MuenzePainter);
    await tester.tap(muenze);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(muenze);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.textContaining('-mal'), findsNothing);
    await tester.tap(muenze);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
  });
}
