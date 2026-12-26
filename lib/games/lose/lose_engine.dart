import 'dart:math';

import '../cards/hand_eval.dart';
import '../cards/playing_card.dart';

part 'lose_eu.dart';
part 'lose_welt.dart';
part 'lose_mehr.dart';
part 'lose_block1.dart';
part 'lose_block2.dart';
part 'lose_block3.dart';
part 'lose_block4.dart';
part 'lose_block5.dart';
part 'lose_block6.dart';
part 'lose_block7.dart';
part 'lose_block8.dart';

/// Rubbellose und Pull-Tabs. Jedes Los wird erst beim Kauf ausgewürfelt: Zuerst der Gewinn nach der
/// Gewinntabelle der Sorte, dann wird das Los passend dazu „bedruckt“. Es gibt keinen begrenzten Stapel.

/// Nenner der exakt gewichteten Gewinntabellen: 100.000 gleich wahrscheinliche virtuelle Ziehungseinheiten.
const losDenominator = 100000;

/// Ein Eintrag der Gewinntabelle: Gewinn (Münzen) und Chance „1 zu oneIn“
/// oder, bei gewichteten Tabellen, genau [weight] von [losDenominator] Einheiten.
class LosPrize {
  const LosPrize(this.amount, this.oneIn) : weight = 0;
  const LosPrize.weighted(this.amount, this.weight) : oneIn = (2 * losDenominator + weight) ~/ (2 * weight);
  final int amount;
  final int oneIn;
  final int weight;
  double get chance => weight > 0 ? weight / losDenominator : 1 / oneIn;
}

/// Gewinn für die Ziehungseinheit [u] (0 bis [losDenominator] − 1) einer gewichteten Tabelle, 0 für eine Niete.
int prizeAtIndex(List<LosPrize> table, int u) {
  var x = u;
  for (final p in table) {
    x -= p.weight;
    if (x < 0) return p.amount;
  }
  return 0;
}

/// Würfelt einen Gewinn aus der Tabelle, 0 für eine Niete.
int drawPrize(List<LosPrize> table, Random rng) {
  if (table.isNotEmpty && table.every((p) => p.weight > 0)) return prizeAtIndex(table, rng.nextInt(losDenominator));
  var x = rng.nextDouble();
  for (final p in table) {
    x -= p.chance;
    if (x < 0) return p.amount;
  }
  return 0;
}

/// Erwartete Auszahlung je Los (Münzen).
double expectedPayout(List<LosPrize> table) => table.fold(0.0, (a, p) => a + p.amount * p.chance);

/// Gewinnchance insgesamt (jede Auszahlung, auch nur der Einsatz zurück).
double winChance(List<LosPrize> table) => table.fold(0.0, (a, p) => a + p.chance);

/// Chance, mehr als den Einsatz zurückzubekommen.
double netWinChance(List<LosPrize> table, int price) => table.where((p) => p.amount > price).fold(0.0, (a, p) => a + p.chance);

// ---------------------------------------------------------------- Rubbellose

enum RubbelKind { dreiGleiche, gewinnzahlen, symbolSuche, sternenreihe, zahlenduell, wuerfelwerk, wortschatz, rasterfund, kristallpfad,
  sternzeichen, einundzwanzig, kreuzwort, zwanzigfach, doppelzone, symbolkasse, viererpack, glueckssieben, traumrente, adventskalender,
  farbrouten, hochdruck, pokalleiter, segmentrad, wunschzahl, grossesrad, zeilensumme, tresorknacker, sammelkalender,
  siebenjagd, pferderennen, schatzkarte, bingofiguren, muenzsumme, puzzlebild, schluesselkammer, kugelfall, preistoepfe,
  rezeptbuch, koordinatenfund, bildertafel, geisterlabyrinth, pokertisch, lospaeckchen, dreieckslos, ballonjagd, viererreihen,
  golfrunde,
  zeilenpaar, sternfaktor, linienprodukt, zahlenkette, neunoderweniger, scherestein,
  baseball, farbrichtung, kartenpaare, zahlenstapel, knappdaneben, dreiinfolge,
  dreitafeln, mahjongblatt, ziehungsmaschine, meisterschuetze, einszweidrei, bilderraetsel,
  gluecksnummer, wachsendesfeld, kettenfall, losheft, risikoleiter,
  goldzonen, kreuzfeuer, doppelwuerfel, rentenbeutel, farbbalken, mauerwerk, lottoschein, zielpunkte,
  bluetenlos, scoparunde, siebeneinhalb, zehnerfreunde, sonnenwoche, dartrunde, angelglueck, allezehne,
  drillingswurf, kartenhoch, edelsteinwaage, sechsgleiche, wortfaktor, tombola, ventti,
  dreifachkirsche, bildhaelften, nachbarn, malgenommen, kleevierer, farbdrilling, pokerblatt }

class RubbelSorte {
  const RubbelSorte({
    required this.id,
    required this.name,
    required this.price,
    required this.kind,
    required this.table,
    required this.rule,
    required this.colors,
    this.land = 'Klassiker',
  });
  final String id;
  final String name;
  final int price;

  /// Gruppe in der Auswahl: Klassiker oder das Land, dessen Lose Vorbild für die Spielidee waren.
  final String land;
  final RubbelKind kind;
  final List<LosPrize> table;

  /// Spielregel in einem Satz, steht auf dem Los.
  final String rule;

  /// Hintergrundfarben des Loses.
  final List<int> colors;

  int get topPrize => table.map((p) => p.amount).reduce(max);
}

/// Ein Feld auf dem Rubbellos: Zahl oder Symbol, dazu ein Betrag.
class RubbelFeld {
  const RubbelFeld({this.number = 0, this.symbol = '', this.amount = 0, this.factor = 1, this.winning = false});
  final int number;
  final String symbol;
  final int amount;

  /// Multiplikator auf dem Feld (Zwanzigfach), sonst 1.
  final int factor;
  final bool winning;
}

/// Eine Zeile bei Zahlenduell (eigene Zahl a, Vergleichszahl b) und Würfelwerk (Würfel a und b).
class RubbelZeile {
  const RubbelZeile(this.a, this.b, this.amount);
  final int a;
  final int b;
  final int amount;
}

class RubbelLos {
  const RubbelLos({
    required this.sorte,
    required this.prize,
    this.fields = const [],
    this.winningNumbers = const [],
    this.value = 0,
    this.grid = const [],
    this.rows = const [],
    this.target = 0,
    this.words = const [],
    this.letters = const [],
    this.card = const [],
    this.calls = const [],
    this.bretter = const [],
    this.seiten = const [],
  });
  final RubbelSorte sorte;
  final int prize;
  final List<RubbelFeld> fields;

  /// Nur bei Gewinnzahlen: die oben stehenden Gewinnzahlen.
  final List<int> winningNumbers;

  /// Aufgedruckter Losgewinn (Sternenreihe, Wortschatz, Rasterfund, Kristallpfad); zählt nur bei erfüllter Regel.
  final int value;

  /// Sternenreihe: 9 Symbole (3 × 3), Kristallpfad: 16 Felder (4 × 4: N, O, S, W, Fels, Kristall), zeilenweise.
  final List<String> grid;

  /// Zahlenduell und Würfelwerk: 4 Zeilen.
  final List<RubbelZeile> rows;

  /// Würfelwerk: Zielsumme.
  final int target;

  /// Wortschatz: 6 Wörter und 14 aufgedeckte Buchstaben.
  final List<String> words;
  final List<String> letters;

  /// Rasterfund: 16 Zahlen der Karte (4 × 4, zeilenweise) und 10 Abrufzahlen.
  final List<int> card;
  final List<int> calls;

  /// Kettenfall: das Feld vor und nach jeder Kette.
  final List<List<String>> bretter;

  /// Losheft: ein kleines Los je Seite.
  final List<RubbelLos> seiten;
}

const rubbelSorten = [
  RubbelSorte(
    id: 'klee',
    name: 'Glücksklee',
    price: 50,
    kind: RubbelKind.dreiGleiche,
    rule: '3 gleiche Beträge gewinnen diesen Betrag.',
    colors: [0xFF2E7D32, 0xFF81C784],
    table: [
      LosPrize(50, 5),
      LosPrize(100, 12),
      LosPrize(250, 40),
      LosPrize(500, 100),
      LosPrize(1000, 400),
      LosPrize(2500, 1000),
      LosPrize(25000, 25000),
    ],
  ),
  RubbelSorte(
    id: 'gold',
    name: 'Goldrausch',
    price: 200,
    kind: RubbelKind.gewinnzahlen,
    rule: 'Stimmt eine deiner Zahlen mit einer Gewinnzahl überein, gewinnst du den Betrag darunter.',
    colors: [0xFF8D6E00, 0xFFFFD54F],
    table: [
      LosPrize(200, 6),
      LosPrize(400, 10),
      LosPrize(1000, 30),
      LosPrize(2000, 100),
      LosPrize(5000, 600),
      LosPrize(10000, 2000),
      LosPrize(200000, 250000),
    ],
  ),
  RubbelSorte(
    id: 'diamant',
    name: 'Diamantfieber',
    price: 500,
    kind: RubbelKind.symbolSuche,
    rule: 'Findest du einen Diamanten, gewinnst du den Betrag in diesem Feld.',
    colors: [0xFF1A237E, 0xFF4FC3F7],
    table: [
      LosPrize(500, 5),
      LosPrize(1000, 10),
      LosPrize(2500, 30),
      LosPrize(5000, 120),
      LosPrize(25000, 1500),
      LosPrize(100000, 20000),
      LosPrize(1000000, 1000000),
    ],
  ),
  RubbelSorte(
    id: 'sternreihe',
    name: 'Sternenreihe',
    price: 75,
    kind: RubbelKind.sternenreihe,
    rule: 'Drei Sterne in einer Reihe – waagerecht, senkrecht oder diagonal – gewinnen den Losgewinn.',
    colors: [0xFF141A46, 0xFF3949AB],
    table: [
      LosPrize.weighted(75, 20000),
      LosPrize.weighted(150, 8000),
      LosPrize.weighted(375, 2000),
      LosPrize.weighted(750, 750),
      LosPrize.weighted(1875, 200),
      LosPrize.weighted(7500, 40),
      LosPrize.weighted(37500, 10),
    ],
  ),
  RubbelSorte(
    id: 'zahlenduell',
    name: 'Zahlenduell',
    price: 100,
    kind: RubbelKind.zahlenduell,
    rule: 'Ist deine Zahl größer als die Zahl daneben, gewinnst du den Betrag dieser Zeile. Gewinne zählen zusammen.',
    colors: [0xFF7F0E22, 0xFFC0392B],
    table: [
      LosPrize.weighted(100, 19000),
      LosPrize.weighted(200, 8000),
      LosPrize.weighted(400, 3000),
      LosPrize.weighted(1000, 700),
      LosPrize.weighted(2500, 180),
      LosPrize.weighted(10000, 40),
      LosPrize.weighted(100000, 5),
    ],
  ),
  RubbelSorte(
    id: 'wuerfelwerk',
    name: 'Würfelwerk',
    price: 150,
    kind: RubbelKind.wuerfelwerk,
    rule: 'Ergibt ein Würfelpaar die Zielsumme, gewinnst du den Betrag dieser Zeile. Gewinne zählen zusammen.',
    colors: [0xFF0B3C40, 0xFF1F7A80],
    table: [
      LosPrize.weighted(150, 18000),
      LosPrize.weighted(300, 9000),
      LosPrize.weighted(450, 4000),
      LosPrize.weighted(1200, 1000),
      LosPrize.weighted(3000, 250),
      LosPrize.weighted(15000, 40),
      LosPrize.weighted(75000, 10),
    ],
  ),
  RubbelSorte(
    id: 'wortschatz',
    name: 'Wortschatz',
    price: 250,
    kind: RubbelKind.wortschatz,
    rule: 'Bestehen mindestens 3 Wörter nur aus deinen Buchstaben, gewinnst du den Losgewinn.',
    colors: [0xFF173D22, 0xFF3E7C4F],
    table: [
      LosPrize.weighted(250, 16000),
      LosPrize.weighted(500, 8500),
      LosPrize.weighted(1250, 3000),
      LosPrize.weighted(2500, 900),
      LosPrize.weighted(7500, 250),
      LosPrize.weighted(25000, 40),
      LosPrize.weighted(250000, 5),
    ],
  ),
  RubbelSorte(
    id: 'rasterfund',
    name: 'Rasterfund',
    price: 350,
    kind: RubbelKind.rasterfund,
    rule: 'Ergeben die Abrufzahlen auf der Karte eine volle Reihe – waagerecht, senkrecht oder diagonal –, gewinnst du den Losgewinn.',
    colors: [0xFF3A1F6E, 0xFF0097A7],
    table: [
      LosPrize.weighted(350, 17000),
      LosPrize.weighted(700, 8000),
      LosPrize.weighted(1400, 3500),
      LosPrize.weighted(2800, 1100),
      LosPrize.weighted(8750, 240),
      LosPrize.weighted(52500, 30),
      LosPrize.weighted(350000, 5),
    ],
  ),
  RubbelSorte(
    id: 'kristallpfad',
    name: 'Kristallpfad',
    price: 750,
    kind: RubbelKind.kristallpfad,
    rule: 'Folge vom Start oben links den Pfeilen: Endet der Weg auf einem Kristall, gewinnst du den Losgewinn.',
    colors: [0xFF263238, 0xFF8D6E2F],
    table: [
      LosPrize.weighted(750, 14000),
      LosPrize.weighted(1500, 9000),
      LosPrize.weighted(3750, 3500),
      LosPrize.weighted(11250, 500),
      LosPrize.weighted(30000, 170),
      LosPrize.weighted(150000, 20),
      LosPrize.weighted(1125000, 2),
    ],
  ),
  ..._euSorten,
  ..._weltSorten,
  ..._sorten1,
  ..._sorten2,
  ..._sorten3,
  ..._sorten4,
  ..._sorten5,
  ..._sorten6,
  ..._sorten7,
  ..._sorten8,
];

/// Symbole der Symbolsuche außer dem Diamanten.
const rubbelNieten = ['Kohle', 'Stein', 'Spitzhacke', 'Laterne', 'Hufeisen'];

/// Würfelt ein Los aus: erst den Gewinn, dann das passende Bild. Danach wird das fertige Bild unabhängig nach der
/// Spielregel ausgewertet; stimmt das nicht genau mit dem ausgewürfelten Gewinn überein, ist das ein Programmfehler.
/// [wunsch] ist die selbst gewählte Zahl (1 bis 9) der Sorte Wunschzahl; an den Chancen ändert sie nichts.
RubbelLos makeRubbelLos(RubbelSorte s, Random rng, {int wunsch = 7}) {
  final prize = drawPrize(s.table, rng);
  final los = makeRubbelLosFor(s, prize, rng, wunsch: wunsch);
  final check = evaluateRubbelLos(los);
  if (check != prize) throw StateError('${s.name}: Bild ergibt $check statt $prize');
  return los;
}

/// Bedruckt ein Los der Sorte [s] passend zum vorgegebenen Gewinn [prize] (0 = Niete).
RubbelLos makeRubbelLosFor(RubbelSorte s, int prize, Random rng, {int wunsch = 7}) {
  switch (s.kind) {
    case RubbelKind.dreiGleiche:
    case RubbelKind.gewinnzahlen:
    case RubbelKind.symbolSuche:
      return _makeKlassisch(s, prize, rng);
    case RubbelKind.sternenreihe:
      return _makeSternenreihe(s, prize, rng);
    case RubbelKind.zahlenduell:
      return _makeZahlenduell(s, prize, rng);
    case RubbelKind.wuerfelwerk:
      return _makeWuerfelwerk(s, prize, rng);
    case RubbelKind.wortschatz:
      return _makeWortschatz(s, prize, rng);
    case RubbelKind.rasterfund:
      return _makeRasterfund(s, prize, rng);
    case RubbelKind.kristallpfad:
      return _makeKristallpfad(s, prize, rng);
    default:
      return _euSorten.contains(s) ? _makeEu(s, prize, rng) : _makeWelt(s, prize, rng, wunsch);
  }
}

RubbelLos _makeKlassisch(RubbelSorte s, int prize, Random rng) {
  final amounts = s.table.map((p) => p.amount).toList();
  int otherAmount(Set<int> avoid) {
    final pool = amounts.where((a) => !avoid.contains(a)).toList();
    // Kleine Beträge öfter als große, damit das Los glaubwürdig aussieht
    final weights = [for (var i = 0; i < pool.length; i++) pool.length - i];
    var x = rng.nextInt(weights.fold(0, (a, b) => a + b));
    for (var i = 0; i < pool.length; i++) {
      x -= weights[i];
      if (x < 0) return pool[i];
    }
    return pool.first;
  }

  switch (s.kind) {
    case RubbelKind.dreiGleiche:
      // 6 Felder; bei Gewinn genau 3 × Gewinnbetrag, sonst höchstens 2 gleiche
      final values = <int>[];
      if (prize > 0) values.addAll([prize, prize, prize]);
      final counts = <int, int>{for (final v in values) v: values.where((x) => x == v).length};
      while (values.length < 6) {
        final full = {for (final e in counts.entries) if (e.value >= 2) e.key, if (prize > 0) prize};
        final v = otherAmount(full);
        values.add(v);
        counts[v] = (counts[v] ?? 0) + 1;
      }
      values.shuffle(rng);
      return RubbelLos(sorte: s, prize: prize, fields: [for (final v in values) RubbelFeld(amount: v, winning: prize > 0 && v == prize)]);
    case RubbelKind.gewinnzahlen:
      // 2 Gewinnzahlen und 8 eigene Zahlen von 1 bis 30, jede mit Betrag darunter
      final all = [for (var i = 1; i <= 30; i++) i]..shuffle(rng);
      final win = all.take(2).toList();
      final rest = all.skip(2).toList();
      final own = <RubbelFeld>[];
      final hit = prize > 0 ? rng.nextInt(8) : -1;
      var k = 0;
      for (var i = 0; i < 8; i++) {
        if (i == hit) {
          own.add(RubbelFeld(number: win[rng.nextInt(2)], amount: prize, winning: true));
        } else {
          own.add(RubbelFeld(number: rest[k++], amount: otherAmount({if (prize > 0) prize})));
        }
      }
      return RubbelLos(sorte: s, prize: prize, fields: own, winningNumbers: win);
    case RubbelKind.symbolSuche:
      // 9 Felder; bei Gewinn genau ein Diamant mit dem Gewinnbetrag
      final hit = prize > 0 ? rng.nextInt(9) : -1;
      return RubbelLos(
        sorte: s,
        prize: prize,
        fields: [
          for (var i = 0; i < 9; i++)
            i == hit
                ? RubbelFeld(symbol: 'Diamant', amount: prize, winning: true)
                : RubbelFeld(symbol: rubbelNieten[rng.nextInt(rubbelNieten.length)], amount: otherAmount({})),
        ],
      );
    default:
      throw ArgumentError(s.kind);
  }
}

// ---------------------------------------------------------------- neue Sorten (Cortana, Dez. 2026)

/// Beträge, die auf einem Los stehen können, klein öfter als groß (damit Nieten glaubwürdig aussehen).
int _printedAmount(RubbelSorte s, Random rng) {
  final pool = s.table.map((p) => p.amount).toList();
  final weights = [for (var i = 0; i < pool.length; i++) pool.length - i];
  var x = rng.nextInt(weights.fold(0, (a, b) => a + b));
  for (var i = 0; i < pool.length; i++) {
    x -= weights[i];
    if (x < 0) return pool[i];
  }
  return pool.first;
}

/// Teilt einen Gewinn auf 1 bis [maxParts] Zeilenbeträge aus der Tabelle auf, deren Summe genau [prize] ist.
/// Meist eine einzige Gewinnzeile, manchmal mehrere.
List<int> _splitPrize(RubbelSorte s, int prize, int maxParts, Random rng) {
  final amounts = s.table.map((p) => p.amount).where((a) => a <= prize).toList()..sort();
  final options = <List<int>>[];
  void walk(int rest, int from, List<int> cur) {
    if (rest == 0 && cur.length > 1) options.add([...cur]);
    if (cur.length == maxParts) return;
    for (var i = from; i < amounts.length; i++) {
      if (amounts[i] > rest) break;
      walk(rest - amounts[i], i, [...cur, amounts[i]]);
    }
  }

  walk(prize, 0, []);
  if (options.isEmpty || rng.nextDouble() < 0.65) return [prize];
  return options[rng.nextInt(options.length)];
}

/// Die 8 Reihen im 3 × 3-Raster und die 10 Reihen im 4 × 4-Raster.
const sternenLinien = [
  [0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6],
];
const rasterLinien = [
  [0, 1, 2, 3], [4, 5, 6, 7], [8, 9, 10, 11], [12, 13, 14, 15],
  [0, 4, 8, 12], [1, 5, 9, 13], [2, 6, 10, 14], [3, 7, 11, 15],
  [0, 5, 10, 15], [3, 6, 9, 12],
];

const sternenSymbole = ['Stern', 'Mond', 'Wolke', 'Ring'];

RubbelLos _makeSternenreihe(RubbelSorte s, int prize, Random rng) {
  String cell() => rng.nextDouble() < 0.3 ? 'Stern' : sternenSymbole[1 + rng.nextInt(3)];
  while (true) {
    final g = [for (var i = 0; i < 9; i++) cell()];
    if (prize > 0) {
      for (final i in sternenLinien[rng.nextInt(sternenLinien.length)]) {
        g[i] = 'Stern';
      }
    } else if (sternenLinien.any((l) => l.every((i) => g[i] == 'Stern'))) {
      continue;
    }
    return RubbelLos(sorte: s, prize: prize, grid: g, value: prize > 0 ? prize : _printedAmount(s, rng));
  }
}

RubbelLos _makeZahlenduell(RubbelSorte s, int prize, Random rng) {
  final parts = prize > 0 ? _splitPrize(s, prize, 4, rng) : <int>[];
  final slots = [0, 1, 2, 3]..shuffle(rng);
  final win = {for (var i = 0; i < parts.length; i++) slots[i]: parts[i]};
  final rows = <RubbelZeile>[];
  for (var i = 0; i < 4; i++) {
    while (true) {
      final a = 1 + rng.nextInt(30), b = 1 + rng.nextInt(30);
      if ((a > b) != win.containsKey(i)) continue;
      rows.add(RubbelZeile(a, b, win[i] ?? _printedAmount(s, rng)));
      break;
    }
  }
  return RubbelLos(sorte: s, prize: prize, rows: rows);
}

RubbelLos _makeWuerfelwerk(RubbelSorte s, int prize, Random rng) {
  final target = 2 + rng.nextInt(6) + rng.nextInt(6);
  final parts = prize > 0 ? _splitPrize(s, prize, 4, rng) : <int>[];
  final slots = [0, 1, 2, 3]..shuffle(rng);
  final win = {for (var i = 0; i < parts.length; i++) slots[i]: parts[i]};
  final rows = <RubbelZeile>[];
  for (var i = 0; i < 4; i++) {
    while (true) {
      final a = 1 + rng.nextInt(6), b = 1 + rng.nextInt(6);
      if ((a + b == target) != win.containsKey(i)) continue;
      rows.add(RubbelZeile(a, b, win[i] ?? _printedAmount(s, rng)));
      break;
    }
  }
  return RubbelLos(sorte: s, prize: prize, rows: rows, target: target);
}

/// Wörter für Wortschatz: 4–6 Buchstaben, nur A–Z.
const wortschatzWoerter = [
  'HAUS', 'BAUM', 'GOLD', 'MOND', 'STERN', 'BLUME', 'FISCH', 'SONNE', 'REGEN', 'WOLKE', 'TISCH', 'LAMPE', 'KERZE',
  'BROT', 'SALZ', 'APFEL', 'BIRNE', 'TRAUM', 'LICHT', 'NACHT', 'FARBE', 'GLAS', 'RING', 'KRONE', 'PERLE', 'INSEL',
  'HAFEN', 'SEGEL', 'ANKER', 'WELLE', 'STRAND', 'BERG', 'WALD', 'WIESE', 'FELD', 'BACH', 'FLUSS', 'BOOT', 'BRIEF',
  'KARTE', 'SPIEL', 'KUGEL', 'GLOCKE', 'GEIGE', 'HARFE', 'ORGEL', 'NOTE', 'LIED', 'TANZ', 'FEST', 'KUCHEN', 'TORTE',
  'HONIG', 'MILCH', 'BUTTER', 'NUDEL', 'REIS', 'SUPPE', 'PILZ', 'ROSE', 'TULPE', 'LILIE', 'EICHE', 'BIRKE', 'TANNE',
  'LINDE', 'ADLER', 'FALKE', 'TAUBE', 'ENTE', 'GANS', 'PFERD', 'ESEL', 'ZIEGE', 'SCHAF', 'HUND', 'KATZE', 'MAUS',
  'IGEL', 'FUCHS', 'WOLF', 'BIBER', 'OTTER', 'KRABBE', 'KOMET', 'PLANET', 'ATLAS', 'GLOBUS', 'FACKEL', 'TREPPE',
  'GARTEN', 'TURM', 'BURG', 'MAUER', 'STEIN', 'SAND', 'KIES', 'LEHM', 'EISEN', 'KUPFER', 'SILBER', 'BRONZE', 'MARMOR',
  'SEIDE', 'WOLLE', 'LEINEN', 'FADEN', 'NADEL', 'KNOPF', 'SCHAL', 'MANTEL', 'BLATT', 'ZWEIG', 'WURZEL', 'SAMEN',
  'ERNTE', 'KORN', 'MEHL', 'OFEN', 'HERD', 'TOPF', 'PFANNE', 'TASSE', 'KANNE', 'GABEL', 'MESSER', 'TELLER', 'SCHALE',
  'KORB', 'KISTE', 'TRUHE', 'SCHATZ', 'TALER',
];

const _alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

bool wortVollstaendig(String w, Set<String> letters) => w.split('').every(letters.contains);

RubbelLos _makeWortschatz(RubbelSorte s, int prize, Random rng) {
  final words = wortschatzWoerter;
  // Gewinn: 3 (meist) oder 4 vollständige Wörter; Niete: 0, 1 oder 2
  final want = prize > 0 ? (rng.nextDouble() < 0.8 ? 3 : 4) : [0, 1, 1, 2, 2][rng.nextInt(5)];
  for (var attempt = 0; attempt < 10000; attempt++) {
    final pool = [...words]..shuffle(rng);
    final complete = <String>[];
    final letters = <String>{};
    for (final w in pool) {
      if (complete.length == want) break;
      final u = {...letters, ...w.split('')};
      if (u.length <= 14) {
        complete.add(w);
        letters.addAll(w.split(''));
      }
    }
    if (complete.length < want) continue;
    final rest = _alphabet.split('').where((c) => !letters.contains(c)).toList()..shuffle(rng);
    while (letters.length < 14) {
      letters.add(rest.removeLast());
    }
    final others = pool.where((w) => !complete.contains(w) && !wortVollstaendig(w, letters)).take(6 - want).toList();
    if (others.length < 6 - want) continue;
    final shown = [...complete, ...others]..shuffle(rng);
    final n = shown.where((w) => wortVollstaendig(w, letters)).length;
    if ((prize > 0) != (n >= 3)) continue;
    final ls = letters.toList()..shuffle(rng);
    return RubbelLos(sorte: s, prize: prize, words: shown, letters: ls, value: prize > 0 ? prize : _printedAmount(s, rng));
  }
  throw StateError('Wortschatz: kein passendes Los gefunden');
}

RubbelLos _makeRasterfund(RubbelSorte s, int prize, Random rng) {
  while (true) {
    final nums = [for (var i = 1; i <= 40; i++) i]..shuffle(rng);
    final card = nums.take(16).toList();
    final List<int> calls;
    if (prize > 0) {
      final line = rasterLinien[rng.nextInt(rasterLinien.length)].map((i) => card[i]).toList();
      final rest = [for (var i = 1; i <= 40; i++) if (!line.contains(i)) i]..shuffle(rng);
      calls = [...line, ...rest.take(6)]..shuffle(rng);
    } else {
      calls = ([for (var i = 1; i <= 40; i++) i]..shuffle(rng)).take(10).toList();
      if (rasterLinien.any((l) => l.every((i) => calls.contains(card[i])))) continue;
    }
    return RubbelLos(sorte: s, prize: prize, card: card, calls: calls, value: prize > 0 ? prize : _printedAmount(s, rng));
  }
}

/// Pfeilrichtungen im Kristallpfad: Zeile/Spalte-Schritt.
const pfadSchritte = {'N': (-1, 0), 'O': (0, 1), 'S': (1, 0), 'W': (0, -1)};

RubbelLos _makeKristallpfad(RubbelSorte s, int prize, Random rng) {
  while (true) {
    // Weg vom Start (oben links) ohne Wiederholung, 3–8 Schritte
    final len = 3 + rng.nextInt(6);
    final path = [0];
    var stuck = false;
    while (path.length <= len) {
      final r = path.last ~/ 4, c = path.last % 4;
      final next = [
        for (final d in pfadSchritte.entries)
          if (r + d.value.$1 >= 0 && r + d.value.$1 < 4 && c + d.value.$2 >= 0 && c + d.value.$2 < 4 && !path.contains((r + d.value.$1) * 4 + c + d.value.$2))
            (d.key, (r + d.value.$1) * 4 + c + d.value.$2),
      ];
      if (next.isEmpty) {
        stuck = true;
        break;
      }
      path.add(next[rng.nextInt(next.length)].$2);
    }
    if (stuck) continue;
    final g = List<String>.filled(16, '');
    for (var i = 0; i + 1 < path.length; i++) {
      final dr = path[i + 1] ~/ 4 - path[i] ~/ 4, dc = path[i + 1] % 4 - path[i] % 4;
      g[path[i]] = pfadSchritte.entries.firstWhere((e) => e.value == (dr, dc)).key;
    }
    g[path.last] = prize > 0 ? 'Kristall' : 'Fels';
    // Übrige Felder: Fels, Kristall oder Pfeil auf ein schon belegtes Nachbarfeld (so endet jeder Weg, keine Schleifen)
    var open = [for (var i = 0; i < 16; i++) if (g[i].isEmpty) i];
    while (open.isNotEmpty) {
      open.shuffle(rng);
      final i = open.first;
      final r = i ~/ 4, c = i % 4;
      final targets = [
        for (final d in pfadSchritte.entries)
          if (r + d.value.$1 >= 0 && r + d.value.$1 < 4 && c + d.value.$2 >= 0 && c + d.value.$2 < 4 && g[(r + d.value.$1) * 4 + c + d.value.$2].isNotEmpty) d.key,
      ];
      final x = rng.nextDouble();
      if (targets.isNotEmpty && x < 0.6) {
        g[i] = targets[rng.nextInt(targets.length)];
      } else {
        g[i] = x < 0.8 ? 'Fels' : 'Kristall';
      }
      open = [for (var j = 0; j < 16; j++) if (g[j].isEmpty) j];
    }
    return RubbelLos(sorte: s, prize: prize, grid: g, value: prize > 0 ? prize : _printedAmount(s, rng));
  }
}

/// Weg im Kristallpfad vom Start bis zum Endfeld; null bei Pfeil nach außen oder Schleife.
List<int>? kristallWeg(List<String> g) {
  final path = [0];
  while (true) {
    final d = pfadSchritte[g[path.last]];
    if (d == null) return path;
    final r = path.last ~/ 4 + d.$1, c = path.last % 4 + d.$2;
    if (r < 0 || r > 3 || c < 0 || c > 3) return null;
    final n = r * 4 + c;
    if (path.contains(n)) return null;
    path.add(n);
  }
}

/// Wertet ein fertiges Los allein nach der Spielregel aus (ohne den ausgewürfelten Gewinn zu kennen).
int evaluateRubbelLos(RubbelLos l) {
  switch (l.sorte.kind) {
    case RubbelKind.dreiGleiche:
      final counts = <int, int>{};
      for (final f in l.fields) {
        counts[f.amount] = (counts[f.amount] ?? 0) + 1;
      }
      final t = counts.entries.where((e) => e.value >= 3).toList();
      return t.isEmpty ? 0 : t.first.key;
    case RubbelKind.gewinnzahlen:
      return l.fields.where((f) => l.winningNumbers.contains(f.number)).fold(0, (a, f) => a + f.amount);
    case RubbelKind.symbolSuche:
      return l.fields.where((f) => f.symbol == 'Diamant').fold(0, (a, f) => a + f.amount);
    case RubbelKind.sternenreihe:
      return sternenLinien.any((li) => li.every((i) => l.grid[i] == 'Stern')) ? l.value : 0;
    case RubbelKind.zahlenduell:
      return l.rows.where((r) => r.a > r.b).fold(0, (a, r) => a + r.amount);
    case RubbelKind.wuerfelwerk:
      return l.rows.where((r) => r.a + r.b == l.target).fold(0, (a, r) => a + r.amount);
    case RubbelKind.wortschatz:
      final set = l.letters.toSet();
      return l.words.where((w) => wortVollstaendig(w, set)).length >= 3 ? l.value : 0;
    case RubbelKind.rasterfund:
      return rasterLinien.any((li) => li.every((i) => l.calls.contains(l.card[i]))) ? l.value : 0;
    case RubbelKind.kristallpfad:
      final w = kristallWeg(l.grid);
      return w != null && l.grid[w.last] == 'Kristall' ? l.value : 0;
    default:
      return _euSorten.contains(l.sorte) ? _evaluateEu(l) : _evaluateWelt(l);
  }
}

// ---------------------------------------------------------------- Pull-Tabs

/// Symbole der Pull-Tabs, von klein nach groß.
const pullSymbole = ['Kirsche', 'Zitrone', 'Glocke', 'Hufeisen', 'Sieben', 'Krone', 'Diamant', 'Goldbarren'];

class PullSorte {
  const PullSorte({required this.id, required this.name, required this.price, required this.pays, required this.colors});
  final String id;
  final String name;
  final int price;

  /// Symbol (Index in pullSymbole) → Vielfaches des Preises und Chance.
  final Map<int, LosPrize> pays;
  final List<int> colors;

  List<LosPrize> get table => [for (final p in pays.values) LosPrize(p.amount * price, p.oneIn)];
}

const pullSorten = [
  PullSorte(
    id: 'kirsch',
    name: 'Kirsch-Tabs',
    price: 25,
    colors: [0xFFC62828, 0xFFFF8A80],
    pays: {0: LosPrize(1, 4), 1: LosPrize(2, 10), 2: LosPrize(5, 30), 3: LosPrize(20, 250), 4: LosPrize(100, 2500), 5: LosPrize(500, 25000)},
  ),
  PullSorte(
    id: 'glocke',
    name: 'Glocken-Tabs',
    price: 50,
    colors: [0xFF6A1B9A, 0xFFCE93D8],
    pays: {
      0: LosPrize(1, 5),
      1: LosPrize(2, 14),
      2: LosPrize(5, 40),
      3: LosPrize(20, 200),
      4: LosPrize(100, 1500),
      5: LosPrize(500, 10000),
      6: LosPrize(2000, 200000),
    },
  ),
  PullSorte(
    id: 'gold',
    name: 'Goldbarren-Tabs',
    price: 100,
    colors: [0xFF4E342E, 0xFFFFCA28],
    pays: {0: LosPrize(1, 6), 2: LosPrize(5, 30), 3: LosPrize(20, 150), 4: LosPrize(100, 1000), 5: LosPrize(500, 7500), 7: LosPrize(5000, 250000)},
  ),
];

class PullTab {
  const PullTab({required this.sorte, required this.prize, required this.rows, required this.winRow});
  final PullSorte sorte;
  final int prize;

  /// 5 Fenster mit je 3 Symbolen (Index in pullSymbole).
  final List<List<int>> rows;

  /// Fenster mit dem Gewinn, -1 bei einer Niete.
  final int winRow;
}

PullTab makePullTab(PullSorte s, Random rng) {
  // Gewinn auswürfeln, dazu das Symbol
  var x = rng.nextDouble();
  var sym = -1;
  for (final e in s.pays.entries) {
    x -= e.value.chance;
    if (x < 0) {
      sym = e.key;
      break;
    }
  }
  final symbols = s.pays.keys.toList();
  List<int> loseRow() {
    // Nie drei gleiche; manchmal zwei gleiche, das sieht nach „knapp daneben“ aus
    while (true) {
      final r = [for (var i = 0; i < 3; i++) symbols[rng.nextInt(symbols.length)]];
      if (!(r[0] == r[1] && r[1] == r[2])) return r;
    }
  }

  final winRow = sym >= 0 ? rng.nextInt(5) : -1;
  final rows = [for (var i = 0; i < 5; i++) i == winRow ? [sym, sym, sym] : loseRow()];
  return PullTab(sorte: s, prize: sym >= 0 ? s.pays[sym]!.amount * s.price : 0, rows: rows, winRow: winRow);
}
