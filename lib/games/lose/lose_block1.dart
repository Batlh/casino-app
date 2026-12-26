part of 'lose_engine.dart';

// Block 1: Zeilenpaar, Sternfaktor, Linienprodukt, Zahlenkette, Neun oder weniger, Schere Stein Papier.

/// Faktoren im Stern und an den Linien.
const sternFaktoren = [2, 3, 5, 10];
const linienFaktoren = [1, 2, 3, 5];

/// Zahlenkette: Feldinhalt für Stern (gewonnen) und Fels (verloren), sonst die Nummer des nächsten Feldes.
const ketteStern = -1, ketteFels = -2;

/// Felder, über die die Kette läuft (Nummern 1 bis 12).
List<int> zahlenKette(RubbelLos l) {
  final weg = [l.target];
  while (true) {
    final n = l.calls[weg.last - 1];
    if (n < 0 || weg.contains(n)) return weg;
    weg.add(n);
  }
}

/// Handzeichen: schlägt [a] die Bank [b]?
const handzeichen = ['Stein', 'Papier', 'Schere'];
bool schlaegt(int a, int b) => (a - b) % 3 == 1;
const siegeAb = 2;

const _sorten1 = [
  RubbelSorte(
    id: 'zeilenpaar',
    name: 'Zeilenpaar',
    price: 100,
    land: 'Türkei',
    kind: RubbelKind.zeilenpaar,
    rule: 'Sind die Bilder links und rechts in einer Zeile gleich, gewinnst du den Betrag dazwischen. Gewinne zählen zusammen.',
    colors: [0xFF8E1B1B, 0xFFE57373],
    table: [
      LosPrize.weighted(100, 18000),
      LosPrize.weighted(200, 9000),
      LosPrize.weighted(500, 2500),
      LosPrize.weighted(1000, 900),
      LosPrize.weighted(2500, 250),
      LosPrize.weighted(10000, 50),
      LosPrize.weighted(50000, 8),
    ],
  ),
  RubbelSorte(
    id: 'sternfaktor',
    name: 'Sternfaktor',
    price: 200,
    land: 'Türkei',
    kind: RubbelKind.sternfaktor,
    rule: 'Trifft deine Zahl eine Gewinnzahl, gewinnst du den Betrag. Der Faktor im Stern vervielfacht alles.',
    colors: [0xFF0B2447, 0xFFFFCA3A],
    table: [
      LosPrize.weighted(200, 18000),
      LosPrize.weighted(400, 9000),
      LosPrize.weighted(1000, 2500),
      LosPrize.weighted(2000, 900),
      LosPrize.weighted(5000, 250),
      LosPrize.weighted(20000, 50),
      LosPrize.weighted(100000, 8),
    ],
  ),
  RubbelSorte(
    id: 'linienprodukt',
    name: 'Linienprodukt',
    price: 200,
    land: 'China',
    kind: RubbelKind.linienprodukt,
    rule: '3 gleiche Symbole in einer Linie gewinnen den Betrag an ihrem einen Ende mal dem Faktor am anderen.',
    colors: [0xFF9A031E, 0xFFFFB703],
    table: [
      LosPrize.weighted(200, 18000),
      LosPrize.weighted(400, 8000),
      LosPrize.weighted(800, 3000),
      LosPrize.weighted(2000, 900),
      LosPrize.weighted(6000, 200),
      LosPrize.weighted(20000, 40),
      LosPrize.weighted(200000, 6),
    ],
  ),
  RubbelSorte(
    id: 'zahlenkette',
    name: 'Zahlenkette',
    price: 150,
    land: 'Japan',
    kind: RubbelKind.zahlenkette,
    rule: 'Jedes Feld nennt das nächste. Fang bei der Startzahl an: Endet deine Kette beim Stern, gewinnst du den Losgewinn.',
    colors: [0xFF283593, 0xFFF48FB1],
    table: [
      LosPrize.weighted(150, 17500),
      LosPrize.weighted(300, 8500),
      LosPrize.weighted(450, 3800),
      LosPrize.weighted(1200, 1000),
      LosPrize.weighted(3000, 260),
      LosPrize.weighted(15000, 45),
      LosPrize.weighted(150000, 5),
    ],
  ),
  RubbelSorte(
    id: 'neunoderweniger',
    name: 'Neun oder weniger',
    price: 100,
    land: 'Japan',
    kind: RubbelKind.neunoderweniger,
    rule: 'Vier Runden mit je drei Zahlen: Ist die Summe höchstens 9, gewinnst du den Betrag der Runde.',
    colors: [0xFF004E64, 0xFF9FFFCB],
    table: [
      LosPrize.weighted(100, 17500),
      LosPrize.weighted(200, 8500),
      LosPrize.weighted(300, 3800),
      LosPrize.weighted(800, 1000),
      LosPrize.weighted(2000, 260),
      LosPrize.weighted(10000, 45),
      LosPrize.weighted(100000, 5),
    ],
  ),
  RubbelSorte(
    id: 'scherestein',
    name: 'Schere, Stein, Papier',
    price: 100,
    land: 'Japan',
    kind: RubbelKind.scherestein,
    rule: 'Sechs Runden gegen die Bank: Ab 2 Siegen gewinnst du, jeder weitere bringt eine Stufe mehr.',
    colors: [0xFF6A040F, 0xFFFAA307],
    table: [
      LosPrize.weighted(100, 19000),
      LosPrize.weighted(200, 9000),
      LosPrize.weighted(500, 3000),
      LosPrize.weighted(2000, 700),
      LosPrize.weighted(50000, 14),
    ],
  ),
];

final Map<RubbelKind, _Bau> _bau1 = {
  RubbelKind.zeilenpaar: (s, prize, rng) {
    final win = _plaetze(s, prize, 6, rng, teile: 3);
    return RubbelLos(sorte: s, prize: prize, rows: _zeilen(s, 6, win, rng), grid: [
      for (var i = 0; i < 6; i++)
        ...() {
          final a = _aus(tresorSymbole, rng);
          while (true) {
            final b = win.containsKey(i) ? a : _aus(tresorSymbole, rng);
            if ((a == b) == win.containsKey(i)) return [a, b];
          }
        }(),
    ]);
  },
  RubbelKind.sternfaktor: (s, prize, rng) {
    final (betrag, faktor) = prize > 0 ? _malFaktor(s, prize, const [1, 1, ...sternFaktoren], rng) : (0, _aus(const [1, 1, 1, ...sternFaktoren], rng));
    final win = _plaetze(s, betrag, 8, rng);
    final z = _gemischt(40, rng);
    final gz = z.take(3).toList();
    final treffer = [...gz]..shuffle(rng);
    return RubbelLos(sorte: s, prize: prize, target: faktor, winningNumbers: gz, fields: [
      for (var i = 0; i < 8; i++)
        RubbelFeld(
          number: win.containsKey(i) ? treffer.removeLast() : z[3 + i],
          amount: win[i] ?? _gedruckt(s, rng, bis: s.topPrize ~/ faktor),
          winning: win.containsKey(i),
        ),
    ]);
  },
  RubbelKind.linienprodukt: (s, prize, rng) {
    final linie = prize > 0 ? rng.nextInt(8) : -1;
    while (true) {
      final g = [for (var i = 0; i < 9; i++) _aus(const ['Klee', 'Sonne', 'Fisch', 'Laterne', 'Glocke'], rng)];
      if (linie >= 0) {
        for (final f in sternenLinien[linie]) {
          g[f] = g[sternenLinien[linie].first];
        }
      }
      final l = RubbelLos(sorte: s, prize: prize, grid: g, rows: [
        for (var i = 0; i < 8; i++)
          () {
            // Auch auf den anderen Linien steht nur, was es wirklich zu gewinnen gibt
            final (a, f) = _malFaktor(s, i == linie ? prize : _printedAmount(s, rng), linienFaktoren, rng);
            return RubbelZeile(f, 0, a);
          }(),
      ]);
      if (evaluateRubbelLos(l) == prize) return l;
    }
  },
  RubbelKind.zahlenkette: (s, prize, rng) {
    final f = _gemischt(12, rng);
    final weg = f.take(3 + rng.nextInt(5)).toList();
    final calls = [for (var i = 1; i <= 12; i++) rng.nextInt(5) == 0 ? (rng.nextBool() ? ketteStern : ketteFels) : 0];
    for (var i = 0; i < 12; i++) {
      if (calls[i] == 0) calls[i] = _aus([for (var k = 1; k <= 12; k++) if (k != i + 1) k], rng);
    }
    for (var i = 0; i < weg.length; i++) {
      calls[weg[i] - 1] = i + 1 < weg.length ? weg[i + 1] : (prize > 0 ? ketteStern : ketteFels);
    }
    return RubbelLos(sorte: s, prize: prize, target: weg.first, calls: calls, value: prize > 0 ? prize : _printedAmount(s, rng));
  },
  RubbelKind.neunoderweniger: (s, prize, rng) {
    final win = _plaetze(s, prize, 4, rng);
    return RubbelLos(sorte: s, prize: prize, rows: _zeilen(s, 4, win, rng), card: [
      for (var i = 0; i < 4; i++)
        ...() {
          while (true) {
            final z = [for (var k = 0; k < 3; k++) 1 + rng.nextInt(7)];
            if ((z[0] + z[1] + z[2] <= 9) == win.containsKey(i)) return z;
          }
        }(),
    ]);
  },
  RubbelKind.scherestein: (s, prize, rng) {
    final siege = prize > 0 ? siegeAb + _betraege(s).indexOf(prize) : rng.nextInt(siegeAb);
    final reihe = [for (var i = 0; i < 6; i++) i < siege]..shuffle(rng);
    return RubbelLos(sorte: s, prize: prize, rows: [
      for (final g in reihe)
        () {
          final bank = rng.nextInt(3);
          return RubbelZeile(g ? (bank + 1) % 3 : (bank + 2 * rng.nextInt(2)) % 3, bank, 0);
        }(),
    ]);
  },
};

final Map<RubbelKind, List<int> Function(RubbelLos)> _treffer1 = {
  RubbelKind.zeilenpaar: (l) => _wo(6, (i) => l.grid[i * 2] == l.grid[i * 2 + 1]),
  RubbelKind.sternfaktor: (l) => _wo(8, (i) => l.winningNumbers.contains(l.fields[i].number)),
  RubbelKind.linienprodukt: (l) => _wo(8, (i) => sternenLinien[i].every((f) => l.grid[f] == l.grid[sternenLinien[i].first])),
  RubbelKind.neunoderweniger: (l) => _wo(4, (i) => l.card[i * 3] + l.card[i * 3 + 1] + l.card[i * 3 + 2] <= 9),
  RubbelKind.scherestein: (l) => _wo(6, (i) => schlaegt(l.rows[i].a, l.rows[i].b)),
};

final Map<RubbelKind, int Function(RubbelLos)> _wert1 = {
  RubbelKind.sternfaktor: (l) => l.target * weltTreffer(l).fold(0, (a, i) => a + l.fields[i].amount),
  RubbelKind.linienprodukt: (l) => weltTreffer(l).fold(0, (a, i) => a + l.rows[i].amount * l.rows[i].a),
  RubbelKind.zahlenkette: (l) => l.calls[zahlenKette(l).last - 1] == ketteStern ? l.value : 0,
  RubbelKind.scherestein: (l) => _stufeAb(l, weltTreffer(l).length, siegeAb),
};
