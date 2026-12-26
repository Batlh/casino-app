part of 'lose_engine.dart';

// Block 5: Goldzonen, Kreuzfeuer, Doppelwürfel, Rentenbeutel, Farbbalken, Mauerwerk, Lottoschein, Zielpunkte.

/// Goldzonen: Faktor je Zone, drei Zahlen je Zone.
const zonenFaktoren = [1, 2, 5, 10, 25];

/// Rentenbeutel: Monatsbetrag und Monate der Renten 1 bis 7 (Reihenfolge wie die Gewinntabelle).
const rentenPlan = [(500, 1), (500, 2), (500, 6), (1000, 6), (1000, 12), (10000, 12), (100000, 12)];

/// Farbbalken: Länge je Farbe; das Feld hat von jeder Farbe sechs Zahlen, gezogen werden 14 von 30.
const balkenLaenge = [3, 4, 4, 5, 6];
const balkenZuege = 14;

/// Treffer der Farbe [i].
int balkenStand(RubbelLos l, int i) => _wo(30, (f) => l.grid[f] == '$i' && l.calls.contains(l.card[f])).length;

/// Mauerwerk: Steine je Reihe.
const mauerReihen = [4, 3, 4, 3, 4, 3];
List<int> mauerSteine(int reihe) {
  final ab = mauerReihen.take(reihe).fold(0, (a, b) => a + b);
  return [for (var i = 0; i < mauerReihen[reihe]; i++) ab + i];
}

const richtigeAb = 4;

/// Zielpunkte: ab so vielen Punkten die kleinste Stufe, je [zielSchritt] eine mehr.
const zielAb = 10, zielSchritt = 5;
const zielSymbole = ['Klee', 'Sonne', 'Fisch', 'Pilz', 'Anker'];
int zielSumme(RubbelLos l) => l.fields.where((f) => f.symbol == zielSymbole[l.target]).fold(0, (a, f) => a + f.number);

const _sorten5 = [
  RubbelSorte(
    id: 'goldzonen',
    name: 'Goldzonen',
    price: 500,
    land: 'Schweiz',
    kind: RubbelKind.goldzonen,
    rule: 'Trifft deine Zahl eine Gewinnzahl, gewinnst du den Betrag mal dem Faktor ihrer Zone.',
    colors: [0xFF713F12, 0xFFFDE047],
    table: [
      LosPrize.weighted(500, 18000),
      LosPrize.weighted(1000, 8000),
      LosPrize.weighted(2000, 3000),
      LosPrize.weighted(5000, 900),
      LosPrize.weighted(15000, 200),
      LosPrize.weighted(50000, 40),
      LosPrize.weighted(500000, 6),
    ],
  ),
  RubbelSorte(
    id: 'kreuzfeuer',
    name: 'Kreuzfeuer',
    price: 200,
    land: 'Taiwan',
    kind: RubbelKind.kreuzfeuer,
    rule: 'Sind Zeile und Spalte eines Feldes beide unter den Glückszahlen, gewinnst du den Betrag am Kreuzungspunkt.',
    colors: [0xFF7F1D1D, 0xFFFB923C],
    table: [
      LosPrize.weighted(200, 17500),
      LosPrize.weighted(400, 8500),
      LosPrize.weighted(600, 3800),
      LosPrize.weighted(1600, 1000),
      LosPrize.weighted(4000, 260),
      LosPrize.weighted(20000, 45),
      LosPrize.weighted(200000, 5),
    ],
  ),
  RubbelSorte(
    id: 'doppelwuerfel',
    name: 'Doppelwürfel',
    price: 150,
    land: 'Südafrika',
    kind: RubbelKind.doppelwuerfel,
    rule: 'Stehen beide Zahlen eines Würfels bei deinen Zahlen, gewinnst du seinen Betrag. Gewinne zählen zusammen.',
    colors: [0xFF134E4A, 0xFFFCA5A5],
    table: [
      LosPrize.weighted(150, 18000),
      LosPrize.weighted(300, 9000),
      LosPrize.weighted(750, 2500),
      LosPrize.weighted(1500, 900),
      LosPrize.weighted(3750, 250),
      LosPrize.weighted(15000, 50),
      LosPrize.weighted(75000, 8),
    ],
  ),
  RubbelSorte(
    id: 'rentenbeutel',
    name: 'Rentenbeutel',
    price: 500,
    land: 'Portugal',
    kind: RubbelKind.rentenbeutel,
    rule: 'Neun Beutel: 3 gleiche Nummern gewinnen die Rente mit dieser Nummer, sofort ausgezahlt.',
    colors: [0xFF065F46, 0xFFFCD34D],
    table: [
      LosPrize.weighted(500, 17000),
      LosPrize.weighted(1000, 8000),
      LosPrize.weighted(3000, 2800),
      LosPrize.weighted(6000, 900),
      LosPrize.weighted(12000, 200),
      LosPrize.weighted(120000, 25),
      LosPrize.weighted(1200000, 1),
    ],
  ),
  RubbelSorte(
    id: 'farbbalken',
    name: 'Farbbalken',
    price: 400,
    land: 'Österreich',
    kind: RubbelKind.farbbalken,
    rule: 'Jede gezogene Zahl füllt den Balken ihrer Farbe um ein Stück. Ein voller Balken gewinnt seinen Betrag.',
    colors: [0xFF312E81, 0xFF67E8F9],
    table: [
      LosPrize.weighted(400, 17500),
      LosPrize.weighted(800, 8500),
      LosPrize.weighted(1200, 3800),
      LosPrize.weighted(3200, 1000),
      LosPrize.weighted(8000, 260),
      LosPrize.weighted(40000, 45),
      LosPrize.weighted(400000, 5),
    ],
  ),
  RubbelSorte(
    id: 'mauerwerk',
    name: 'Mauerwerk',
    price: 300,
    land: 'USA',
    kind: RubbelKind.mauerwerk,
    rule: 'Jeder Buchstabe schlägt seine Steine aus der Mauer. Ist eine ganze Steinreihe weg, gewinnst du ihren Betrag.',
    colors: [0xFF7C2D12, 0xFFCBD5E1],
    table: [
      LosPrize.weighted(300, 18000),
      LosPrize.weighted(600, 8000),
      LosPrize.weighted(1200, 3000),
      LosPrize.weighted(3000, 900),
      LosPrize.weighted(9000, 200),
      LosPrize.weighted(30000, 40),
      LosPrize.weighted(300000, 6),
    ],
  ),
  RubbelSorte(
    id: 'lottoschein',
    name: 'Lottoschein',
    price: 200,
    land: 'USA',
    kind: RubbelKind.lottoschein,
    rule: 'Acht eigene Zahlen gegen eine Ziehung: Ab 4 Richtigen gewinnst du, jede weitere bringt eine Stufe mehr.',
    colors: [0xFF1D4ED8, 0xFFFDE68A],
    table: [
      LosPrize.weighted(200, 19000),
      LosPrize.weighted(400, 9000),
      LosPrize.weighted(1000, 3000),
      LosPrize.weighted(4000, 700),
      LosPrize.weighted(100000, 14),
    ],
  ),
  RubbelSorte(
    id: 'zielpunkte',
    name: 'Zielpunkte',
    price: 100,
    land: 'Japan',
    kind: RubbelKind.zielpunkte,
    rule: 'Nur die Punkte bei deinem Zielsymbol zählen. Ab 10 Punkten gewinnst du, alle 5 Punkte eine Stufe mehr.',
    colors: [0xFF86198F, 0xFFBEF264],
    table: [
      LosPrize.weighted(100, 18000),
      LosPrize.weighted(200, 8000),
      LosPrize.weighted(400, 3000),
      LosPrize.weighted(1000, 900),
      LosPrize.weighted(3000, 200),
      LosPrize.weighted(10000, 40),
      LosPrize.weighted(100000, 6),
    ],
  ),
];

final Map<RubbelKind, _Bau> _bau5 = {
  RubbelKind.goldzonen: (s, prize, rng) {
    final (betrag, faktor) = prize > 0 ? _malFaktor(s, prize, zonenFaktoren, rng) : (0, 0);
    final hit = prize > 0 ? zonenFaktoren.indexOf(faktor) * 3 + rng.nextInt(3) : -1;
    final z = _gemischt(50, rng);
    return RubbelLos(sorte: s, prize: prize, winningNumbers: z.take(4).toList(), fields: [
      for (var i = 0; i < 15; i++)
        i == hit
            ? RubbelFeld(number: z[rng.nextInt(4)], amount: betrag, factor: faktor, winning: true)
            : RubbelFeld(number: z[4 + i], amount: _gedruckt(s, rng, bis: s.topPrize ~/ zonenFaktoren[i ~/ 3]), factor: zonenFaktoren[i ~/ 3]),
    ]);
  },
  RubbelKind.kreuzfeuer: (s, prize, rng) {
    final z = _gemischt(30, rng);
    final calls = z.take(5).toList(), rest = z.skip(5).toList();
    final card = rest.take(8).toList();
    final hit = prize > 0 ? rng.nextInt(16) : -1;
    if (hit >= 0) {
      card[hit ~/ 4] = calls[0];
      card[4 + hit % 4] = calls[1];
    } else {
      // Treffer nur in Zeilen oder nur in Spalten: kein Kreuzungspunkt
      final seite = rng.nextInt(2) * 4;
      final n = rng.nextInt(3);
      final stellen = [0, 1, 2, 3]..shuffle(rng);
      for (var i = 0; i < n; i++) {
        card[seite + stellen[i]] = calls[i];
      }
    }
    return RubbelLos(sorte: s, prize: prize, card: card, calls: calls..shuffle(rng), rows: _zeilen(s, 16, {if (hit >= 0) hit: prize}, rng));
  },
  RubbelKind.doppelwuerfel: (s, prize, rng) {
    final win = _plaetze(s, prize, 6, rng);
    while (true) {
      final card = _gemischt(36, rng).take(12).toList();
      final calls = _aufrufe([for (var i = 0; i < 6; i++) card.sublist(i * 2, i * 2 + 2)], win.keys, _gemischt(36, rng), 12, rng);
      if (calls != null) return RubbelLos(sorte: s, prize: prize, card: card, calls: calls..sort(), rows: _zeilen(s, 6, win, rng));
    }
  },
  RubbelKind.rentenbeutel: (s, prize, rng) => RubbelLos(sorte: s, prize: prize, calls: [
        for (final i in _dreiZone([for (var i = 0; i < 7; i++) i], prize > 0 ? _betraege(s).indexOf(prize) : null, 9, rng)) i + 1,
      ]),
  RubbelKind.farbbalken: (s, prize, rng) {
    final win = _plaetze(s, prize, 5, rng);
    final n = [for (var i = 0; i < 5; i++) win.containsKey(i) ? balkenLaenge[i] : 0];
    for (var rest = balkenZuege - n.fold(0, (a, b) => a + b); rest > 0;) {
      final i = rng.nextInt(5);
      if (win.containsKey(i) || n[i] == balkenLaenge[i] - 1) continue;
      n[i]++;
      rest--;
    }
    final farben = [for (var i = 0; i < 30; i++) '${i ~/ 6}']..shuffle(rng);
    final card = _gemischt(30, rng);
    return RubbelLos(sorte: s, prize: prize, grid: farben, card: card, rows: _zeilen(s, 5, win, rng), calls: [
      for (var i = 0; i < 5; i++) ...([for (var f = 0; f < 30; f++) if (farben[f] == '$i') card[f]]..shuffle(rng)).take(n[i]),
    ]..sort());
  },
  RubbelKind.mauerwerk: (s, prize, rng) {
    final win = _plaetze(s, prize, mauerReihen.length, rng);
    final alle = [for (var i = 0; i < 20; i++) i];
    while (true) {
      final card = [for (final n in mauerReihen) ...([...alle]..shuffle(rng)).take(n)];
      final calls = _aufrufe([for (var i = 0; i < mauerReihen.length; i++) [for (final x in mauerSteine(i)) card[x]]], win.keys, alle, 11, rng);
      if (calls != null) return RubbelLos(sorte: s, prize: prize, card: card, calls: calls..sort(), rows: _zeilen(s, mauerReihen.length, win, rng));
    }
  },
  RubbelKind.lottoschein: (s, prize, rng) {
    final n = prize > 0 ? richtigeAb + _betraege(s).indexOf(prize) : rng.nextInt(richtigeAb);
    final z = _gemischt(45, rng);
    final card = z.take(8).toList();
    return RubbelLos(sorte: s, prize: prize, calls: [...card.take(n), ...z.skip(8).take(16 - n)]..sort(), card: card..sort());
  },
  RubbelKind.zielpunkte: (s, prize, rng) {
    final stufe = _betraege(s).indexOf(prize);
    final ziel = rng.nextInt(zielSymbole.length);
    while (true) {
      final n = 1 + rng.nextInt(6);
      final l = RubbelLos(sorte: s, prize: prize, target: ziel, fields: [
        for (var i = 0; i < 10; i++)
          RubbelFeld(number: 1 + rng.nextInt(12), symbol: i < n ? zielSymbole[ziel] : zielSymbole[(ziel + 1 + rng.nextInt(4)) % 5]),
      ]..shuffle(rng));
      final p = zielSumme(l);
      if (stufe < 0 ? p < zielAb : p >= zielAb + stufe * zielSchritt && p < zielAb + (stufe + 1) * zielSchritt) return l;
    }
  },
};

final Map<RubbelKind, List<int> Function(RubbelLos)> _treffer5 = {
  RubbelKind.goldzonen: (l) => _wo(15, (i) => l.winningNumbers.contains(l.fields[i].number)),
  RubbelKind.kreuzfeuer: (l) => _wo(16, (i) => l.calls.contains(l.card[i ~/ 4]) && l.calls.contains(l.card[4 + i % 4])),
  RubbelKind.doppelwuerfel: (l) => _wo(6, (i) => l.calls.contains(l.card[i * 2]) && l.calls.contains(l.card[i * 2 + 1])),
  RubbelKind.rentenbeutel: (l) => _wo(7, (i) => l.calls.where((x) => x == i + 1).length >= 3),
  RubbelKind.farbbalken: (l) => _wo(5, (i) => balkenStand(l, i) >= balkenLaenge[i]),
  RubbelKind.mauerwerk: (l) => _wo(mauerReihen.length, (i) => mauerSteine(i).every((x) => l.calls.contains(l.card[x]))),
  RubbelKind.lottoschein: (l) => _wo(8, (i) => l.calls.contains(l.card[i])),
};

final Map<RubbelKind, int Function(RubbelLos)> _wert5 = {
  RubbelKind.goldzonen: (l) => weltTreffer(l).fold(0, (a, i) => a + l.fields[i].amount * zonenFaktoren[i ~/ 3]),
  RubbelKind.rentenbeutel: (l) => weltTreffer(l).fold(0, (a, i) => a + rentenPlan[i].$1 * rentenPlan[i].$2),
  RubbelKind.lottoschein: (l) => _stufeAb(l, weltTreffer(l).length, richtigeAb),
  RubbelKind.zielpunkte: (l) {
    final p = zielSumme(l);
    return p < zielAb ? 0 : _stufeAb(l, (p - zielAb) ~/ zielSchritt, 0);
  },
};
