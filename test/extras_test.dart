import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/core/scope.dart';
import 'package:gluckspfennig/core/settings.dart';
import 'package:gluckspfennig/core/stil.dart';
import 'package:gluckspfennig/ui/extras_screens.dart';
import 'package:gluckspfennig/ui/lobby_extra.dart';
import 'package:gluckspfennig/ui/lobby_screen.dart';
import 'package:gluckspfennig/ui/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' show pumpApp, sizes;

AppScope app(WidgetTester t) => t.widget<AppScope>(find.byType(AppScope));

void main() {
  test('Einstellungen: Vorgaben und Grenzen', () async {
    SharedPreferences.setMockInitialValues({'settings.cardBack': 99, 'settings.tisch': -3, 'settings.wuerfel': 77});
    final s = Settings(await SharedPreferences.getInstance());
    expect(s.cardBack, kartenRuecken.length - 1);
    expect(s.tisch, 0);
    expect(s.wuerfel, wuerfelStile.length - 1);
    expect(s.kinderModus || s.grosseSchrift || s.vierfarbenblatt, isFalse);
    s.vierfarbenblatt = true;
    expect(vierfarben.value, isTrue);
    s.vierfarbenblatt = false;
    s.wuerfel = 0;
    vitrineLege(s, 2);
    vitrineLege(s, 2);
    expect(vitrine(s), [0, 0, 2, 0, 0]);
  });

  testWidgets('Laden, Vitrine, Spieleabend auf allen Größen', (t) async {
    for (final size in sizes.values) {
      for (final w in const [LadenScreen(), VitrineScreen(), SpieleabendScreen()]) {
        await pumpApp(t, size, screen: w);
        expect(t.takeException(), isNull, reason: '$w $size');
      }
    }
  });

  testWidgets('Laden: kaufen kostet einmal, danach nur wechseln', (t) async {
    await pumpApp(t, sizes['Desktop']!, screen: const LadenScreen());
    final a = app(t);
    a.wallet.credit(20000);
    await t.pump();
    final vor = a.wallet.balance;
    await t.tap(find.text('Katzenpfoten'));
    await t.pump();
    expect(a.settings.cardBack, 3);
    expect(a.wallet.balance, vor - 2000);
    await t.tap(find.text('70er'));
    await t.pump();
    await t.tap(find.text('Katzenpfoten'));
    await t.pump();
    expect(a.settings.cardBack, 3);
    expect(a.wallet.balance, vor - 2000);
    expect(ladenBesitz(a.settings), contains('ruecken3'));
  });

  testWidgets('Spieleabend: Punkte nach Platz', (t) async {
    await pumpApp(t, const Size(1000, 2400), screen: const SpieleabendScreen());
    for (final n in ['Anna', 'Ben', 'Cem']) {
      await t.enterText(find.descendant(of: find.byType(SpieleabendScreen), matching: find.byType(TextField)).first, n);
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pump(const Duration(milliseconds: 300));
    }
    expect(find.byType(InputChip), findsNWidgets(3));
    for (final n in ['Ben', 'Cem', 'Anna']) {
      await t.tap(find.widgetWithText(ChoiceChip, n));
      await t.pump();
    }
    await t.tap(find.text('Eintragen'));
    await t.pump();
    expect(find.text('3 Punkte'), findsOneWidget);
    expect(find.text('1 Punkt'), findsOneWidget);
    expect(find.text('0 Punkte'), findsOneWidget);
    expect(find.textContaining('Ben 3, Cem 1, Anna 0'), findsOneWidget);
  });

  testWidgets('Kindermodus blendet das Casino aus', (t) async {
    await pumpApp(t, sizes['Desktop']!);
    expect(find.text('Casino'), findsWidgets);
    app(t).settings.kinderModus = true;
    await t.pump();
    expect(find.text('Casino'), findsNothing);
    expect(find.byType(LobbyScreen), findsOneWidget);
    await t.enterText(find.byType(TextField), 'roulette');
    await t.pump();
    expect(find.text('Kein Spiel gefunden'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'greifautomat');
    await t.pump();
    expect(find.text('Gefunden'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'schocken');
    await t.pump();
    expect(find.text('Kein Spiel gefunden'), findsOneWidget);
  });

  testWidgets('Große Schrift: Lobby und neue Spiele ohne Überlauf', (t) async {
    final alle = [...casinoExtra, ...kartenExtra, ...brettExtra, ...wuerfelExtra, ...kirmesExtra, ...raetselExtra];
    final fehler = <String>[];
    for (final size in ['Handy klein', 'Handy']) {
      for (final e in [null, ...alle]) {
        await pumpApp(t, sizes[size]!);
        app(t).settings.grosseSchrift = true;
        await t.pump();
        if (e != null) {
          t.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute<void>(builder: (_) => e.build()));
          await t.pump();
          await t.pump(const Duration(milliseconds: 500));
          expect(find.byType(GameFrame), findsOneWidget);
        }
        final x = t.takeException();
        if (x != null) fehler.add('${e?.name ?? 'Lobby'} auf $size: $x');
      }
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
    expect(fehler, isEmpty);
  });
}
