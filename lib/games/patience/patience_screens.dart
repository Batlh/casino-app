import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../cards/card_widgets.dart' show CardSlot;
import '../cards/playing_card.dart';
import '../extra/kit.dart';
import 'patience_engine.dart';

// ================================================================ FreeCell

class FreeCellScreen extends StatefulWidget {
  const FreeCellScreen({super.key, this.seed});
  final int? seed;
  @override
  State<FreeCellScreen> createState() => _FreeCellState();
}

class _FreeCellState extends State<FreeCellScreen> with PraemienSpiel {
  static const _lohn = 250;
  late final _rng = math.Random(widget.seed);
  FreeCell? _g;
  bool _bezahlt = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_g != null) return;
    final d = app.settings.loadGame('freecell');
    if (d != null) {
      try {
        _g = FreeCell.fromJson(d);
      } catch (_) {
        app.settings.clearGame('freecell');
      }
    }
    _g ??= FreeCell.neu(_rng);
  }

  void _nach(bool ok) {
    final g = _g!;
    if (!ok) return;
    app.sfx.play(Sound.card);
    while (g.autoAblage()) {}
    setState(() => msg = '');
    if (g.gewonnen && !_bezahlt) {
      _bezahlt = true;
      final neu = merkeBest('freecell', g.zuege, kleinerIstBesser: true);
      praemie(_lohn, 'Aufgegangen in ${g.zuege} Zügen${neu ? ', neuer Bestwert' : ''}!');
    }
    g.gewonnen ? app.settings.clearGame('freecell') : app.settings.saveGame('freecell', g.toJson());
  }

  void _tipp(int von, int i) {
    final g = _g!;
    final z = g.bestesZiel(von, i);
    if (z < 0) {
      setState(() => msg = g.griff(von, i).isEmpty ? 'Nur geordnete Reihen lassen sich bewegen' : 'Dafür ist gerade kein Platz');
      return;
    }
    _nach(g.ziehe(von, i, z));
  }

  void _neu() => setState(() {
        _g = FreeCell.neu(_rng);
        _bezahlt = false;
        msg = '';
        big = false;
        app.settings.clearGame('freecell');
      });

  @override
  Widget build(BuildContext context) {
    final g = _g!;
    return SpielSeite(
      title: 'FreeCell',
      guide: const GameGuide('FreeCell', [
        GuideSection('Ziel', 'Leg alle Karten nach Farben von Ass bis König oben rechts ab. Alle Karten liegen von Anfang an offen, fast jede Partie ist lösbar.'),
        GuideSection('Ziehen', 'In den acht Spalten wird absteigend mit wechselnden Farben angelegt. Links oben sind vier freie Zellen für je eine Karte. Geordnete Reihen gehen zusammen, so viele Karten, wie freie Zellen und leere Spalten erlauben.'),
        GuideSection('Bedienung', 'Antippen zieht die Karte an den sinnvollsten Platz. Oder du ziehst sie selbst dorthin. Karten, die niemand mehr braucht, wandern von selbst auf die Ablage.'),
        GuideSection('Münzen', 'Geht sie auf, gibt es $_lohn Münzen. Der Spielstand bleibt gespeichert.'),
      ]),
      info: 'Züge ${g.zuege}${bestwert('freecell') > 0 ? ' · Bestwert ${bestwert('freecell')}' : ''}',
      message: msg,
      big: big,
      field: (context, platz) {
        final w = math.min(platz.width / 8, platz.height * 0.13).clamp(24.0, 110.0);
        final cw = w * 0.94, ch = cw / cardAspect;
        final breite = w * 8;
        final kinder = <Widget>[];
        Widget karte(int von, int i, PlayingCard c) {
          final lauf = g.griff(von, i);
          final step = ch * 0.3;
          final bild = PlayingCardView(width: cw, card: c, strip: von < 8 && i < g.spalten[von].length - 1);
          if (lauf.isEmpty) return GestureDetector(onTap: () => _tipp(von, i), child: bild);
          return Draggable<(int, int)>(
            data: (von, i),
            feedback: SizedBox(
              width: cw,
              height: ch + step * (lauf.length - 1),
              child: Stack(children: [for (final (k, x) in lauf.indexed) Positioned(top: k * step, child: PlayingCardView(width: cw, card: x))]),
            ),
            childWhenDragging: Opacity(opacity: 0.35, child: bild),
            child: GestureDetector(onTap: () => _tipp(von, i), child: bild),
          );
        }

        Widget ziel(int z, double h, Widget child) => DragTarget<(int, int)>(
              onWillAcceptWithDetails: (d) => g.darf(d.data.$1, d.data.$2, z),
              onAcceptWithDetails: (d) => _nach(g.ziehe(d.data.$1, d.data.$2, z)),
              builder: (_, k, __) => Container(
                width: cw,
                height: h,
                alignment: Alignment.topCenter,
                decoration: k.isEmpty ? null : BoxDecoration(borderRadius: BorderRadius.circular(6), border: Border.all(color: const Color(0xFFFFC95C), width: 2)),
                child: child,
              ),
            );

        for (var z = 0; z < 4; z++) {
          final c = g.zellen[z];
          kinder.add(Positioned(left: z * w, top: 0, child: ziel(8 + z, ch, c == null ? CardSlot(width: cw) : karte(8 + z, 0, c))));
          final a = g.ablage[z];
          kinder.add(Positioned(
            left: (4 + z) * w,
            top: 0,
            child: ziel(
                12 + z,
                ch,
                a == 0
                    ? Stack(alignment: Alignment.center, children: [CardSlot(width: cw), Opacity(opacity: 0.4, child: SuitIcon(suit: Suit.values[z], size: cw * 0.5, color: Colors.white))])
                    : PlayingCardView(width: cw, card: PlayingCard(a == 1 ? 14 : a, Suit.values[z]))),
          ));
        }
        final top = ch * 1.12, raum = platz.height - top;
        for (var s = 0; s < 8; s++) {
          final k = g.spalten[s];
          final step = k.length < 2 ? 0.0 : math.min(ch * 0.38, (raum - ch) / (k.length - 1));
          kinder.add(Positioned(left: s * w, top: top, child: ziel(s, math.max(ch, raum), k.isEmpty ? CardSlot(width: cw) : const SizedBox())));
          for (var i = 0; i < k.length; i++) {
            kinder.add(Positioned(left: s * w, top: top + i * step, child: karte(s, i, k[i])));
          }
        }
        return SizedBox(width: breite, height: platz.height, child: Stack(clipBehavior: Clip.none, children: kinder));
      },
      controls: [
        ActionButton(label: 'Zurück', onPressed: g.kannZurueck && !g.gewonnen ? () => setState(g.zurueck) : null),
        ActionButton(primary: g.gewonnen, label: 'Neu geben', onPressed: _neu),
      ],
    );
  }
}

// ================================================================ Pyramide, Drei Gipfel, Golf

class AbraeumScreen extends StatefulWidget {
  const AbraeumScreen(this.art, {super.key, this.seed});
  final AbraeumArt art;
  final int? seed;
  @override
  State<AbraeumScreen> createState() => _AbraeumState();
}

class _AbraeumState extends State<AbraeumScreen> with PraemienSpiel {
  late final _rng = math.Random(widget.seed);
  late Abraeumer _g = Abraeumer(widget.art, _rng);
  int? _wahl; // Pyramide: −1 offene Karte
  bool _ende = false;
  static const _proKarte = 3;

  static const _titel = {AbraeumArt.pyramide: 'Pyramide', AbraeumArt.gipfel: 'Drei Gipfel', AbraeumArt.golf: 'Golf'};
  static const _lohn = {AbraeumArt.pyramide: 500, AbraeumArt.gipfel: 200, AbraeumArt.golf: 400};

  void _nach() {
    app.sfx.play(Sound.card);
    setState(() {
      _wahl = null;
      msg = '';
    });
    if (_g.gewonnen) {
      _ende = true;
      praemie(_lohn[widget.art]!, 'Alles abgeräumt!');
    } else if (_g.fest) {
      _schluss('Nichts geht mehr. ${_g.geraeumt} Karten geräumt.');
    }
  }

  void _schluss(String t) {
    if (_ende) return;
    _ende = true;
    praemie(_g.geraeumt * _proKarte, t);
  }

  void _tipp(int i) {
    if (_ende) return;
    if (widget.art != AbraeumArt.pyramide) {
      if (_g.lege(i)) _nach();
      return;
    }
    if (i >= 0 && !_g.frei(i)) return;
    if (_g.paar(i)) return _nach();
    if (_wahl != null && _wahl != i && _g.paar(_wahl!, i)) return _nach();
    app.sfx.play(Sound.tick);
    setState(() => _wahl = _wahl == i ? null : i);
  }

  void _zieh() {
    if (_ende || !_g.ziehe()) return;
    _nach();
  }

  void _neu() {
    if (!_ende && _g.geraeumt > 0) app.wallet.credit(_g.geraeumt * _proKarte);
    setState(() {
      _g = Abraeumer(widget.art, _rng);
      _wahl = null;
      _ende = false;
      msg = '';
      big = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final art = widget.art;
    final spalten = art == AbraeumArt.gipfel ? 10 : 7;
    final zeilen = const {AbraeumArt.pyramide: 7, AbraeumArt.gipfel: 4, AbraeumArt.golf: 5}[art]!;
    final dy = const {AbraeumArt.pyramide: 0.42, AbraeumArt.gipfel: 0.5, AbraeumArt.golf: 0.34}[art]!;
    return SpielSeite(
      title: _titel[art]!,
      guide: GameGuide(_titel[art]!, [
        GuideSection('So geht es', switch (art) {
          AbraeumArt.pyramide => 'Räume die Pyramide ab: Zwei freie Karten, die zusammen 13 ergeben, verschwinden. Bube zählt 11, Dame 12, Ass 1, und ein König geht allein. Die offene Karte vom Stapel darfst du mitbenutzen. Den Stapel kannst du zweimal umdrehen.',
          AbraeumArt.gipfel => 'Räume die drei Gipfel ab: Eine freie Karte darf auf den offenen Stapel, wenn sie genau eins höher oder tiefer ist, die Farbe ist egal. König und Ass passen aufeinander. Geht nichts, zieh eine Karte vom Stapel.',
          AbraeumArt.golf => 'Räume sieben Spalten ab: Die unterste Karte einer Spalte darf auf den offenen Stapel, wenn sie genau eins höher oder tiefer ist, die Farbe ist egal. König und Ass passen hier nicht aufeinander. Geht nichts, zieh vom Stapel.',
        }),
        GuideSection('Münzen', 'Alles abgeräumt bringt ${_lohn[art]} Münzen, sonst gibt es $_proKarte je geräumter Karte. „Zurück“ nimmt Züge zurück, solange die Runde läuft.'),
      ]),
      info: 'Noch ${_g.tisch.length - _g.geraeumt} Karten · Stapel ${_g.stapel.length}${art == AbraeumArt.pyramide ? ' · Umdrehen ${_g.umdrehen}' : ''}',
      message: msg,
      big: big,
      field: (context, platz) {
        final hoch = (zeilen - 1) * dy + 1 + 1.15;
        final cw = math.min(platz.width / spalten, platz.height / hoch * cardAspect).clamp(20.0, 120.0);
        final ch = cw / cardAspect;
        Widget tippbar(VoidCallback f, Widget w) => GestureDetector(onTap: f, child: w);
        final unten = ((zeilen - 1) * dy + 1.12) * ch;
        return SizedBox(
          width: cw * spalten,
          height: unten + ch,
          child: Stack(clipBehavior: Clip.none, children: [
            for (var i = 0; i < _g.tisch.length; i++)
              if (_g.tisch[i] != null)
                Positioned(
                  left: _g.plaetze[i].x * cw,
                  top: _g.plaetze[i].y * dy * ch,
                  child: tippbar(
                    () => _tipp(i),
                    Stack(children: [
                      PlayingCardView(width: cw * 0.96, card: art == AbraeumArt.gipfel && !_g.frei(i) ? null : _g.tisch[i], highlighted: _wahl == i),
                      if (!_g.frei(i) && art != AbraeumArt.gipfel)
                        Positioned.fill(child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(color: const Color(0x44000000), borderRadius: BorderRadius.circular(cw * 0.09))))),
                    ]),
                  ),
                ),
            Positioned(
              left: cw * (spalten / 2 - 1.15),
              top: unten,
              child: tippbar(_zieh, _g.stapel.isEmpty ? CardSlot(width: cw * 0.96, icon: art == AbraeumArt.pyramide && _g.umdrehen > 0 ? Icons.refresh : Icons.block) : PlayingCardView(width: cw * 0.96)),
            ),
            Positioned(
              left: cw * (spalten / 2 + 0.15),
              top: unten,
              child: tippbar(
                () => art == AbraeumArt.pyramide && _g.offen.isNotEmpty ? _tipp(-1) : null,
                _g.offen.isEmpty ? CardSlot(width: cw * 0.96) : PlayingCardView(width: cw * 0.96, card: _g.offen.last, highlighted: _wahl == -1),
              ),
            ),
          ]),
        );
      },
      controls: [
        ActionButton(label: 'Zurück', onPressed: _g.kannZurueck && !_ende ? () => setState(() { _g.zurueck(); _wahl = null; }) : null),
        ActionButton(primary: _ende, label: 'Neu geben', onPressed: _neu),
      ],
    );
  }
}
