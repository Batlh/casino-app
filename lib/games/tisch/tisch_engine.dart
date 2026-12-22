import 'dart:math';

import '../cards/hand_eval.dart';
import '../cards/playing_card.dart';

/// Regeln der einfachen Spieltische. Alle Auszahlungen als Vielfaches des Einsatzes, Einsatz inbegriffen (0 = verloren, 1 = zurück).

// ---------------------------------------------------------------- Red Dog

/// Abstand der ersten zwei Karten: −1 Paar, 0 Nachbarn, sonst Anzahl der Ränge dazwischen.
int redDogAbstand(int a, int b) => a == b ? -1 : (a - b).abs() - 1;

/// Quote bei Treffer nach Abstand.
int redDogQuote(int abstand) => switch (abstand) { 1 => 5, 2 => 4, 3 => 2, _ => 1 };

bool redDogTrifft(int a, int b, int c) => c > min(a, b) && c < max(a, b);

// ---------------------------------------------------------------- Lass es laufen

/// Auszahlung je Einsatz (Gewinn zu 1) für die fertige Fünf-Karten-Hand, 0 wenn sie nichts zahlt.
int laufenQuote(HandValue v) => switch (v.category) {
      HandCategory.royalFlush => 1000,
      HandCategory.straightFlush => 200,
      HandCategory.quads => 50,
      HandCategory.fullHouse => 11,
      HandCategory.flush => 8,
      HandCategory.straight => 5,
      HandCategory.trips => 3,
      HandCategory.twoPair => 2,
      HandCategory.pair => v.ranks.first >= 10 ? 1 : 0,
      HandCategory.highCard => 0,
    };

const handNamen = {
  HandCategory.royalFlush: 'Royal Flush',
  HandCategory.straightFlush: 'Straight Flush',
  HandCategory.quads: 'Vierling',
  HandCategory.fullHouse: 'Full House',
  HandCategory.flush: 'Flush',
  HandCategory.straight: 'Straße',
  HandCategory.trips: 'Drilling',
  HandCategory.twoPair: 'Zwei Paare',
  HandCategory.pair: 'Paar',
  HandCategory.highCard: 'Hohe Karte',
};

// ---------------------------------------------------------------- Pai Gow

/// Der Joker: zählt als Ass oder schließt Straße, Flush und Straight Flush.
const paiGowJoker = PlayingCard(0, Suit.spades);

List<PlayingCard> paiGowDeck(Random rng) => [...freshDeck(), paiGowJoker]..shuffle(rng);

HandValue paiGowHoch(List<PlayingCard> five) {
  final i = five.indexOf(paiGowJoker);
  if (i < 0) return evaluateFive(five);
  HandValue? best;
  for (final c in freshDeck()) {
    if (five.contains(c)) continue;
    final v = evaluateFive([...five]..[i] = c);
    final gilt = c.rank == 14 ||
        const {HandCategory.straight, HandCategory.flush, HandCategory.straightFlush, HandCategory.royalFlush}.contains(v.category);
    if (gilt && (best == null || v.compareTo(best) > 0)) best = v;
  }
  return best ?? evaluateFive([...five]..[i] = const PlayingCard(14, Suit.spades));
}

/// Zwei-Karten-Hand als vergleichbare Zahl; Paare über allem anderen.
int paiGowTief(List<PlayingCard> two) {
  int r(PlayingCard c) => c == paiGowJoker ? 14 : c.rank;
  final a = max(r(two[0]), r(two[1])), b = min(r(two[0]), r(two[1]));
  return (a == b ? 1000 : 0) + a * 15 + b;
}

/// Ist die Fünferhand mindestens so stark wie die Zweierhand (Pflicht)?
bool paiGowGueltig(List<PlayingCard> five, List<PlayingCard> two) {
  final v = paiGowHoch(five);
  final t = paiGowTief(two);
  if (v.category.index >= HandCategory.twoPair.index) return true;
  if (v.category == HandCategory.pair) return t < 1000 || v.ranks.first >= (t - 1000) ~/ 16;
  if (t >= 1000) return false;
  final a = t ~/ 15, b = t % 15;
  return v.ranks[0] > a || (v.ranks[0] == a && v.ranks[1] >= b);
}

double _schaetzHoch(HandValue v) => switch (v.category) {
      HandCategory.highCard => 0.02 + v.ranks.first * 0.008,
      HandCategory.pair => 0.16 + v.ranks.first * 0.024,
      HandCategory.twoPair => 0.56 + v.ranks.first * 0.012,
      HandCategory.trips => 0.76 + v.ranks.first * 0.003,
      HandCategory.straight => 0.84,
      HandCategory.flush => 0.89,
      HandCategory.fullHouse => 0.95,
      HandCategory.quads => 0.985,
      _ => 1.0,
    };

double _schaetzTief(int t) {
  if (t >= 1000) return 0.84 + (t - 1000) / 16 * 0.011;
  final a = t ~/ 15, b = t % 15;
  return switch (a) { 14 => 0.52 + b * 0.02, 13 => 0.34 + b * 0.012, 12 => 0.2 + b * 0.01, _ => a * 0.014 };
}

/// Teilt sieben Karten auf: Indizes der zwei Karten für die kleine Hand. So setzt die Bank, und so setzt der Knopf „Vorschlag“.
List<int> paiGowTeilen(List<PlayingCard> seven) {
  var best = -1.0;
  var pick = [0, 1];
  for (var i = 0; i < 7; i++) {
    for (var j = i + 1; j < 7; j++) {
      final two = [seven[i], seven[j]];
      final five = [for (var k = 0; k < 7; k++) if (k != i && k != j) seven[k]];
      if (!paiGowGueltig(five, two)) continue;
      final h = _schaetzHoch(paiGowHoch(five)), t = _schaetzTief(paiGowTief(two));
      final wert = h + t + 0.35 * h * t;
      if (wert > best) {
        best = wert;
        pick = [i, j];
      }
    }
  }
  return pick;
}

/// 1 gewonnen (beide Hände besser), −1 verloren, 0 unentschieden. Gleichstand einer Hand zählt für die Bank.
int paiGowErgebnis(List<PlayingCard> five, List<PlayingCard> two, List<PlayingCard> bankFive, List<PlayingCard> bankTwo) {
  final hoch = paiGowHoch(five).compareTo(paiGowHoch(bankFive)) > 0;
  final tief = paiGowTief(two) > paiGowTief(bankTwo);
  return hoch && tief ? 1 : (hoch || tief ? 0 : -1);
}

// ---------------------------------------------------------------- Lotto 6 aus 49

class LottoKlasse {
  const LottoKlasse(this.name, this.richtige, this.superzahl, this.faktor);
  final String name;
  final int richtige;
  final bool superzahl;

  /// Auszahlung als Vielfaches des Tippscheinpreises.
  final int faktor;
}

const lottoKlassen = [
  LottoKlasse('6 Richtige + Superzahl', 6, true, 1000000),
  LottoKlasse('6 Richtige', 6, false, 250000),
  LottoKlasse('5 Richtige + Superzahl', 5, true, 15000),
  LottoKlasse('5 Richtige', 5, false, 7500),
  LottoKlasse('4 Richtige + Superzahl', 4, true, 300),
  LottoKlasse('4 Richtige', 4, false, 60),
  LottoKlasse('3 Richtige + Superzahl', 3, true, 30),
  LottoKlasse('3 Richtige', 3, false, 18),
  LottoKlasse('2 Richtige + Superzahl', 2, true, 8),
];

LottoKlasse? lottoKlasse(int richtige, bool superzahl) {
  for (final k in lottoKlassen) {
    if (k.richtige == richtige && k.superzahl == superzahl) return k;
  }
  return null;
}

double _binom(int n, int k) {
  var r = 1.0;
  for (var i = 0; i < k; i++) {
    r = r * (n - i) / (i + 1);
  }
  return r;
}

double lottoChance(LottoKlasse k) =>
    _binom(6, k.richtige) * _binom(43, 6 - k.richtige) / _binom(49, 6) * (k.superzahl ? 0.1 : 0.9);

// ---------------------------------------------------------------- Kugelbrett (Plinko)

const plinkoReihen = 12;

/// Auszahlung in Hundertsteln je Fach, von der Mitte (0) zum Rand (6).
const plinkoStufen = {
  'Ruhig': [40, 100, 110, 140, 160, 300, 1000],
  'Normal': [20, 60, 110, 200, 400, 1100, 3300],
  'Wild': [20, 20, 70, 200, 810, 2000, 17000],
};

int plinkoAuszahlung(int bet, String stufe, int fach) => bet * plinkoStufen[stufe]![(fach - plinkoReihen ~/ 2).abs()] ~/ 100;

double plinkoQuote(String stufe) {
  var q = 0.0;
  for (var f = 0; f <= plinkoReihen; f++) {
    q += _binom(plinkoReihen, f) / pow(2, plinkoReihen) * plinkoStufen[stufe]![(f - plinkoReihen ~/ 2).abs()] / 100;
  }
  return q;
}
