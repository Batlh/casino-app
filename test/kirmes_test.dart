import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/geschick/geschick_screens.dart';
import 'package:gluckspfennig/games/kirmes/kirmes_screens.dart';
import 'package:gluckspfennig/ui/widgets.dart';

import 'widget_test.dart' show pumpApp, sizes;

/// Spiele mit Bildtakt wirklich laufen lassen: kein Fehler im Spielverlauf, Runde kommt zum Ende.
void main() {
  Future<void> bilder(WidgetTester t, int n) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
  }

  Future<void> ende(WidgetTester t) async {
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  }

  Finder feld() => find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == 'ArtPaint').first;

  testWidgets('Hau den Lukas: drei Schläge bis zum Ende', (t) async {
    await pumpApp(t, sizes['Handy']!, screen: const LukasScreen());
    for (var i = 0; i < 3; i++) {
      await t.tap(find.text('Zuschlagen'));
      await bilder(t, 140);
    }
    expect(find.text('Nochmal'), findsOneWidget);
    expect(find.textContaining('Bester Schlag'), findsOneWidget);
    await ende(t);
  });

  testWidgets('Dosenwerfen: drei Bälle', (t) async {
    await pumpApp(t, sizes['Handy']!, screen: const DosenScreen());
    for (var i = 0; i < 3; i++) {
      await t.dragFrom(t.getCenter(feld()) + const Offset(0, 120), const Offset(0, -170));
      await bilder(t, 70);
    }
    expect(find.textContaining(RegExp('Runde 1 abgeräumt|Nochmal')), findsWidgets);
    await ende(t);
  });

  testWidgets('Schießbude: volle Zeit', (t) async {
    await pumpApp(t, sizes['Handy']!, screen: const SchiessbudeScreen());
    await t.tap(find.text('Start'));
    for (var i = 0; i < 65; i++) {
      await t.tapAt(t.getCenter(feld()) + Offset((i % 7 - 3) * 30, (i % 3 - 1) * 70));
      await bilder(t, 20);
    }
    expect(find.text('Nochmal'), findsOneWidget);
    await ende(t);
  });

  testWidgets('Kugelrollen: neun Kugeln', (t) async {
    await pumpApp(t, sizes['Handy']!, screen: const KugelrollenScreen());
    for (var i = 0; i < 9; i++) {
      await t.flingFrom(t.getCenter(feld()) + const Offset(0, 150), Offset(i * 4.0 - 16, -200), 400 + i * 180);
      await bilder(t, 290);
    }
    expect(find.text('Nochmal'), findsOneWidget);
    await ende(t);
  });

  testWidgets('Kamelrennen: Rennen endet', (t) async {
    await pumpApp(t, sizes['Handy']!, screen: const KamelScreen());
    await t.tap(find.widgetWithText(ActionButton, 'Start'));
    for (var i = 0; i < 60 && find.text('Nochmal').evaluate().isEmpty; i++) {
      await bilder(t, 27);
      if (find.text('Kugel rollen').evaluate().isNotEmpty) await t.tap(find.text('Kugel rollen'));
    }
    await bilder(t, 3);
    expect(find.text('Nochmal'), findsOneWidget);
    await ende(t);
  });

  testWidgets('Turmstapel: ablegen bis zum Umkippen', (t) async {
    await pumpApp(t, sizes['Handy']!, screen: const TurmScreen());
    await t.tap(find.widgetWithText(ActionButton, 'Start'));
    for (var i = 0; i < 20 && find.text('Nochmal').evaluate().isEmpty; i++) {
      await bilder(t, 11);
      if (find.text('Ablegen').evaluate().isNotEmpty) await t.tap(find.text('Ablegen'));
      if (find.text('150 nehmen').evaluate().isNotEmpty) await t.tap(find.text('150 nehmen'));
      await t.pump();
    }
    expect(find.text('Nochmal'), findsOneWidget);
    await ende(t);
  });

  testWidgets('Schlange läuft gegen die Wand, Steinbrecher und Schlägerduell laufen', (t) async {
    await pumpApp(t, sizes['Handy']!, screen: const SchlangeScreen(seed: 1));
    await t.tap(find.text('Start'));
    await bilder(t, 90);
    expect(find.text('Nochmal'), findsOneWidget);
    await pumpApp(t, sizes['Handy']!, screen: const SteinbrecherScreen(seed: 1));
    for (var i = 0; i < 8; i++) {
      final b = find.widgetWithText(ActionButton, 'Start');
      if (b.evaluate().isNotEmpty) await t.tap(b);
      await bilder(t, 200);
    }
    expect(t.takeException(), isNull);
    await pumpApp(t, sizes['Handy']!, screen: const SchlaegerScreen(seed: 1));
    await t.tap(find.widgetWithText(ActionButton, 'Start'));
    for (var i = 0; i < 80 && find.text('Pause').evaluate().isNotEmpty || i == 0; i++) {
      await bilder(t, 60);
    }
    expect(find.textContaining(RegExp('Gewonnen|Computer gewinnt')), findsOneWidget);
    await ende(t);
  });
}
