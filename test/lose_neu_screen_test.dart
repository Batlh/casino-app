import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/lose/lose_screens.dart';

import 'widget_test.dart' show pumpApp, sizes;

void main() {
  for (final size in ['Handy klein', 'Handy', 'Handy quer', 'Desktop']) {
    testWidgets('Neue Rubbellose ohne Layoutfehler: $size', (tester) async {
      for (final name in ['Sternenreihe', 'Zahlenduell', 'Würfelwerk', 'Wortschatz', 'Rasterfund', 'Kristallpfad', 'Sternzeichen', 'Einundzwanzig', 'Kreuzwort', 'Zwanzigfach', 'Doppelzone', 'Symbolkasse', 'Viererpack', 'Glückssieben', 'Traumrente', 'Adventskalender']) {
        await pumpApp(tester, sizes[size]!, screen: const RubbelScreen(seed: 3));
        await tester.ensureVisible(find.textContaining(name).first);
        await tester.pump();
        await tester.tap(find.textContaining(name).first);
        await tester.pump();
        await tester.tap(find.textContaining('Los kaufen:'));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '$name gekauft bei $size');
        final area = tester.getCenter(find.byType(CustomPaint).last);
        await tester.dragFrom(area - const Offset(60, 0), const Offset(120, 20));
        await tester.pump();
        await tester.tap(find.text('Alles aufrubbeln'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull, reason: '$name aufgedeckt bei $size');
        expect(find.textContaining(RegExp('Gewonnen|Einsatz zurück|Kleiner Gewinn|Niete')), findsOneWidget, reason: name);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 4));
    });
  }
}
