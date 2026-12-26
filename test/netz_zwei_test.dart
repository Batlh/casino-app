import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/core/scope.dart';
import 'package:gluckspfennig/core/settings.dart';
import 'package:gluckspfennig/core/sfx.dart';
import 'package:gluckspfennig/core/theme.dart';
import 'package:gluckspfennig/core/wallet.dart';
import 'package:gluckspfennig/games/brett/brett_engine.dart';
import 'package:gluckspfennig/games/brett/brett_screens.dart';
import 'package:gluckspfennig/games/extra/netz.dart';
import 'package:gluckspfennig/games/lege/canasta_engine.dart';
import 'package:gluckspfennig/games/lege/elf_engine.dart';
import 'package:gluckspfennig/games/lege/lege_screens.dart';
import 'package:gluckspfennig/games/lege/rommee_engine.dart';
import 'package:gluckspfennig/games/arschloch/ah_screen.dart';
import 'package:gluckspfennig/games/madn/madn_screen.dart';
import 'package:gluckspfennig/games/ladder/ladder_screen.dart';
import 'package:gluckspfennig/games/quatro/quatro_screen.dart';
import 'package:gluckspfennig/games/pikdame/pd_screen.dart';
import 'package:gluckspfennig/games/kniffel/kniffel_screen.dart';
import 'package:gluckspfennig/games/memory/memory_screen.dart';
import 'package:gluckspfennig/games/hearts/hearts_screen.dart';
import 'package:gluckspfennig/games/halma/halma_screen.dart';
import 'package:gluckspfennig/games/mahjong/riichi_screen.dart';
import 'package:gluckspfennig/games/craps/craps_screen.dart';
import 'package:gluckspfennig/games/gluecksrad/gluecksrad_screen.dart';
import 'package:gluckspfennig/games/sicbo/sicbo_screen.dart';
import 'package:gluckspfennig/games/horses/horse_screen.dart';
import 'package:gluckspfennig/games/blackjack/blackjack_screen.dart';
import 'package:gluckspfennig/games/caribbean/caribbean_screen.dart';
import 'package:gluckspfennig/games/keno/keno_screen.dart';
import 'package:gluckspfennig/games/threecard/three_card_screen.dart';
import 'package:gluckspfennig/games/baccarat/baccarat_screen.dart';
import 'package:gluckspfennig/games/roulette/roulette_screen.dart';
import 'package:gluckspfennig/games/backgammon/bg_screen.dart';
import 'package:gluckspfennig/games/reversi/reversi_screen.dart';
import 'package:gluckspfennig/games/chess/chess_screen.dart';
import 'package:gluckspfennig/games/shogi/shogi_screen.dart';
import 'package:gluckspfennig/games/go/go_screen.dart';
import 'package:gluckspfennig/games/dame/dame_screen.dart';
import 'package:gluckspfennig/games/muehle/muehle_screen.dart';
import 'package:gluckspfennig/games/stich/stich_engine.dart';
import 'package:gluckspfennig/games/stich/stich_screen.dart';
import 'package:gluckspfennig/games/wuerfel/wuerfel_engine.dart';
import 'package:gluckspfennig/games/wuerfel/wuerfel_partien.dart';
import 'package:gluckspfennig/games/wuerfel/wuerfel_screens.dart';
import 'package:gluckspfennig/ui/extras_screens.dart';
import 'package:gluckspfennig/ui/net_duel_mixin.dart';
import 'package:gluckspfennig/ui/net_panels.dart';
import 'package:gluckspfennig/ui/net_replay_mixin.dart';
import 'package:gluckspfennig/ui/net_shared_mixin.dart';
import 'package:gluckspfennig/ui/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Zwei Geräte nebeneinander in einem Test, verbunden über das echte Netzwerk auf diesem Rechner:
/// Tisch eröffnen, von Hand beitreten, starten, Züge auf beiden Seiten, beide Partien müssen gleich bleiben.
void main() {
  /// Echte Zeit für die Verbindung und Zeit der App laufen lassen.
  Future<void> warte(WidgetTester t, [int n = 1]) async {
    for (var i = 0; i < n; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 12)));
      await t.pump(const Duration(milliseconds: 250));
    }
  }

  /// Warten, bis etwas eintritt, statt eine feste Zeit: Unter Windows brauchen Nachrichten länger.
  Future<void> bis(WidgetTester t, bool Function() da, {int max = 250}) async {
    for (var i = 0; i < max && !da(); i++) {
      await warte(t);
    }
  }

  Future<(Finder, Finder)> verbinde(WidgetTester t, Widget Function() screen, Type typ) async {
    t.view.physicalSize = const Size(1700, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({'settings.botSpeed': 'fast'});
    final prefs = await SharedPreferences.getInstance();
    Widget app(Key k) => AppScope(
          key: k,
          wallet: Wallet(prefs),
          sfx: Sfx(prefs, silent: true),
          settings: Settings(prefs),
          child: MaterialApp(theme: buildTheme(Brightness.light), home: screen()),
        );
    await t.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Row(children: [
        for (final k in ['a', 'b'])
          SizedBox(
            width: 850,
            child: MediaQuery(data: const MediaQueryData(size: Size(850, 900)), child: ClipRect(child: app(ValueKey(k)))),
          ),
      ]),
    ));
    await t.pump();
    final a = find.byKey(const ValueKey('a')), b = find.byKey(const ValueKey('b'));
    await t.pump(const Duration(milliseconds: 600));
    // Manche Spiele fragen beim Öffnen nach Gegner und Stufe: mit der Vorauswahl anfangen
    for (var i = 0; i < 12; i++) {
      final x = [a, b][i % 2], fenster = find.descendant(of: x, matching: find.byType(BottomSheet));
      if (fenster.evaluate().isEmpty) continue;
      var los = find.descendant(of: fenster, matching: find.byType(FilledButton));
      if (los.evaluate().isEmpty) los = find.descendant(of: fenster, matching: find.byType(InkWell));
      await t.ensureVisible(los.first);
      await t.pump();
      await t.tap(los.first);
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
    }
    await t.pump(const Duration(milliseconds: 600));
    Finder in_(Finder w, Finder x) => find.descendant(of: w, matching: x);
    for (final x in [a, b]) {
      final s = t.state(in_(x, find.byType(typ)));
      if (s is NetReplayScreen) {
        s.replayOpenPanel();
      } else if (s is NetDuelScreen) {
        s.duelOpenPanel();
      } else {
        (s as NetSharedTable).sharedOpenPanel();
      }
    }
    await t.pump();
    await t.tap(in_(a, find.text('Tisch eröffnen')));
    await warte(t, 8);
    final offen = t.widget<Text>(in_(a, find.textContaining('Von Hand beitreten'))).data!;
    final port = RegExp(r':(\d+)').allMatches(offen).last[1]!;
    await t.tap(in_(b, find.text('Tisch beitreten')));
    await warte(t, 6);
    await t.enterText(in_(b, find.descendant(of: find.byType(NetBrowsePanel), matching: find.byType(TextField))), '127.0.0.1:$port');
    await t.tap(in_(b, find.text('Verbinden')));
    final start = in_(a, find.byWidgetPredicate((w) => w is ActionButton && w.primary && w.onPressed != null));
    await bis(t, () => start.evaluate().isNotEmpty);
    await warte(t, 4);
    expect(start, findsOneWidget, reason: 'Gast ist am Tisch');
    await t.tap(start);
    await warte(t, 8);
    return (a, b);
  }

  Future<void> weg(WidgetTester t) async {
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await warte(t, 10);
    await t.pump(const Duration(seconds: 30));
  }

  final tische = <String, (Widget Function(), Type)>{
    'Domino': (() => const DominoScreen(), DominoScreen),
    'Elf legen': (() => const ElfScreen(), ElfScreen),
    'Rommé': (() => const RommeeScreen(), RommeeScreen),
    'Canasta': (() => const CanastaScreen(), CanastaScreen),
    'Doppelkopf': (() => StichScreen(doppelkopf), StichScreen),
    'Schafkopf': (() => StichScreen(schafkopf), StichScreen),
    'Watten': (() => StichScreen(watten), StichScreen),
    'Zehntausend': (() => const ZehntausendScreen(), ZehntausendScreen),
    'Mäxchen': (() => const MaexchenScreen(), MaexchenScreen),
    'Schocken': (() => const SchockenScreen(), SchockenScreen),
  };
  tische.forEach((name, e) {
    testWidgets('Zwei Geräte: $name', (t) async {
      final (a, b) = await verbinde(t, e.$1, e.$2);
      NetzTisch tisch(Finder x) => t.state(find.descendant(of: x, matching: find.byType(e.$2))) as NetzTisch;
      final ta = tisch(a), tb = tisch(b);
      expect(ta.replayPlaying && tb.replayPlaying, isTrue);
      expect((ta.ich, tb.ich), (0, 1));
      expect(find.byType(NetStartPanel), findsNothing, reason: 'beide sehen den Tisch');
      expect((ta.name(0), tb.name(1)), ('Du', 'Du'));
      final zuege = [0, 0];
      var runden = 0;
      final rng = Random(4);
      for (var i = 0; i < 1500 && runden < 2; i++) {
        // Beide Seiten lassen den Computer für sich denken, der Zug geht aber den echten Weg über das Netz
        for (final (k, x) in [ta, tb].indexed) {
          final s = x.spiel;
          if (s.vorbei) continue;
          List<Object?>? zug;
          if (s is StichSpiel) {
            final z = s.zurufe(x.ich);
            if (s.gesperrt && z.isNotEmpty) {
              zug = ['r', x.ich, 0];
            } else if (x.dran && !s.gesperrt) {
              if (s.phase == StichPhase.ansage) {
                zug = ['s', x.ich, rng.nextInt(s.ansagen(x.ich).length)];
              } else {
                final c = s.botKarte(x.ich);
                zug = ['k', x.ich, c.rank, c.suit.index];
              }
            }
          } else if (x.dran) {
            zug = _naechster(s, rng);
          }
          if (zug != null) {
            if (x.ziehe(zug)) zuege[k]++;
          }
        }
        await warte(t);
        expect(t.takeException(), isNull, reason: '$name Schritt $i');
        if (ta.spiel.vorbei) {
          await bis(t, () => tb.spiel.vorbei && ta.fertig && tb.fertig);
          expect(tb.spiel.vorbei, isTrue);
          expect(tb.spiel.actionLog.toString(), ta.spiel.actionLog.toString());
          expect(ta.fertig && tb.fertig, isTrue);
          runden++;
          if (runden < 2) {
            await t.tap(find.descendant(of: a, matching: find.byWidgetPredicate((w) => w is ActionButton && w.primary && w.onPressed != null)).first);
            await bis(t, () => !tb.spiel.vorbei);
            expect(tb.spiel.vorbei, isFalse, reason: 'nächste Runde kommt beim Gast an');
          }
        }
      }
      expect(runden, greaterThan(0), reason: 'eine Runde muss zu Ende gehen');
      expect(zuege.every((z) => z > 0), isTrue, reason: '$zuege');
      await weg(t);
    }, timeout: const Timeout(Duration(minutes: 4)));
  });

  // Die älteren Netzspiele: Nach dem Start müssen beide den Tisch sehen, nicht mehr die Netzauswahl
  <Type, Widget Function()>{
    ArschlochScreen: () => const ArschlochScreen(),
    MadnScreen: () => const MadnScreen(),
    LadderScreen: () => const LadderScreen(),
    QuatroScreen: () => const QuatroScreen(),
    PikDameScreen: () => const PikDameScreen(),
    KniffelScreen: () => const KniffelScreen(),
    MemoryScreen: () => const MemoryScreen(),
    HeartsScreen: () => const HeartsScreen(),
    HalmaScreen: () => const HalmaScreen(),
    RiichiScreen: () => const RiichiScreen(),
    CrapsScreen: () => const CrapsScreen(),
    GluecksradScreen: () => const GluecksradScreen(),
    SicBoScreen: () => const SicBoScreen(),
    HorseScreen: () => const HorseScreen(),
    BlackjackScreen: () => const BlackjackScreen(),
    CaribbeanScreen: () => const CaribbeanScreen(),
    KenoScreen: () => const KenoScreen(),
    ThreeCardScreen: () => const ThreeCardScreen(),
    BaccaratScreen: () => const BaccaratScreen(),
    RouletteScreen: () => const RouletteScreen(),
    BgScreen: () => const BgScreen(),
    ReversiScreen: () => const ReversiScreen(),
    ChessScreen: () => const ChessScreen(),
    ShogiScreen: () => const ShogiScreen(),
    GoScreen: () => const GoScreen(),
    DameScreen: () => const DameScreen(),
    MuehleScreen: () => const MuehleScreen(),
  }.forEach((typ, f) {
    testWidgets('Zwei Geräte sehen den Tisch: $typ', (t) async {
      final (a, b) = await verbinde(t, f, typ);
      for (final x in [a, b]) {
        final s = t.state(find.descendant(of: x, matching: find.byType(typ)));
        expect(s is NetReplayScreen ? s.replayPlaying : s is NetDuelScreen ? s.duelPlaying : (s as NetSharedTable).sharedPlaying, isTrue);
      }
      expect(find.byType(NetStartPanel), findsNothing);
      expect(find.byType(NetHostLobby), findsNothing);
      expect(find.byType(NetGuestWaiting), findsNothing);
      await weg(t);
    });
  });

  testWidgets('Zwei Geräte: Spieleabend-Tafel', (t) async {
    t.view.physicalSize = const Size(1700, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({'save.spieleabend': '{"leute":["Anna","Ben"],"runden":[]}'});
    final prefs = await SharedPreferences.getInstance();
    await t.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Row(children: [
        for (final k in ['a', 'b'])
          SizedBox(
            width: 850,
            child: AppScope(
              key: ValueKey(k),
              wallet: Wallet(prefs),
              sfx: Sfx(prefs, silent: true),
              settings: Settings(prefs),
              child: MaterialApp(theme: buildTheme(Brightness.light), home: const SpieleabendScreen()),
            ),
          ),
      ]),
    ));
    await t.pump();
    final a = find.byKey(const ValueKey('a')), b = find.byKey(const ValueKey('b'));
    Finder in_(Finder w, Finder x) => find.descendant(of: w, matching: x);
    await t.tap(in_(a, find.text('Tafel teilen')));
    await warte(t, 8);
    final port = RegExp(r':(\d+)').allMatches(t.widget<Text>(in_(a, find.textContaining('Von Hand beitreten'))).data!).last[1]!;
    await t.tap(in_(b, find.text('Tafel ansehen')));
    await warte(t, 6);
    await t.enterText(in_(b, find.byType(TextField)).last, '127.0.0.1:$port');
    await t.tap(in_(b, find.text('Verbinden')));
    await warte(t, 12);
    expect(in_(a, find.textContaining('Verbunden: Gast')), findsOneWidget);
    // Gast trägt sich ein und danach ein Spiel, beides erscheint auf beiden Geräten
    await t.enterText(in_(b, find.byType(TextField)).first, 'Cem');
    await t.tap(in_(b, find.text('Dazu')));
    await warte(t, 5);
    expect(find.widgetWithText(ChoiceChip, 'Cem'), findsNWidgets(2));
    for (final n in ['Cem', 'Anna', 'Ben']) {
      await t.tap(in_(b, find.widgetWithText(ChoiceChip, n)));
      await t.pump();
    }
    await t.tap(in_(b, find.text('Eintragen')));
    await warte(t, 5);
    expect(find.textContaining('Cem 3, Anna 1, Ben 0'), findsNWidgets(2));
    // Gastgeber löscht, Gast sieht es; danach macht der Gastgeber zu
    await t.tap(in_(a, find.text('Letztes löschen')));
    await warte(t, 5);
    expect(find.textContaining('Cem 3, Anna 1, Ben 0'), findsNothing);
    await t.tap(in_(a, find.text('Nicht mehr teilen')));
    await warte(t, 10);
    expect(in_(b, find.text('Die Tafel wird nicht mehr geteilt')), findsOneWidget);
    await weg(t);
  });

  /// Mitte eines Feldes auf dem Brett von Seite [x] antippen.
  Future<void> tippe(WidgetTester t, Finder x, double fx, double fy) async {
    final r = t.getRect(find.descendant(of: x, matching: find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == 'ArtPaint')).first);
    await t.tapAt(Offset(r.left + fx * r.width, r.top + fy * r.height));
    await t.pump(const Duration(milliseconds: 30));
  }

  testWidgets('Zwei Geräte: Xiangqi', (t) async {
    final (a, b) = await verbinde(t, () => const XiangqiScreen(), XiangqiScreen);
    Xiangqi stand(Finder x) => brettStand(t.state(find.descendant(of: x, matching: find.byType(XiangqiScreen))))! as Xiangqi;
    final rng = Random(2);
    var n = 0;
    for (; n < 40; n++) {
      final x = n.isEven ? a : b, g = stand(x);
      expect(g.rot, n.isEven, reason: 'Zug $n ist angekommen');
      final zuege = [for (var v = 0; v < 90; v++) if (g.feld[v] != 0 && (g.feld[v] > 0) == g.rot) for (final z in g.zuegeVon(v)) (v, z)];
      if (zuege.isEmpty) break;
      final (v, z) = zuege[rng.nextInt(zuege.length)];
      for (final f in [v, z]) {
        final i = n.isEven ? f : 89 - f; // Schwarz sieht das Brett gedreht
        await tippe(t, x, (i % 9 + 0.5) / 9, (i ~/ 9 + 0.5) / 10);
      }
      await warte(t, 3);
      expect('${stand(b).feld}', '${stand(a).feld}');
    }
    expect(n, greaterThan(10));
    await weg(t);
  });

  testWidgets('Zwei Geräte: Kalaha', (t) async {
    final (a, b) = await verbinde(t, () => const KalahaScreen(), KalahaScreen);
    Kalaha stand(Finder x) => brettStand(t.state(find.descendant(of: x, matching: find.byType(KalahaScreen))))! as Kalaha;
    final anfang = '${stand(a).feld}';
    var wechsel = 0;
    for (var i = 0; i < 60; i++) {
      for (final x in [a, b]) {
        final vorher = '${stand(x).feld}';
        // Alle Mulden abklopfen, bis eine zieht
        for (final (fx, fy) in [for (final fy in [0.08, 0.2, 0.32, 0.44, 0.56, 0.68, 0.8, 0.92]) for (final fx in [0.08, 0.2, 0.32, 0.44, 0.56, 0.68, 0.8, 0.92]) (fx, fy)]) {
          await tippe(t, x, fx, fy);
          if ('${stand(x).feld}' != vorher) break;
        }
        await warte(t, 10);
        expect('${stand(b).feld}', '${stand(a).feld}');
        if ('${stand(x).feld}' != vorher) wechsel++;
      }
      if (stand(a).zuege().isEmpty) break;
    }
    expect('${stand(a).feld}', isNot(anfang));
    expect(wechsel, greaterThan(4));
    await weg(t);
  }, timeout: const Timeout(Duration(minutes: 4)));

  testWidgets('Zwei Geräte: Schiffe versenken', (t) async {
    final (a, b) = await verbinde(t, () => const SchiffeScreen(), SchiffeScreen);
    stand(Finder x) => brettStand(t.state(find.descendant(of: x, matching: find.byType(SchiffeScreen))))! as ({bool dran, bool vorbei, Flotte ich, Flotte gegner});
    // Der zweite Platz ist zuerst fertig: Die Flotten dürfen sich trotzdem nicht kreuzen
    await t.tap(find.descendant(of: b, matching: find.text('Flotte steht')));
    await warte(t, 3);
    await t.tap(find.descendant(of: a, matching: find.text('Flotte steht')));
    await warte(t, 6);
    expect(find.text('Du schießt zuerst'), findsOneWidget);
    for (var i = 0; i < 220 && !stand(a).vorbei; i++) {
      for (final x in [a, b]) {
        final s = stand(x);
        if (!s.dran) continue;
        final f = [for (var k = 0; k < 100; k++) if (!s.gegner.schuesse.contains(k)) k].first;
        await tippe(t, x, (f % 10 + 0.5) / 10, (f ~/ 10 + 0.5) / 10);
        await warte(t, 2);
      }
      expect(t.takeException(), isNull);
    }
    await warte(t, 4);
    final sa = stand(a), sb = stand(b);
    expect(sa.vorbei && sb.vorbei, isTrue);
    expect('${sa.ich.schiffe}', '${sb.gegner.schiffe}');
    expect('${sa.gegner.schuesse}', '${sb.ich.schuesse}');
    expect(find.textContaining('Alle Schiffe versenkt'), findsOneWidget);
    expect(find.textContaining('Deine Flotte ist versenkt'), findsOneWidget);
    await weg(t);
  }, timeout: const Timeout(Duration(minutes: 4)));
}

/// Ein einfacher erlaubter Zug für Tests, ohne die Partie zu verändern.

List<Object?>? _naechster(NetzSpiel s, Random rng) {
  if (s is Domino) {
    final z = s.bot();
    return z == null ? ['z'] : ['l', z.$1.a, z.$1.b, z.$2];
  }
  if (s is ElfSpiel) {
    final k = s.bot();
    return k != null ? ['l', k.farbe, k.zahl] : [s.darfZiehen ? 'z' : 'w'];
  }
  if (s is Zehntausend) {
    if (!s.geworfen) return ['w', <int>[]];
    final f = s.frei, i = [for (final k in zehntausendBeste([for (final x in f) s.w[x]])) f[k]];
    return [s.offen + s.punkte(i) >= Zehntausend.mindest ? 's' : 'w', i];
  }
  if (s is Maexchen) {
    if (s.geworfen) return ['a', max(maexchenRang(s.wahr), s.angesagt + 1)];
    return s.angesagt < 0 ? ['w'] : [s.angesagt == 20 ? 'h' : s.angesagt > 9 ? 'z' : 'w'];
  }
  if (s is Schocken) return s.wuerfe == 0 ? ['w', <int>[]] : ['s'];
  if (s is Rommee) {
    final h = s.hand[s.dran];
    if (!s.gezogen) return ['s'];
    if (s.offen.contains(s.dran) || s.zugAugen > 0) {
      final m = rommeeBeste(h).where((m) => h.length - m.length >= 1).firstOrNull;
      if (m != null) return ['l', [for (final c in m) c.id]];
      if (h.length > 1) {
        for (final c in h) {
          for (var i = 0; i < s.tisch.length; i++) {
            if (s.darfAnlegen(s.dran) && s.passtAn(i, c)) return ['x', i, c.id];
          }
        }
      }
    } else {
      final b = rommeeBeste(h);
      if (b.fold(0, (a, m) => a + auslageAugen(rommeeAuslage(m, 0)!)) >= 30) return ['l', [for (final c in b.first) c.id]];
    }
    return s.sperre() == null ? ['w', h[rng.nextInt(h.length)].id] : ['u'];
  }
  if (s is Canasta) {
    final h = s.hand[s.dran];
    if (!s.gezogen) return ['s'];
    return s.sperre() == null ? ['w', h[rng.nextInt(h.length)].id] : ['u'];
  }
  return null;
}
