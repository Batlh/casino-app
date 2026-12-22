import 'dart:math';

import '../cards/playing_card.dart';
import '../pikdame/pd_engine.dart' show PdCard, PdMeld, pdBuildMeld;

/// Rommé mit 110 Karten (2 × 52 und 6 Joker), 13 Karten je Spieler, Erstauslage 30 Augen.

int rommeeWert(PdCard c) => c.joker ? 20 : (c.rank == 14 ? 11 : min(c.rank, 10));

/// Auslage nach Rommé-Regeln: Satz aus drei oder vier verschiedenen Farben oder Folge ab drei Karten, höchstens ein Joker auf drei Karten.
PdMeld? rommeeAuslage(List<PdCard> cards, int owner) {
  final m = pdBuildMeld(cards, owner, maxJokers: max(1, cards.length ~/ 3));
  if (m == null) return null;
  if (!m.run) {
    final farben = [for (final c in cards) if (!c.joker) c.suit];
    if (cards.length > 4 || farben.toSet().length != farben.length) return null;
  }
  return m;
}

/// Augen einer Auslage: Joker zählen so viel wie die Karte, die sie ersetzen. Das tiefe Ass zählt 1.
int auslageAugen(PdMeld m) => m.ranks.fold(0, (a, r) => a + (r == 1 ? 1 : (r == 14 ? 11 : min(r, 10))));

/// Beste überschneidungsfreie Auslagen aus einer Hand, mindestens eine Karte bleibt zum Ablegen übrig.
List<List<PdCard>> rommeeBeste(List<PdCard> hand) {
  final joker = hand.where((c) => c.joker).toList();
  final echt = hand.where((c) => !c.joker).toList();
  final k = <List<PdCard>>[];
  for (var r = 2; r <= 14; r++) {
    final d = <Suit, PdCard>{for (final c in echt) if (c.rank == r) c.suit!: c}.values.toList();
    if (d.length >= 3) k.add(d);
    if (d.length == 4) {
      for (final o in d) {
        k.add([for (final c in d) if (c != o) c]);
      }
    }
    if (d.length == 2 && joker.isNotEmpty) k.add([...d, joker.first]);
  }
  for (final s in Suit.values) {
    final at = <int, PdCard>{};
    for (final c in echt.where((c) => c.suit == s)) {
      at[c.rank] = c;
      if (c.rank == 14) at[1] = c;
    }
    for (var a = 1; a <= 12; a++) {
      final f = <PdCard>[];
      var j = false;
      for (var r = a; r <= 14; r++) {
        final c = at[r];
        if (c != null && !f.contains(c)) {
          f.add(c);
        } else if (!j && joker.isNotEmpty && f.isNotEmpty) {
          f.add(joker.first);
          j = true;
        } else {
          break;
        }
        if (f.length >= 3 && !f.last.joker) k.add([...f]);
      }
    }
  }
  k.sort((a, b) => b.fold(0, (x, c) => x + rommeeWert(c)) - a.fold(0, (x, c) => x + rommeeWert(c)));
  var best = <List<PdCard>>[];
  var bw = 0, knoten = 0;
  void suche(int i, List<List<PdCard>> w, Set<int> weg, int p) {
    if (++knoten > 15000) return;
    if (p > bw) {
      bw = p;
      best = [...w];
    }
    for (var x = i; x < k.length; x++) {
      if (k[x].any((c) => weg.contains(c.id)) || hand.length - weg.length - k[x].length < 1) continue;
      suche(x + 1, [...w, k[x]], {...weg, for (final c in k[x]) c.id}, p + k[x].fold(0, (a, c) => a + rommeeWert(c)));
    }
  }

  suche(0, [], {}, 0);
  return best;
}

class Rommee {
  Rommee(this.n, this.rng, this.dran) {
    var id = 0;
    stapel = [
      for (var d = 0; d < 2; d++)
        for (final s in Suit.values)
          for (var r = 2; r <= 14; r++) PdCard(r, s, id++),
      for (var j = 0; j < 6; j++) PdCard.joker(id++),
    ]..shuffle(rng);
    for (var p = 0; p < n; p++) {
      hand.add([for (var i = 0; i < 13; i++) stapel.removeLast()]);
    }
    ablage.add(stapel.removeLast());
  }

  final int n;
  final Random rng;
  int dran;
  late List<PdCard> stapel;
  final List<PdCard> ablage = [];
  final List<List<PdCard>> hand = [];
  final List<PdMeld> tisch = [];
  final Set<int> offen = {}; // Spieler mit Erstauslage
  bool gezogen = false;

  /// Von der Ablage genommen: muss in diesem Zug ausgelegt werden.
  PdCard? pflicht;
  final List<PdMeld> _zug = [];
  ({List<PdCard> hand, List<PdMeld> tisch, List<PdCard> ablage})? _vor;
  int sieger = -1;
  bool handRommee = false, stapelLeer = false;
  int _gemischt = 0;

  bool get vorbei => sieger >= 0 || stapelLeer;
  int augen(int p) => hand[p].fold(0, (a, c) => a + rommeeWert(c));
  int get zugAugen => _zug.fold(0, (a, m) => a + auslageAugen(m));

  void _merke() {
    _vor = (hand: [...hand[dran]], tisch: [...tisch], ablage: [...ablage]);
    _zug.clear();
  }

  void zieheStapel() {
    if (gezogen || vorbei) return;
    if (stapel.isEmpty) {
      if (ablage.length < 2 || _gemischt >= 2) {
        stapelLeer = true;
        return;
      }
      final top = ablage.removeLast();
      stapel = [...ablage]..shuffle(rng);
      ablage
        ..clear()
        ..add(top);
      _gemischt++;
    }
    hand[dran].add(stapel.removeLast());
    gezogen = true;
    _merke();
  }

  void nimmAblage() {
    if (gezogen || vorbei || ablage.isEmpty) return;
    _merke();
    final c = ablage.removeLast();
    hand[dran].add(c);
    pflicht = c;
    gezogen = true;
  }

  bool lege(List<PdCard> k) {
    if (!gezogen || !k.every(hand[dran].contains) || hand[dran].length - k.length < 1) return false;
    final m = rommeeAuslage(k, dran);
    if (m == null) return false;
    k.forEach(hand[dran].remove);
    tisch.add(m);
    _zug.add(m);
    if (k.contains(pflicht)) pflicht = null;
    return true;
  }

  /// Anlegen erst, wenn die eigene Erstauslage liegt (auch im selben Zug, sobald 30 Augen erreicht sind).
  bool darfAnlegen(int p) => offen.contains(p) || (p == dran && zugAugen >= 30);

  bool passtAn(int i, PdCard c) => rommeeAuslage([...tisch[i].cards, c], tisch[i].owner) != null;

  bool lege1(int i, PdCard c) {
    if (!gezogen || !darfAnlegen(dran) || !hand[dran].contains(c) || hand[dran].length < 2) return false;
    final m = rommeeAuslage([...tisch[i].cards, c], tisch[i].owner);
    if (m == null) return false;
    hand[dran].remove(c);
    tisch[i] = m;
    if (c == pflicht) pflicht = null;
    return true;
  }

  /// Joker gegen die echte Karte tauschen.
  bool tausche(int i, PdCard c) {
    if (!gezogen || !darfAnlegen(dran) || c.joker || !hand[dran].contains(c)) return false;
    final m = tisch[i];
    for (var k = 0; k < m.cards.length; k++) {
      if (!m.cards[k].joker) continue;
      final neu = [...m.cards]..[k] = c;
      final x = rommeeAuslage(neu, m.owner);
      if (x == null || !(m.run ? x.ranks.join() == m.ranks.join() : true)) continue;
      hand[dran]
        ..remove(c)
        ..add(m.cards[k]);
      tisch[i] = x;
      if (c == pflicht) pflicht = null;
      return true;
    }
    return false;
  }

  bool get kannZurueck => _vor != null && gezogen && (tisch.length != _vor!.tisch.length || pflicht != null || _zug.isNotEmpty);

  /// Alle Auslagen dieses Zugs zurücknehmen (und die genommene Ablagekarte zurücklegen).
  void zurueck() {
    final v = _vor;
    if (v == null) return;
    hand[dran] = [...v.hand];
    tisch
      ..clear()
      ..addAll(v.tisch);
    if (ablage.length != v.ablage.length) {
      ablage
        ..clear()
        ..addAll(v.ablage);
      gezogen = false;
      _vor = null;
    }
    pflicht = null;
    _zug.clear();
  }

  String? sperre() {
    if (!gezogen) return 'Erst ziehen';
    if (pflicht != null) return 'Die Karte von der Ablage muss ausgelegt werden';
    if (!offen.contains(dran) && _zug.isNotEmpty && zugAugen < 30) return 'Die Erstauslage braucht 30 Augen, es sind $zugAugen';
    return null;
  }

  bool wirf(PdCard c) {
    if (sperre() != null || !hand[dran].contains(c)) return false;
    final vorher = offen.contains(dran);
    hand[dran].remove(c);
    ablage.add(c);
    if (_zug.isNotEmpty) offen.add(dran);
    if (hand[dran].isEmpty) {
      sieger = dran;
      handRommee = !vorher;
    }
    gezogen = false;
    _vor = null;
    _zug.clear();
    if (sieger < 0) dran = (dran + 1) % n;
    return true;
  }

  /// Ein ganzer Computerzug.
  void bot() {
    final p = dran, h = hand[p];
    final top = ablage.isEmpty ? null : ablage.last;
    var nimm = false;
    if (top != null && !top.joker) {
      final mit = rommeeBeste([...h, top]);
      if (mit.any((m) => m.contains(top))) {
        nimm = offen.contains(p) || mit.fold(0, (a, m) => a + auslageAugen(rommeeAuslage(m, p)!)) >= 30;
      }
    }
    nimm ? nimmAblage() : zieheStapel();
    if (vorbei) return;
    final b = [for (final m in rommeeBeste(h)) if (rommeeAuslage(m, p) != null) m];
    if (offen.contains(p) || b.fold(0, (a, m) => a + auslageAugen(rommeeAuslage(m, p)!)) >= 30) {
      for (final m in b) {
        lege(m);
      }
    }
    if (darfAnlegen(p)) {
      var los = true;
      while (los && h.length > 1) {
        los = false;
        for (var i = 0; i < tisch.length && !los; i++) {
          for (final c in h.toList()) {
            if (c.joker && h.length > 2) continue;
            if (tausche(i, c) || lege1(i, c)) {
              los = true;
              break;
            }
          }
        }
      }
    }
    if (sperre() != null) {
      zurueck();
      if (!gezogen) zieheStapel();
      if (vorbei) return;
    }
    // Nutzloseste teure Karte abwerfen
    int nutzen(PdCard c) {
      if (c.joker) return 1000;
      var u = -rommeeWert(c);
      for (final o in h) {
        if (o == c || o.joker) continue;
        if (o.rank == c.rank && o.suit != c.suit) u += 9;
        if (o.suit == c.suit && (o.rank - c.rank).abs() <= 2 && o.rank != c.rank) u += (o.rank - c.rank).abs() == 1 ? 9 : 5;
      }
      return u;
    }

    wirf(h.reduce((a, b) => nutzen(a) <= nutzen(b) ? a : b));
  }
}
