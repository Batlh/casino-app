import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/lose/lose_engine.dart';
import 'package:gluckspfennig/games/lose/lose_screens.dart';

import 'widget_test.dart' show pumpApp, sizes;

/// Sorte über die Aufklappliste wählen.
Future<void> waehleLos(WidgetTester tester, String id) async {
  await tester.tap(find.byKey(const ValueKey('loswahl')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  final eintrag = find.byKey(ValueKey('los:$id'));
  await tester.ensureVisible(eintrag);
  await tester.pump();
  await tester.tap(eintrag);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

/// Alles aufdecken und einen Ablauf (Glücksrad, Kettenfall, Wachsendes Feld) zu Ende laufen lassen.
Future<void> aufrubbeln(WidgetTester tester) async {
  await tester.tap(find.text('Alles aufrubbeln'));
  await tester.pump();
  for (var i = 0; i < 60 && find.text('Überspringen').evaluate().isNotEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  for (final size in ['Handy klein', 'Handy', 'Handy quer', 'Desktop']) {
    testWidgets('Neue Rubbellose ohne Layoutfehler: $size', (tester) async {
      for (final sorte in rubbelSorten) {
        final name = sorte.name;
        await pumpApp(tester, sizes[size]!, screen: const RubbelScreen(seed: 3));
        await waehleLos(tester, sorte.id);
        await tester.tap(find.textContaining('Los kaufen:'));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '$name gekauft bei $size');
        final area = tester.getCenter(find.byType(CustomPaint).last);
        await tester.dragFrom(area - const Offset(60, 0), const Offset(120, 20));
        await tester.pump();
        await aufrubbeln(tester);
        expect(tester.takeException(), isNull, reason: '$name aufgedeckt bei $size');
        expect(find.textContaining(RegExp('Gewonnen|Einsatz zurück|Kleiner Gewinn|Niete')), findsOneWidget, reason: name);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 4));
    });
  }

  testWidgets('Aufklappliste: Land filtern, alle Sorten erreichbar, während des Rubbelns gesperrt', (tester) async {
    await pumpApp(tester, sizes['Handy klein']!, screen: const RubbelScreen(seed: 3));
    await tester.tap(find.byKey(const ValueKey('losland')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.textContaining('Luxemburg (').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('loswahl')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    for (final s in rubbelSorten) {
      expect(find.byKey(ValueKey('los:${s.id}')), s.land == 'Luxemburg' ? findsOneWidget : findsNothing, reason: s.name);
    }
    final lux = rubbelSorten.lastWhere((s) => s.land == 'Luxemburg');
    await tester.tap(find.byKey(ValueKey('los:${lux.id}')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.textContaining('Los kaufen:'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('loswahl')), warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(ValueKey('los:${lux.id}')), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('Aufklappliste bei den Pull-Tabs', (tester) async {
    await pumpApp(tester, sizes['Handy klein']!, screen: const PullTabScreen(seed: 3));
    for (final s in pullSorten) {
      await waehleLos(tester, s.id);
      expect(find.textContaining('${s.name} ·'), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  });
}
