import 'dart:math';

import '../cards/playing_card.dart';

int patRang(PlayingCard c) => c.rank == 14 ? 1 : c.rank;

String patCode(PlayingCard c) => '${c.rank}-${c.suit.index}';
PlayingCard patKarte(String s) {
  final t = s.split('-');
  return PlayingCard(int.parse(t[0]), Suit.values[int.parse(t[1])]);
}

// ================================================================ FreeCell

/// Plätze: 0–7 Spalten, 8–11 freie Zellen, 12–15 Ablagen (nach Suit.index).
class FreeCell {
  FreeCell.neu(Random rng) : spalten = List.generate(8, (_) => <PlayingCard>[]) {
    final d = shuffledDeck(rng);
    for (var i = 0; i < 52; i++) {
      spalten[i % 8].add(d[i]);
    }
  }
  FreeCell._(this.spalten);

  final List<List<PlayingCard>> spalten;
  final List<PlayingCard?> zellen = List.filled(4, null);
  final List<int> ablage = List.filled(4, 0);
  final List<String> _verlauf = [];
  int zuege = 0;

  bool get gewonnen => ablage.every((a) => a == 13);
  bool get kannZurueck => _verlauf.isNotEmpty;

  String _bild() => [
        for (final s in spalten) s.map(patCode).join(' '),
        zellen.map((z) => z == null ? '' : patCode(z)).join(' '),
        ablage.join(' '),
      ].join('|');

  void _lade(String b) {
    final t = b.split('|');
    for (var i = 0; i < 8; i++) {
      spalten[i]
        ..clear()
        ..addAll([for (final x in t[i].split(' ')) if (x.isNotEmpty) patKarte(x)]);
    }
    final z = t[8].split(' ');
    for (var i = 0; i < 4; i++) {
      zellen[i] = z[i].isEmpty ? null : patKarte(z[i]);
      ablage[i] = int.parse(t[9].split(' ')[i]);
    }
  }

  Map<String, Object> toJson() => {'b': _bild(), 'z': zuege};
  static FreeCell fromJson(Map<String, dynamic> j) => FreeCell._(List.generate(8, (_) => <PlayingCard>[]))
    .._lade(j['b'] as String)
    ..zuege = (j['z'] as num).toInt();

  /// Bilden die Karten ab [i] eine absteigende Reihe in wechselnden Farben?
  bool reihe(int s, int i) {
    final k = spalten[s];
    for (var j = i; j + 1 < k.length; j++) {
      if (k[j].isRed == k[j + 1].isRed || patRang(k[j]) != patRang(k[j + 1]) + 1) return false;
    }
    return i < k.length;
  }

  /// So viele Karten dürfen auf einmal nach [ziel] (0–7).
  int maximal(int ziel) {
    final frei = zellen.where((z) => z == null).length;
    final leer = [for (var i = 0; i < 8; i++) if (i != ziel && spalten[i].isEmpty) i].length;
    return (frei + 1) << leer;
  }

  /// Karten, die an Platz [von] ab Index [i] gegriffen würden.
  List<PlayingCard> griff(int von, int i) {
    if (von < 8) return reihe(von, i) ? spalten[von].sublist(i) : const [];
    if (von < 12) return [if (zellen[von - 8] != null) zellen[von - 8]!];
    return const [];
  }

  bool darf(int von, int i, int ziel) {
    final g = griff(von, i);
    if (g.isEmpty || von == ziel) return false;
    final c = g.first;
    if (ziel >= 12) return g.length == 1 && ziel - 12 == c.suit.index && ablage[ziel - 12] == patRang(c) - 1;
    if (ziel >= 8) return g.length == 1 && zellen[ziel - 8] == null;
    if (g.length > maximal(ziel)) return false;
    if (spalten[ziel].isEmpty) return true;
    final o = spalten[ziel].last;
    return o.isRed != c.isRed && patRang(o) == patRang(c) + 1;
  }

  bool ziehe(int von, int i, int ziel) {
    if (!darf(von, i, ziel)) return false;
    final g = griff(von, i);
    _verlauf.add(_bild());
    if (von < 8) {
      spalten[von].removeRange(i, spalten[von].length);
    } else {
      zellen[von - 8] = null;
    }
    if (ziel >= 12) {
      ablage[ziel - 12]++;
    } else if (ziel >= 8) {
      zellen[ziel - 8] = g.first;
    } else {
      spalten[ziel].addAll(g);
    }
    zuege++;
    return true;
  }

  /// Sinnvollstes Ziel beim Antippen: Ablage, passende Spalte, freie Zelle, leere Spalte. −1, wenn nichts geht.
  int bestesZiel(int von, int i) {
    final g = griff(von, i);
    if (g.isEmpty) return -1;
    final ab = 12 + g.first.suit.index;
    if (darf(von, i, ab)) return ab;
    for (var s = 0; s < 8; s++) {
      if (spalten[s].isNotEmpty && darf(von, i, s)) return s;
    }
    if (von < 8 && i > 0) {
      for (var s = 0; s < 8; s++) {
        if (spalten[s].isEmpty && g.length > 1 && darf(von, i, s)) return s;
      }
    }
    if (von < 8) {
      for (var z = 8; z < 12; z++) {
        if (darf(von, i, z)) return z;
      }
    }
    for (var s = 0; s < 8; s++) {
      if (spalten[s].isEmpty && !(von < 8 && i == 0) && darf(von, i, s)) return s;
    }
    return -1;
  }

  /// Legt eine Karte ab, die niemand mehr braucht (alle kleineren der Gegenfarbe liegen schon). true, wenn eine ging.
  bool autoAblage() {
    for (var von = 0; von < 12; von++) {
      final i = von < 8 ? spalten[von].length - 1 : 0;
      if (von < 8 && i < 0) continue;
      final g = griff(von, i);
      if (g.isEmpty) continue;
      final c = g.first;
      final z = 12 + c.suit.index;
      if (!darf(von, i, z)) continue;
      final gegen = [for (final s in Suit.values) if ((s == Suit.hearts || s == Suit.diamonds) != c.isRed) ablage[s.index]].reduce(min);
      if (patRang(c) <= max(2, gegen + 1)) return ziehe(von, i, z);
    }
    return false;
  }

  void zurueck() {
    if (_verlauf.isEmpty) return;
    _lade(_verlauf.removeLast());
    zuege++;
  }
}

// ================================================================ Abräum-Patiencen: Pyramide, Drei Gipfel, Golf

enum AbraeumArt { pyramide, gipfel, golf }

/// Platz einer Karte: Mitte in Kartenbreiten bzw. Zeilen, und welche Plätze darauf liegen.
class AbraeumPlatz {
  const AbraeumPlatz(this.x, this.y, this.drauf);
  final double x;
  final double y;
  final List<int> drauf;
}

List<AbraeumPlatz> abraeumPlaetze(AbraeumArt a) {
  switch (a) {
    case AbraeumArt.pyramide:
      return [
        for (var r = 0; r < 7; r++)
          for (var i = 0; i <= r; i++) AbraeumPlatz(3 + i - r / 2, r.toDouble(), r == 6 ? const [] : [(r + 1) * (r + 2) ~/ 2 + i, (r + 1) * (r + 2) ~/ 2 + i + 1]),
      ];
    case AbraeumArt.gipfel:
      final p = <AbraeumPlatz>[];
      for (var g = 0; g < 3; g++) {
        p.add(AbraeumPlatz(1.5 + g * 3, 0, [3 + g * 2, 4 + g * 2]));
      }
      for (var g = 0; g < 3; g++) {
        for (var i = 0; i < 2; i++) {
          p.add(AbraeumPlatz(1.0 + g * 3 + i, 1, [9 + g * 3 + i, 10 + g * 3 + i]));
        }
      }
      for (var i = 0; i < 9; i++) {
        p.add(AbraeumPlatz(0.5 + i, 2, [18 + i, 19 + i]));
      }
      for (var i = 0; i < 10; i++) {
        p.add(AbraeumPlatz(i.toDouble(), 3, const []));
      }
      return p;
    case AbraeumArt.golf:
      return [
        for (var r = 0; r < 5; r++)
          for (var s = 0; s < 7; s++) AbraeumPlatz(s.toDouble(), r.toDouble(), r == 4 ? const [] : [(r + 1) * 7 + s]),
      ];
  }
}

class Abraeumer {
  Abraeumer(this.art, Random rng) : plaetze = abraeumPlaetze(art) {
    final d = shuffledDeck(rng);
    tisch = [for (var i = 0; i < plaetze.length; i++) d[i]];
    stapel = d.sublist(plaetze.length);
    if (art != AbraeumArt.pyramide) offen.add(stapel.removeLast());
  }

  final AbraeumArt art;
  final List<AbraeumPlatz> plaetze;
  late final List<PlayingCard?> tisch;
  late List<PlayingCard> stapel;
  final List<PlayingCard> offen = [];

  /// Pyramide: So oft darf der Stapel noch umgedreht werden.
  int umdrehen = 2;
  final List<(List<PlayingCard?>, List<PlayingCard>, List<PlayingCard>, int)> _verlauf = [];

  int get geraeumt => tisch.where((c) => c == null).length;
  bool get gewonnen => geraeumt == tisch.length;
  bool frei(int i) => tisch[i] != null && plaetze[i].drauf.every((d) => tisch[d] == null);
  bool get kannZurueck => _verlauf.isNotEmpty;

  void _merke() => _verlauf.add(([...tisch], [...stapel], [...offen], umdrehen));

  void zurueck() {
    if (_verlauf.isEmpty) return;
    final (t, s, o, u) = _verlauf.removeLast();
    tisch.setAll(0, t);
    stapel = s;
    offen
      ..clear()
      ..addAll(o);
    umdrehen = u;
  }

  bool _nachbar(PlayingCard a, PlayingCard b) {
    final d = (patRang(a) - patRang(b)).abs();
    return d == 1 || (art == AbraeumArt.gipfel && d == 12);
  }

  /// Gipfel und Golf: Karte auf den offenen Stapel legen.
  bool lege(int i) {
    if (art == AbraeumArt.pyramide || !frei(i) || !_nachbar(tisch[i]!, offen.last)) return false;
    _merke();
    offen.add(tisch[i]!);
    tisch[i] = null;
    return true;
  }

  /// Pyramide: König allein oder zwei Karten mit Summe 13. −1 steht für die offene Stapelkarte.
  bool paar(int a, [int? b]) {
    PlayingCard? k(int i) => i < 0 ? offen.lastOrNull : (frei(i) ? tisch[i] : null);
    final x = k(a), y = b == null ? null : k(b);
    if (x == null || (b != null && (y == null || a == b))) return false;
    if (patRang(x) + (y == null ? 0 : patRang(y)) != 13) return false;
    _merke();
    for (final i in [a, if (b != null) b]) {
      if (i < 0) {
        offen.removeLast();
      } else {
        tisch[i] = null;
      }
    }
    return true;
  }

  bool ziehe() {
    if (stapel.isEmpty) {
      if (art != AbraeumArt.pyramide || umdrehen == 0 || offen.isEmpty) return false;
      _merke();
      umdrehen--;
      stapel = offen.reversed.toList();
      offen.clear();
      return true;
    }
    _merke();
    offen.add(stapel.removeLast());
    return true;
  }

  /// Geht noch etwas?
  bool get fest {
    if (gewonnen || stapel.isNotEmpty) return false;
    final f = [for (var i = 0; i < tisch.length; i++) if (frei(i)) i];
    if (art != AbraeumArt.pyramide) return !f.any((i) => _nachbar(tisch[i]!, offen.last));
    if (umdrehen > 0 && offen.isNotEmpty) return false;
    final r = [for (final i in f) patRang(tisch[i]!), if (offen.isNotEmpty) patRang(offen.last)];
    for (var i = 0; i < r.length; i++) {
      if (r[i] == 13) return false;
      for (var j = i + 1; j < r.length; j++) {
        if (r[i] + r[j] == 13) return false;
      }
    }
    return true;
  }
}
