import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/core/settings.dart';
import 'package:gluckspfennig/core/sfx.dart';
import 'package:gluckspfennig/core/wallet.dart';
import 'package:gluckspfennig/games/lose/lose_engine.dart';
import 'package:gluckspfennig/games/lose/lose_screens.dart';
import 'package:gluckspfennig/games/lose/nachziehung.dart';
import 'package:gluckspfennig/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'lose_neu_screen_test.dart' show aufrubbeln, waehleLos;

void main() {
  RubbelSorte sorte(RubbelKind k) => rubbelSorten.firstWhere((s) => s.kind == k);

  Future<Wallet> start(WidgetTester tester, {int seed = 1, Map<String, Object> werte = const {}}) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'wallet.balance': 1000000, ...werte});
    final prefs = await SharedPreferences.getInstance();
    final wallet = Wallet(prefs);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(GluckspfennigApp(wallet: wallet, sfx: Sfx(prefs, silent: true), settings: Settings(prefs)));
    await tester.pump();
    tester.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute<void>(builder: (_) => RubbelScreen(seed: seed)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    return wallet;
  }

  Future<void> ende(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  }

  test('Nachziehung: Endziffern und Erwartung stimmen mit allen 10.000 Zahlen überein', () {
    expect(endziffern(1234, 1234), 4);
    expect(endziffern(1234, 5234), 3);
    expect(endziffern(1234, 1235), 0);
    expect(endziffern(7, 1007), 3);
    var summe = 0;
    for (var z = 0; z < 10000; z++) {
      summe += nachziehungGewinne[endziffern(4711, z)] ?? 0;
    }
    expect(nachziehungErwartung(), closeTo(summe / 10000, 1e-9));
  });

  test('Nachziehung: erst am nächsten Tag, jede Nummer genau einmal', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    var jetzt = DateTime(2026, 12, 31, 23, 50);
    final n = Nachziehung(prefs, uhr: () => jetzt);
    n
      ..merken(12)
      ..merken(4711);
    expect(n.auswerten(Random(1)), isEmpty);
    expect(n.offen, 2);
    jetzt = DateTime(2027, 1, 1, 0, 5);
    n.merken(9);
    final z = n.auswerten(Random(1));
    expect(z.single.tag, '2026-12-31');
    expect(z.single.lose.map((l) => l.$1), [12, 4711]);
    for (final (nummer, gewinn) in z.single.lose) {
      expect(gewinn, nachziehungGewinne[endziffern(nummer, z.single.zahl)] ?? 0);
    }
    expect(n.offen, 1);
    expect(n.auswerten(Random(1)), isEmpty);
  });

  test('Kettenfall: Übrige Symbole rutschen richtig nach', () {
    final s = sorte(RubbelKind.kettenfall);
    for (final (i, p) in s.table.indexed) {
      for (var seed = 0; seed < 30; seed++) {
        final l = makeRubbelLosFor(s, p.amount, Random(seed));
        expect(l.bretter.length, i + 2);
        for (var k = 0; k + 1 < l.bretter.length; k++) {
          final weg = {for (final g in symbolGruppen(l.bretter[k])) ...g};
          final soll = nachrutschen(l.bretter[k], weg, () => '?');
          for (var f = 0; f < 25; f++) {
            if (soll[f] != '?') expect(l.bretter[k + 1][f], soll[f]);
          }
        }
      }
    }
  });

  test('Wachsendes Feld: Reihen passen zu den Pfeilen', () {
    final s = sorte(RubbelKind.wachsendesfeld);
    for (final prize in [0, ...s.table.map((p) => p.amount)]) {
      for (var seed = 0; seed < 60; seed++) {
        final l = makeRubbelLosFor(s, prize, Random(seed));
        expect(offeneReihen(l.grid) * gruppenSpalten, l.grid.length);
        expect(losSchritte(l), inInclusiveRange(0, 4));
      }
    }
  });

  test('Risikoleiter: im Schnitt bleibt der Betrag gleich und immer ganzzahlig', () {
    for (final p in sorte(RubbelKind.risikoleiter).table) {
      var b = p.amount;
      for (var i = 0; i < risikoStufen; i++) {
        expect(b.isEven, isTrue);
        expect(risikoGewinn(b) * 2, b * 3);
        b = risikoGewinn(b);
      }
    }
  });

  testWidgets('Risikoleiter: auszahlen und riskieren rechnen richtig ab', (tester) async {
    final wallet = await start(tester);
    await waehleLos(tester, 'risikoleiter');
    var ausgezahlt = 0, verloren = 0, oben = 0;
    for (var k = 0; k < 120 && (ausgezahlt < 3 || verloren < 2 || oben < 1); k++) {
      final vorher = wallet.balance;
      await tester.tap(find.textContaining('Los kaufen:'));
      await tester.pump();
      await aufrubbeln(tester);
      if (find.byKey(const ValueKey('risiko:aus')).evaluate().isEmpty) {
        expect(wallet.balance, vorher - 400);
        continue;
      }
      expect(wallet.balance, vorher - 400, reason: 'noch nicht gutgeschrieben');
      expect(find.textContaining('Los kaufen:'), findsNothing);
      if (ausgezahlt < 3) {
        final text = tester.widget<Text>(find.descendant(of: find.byKey(const ValueKey('risiko:aus')), matching: find.byType(Text)).first).data!;
        final betrag = int.parse(text.replaceAll(RegExp('[^0-9]'), ''));
        await tester.tap(find.byKey(const ValueKey('risiko:aus')));
        await tester.pump(const Duration(milliseconds: 300));
        expect(wallet.balance, vorher - 400 + betrag);
        ausgezahlt++;
        continue;
      }
      var stufe = 0;
      while (find.byKey(const ValueKey('tuer:1')).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(const ValueKey('tuer:1')));
        await tester.pump(const Duration(milliseconds: 300));
        stufe++;
      }
      expect(stufe, lessThanOrEqualTo(risikoStufen));
      if (wallet.balance == vorher - 400) {
        verloren++;
        expect(find.textContaining('Falsche Tür'), findsOneWidget);
      } else {
        oben++;
        expect(stufe, risikoStufen);
      }
    }
    expect((ausgezahlt, verloren > 0, oben > 0), (3, true, true));
    expect(tester.takeException(), isNull);
    await ende(tester);
  });

  testWidgets('Losheft: Seiten einzeln, erst nach der letzten wird abgerechnet', (tester) async {
    final wallet = await start(tester, seed: 5);
    await waehleLos(tester, 'losheft');
    final vorher = wallet.balance;
    await tester.tap(find.textContaining('Los kaufen:'));
    await tester.pump();
    for (var i = 0; i < 4; i++) {
      expect(wallet.balance, vorher - 1000);
      await tester.tap(find.byKey(ValueKey('seite:$i')));
      await tester.pump();
      // Die ganze Seite in Zeilen freirubbeln
      final box = tester.getRect(find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == '_RubbelPainter'));
      for (var y = box.top + 10; y < box.bottom - 5; y += box.height / 12) {
        if (find.byKey(ValueKey('fertig:$i')).evaluate().isNotEmpty) break;
        await tester.timedDragFrom(Offset(box.left + 6, y), Offset(box.width - 12, 0), const Duration(milliseconds: 200));
        await tester.pump();
      }
      expect(find.byKey(ValueKey('fertig:$i')), findsOneWidget);
    }
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Los kaufen:'), findsOneWidget);
    expect(find.textContaining(RegExp('Gewonnen|Einsatz zurück|Niete')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await ende(tester);
  });

  testWidgets('Glücksnummer: Kauf merkt sich die Nummer, alte Nummern werden beim Öffnen gezogen', (tester) async {
    final wallet = await start(tester, werte: {
      'lose.gluecksnummern': [for (var i = 0; i < 10; i++) '2026-01-05:$i'],
    });
    await tester.pump(const Duration(milliseconds: 500));
    // Zehn Nummern mit allen Endziffern: genau eine hat mindestens eine richtige
    expect(find.textContaining('Ziehung für den 05.01.2026'), findsOneWidget);
    expect(wallet.balance, greaterThan(1000000));
    await tester.tap(find.text('OK'));
    await tester.pump(const Duration(milliseconds: 500));
    await waehleLos(tester, 'gluecksnummer');
    await tester.tap(find.textContaining('Los kaufen:'));
    await tester.pump();
    expect(find.text('1 Nummer wartet auf die Ziehung'), findsOneWidget);
    await aufrubbeln(tester);
    expect(tester.takeException(), isNull);
    await ende(tester);
  });

  testWidgets('Abläufe: Überspringen rechnet einmal ab, Verlassen mittendrin verliert nichts', (tester) async {
    for (final id in ['kettenfall', 'wachsendesfeld', 'grossesrad']) {
      final wallet = await start(tester, seed: 9);
      await waehleLos(tester, id);
      final preis = rubbelSorten.firstWhere((s) => s.id == id).price;
      var gesehen = 0;
      for (var k = 0; k < 60 && gesehen < 2; k++) {
        final vorher = wallet.balance;
        await tester.tap(find.textContaining('Los kaufen:'));
        await tester.pump();
        await tester.tap(find.text('Alles aufrubbeln'));
        await tester.pump();
        if (find.text('Überspringen').evaluate().isEmpty) continue;
        gesehen++;
        await tester.pump(const Duration(milliseconds: 400));
        expect(wallet.balance, vorher - preis);
        await tester.tap(find.text('Überspringen'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.textContaining('Los kaufen:'), findsOneWidget);
        final danach = wallet.balance;
        await tester.pump(const Duration(seconds: 6));
        expect(wallet.balance, danach);
      }
      expect(gesehen, 2, reason: id);
      expect(tester.takeException(), isNull);
      await ende(tester);
    }
  });
}
