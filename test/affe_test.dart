import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/core/scope.dart';
import 'package:gluckspfennig/games/cards/card_widgets.dart';
import 'package:gluckspfennig/ui/lobby_extra.dart';
import 'package:gluckspfennig/ui/net_panels.dart';
import 'package:gluckspfennig/ui/widgets.dart';

import 'widget_test.dart' show pumpApp, sizes;

/// Tippt in jedem neuen Spiel wild herum: Knöpfe, Karten, Feld. Es darf nie ein Fehler auftreten, und der
/// Kontostand darf nie unter null fallen.
void main() {
  final alle = [...casinoExtra, ...kartenExtra, ...brettExtra, ...wuerfelExtra, ...kirmesExtra, ...raetselExtra];
  for (final e in alle) {
    testWidgets('Wildes Tippen: ${e.name}', (t) async {
      for (var lauf = 0; lauf < 2; lauf++) {
        final rng = Random(lauf * 7 + 1);
        final size = lauf == 0 ? sizes['Handy']! : sizes['Desktop']!;
        await pumpApp(t, size, screen: e.build());
        final app = t.widget<AppScope>(find.byType(AppScope));
        app.wallet.credit(100000);
        for (var i = 0; i < 220; i++) {
          if (find.byType(NetStartPanel).evaluate().isNotEmpty) {
            // Hier keine echten Verbindungen, die prüft netz_zwei_test.dart
            await t.tap(find.descendant(of: find.byType(NetStartPanel), matching: find.text('Zurück')));
            await t.pump();
            continue;
          }
          final sheet = find.descendant(of: find.byType(BottomSheet), matching: find.byWidgetPredicate((w) => w is ListTile || w is ActionButton || w is InkWell));
          if (sheet.evaluate().isNotEmpty) {
            await t.tap(sheet.at(rng.nextInt(sheet.evaluate().length)), warnIfMissed: false);
          } else {
            final knoepfe = find.descendant(of: find.byType(GameFrame), matching: find.byWidgetPredicate((w) => w is ActionButton && w.onPressed != null && !w.label.contains('Netz') || w is ChoiceChip));
            final n = knoepfe.evaluate().length, x = rng.nextInt(10);
            final hand = find.byType(HandFan);
            if (n > 0 && x < 5) {
              final k = knoepfe.at(rng.nextInt(n));
              await t.ensureVisible(k);
              await t.pump();
              await t.tap(k, warnIfMissed: false);
            } else if (hand.evaluate().isNotEmpty && x < 9) {
              final r = t.getRect(hand.first);
              await t.tapAt(Offset(r.left + rng.nextDouble() * r.width, r.bottom - r.height * 0.4));
            } else {
              await t.tapAt(Offset(rng.nextDouble() * size.width, 60 + rng.nextDouble() * (size.height - 60)));
            }
          }
          await t.pump(const Duration(milliseconds: 60));
          for (var k = rng.nextInt(4); k > 0; k--) {
            await t.pump(const Duration(milliseconds: 700));
          }
          expect(t.takeException(), isNull, reason: '${e.name}, Schritt $i');
          expect(app.wallet.balance, greaterThanOrEqualTo(0));
          if (find.byType(GameFrame).evaluate().isEmpty) break; // Zurück angetippt oder Hilfe offen
        }
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 8));
        expect(t.takeException(), isNull, reason: '${e.name} beim Verlassen');
      }
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
}
