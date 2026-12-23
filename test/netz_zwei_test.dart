import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/core/settings.dart';
import 'package:gluckspfennig/core/sfx.dart';
import 'package:gluckspfennig/core/wallet.dart';
import 'package:gluckspfennig/main.dart';
import 'package:gluckspfennig/games/brett/brett_engine.dart';
import 'package:gluckspfennig/games/brett/brett_screens.dart';
import 'package:gluckspfennig/games/extra/netz.dart';
import 'package:gluckspfennig/games/lege/canasta_engine.dart';
import 'package:gluckspfennig/games/lege/elf_engine.dart';
import 'package:gluckspfennig/games/lege/lege_screens.dart';
import 'package:gluckspfennig/games/lege/rommee_engine.dart';
import 'package:gluckspfennig/games/stich/stich_engine.dart';
import 'package:gluckspfennig/games/stich/stich_screen.dart';
import 'package:gluckspfennig/ui/net_duel_mixin.dart';
import 'package:gluckspfennig/ui/net_panels.dart';
import 'package:gluckspfennig/ui/net_replay_mixin.dart';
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

  Future<(Finder, Finder)> verbinde(WidgetTester t, Widget Function() screen, Type typ) async {
    t.view.physicalSize = const Size(1700, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({'settings.botSpeed': 'fast'});
    final prefs = await SharedPreferences.getInstance();
    GluckspfennigApp app(Key k) => GluckspfennigApp(key: k, wallet: Wallet(prefs), sfx: Sfx(prefs, silent: true), settings: Settings(prefs));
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
    for (final x in [a, b]) {
      t.state<NavigatorState>(find.descendant(of: x, matching: find.byType(Navigator)).first).push(MaterialPageRoute<void>(builder: (_) => screen()));
    }
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    Finder in_(Finder w, Finder x) => find.descendant(of: w, matching: x);
    for (final x in [a, b]) {
      final s = t.state(in_(x, find.byType(typ)));
      s is NetReplayScreen ? s.replayOpenPanel() : (s as NetDuelScreen).duelOpenPanel();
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
    await warte(t, 12);
    final start = in_(a, find.byWidgetPredicate((w) => w is ActionButton && w.primary && w.onPressed != null));
    expect(start, findsOneWidget, reason: 'Gast ist am Tisch');
    await t.tap(start);
    await warte(t, 8);
    return (a, b);
  }

  Future<void> weg(WidgetTester t) async {
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await warte(t, 10);
    await t.pump(const Duration(seconds: 8));
  }

  final tische = <String, (Widget Function(), Type)>{
    'Domino': (() => const DominoScreen(), DominoScreen),
    'Elf legen': (() => const ElfScreen(), ElfScreen),
    'Rommé': (() => const RommeeScreen(), RommeeScreen),
    'Canasta': (() => const CanastaScreen(), CanastaScreen),
    'Doppelkopf': (() => StichScreen(doppelkopf), StichScreen),
    'Schafkopf': (() => StichScreen(schafkopf), StichScreen),
    'Watten': (() => StichScreen(watten), StichScreen),
  };
  tische.forEach((name, e) {
    testWidgets('Zwei Geräte: $name', (t) async {
      final (a, b) = await verbinde(t, e.$1, e.$2);
      NetzTisch tisch(Finder x) => t.state(find.descendant(of: x, matching: find.byType(e.$2))) as NetzTisch;
      final ta = tisch(a), tb = tisch(b);
      expect(ta.replayPlaying && tb.replayPlaying, isTrue);
      expect((ta.ich, tb.ich), (0, 1));
      expect((ta.name(0), tb.name(1)), ('Du', 'Du'));
      final zuege = [0, 0];
      var runden = 0;
      final rng = Random(4);
      for (var i = 0; i < 700 && runden < 2; i++) {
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
          await warte(t, 14);
          expect(tb.spiel.vorbei, isTrue);
          expect(tb.spiel.actionLog.toString(), ta.spiel.actionLog.toString());
          expect(ta.fertig && tb.fertig, isTrue);
          runden++;
          if (runden < 2) {
            await t.tap(find.descendant(of: a, matching: find.byWidgetPredicate((w) => w is ActionButton && w.primary && w.onPressed != null)).first);
            await warte(t, 6);
            expect(tb.spiel.vorbei, isFalse, reason: 'nächste Runde kommt beim Gast an');
          }
        }
      }
      expect(runden, greaterThan(0), reason: 'eine Runde muss zu Ende gehen');
      expect(zuege.every((z) => z > 0), isTrue, reason: '$zuege');
      await weg(t);
    }, timeout: const Timeout(Duration(minutes: 4)));
  });

  testWidgets('Zwei Geräte: Xiangqi und Kalaha', (t) async {
    for (final (f, typ) in <(Widget Function(), Type)>[(() => const XiangqiScreen(), XiangqiScreen), (() => const KalahaScreen(), KalahaScreen)]) {
      final (a, b) = await verbinde(t, f, typ);
      final da = t.state(find.descendant(of: a, matching: find.byType(typ))) as NetDuelScreen;
      final db = t.state(find.descendant(of: b, matching: find.byType(typ))) as NetDuelScreen;
      expect((da.duelSeat, db.duelSeat), (0, 1));
      // Zufällig tippen, bis beide gezogen haben; danach müssen die Bretter gleich sein
      final rng = Random(2);
      for (var i = 0; i < 260; i++) {
        final x = i.isEven ? a : b;
        final r = t.getRect(find.descendant(of: x, matching: find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == 'ArtPaint')).first);
        await t.tapAt(Offset(r.left + rng.nextDouble() * r.width, r.top + rng.nextDouble() * r.height));
        await t.pump(const Duration(milliseconds: 50));
        if (i % 4 == 3) await warte(t, 2);
        expect(t.takeException(), isNull);
      }
      await warte(t, 20);
      final bild = [for (final d in [da, db]) brettBild(d)];
      expect(bild[0], bild[1]);
      expect(bild[0], isNot(typ == KalahaScreen ? '${Kalaha().feld}' : '${Xiangqi().feld}'), reason: 'es wurde gezogen');
      await weg(t);
    }
  }, timeout: const Timeout(Duration(minutes: 4)));

  testWidgets('Zwei Geräte: Schiffe versenken', (t) async {
    final (a, b) = await verbinde(t, () => const SchiffeScreen(), SchiffeScreen);
    // Der zweite Platz ist zuerst fertig: Die Flotten dürfen sich trotzdem nicht kreuzen
    await t.tap(find.descendant(of: b, matching: find.text('Flotte steht')));
    await warte(t, 3);
    await t.tap(find.descendant(of: a, matching: find.text('Flotte steht')));
    await warte(t, 6);
    expect(find.text('Du schießt zuerst'), findsOneWidget);
    for (var i = 0; i < 220; i++) {
      for (final x in [a, b]) {
        final ziel = find.descendant(of: x, matching: find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == 'ArtPaint'));
        if (ziel.evaluate().isEmpty) continue;
        final r = t.getRect(ziel.first);
        await t.tapAt(Offset(r.left + (i % 10 + 0.5) * r.width / 10, r.top + (i ~/ 10 % 10 + 0.5) * r.height / 10));
        await t.pump(const Duration(milliseconds: 20));
        await warte(t);
      }
      expect(t.takeException(), isNull);
      if (find.textContaining('Alle Schiffe versenkt').evaluate().isNotEmpty) break;
    }
    await warte(t, 4);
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
