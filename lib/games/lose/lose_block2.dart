part of 'lose_engine.dart';

// Block 2: Baseball-Schlag, Farbrichtung, Kartenpaare, Zahlenstapel, Knapp daneben, Drei in Folge.

/// Baseball: Läufe eines Durchgangs mit [laeufer] Läufern und Schlag 0 (Aus), 1 (Treffer) oder 2 (Homerun).
int laeufe(int laeufer, int schlag) => schlag == 0 ? 0 : laeufer + schlag - 1;
const baseballDurchgaenge = 3;

const paareAb = 2;

/// Kartenpaare: Ränge, die zweimal vorkommen.
Set<int> kartenPaare(List<int> karten) => {for (final r in karten) if (karten.where((x) => x == r).length == 2) r};

/// Zahlenstapel: erstes Feld jeder Reihe; die Reihen haben 2 bis 6 Zahlen.
const stapelStart = [0, 2, 5, 9, 14];

/// Knapp daneben: richtige Ziffern an der richtigen Stelle.
int richtigeZiffern(int a, int b) {
  var n = 0;
  for (var i = 0; i < 4; i++, a ~/= 10, b ~/= 10) {
    if (a % 10 == b % 10) n++;
  }
  return n;
}

/// Drei in Folge: erstes Feld, ab dem auf dem Weg drei gleiche Symbole liegen, sonst −1.
int folgeAb(List<String> weg) {
  for (var i = 0; i + 2 < weg.length; i++) {
    if (weg[i] == weg[i + 1] && weg[i] == weg[i + 2]) return i;
  }
  return -1;
}

const _sorten2 = [
  RubbelSorte(
    id: 'baseball',
    name: 'Baseball-Schlag',
    price: 150,
    land: 'Japan',
    kind: RubbelKind.baseball,
    rule: 'Ein Treffer bringt alle Läufer nach Hause, ein Homerun dazu dich selbst. Je mehr Läufe, desto höher der Gewinn.',
    colors: [0xFF14532D, 0xFFE9C46A],
    table: [
      LosPrize.weighted(150, 18000),
      LosPrize.weighted(300, 8000),
      LosPrize.weighted(600, 3000),
      LosPrize.weighted(1500, 900),
      LosPrize.weighted(4500, 200),
      LosPrize.weighted(15000, 40),
      LosPrize.weighted(150000, 6),
    ],
  ),
  RubbelSorte(
    id: 'farbrichtung',
    name: 'Farbrichtung',
    price: 200,
    land: 'Japan',
    kind: RubbelKind.farbrichtung,
    rule: '3 weiße Steine gewinnen nur senkrecht, 3 schwarze nur waagerecht. Der Betrag steht am Ende der Linie.',
    colors: [0xFF3D348B, 0xFFF7B801],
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
    id: 'kartenpaare',
    name: 'Kartenpaare',
    price: 150,
    land: 'Japan',
    kind: RubbelKind.kartenpaare,
    rule: 'Zwölf Karten: Ab 2 Paaren gewinnst du, jedes weitere Paar bringt eine Stufe mehr.',
    colors: [0xFF7B2D26, 0xFFE0A96D],
    table: [
      LosPrize.weighted(150, 19000),
      LosPrize.weighted(300, 9000),
      LosPrize.weighted(750, 3000),
      LosPrize.weighted(3000, 700),
      LosPrize.weighted(75000, 14),
    ],
  ),
  RubbelSorte(
    id: 'zahlenstapel',
    name: 'Zahlenstapel',
    price: 300,
    land: 'Taiwan',
    kind: RubbelKind.zahlenstapel,
    rule: 'Sind alle Zahlen einer Reihe gleich, gewinnst du ihren Betrag. Lange Reihen zahlen mehr.',
    colors: [0xFF5F0F40, 0xFFFB8B24],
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
    id: 'knappdaneben',
    name: 'Knapp daneben',
    price: 100,
    land: 'Vietnam',
    kind: RubbelKind.knappdaneben,
    rule: 'Alle vier Ziffern richtig: Du gewinnst den Betrag. Genau eine Ziffer falsch: Du bekommst den Lospreis zurück.',
    colors: [0xFF006D77, 0xFFFFDDD2],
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
    id: 'dreiinfolge',
    name: 'Drei in Folge',
    price: 200,
    land: 'Japan',
    kind: RubbelKind.dreiinfolge,
    rule: 'Geh den Weg entlang: Liegen 3 gleiche Symbole direkt hintereinander, gewinnst du den Betrag aus der Liste.',
    colors: [0xFF432371, 0xFFFAAE7B],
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
];

final Map<RubbelKind, _Bau> _bau2 = {
  RubbelKind.baseball: (s, prize, rng) {
    final soll = prize > 0 ? _betraege(s).indexOf(prize) + 1 : 0;
    while (true) {
      final l = RubbelLos(sorte: s, prize: prize, rows: [
        for (var i = 0; i < baseballDurchgaenge; i++) RubbelZeile(rng.nextInt(4), _aus(const [0, 0, 1, 1, 2], rng), 0),
      ]);
      if (l.rows.fold(0, (a, r) => a + laeufe(r.a, r.b)) == soll) return l;
    }
  },
  RubbelKind.farbrichtung: (s, prize, rng) {
    while (true) {
      // Linien 0 bis 2 sind Zeilen (schwarz), 3 bis 5 Spalten (weiß)
      final win = _plaetze(s, prize, 6, rng);
      final g = [for (var i = 0; i < 9; i++) _aus(const ['weiß', 'schwarz', 'weiß', 'schwarz', ''], rng)];
      for (final i in win.keys) {
        for (final f in sternenLinien[i]) {
          g[f] = i < 3 ? 'schwarz' : 'weiß';
        }
      }
      final l = RubbelLos(sorte: s, prize: prize, grid: g, rows: _zeilen(s, 6, win, rng));
      final t = weltTreffer(l);
      if (t.length == win.length && t.every(win.containsKey)) return l;
    }
  },
  RubbelKind.kartenpaare: (s, prize, rng) {
    final n = prize > 0 ? paareAb + _betraege(s).indexOf(prize) : rng.nextInt(paareAb);
    final r = [for (var i = 2; i <= 14; i++) i]..shuffle(rng);
    return RubbelLos(sorte: s, prize: prize, card: [
      for (var i = 0; i < n; i++) ...[r[i], r[i]],
      ...r.skip(n).take(12 - 2 * n),
    ]..shuffle(rng));
  },
  RubbelKind.zahlenstapel: (s, prize, rng) {
    final stufen = _betraege(s);
    // Hohe Gewinne liegen auf den langen Reihen: Lange Reihen zahlen nie weniger als kurze
    final win = prize > 0 ? max(rng.nextInt(5), min(4, stufen.indexOf(prize) - 2)) : -1;
    final b = [for (var i = 0; i < 5; i++) if (i <= win) _gedruckt(s, rng, bis: prize) else if (win < 0) _printedAmount(s, rng)]..sort();
    if (win >= 0) {
      b[win] = prize;
      while (b.length < 5) {
        final a = stufen.indexOf(b.last);
        b.add(stufen[min(stufen.length - 1, a + rng.nextInt(2))]);
      }
    }
    return RubbelLos(sorte: s, prize: prize, rows: [for (final x in b) RubbelZeile(0, 0, x)], card: [
        for (var i = 0; i < 5; i++)
          ...() {
            final a = 1 + rng.nextInt(9);
            while (true) {
              final z = [for (var k = 0; k < i + 2; k++) i == win || rng.nextInt(3) > 0 ? a : 1 + rng.nextInt(9)];
              if ((z.toSet().length == 1) == (i == win)) return z;
            }
          }(),
      ]);
  },
  RubbelKind.knappdaneben: (s, prize, rng) {
    final trost = prize == s.price && rng.nextInt(5) > 0;
    final hit = prize > 0 ? rng.nextInt(4) : -1;
    final ziel = rng.nextInt(10000);
    return RubbelLos(sorte: s, prize: prize, target: ziel, rows: [
      for (var i = 0; i < 4; i++)
        () {
          final soll = i != hit ? -1 : (trost ? 3 : 4);
          while (true) {
            var z = 0;
            for (var k = 1; k <= 1000; k *= 10) {
              z += k * (rng.nextInt(10) < (soll > 0 ? 9 : 3) ? ziel ~/ k % 10 : rng.nextInt(10));
            }
            final n = richtigeZiffern(z, ziel);
            if (soll < 0 ? n <= 2 : n == soll) return RubbelZeile(z, 0, i == hit && !trost ? prize : _printedAmount(s, rng));
          }
        }(),
    ]);
  },
  RubbelKind.dreiinfolge: (s, prize, rng) {
    final gut = prize > 0 ? pullSymbole[_betraege(s).indexOf(prize)] : '';
    while (true) {
      final weg = [for (var i = 0; i < 12; i++) pullSymbole[rng.nextInt(7)]];
      // Paare sind häufig, damit der Weg spannend aussieht
      for (var i = 1; i < 12; i++) {
        if (rng.nextInt(3) == 0) weg[i] = weg[i - 1];
      }
      if (prize > 0) {
        final ab = rng.nextInt(10);
        for (var k = 0; k < 3; k++) {
          weg[ab + k] = gut;
        }
      }
      final l = RubbelLos(sorte: s, prize: prize, grid: weg);
      if (evaluateRubbelLos(l) == prize) return l;
    }
  },
};

final Map<RubbelKind, List<int> Function(RubbelLos)> _treffer2 = {
  RubbelKind.farbrichtung: (l) => _wo(6, (i) => sternenLinien[i].every((f) => l.grid[f] == (i < 3 ? 'schwarz' : 'weiß'))),
  RubbelKind.zahlenstapel: (l) => _wo(5, (i) => l.card.skip(stapelStart[i]).take(i + 2).toSet().length == 1),
  RubbelKind.knappdaneben: (l) => _wo(4, (i) => richtigeZiffern(l.rows[i].a, l.target) >= 3),
};

final Map<RubbelKind, int Function(RubbelLos)> _wert2 = {
  RubbelKind.baseball: (l) => _stufeAb(l, l.rows.fold(0, (a, r) => a + laeufe(r.a, r.b)), 1),
  RubbelKind.kartenpaare: (l) => _stufeAb(l, kartenPaare(l.card).length, paareAb),
  RubbelKind.knappdaneben: (l) =>
      weltTreffer(l).fold(0, (a, i) => a + (richtigeZiffern(l.rows[i].a, l.target) == 4 ? l.rows[i].amount : l.sorte.price)),
  RubbelKind.dreiinfolge: (l) {
    // Jede Dreierfolge zählt; gedruckt wird höchstens eine
    var sum = 0;
    for (var i = 0; i < 12; ) {
      var k = i;
      while (k < 12 && l.grid[k] == l.grid[i]) {
        k++;
      }
      if (k - i >= 3) sum += _betraege(l.sorte)[pullSymbole.indexOf(l.grid[i])];
      i = k;
    }
    return sum;
  },
};
