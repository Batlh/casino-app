import 'dart:math';

import '../cards/hand_eval.dart';
import '../cards/playing_card.dart';

enum VpPhase { betting, holding, done }

class VpPay {
  const VpPay(this.name, this.multiplier);
  final String name;
  final int multiplier;
}

/// Gewinntabelle Jacks or Better 9/6, höchste Hand zuerst.
const List<VpPay> vpPayTable = [
  VpPay('Royal Flush', 800),
  VpPay('Straight Flush', 50),
  VpPay('Vierling', 25),
  VpPay('Full House', 9),
  VpPay('Flush', 6),
  VpPay('Straße', 4),
  VpPay('Drilling', 3),
  VpPay('Zwei Paare', 2),
  VpPay('Paar ab Bube', 1),
];

/// Tabellenzeile einer Hand oder null, wenn sie nichts gewinnt.
int? vpPayIndex(List<PlayingCard> hand) {
  final v = evaluateFive(hand);
  return switch (v.category) {
    HandCategory.royalFlush => 0,
    HandCategory.straightFlush => 1,
    HandCategory.quads => 2,
    HandCategory.fullHouse => 3,
    HandCategory.flush => 4,
    HandCategory.straight => 5,
    HandCategory.trips => 6,
    HandCategory.twoPair => 7,
    HandCategory.pair => v.ranks.first >= 11 ? 8 : null,
    HandCategory.highCard => null,
  };
}

/// Spielart mit eigener Gewinntabelle.
class VpVariant {
  const VpVariant(this.id, this.name, this.table, this.index, this.rtp, this.hint);
  final String id;
  final String name;
  final List<VpPay> table;

  /// Tabellenzeile einer Hand oder null.
  final int? Function(List<PlayingCard> hand) index;

  /// Rücklauf in Prozent bei bestem Spiel.
  final double rtp;
  final String hint;
}

const vpKlassisch =
    VpVariant('jacks', 'Klassisch (Paar ab Bube)', vpPayTable, vpPayIndex, 99.5, 'Halte jedes Paar ab Bube und jede fertige Gewinnhand.');

const vpVariants = [
  vpKlassisch,
  VpVariant('bonus', 'Bonus Poker', [
    VpPay('Royal Flush', 800),
    VpPay('Vier Asse', 80),
    VpPay('Straight Flush', 50),
    VpPay('Vierling 2 bis 4', 40),
    VpPay('Vierling 5 bis König', 25),
    VpPay('Full House', 8),
    VpPay('Flush', 5),
    VpPay('Straße', 4),
    VpPay('Drilling', 3),
    VpPay('Zwei Paare', 2),
    VpPay('Paar ab Bube', 1),
  ], vpBonusIndex, 99.2, 'Wie klassisch, nur zahlen Vierlinge mehr, vor allem Asse.'),
  VpVariant('zweier', 'Wilde Zweier', [
    VpPay('Royal Flush ohne Zweier', 800),
    VpPay('Vier Zweier', 200),
    VpPay('Royal Flush mit Zweier', 25),
    VpPay('Fünfling', 16),
    VpPay('Straight Flush', 10),
    VpPay('Vierling', 4),
    VpPay('Full House', 4),
    VpPay('Flush', 3),
    VpPay('Straße', 2),
    VpPay('Drilling', 1),
  ], vpZweierIndex, 99.7, 'Alle vier Zweier sind Joker. Wirf nie eine Zwei weg. Paare zahlen nichts, erst ab Drilling gibt es Geld.'),
];

int? vpBonusIndex(List<PlayingCard> hand) {
  final v = evaluateFive(hand);
  return switch (v.category) {
    HandCategory.royalFlush => 0,
    HandCategory.quads => v.ranks.first == 14 ? 1 : (v.ranks.first <= 4 ? 3 : 4),
    HandCategory.straightFlush => 2,
    HandCategory.fullHouse => 5,
    HandCategory.flush => 6,
    HandCategory.straight => 7,
    HandCategory.trips => 8,
    HandCategory.twoPair => 9,
    HandCategory.pair => v.ranks.first >= 11 ? 10 : null,
    HandCategory.highCard => null,
  };
}

int? vpZweierIndex(List<PlayingCard> hand) {
  final rest = [for (final c in hand) if (c.rank != 2) c];
  final d = 5 - rest.length;
  if (d == 4) return 1;
  final counts = <int, int>{};
  for (final c in rest) {
    counts[c.rank] = (counts[c.rank] ?? 0) + 1;
  }
  final flush = rest.every((c) => c.suit == rest.first.suit);
  final verschieden = counts.length == rest.length;
  bool spanne(List<int> r) => r.reduce(max) - r.reduce(min) <= 4;
  final strasse = verschieden && (spanne([for (final c in rest) c.rank]) || spanne([for (final c in rest) c.rank == 14 ? 1 : c.rank]));
  final meist = counts.values.reduce(max) + d;
  if (flush && verschieden && rest.every((c) => c.rank >= 10)) return d == 0 ? 0 : 2;
  if (meist >= 5) return 3;
  if (flush && strasse) return 4;
  if (meist == 4) return 5;
  if (counts.length == 2) return 6;
  if (flush) return 7;
  if (strasse) return 8;
  if (meist == 3) return 9;
  return null;
}

class VideoPokerEngine {
  VideoPokerEngine({Random? rng, this.variant = vpKlassisch}) : _rng = rng ?? Random.secure();

  VpVariant variant;

  final Random _rng;
  List<PlayingCard> _deck = [];
  List<PlayingCard> hand = [];
  List<bool> held = List.filled(5, false);
  VpPhase phase = VpPhase.betting;
  int bet = 0;
  int payout = 0;
  int? payIndex;

  void deal(int stake, {List<PlayingCard>? stacked}) {
    bet = stake;
    _deck = stacked?.toList() ?? shuffledDeck(_rng);
    hand = [for (var i = 0; i < 5; i++) _deck.removeLast()];
    held = List.filled(5, false);
    payout = 0;
    payIndex = variant.index(hand);
    phase = VpPhase.holding;
  }

  void toggleHold(int i) {
    if (phase == VpPhase.holding) held[i] = !held[i];
  }

  void draw() {
    for (var i = 0; i < 5; i++) {
      if (!held[i]) hand[i] = _deck.removeLast();
    }
    payIndex = variant.index(hand);
    payout = payIndex == null ? 0 : bet * variant.table[payIndex!].multiplier;
    phase = VpPhase.done;
  }
}
