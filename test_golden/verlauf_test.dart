// Bilder mitten aus dem Spiel, nach zufälligem Tippen. Läuft nur mit --update-goldens.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/core/settings.dart';
import 'package:gluckspfennig/core/sfx.dart';
import 'package:gluckspfennig/core/wallet.dart';
import 'package:gluckspfennig/games/cards/card_widgets.dart';
import 'package:gluckspfennig/main.dart';
import 'package:gluckspfennig/ui/lobby_extra.dart';
import 'package:gluckspfennig/ui/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show loadFonts;

const namen = ['Doppelkopf', 'Watten', 'Rommé', 'Canasta', 'Elf legen', 'Domino', 'Kalaha', 'Schießbude', 'Pai Gow Poker', 'Schocken'];

void main() {
  for (final (g, size) in [('hoch', const Size(393, 852)), ('quer', const Size(852, 393))]) {
    for (final e in [...casinoExtra, ...kartenExtra, ...brettExtra, ...wuerfelExtra, ...kirmesExtra].where((e) => namen.contains(e.name))) {
      testWidgets('${e.name} $g', (t) async {
        await t.runAsync(loadFonts);
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        SharedPreferences.setMockInitialValues({if (g == 'quer') 'settings.vierfarben': true});
        final prefs = await SharedPreferences.getInstance();
        await t.pumpWidget(GluckspfennigApp(wallet: Wallet(prefs), sfx: Sfx(prefs, silent: true), settings: Settings(prefs)));
        await t.pump();
        t.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute<void>(builder: (_) => e.build()));
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
        final rng = Random(5);
        for (var i = 0; i < 26; i++) {
          final k = find.byWidgetPredicate((w) => w is ActionButton && w.onPressed != null && !w.label.contains('Gegner') && !w.label.contains('Neu') && !w.label.contains('Zurück'));
          final hand = find.byWidgetPredicate((w) => w is HandFan || w is CardFan);
          if (k.evaluate().isNotEmpty && (i.isEven || hand.evaluate().isEmpty)) {
            await t.tap(k.at(rng.nextInt(k.evaluate().length)), warnIfMissed: false);
          } else if (hand.evaluate().isNotEmpty) {
            final r = t.getRect(hand.first);
            await t.tapAt(Offset(r.left + rng.nextDouble() * r.width, r.bottom - r.height * 0.4));
          } else {
            await t.tapAt(Offset(rng.nextDouble() * size.width, 80 + rng.nextDouble() * (size.height * 0.7)));
          }
          for (var j = 0; j < 4; j++) {
            await t.pump(const Duration(milliseconds: 500));
          }
        }
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/z_${g}_${e.name.replaceAll(' ', '_')}.png'));
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 6));
      });
    }
  }
}
