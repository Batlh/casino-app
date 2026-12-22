import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/ui/lobby_extra.dart';

import 'widget_test.dart' show pumpApp, sizes;

/// Alle Spiele aus lobby_extra.dart öffnen: kein Layoutfehler auf keiner Bildschirmgröße.
void main() {
  final alle = [...casinoExtra, ...kartenExtra, ...brettExtra, ...wuerfelExtra, ...kirmesExtra, ...raetselExtra];
  test('Namen eindeutig', () => expect(alle.map((e) => e.name).toSet().length, alle.length));
  for (final e in alle) {
    testWidgets('Öffnet überall: ${e.name}', (tester) async {
      for (final size in sizes.entries) {
        await pumpApp(tester, size.value, screen: e.build());
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 300));
        }
        expect(tester.takeException(), isNull, reason: '${e.name} auf ${size.key}');
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
    });
  }
}
