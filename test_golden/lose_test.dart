// Vorschaubilder Rubbellose und Pull-Tabs. Läuft nur mit --update-goldens.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/core/settings.dart';
import 'package:gluckspfennig/core/sfx.dart';
import 'package:gluckspfennig/core/wallet.dart';
import 'package:gluckspfennig/games/lose/lose_engine.dart';
import 'package:gluckspfennig/games/lose/lose_screens.dart';
import 'package:gluckspfennig/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/lose_neu_screen_test.dart' show aufrubbeln, waehleLos;
import 'screens_test.dart' show loadFonts;

void main() {
  Future<void> start(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    SharedPreferences.setMockInitialValues({'wallet.balance': 5000000});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(GluckspfennigApp(wallet: Wallet(prefs), sfx: Sfx(prefs, silent: true), settings: Settings(prefs)));
    await tester.pump();
    tester.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute<void>(builder: (_) => screen));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> snap(String name) => expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));

  testWidgets('Rubbellose', (tester) async {
    await tester.runAsync(loadFonts);
    await start(tester, const RubbelScreen(seed: 11));
    await snap('rubbel_start');
    await tester.tap(find.byKey(const ValueKey('loswahl')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await snap('rubbel_liste');
    await tester.tapAt(const Offset(5, 845));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    for (final (i, name) in ['Glücksklee', 'Goldrausch', 'Diamantfieber'].indexed) {
      await waehleLos(tester, [...rubbelSorten.map((s) => (s.name, s.id)), ...pullSorten.map((s) => (s.name, s.id))].firstWhere((s) => s.$1 == name).$2);
      await tester.tap(find.textContaining('Los kaufen:'));
      await tester.pump();
      // Ein Stück freirubbeln
      final area = tester.getCenter(find.byType(CustomPaint).last);
      await tester.dragFrom(area - const Offset(120, 40), const Offset(240, 60));
      await tester.pump();
      await snap('rubbel_${i}_halb');
      await tester.tap(find.text('Alles aufrubbeln'));
      await tester.pump(const Duration(milliseconds: 300));
      await snap('rubbel_${i}_offen');
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('Rubbellose neu (Cortana)', (tester) async {
    await tester.runAsync(loadFonts);
    await start(tester, const RubbelScreen(seed: 23));
    for (final name in ['Sternenreihe', 'Zahlenduell', 'Würfelwerk', 'Wortschatz', 'Rasterfund', 'Kristallpfad']) {
      for (var k = 0; k < 2; k++) {
        await waehleLos(tester, rubbelSorten.firstWhere((s) => s.name == name).id);
        await tester.tap(find.textContaining('Los kaufen:'));
        await tester.pump();
        if (k == 0) {
          final area = tester.getCenter(find.byType(CustomPaint).last);
          await tester.dragFrom(area - const Offset(120, 0), const Offset(240, 40));
          await tester.pump();
          await snap('rubbel_neu_${name}_halb');
        }
        await tester.tap(find.text('Alles aufrubbeln'));
        await tester.pump(const Duration(milliseconds: 300));
        await snap('rubbel_neu_${name}_offen_$k');
      }
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  });

  // Auswahl über --dart-define=LOSE=id,id möglich
  const nur = String.fromEnvironment('LOSE');
  testWidgets('Rubbellose nach Land', (tester) async {
    await tester.runAsync(loadFonts);
    await start(tester, const RubbelScreen(seed: 8));
    for (final s in rubbelSorten.where((s) => nur.isEmpty ? s.land != 'Klassiker' : nur.split(',').contains(s.id))) {
      await waehleLos(tester, s.id);
      // Bis zu 40 Käufe, damit nach Möglichkeit ein Gewinn im Bild ist
      for (var k = 0; k < 40; k++) {
        await tester.tap(find.textContaining('Los kaufen:'));
        await tester.pump();
        if (k == 0) await snap('rubbel_eu_${s.id}_zu');
        await aufrubbeln(tester);
        if (find.textContaining('Gewonnen').evaluate().isNotEmpty) break;
      }
      await tester.pump(const Duration(milliseconds: 300));
      await snap('rubbel_eu_${s.id}');
      final aus = find.byKey(const ValueKey('risiko:aus'));
      if (aus.evaluate().isNotEmpty) await tester.tap(aus);
      await tester.pump(const Duration(milliseconds: 300));
      if (s.kind == RubbelKind.losheft) {
        for (var i = 1; i < 4; i++) {
          await tester.tap(find.byKey(ValueKey('seite:$i')));
          await tester.pump(const Duration(milliseconds: 300));
          await snap('rubbel_eu_${s.id}_s$i');
        }
      }
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('Pull-Tabs', (tester) async {
    await tester.runAsync(loadFonts);
    await start(tester, const PullTabScreen(seed: 5));
    for (final (i, name) in ['Kirsch-Tabs', 'Glocken-Tabs', 'Goldbarren-Tabs'].indexed) {
      await waehleLos(tester, [...rubbelSorten.map((s) => (s.name, s.id)), ...pullSorten.map((s) => (s.name, s.id))].firstWhere((s) => s.$1 == name).$2);
      await tester.tap(find.textContaining('Los kaufen:'));
      await tester.pump();
      await snap('pull_${i}_neu');
      await tester.tap(find.textContaining('AUFREISSEN').first);
      await tester.pump(const Duration(milliseconds: 400));
      await snap('pull_${i}_eins');
      await tester.tap(find.text('Alle aufreißen'));
      await tester.pump(const Duration(milliseconds: 400));
      await snap('pull_${i}_offen');
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  });
}
