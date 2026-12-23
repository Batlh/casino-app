import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/lege/lege_screens.dart';
import 'package:gluckspfennig/ui/zeiger.dart';

import 'extras_test.dart' show app;
import 'widget_test.dart' show pumpApp;

void main() {
  testWidgets('Zeiger: bewegen, tippen, ziehen, blättern, Textfeld', (t) async {
    t.view.physicalSize = const Size(400, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    var tipps = 0, zurueck = 0;
    var zug = 0.0;
    final rollen = ScrollController();
    addTearDown(rollen.dispose);
    Widget probe(bool an) => MaterialApp(
          builder: (_, c) => ZeigerSteuerung(aktiv: an, zurueck: () => zurueck++, child: c!),
          home: Scaffold(
            body: Column(children: [
              const TextField(),
              SizedBox(height: 200, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => tipps++, child: const SizedBox.expand())),
              GestureDetector(behavior: HitTestBehavior.opaque, onPanUpdate: (d) => zug += d.delta.dx, child: const SizedBox(height: 250, width: 400)),
              Expanded(child: ListView(controller: rollen, children: [for (var i = 0; i < 40; i++) SizedBox(height: 40, child: Text('$i'))])),
            ]),
          ),
        );
    await t.pumpWidget(probe(false));
    await t.pump();
    final z = t.state<ZeigerSteuerungState>(find.byType(ZeigerSteuerung));
    Future<void> halte(LogicalKeyboardKey k, bool Function() bis) async {
      await t.sendKeyDownEvent(k);
      for (var i = 0; i < 400 && !bis(); i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      await t.sendKeyUpEvent(k);
      await t.pump(const Duration(milliseconds: 16));
      expect(bis(), isTrue);
    }

    // Ausgeschaltet passiert nichts
    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    expect(z.ort.value, isNull);
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpWidget(probe(true));
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(z.ort.value, const Offset(200, 400));
    await halte(LogicalKeyboardKey.arrowUp, () => z.ort.value!.dy < 200);
    await t.sendKeyEvent(LogicalKeyboardKey.gameButtonA);
    await t.pump();
    expect(tipps, 1);
    // Ziehen: gedrückt halten und bewegen
    await halte(LogicalKeyboardKey.arrowDown, () => z.ort.value!.dy > 330);
    await t.sendKeyDownEvent(LogicalKeyboardKey.space);
    await halte(LogicalKeyboardKey.arrowRight, () => zug > 60);
    await t.sendKeyUpEvent(LogicalKeyboardKey.space);
    // Blättern mit der Schultertaste und am unteren Rand
    await halte(LogicalKeyboardKey.arrowDown, () => z.ort.value!.dy > 700);
    await t.sendKeyEvent(LogicalKeyboardKey.gameButtonRight1);
    await t.pump();
    expect(rollen.offset, greaterThan(100));
    final vor = rollen.offset;
    await halte(LogicalKeyboardKey.arrowDown, () => rollen.offset > vor + 100);
    await t.sendKeyEvent(LogicalKeyboardKey.gameButtonB);
    expect(zurueck, 1);
    // Im Textfeld gehören Pfeile und Leertaste dem Text, ein echter Finger blendet den Zeiger aus
    await t.tap(find.byType(TextField));
    await t.pump();
    expect(z.ort.value, isNull);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    expect(z.ort.value, isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Zeiger in der ganzen App: Kachel öffnen, mit B zurück', (t) async {
    await pumpApp(t, const Size(1000, 800));
    app(t).settings.zeiger = true;
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    final z = t.state<ZeigerSteuerungState>(find.byType(ZeigerSteuerung));
    await t.sendKeyEvent(LogicalKeyboardKey.gameButtonA);
    expect(z.ort.value, const Offset(500, 400));
    t.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute<void>(builder: (_) => const ElfScreen()));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(ElfScreen), findsOneWidget);
    // Der Pfeil bewegt auch über einem Spiel den Zeiger
    await t.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(milliseconds: 50));
    await t.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
    expect(z.ort.value!.dx, lessThan(500));
    await t.sendKeyEvent(LogicalKeyboardKey.gameButtonB);
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(ElfScreen), findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });
}
