part of 'lose_engine.dart';

// Sorten nach Art der Rubbellose aus Frankreich, Luxemburg und Deutschland (Dez. 2026). Spielideen wie dort üblich,
// Namen, Bilder und Gewinntabellen sind eigene.

const sternzeichen = [
  'Widder', 'Stier', 'Zwillinge', 'Krebs', 'Löwe', 'Jungfrau', 'Waage', 'Skorpion', 'Schütze', 'Steinbock', 'Wassermann', 'Fische',
];

/// Sortengruppen für die Auswahl.
const losLaender = [
  'Klassiker', 'Deutschland', 'Österreich', 'Schweiz', 'Frankreich', 'Luxemburg', 'Belgien', 'Niederlande', 'Italien', 'Spanien', 'Portugal',
  'Tschechien', 'Polen', 'Bulgarien', 'Türkei', 'USA', 'Kanada', 'China', 'Japan', 'Taiwan', 'Vietnam', 'Südafrika', 'Australien',
  'Südkorea', 'Irland', 'Finnland',
  'Griechenland',
];

/// Kreuzwort: ab so vielen vollständigen Wörtern gibt es Gewinne (kleinster Gewinn), je Wort mehr eine Stufe höher.
const kreuzwortAb = 3;
const kreuzwortSeite = 11;

/// Adventskalender: so viele Sterne bringen den kleinsten Gewinn, jeder weitere eine Stufe mehr.
const adventAb = 3;

const _euSorten = [
  RubbelSorte(
    id: 'sternzeichen',
    name: 'Sternzeichen',
    price: 100,
    land: 'Frankreich',
    kind: RubbelKind.sternzeichen,
    rule: 'Findest du dein Sternzeichen von oben noch einmal, gewinnst du den Betrag darunter.',
    colors: [0xFF1A1446, 0xFF7E57C2],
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
    id: 'einundzwanzig',
    name: 'Einundzwanzig',
    price: 200,
    land: 'Frankreich',
    kind: RubbelKind.einundzwanzig,
    rule: 'Hat eine deiner Hände mehr Punkte als die Bank, gewinnst du ihren Betrag. Gewinne zählen zusammen.',
    colors: [0xFF0B3D20, 0xFF2E7D32],
    table: [
      LosPrize.weighted(200, 17000),
      LosPrize.weighted(400, 9000),
      LosPrize.weighted(1000, 2800),
      LosPrize.weighted(2000, 900),
      LosPrize.weighted(5000, 200),
      LosPrize.weighted(20000, 40),
      LosPrize.weighted(200000, 4),
    ],
  ),
  RubbelSorte(
    id: 'kreuzwort',
    name: 'Kreuzwort',
    price: 300,
    land: 'Frankreich',
    kind: RubbelKind.kreuzwort,
    rule: 'Je mehr Wörter du mit deinen 18 Buchstaben ganz füllst, desto höher der Gewinn. Ab 3 Wörtern geht es los.',
    colors: [0xFF0D3B66, 0xFF3A86C8],
    table: [
      LosPrize.weighted(300, 18000),
      LosPrize.weighted(600, 9000),
      LosPrize.weighted(1500, 3000),
      LosPrize.weighted(3000, 900),
      LosPrize.weighted(9000, 180),
      LosPrize.weighted(30000, 30),
      LosPrize.weighted(300000, 3),
    ],
  ),
  RubbelSorte(
    id: 'zwanzigfach',
    name: 'Zwanzigfach',
    price: 500,
    land: 'Luxemburg',
    kind: RubbelKind.zwanzigfach,
    rule: 'Trifft deine Zahl eine Gewinnzahl, gewinnst du den Betrag. Steht ein Faktor im Feld, zählt er so oft.',
    colors: [0xFF4A0D0D, 0xFFE65100],
    table: [
      LosPrize.weighted(500, 16000),
      LosPrize.weighted(1000, 8500),
      LosPrize.weighted(2500, 3500),
      LosPrize.weighted(5000, 1100),
      LosPrize.weighted(10000, 250),
      LosPrize.weighted(50000, 35),
      LosPrize.weighted(500000, 4),
    ],
  ),
  RubbelSorte(
    id: 'doppelzone',
    name: 'Doppelzone',
    price: 200,
    land: 'Luxemburg',
    kind: RubbelKind.doppelzone,
    rule: '3 gleiche Beträge in einer Zone gewinnen diesen Betrag. 3 × Freilos in einer Zone gibt den Lospreis zurück.',
    colors: [0xFF006064, 0xFF26C6DA],
    table: [
      LosPrize.weighted(200, 14000),
      LosPrize.weighted(400, 8000),
      LosPrize.weighted(800, 3000),
      LosPrize.weighted(2000, 1000),
      LosPrize.weighted(5000, 300),
      LosPrize.weighted(20000, 60),
      LosPrize.weighted(100000, 8),
    ],
  ),
  RubbelSorte(
    id: 'symbolkasse',
    name: 'Symbolkasse',
    price: 100,
    land: 'Luxemburg',
    kind: RubbelKind.symbolkasse,
    rule: '3 gleiche Symbole gewinnen den Betrag aus der Tabelle oben.',
    colors: [0xFF7B1FA2, 0xFFF06292],
    table: [
      LosPrize.weighted(100, 19000),
      LosPrize.weighted(200, 8500),
      LosPrize.weighted(400, 3200),
      LosPrize.weighted(1000, 900),
      LosPrize.weighted(3000, 200),
      LosPrize.weighted(10000, 40),
      LosPrize.weighted(40000, 8),
    ],
  ),
  RubbelSorte(
    id: 'viererpack',
    name: 'Viererpack',
    price: 1000,
    land: 'Luxemburg',
    kind: RubbelKind.viererpack,
    rule: 'Vier Spiele auf einem Los: Zahl treffen, 3 gleiche Beträge, Krone finden, Bank schlagen. Alles zählt zusammen.',
    colors: [0xFF1B1B1B, 0xFFB8860B],
    table: [
      LosPrize.weighted(1000, 16000),
      LosPrize.weighted(2000, 8500),
      LosPrize.weighted(3000, 4000),
      LosPrize.weighted(5000, 1800),
      LosPrize.weighted(10000, 600),
      LosPrize.weighted(50000, 70),
      LosPrize.weighted(200000, 14),
      LosPrize.weighted(2000000, 1),
    ],
  ),
  RubbelSorte(
    id: 'glueckssieben',
    name: 'Glückssieben',
    price: 250,
    land: 'Deutschland',
    kind: RubbelKind.glueckssieben,
    rule: 'Eine 7 gewinnt den Betrag darunter, ein Goldbarren das Doppelte. Der Stern gewinnt alle zehn Beträge.',
    colors: [0xFFB71C1C, 0xFFFFA000],
    table: [
      LosPrize.weighted(250, 17000),
      LosPrize.weighted(500, 9000),
      LosPrize.weighted(1000, 3500),
      LosPrize.weighted(2500, 1100),
      LosPrize.weighted(5000, 250),
      LosPrize.weighted(25000, 40),
      LosPrize.weighted(250000, 4),
    ],
  ),
  RubbelSorte(
    id: 'traumrente',
    name: 'Traumrente',
    price: 500,
    land: 'Deutschland',
    kind: RubbelKind.traumrente,
    rule: '3 gleiche Monatsbeträge gewinnen: Monatsbetrag mal Anzahl der Monate, sofort ausgezahlt.',
    colors: [0xFF33691E, 0xFFAED581],
    table: [
      LosPrize.weighted(500, 17000),
      LosPrize.weighted(1000, 8000),
      LosPrize.weighted(3000, 2800),
      LosPrize.weighted(6000, 900),
      LosPrize.weighted(12000, 200),
      LosPrize.weighted(60000, 25),
      LosPrize.weighted(1200000, 2),
    ],
  ),
  RubbelSorte(
    id: 'adventskalender',
    name: 'Adventskalender',
    price: 500,
    land: 'Deutschland',
    kind: RubbelKind.adventskalender,
    rule: 'Hinter 24 Türchen: Zähl die Sterne. Jeder Kalender gewinnt etwas, meist aber weniger als den Lospreis.',
    colors: [0xFF0B3D2E, 0xFFC62828],
    table: [
      LosPrize.weighted(100, 50000),
      LosPrize.weighted(250, 28000),
      LosPrize.weighted(500, 14000),
      LosPrize.weighted(1000, 5500),
      LosPrize.weighted(2500, 2000),
      LosPrize.weighted(10000, 460),
      LosPrize.weighted(50000, 38),
      LosPrize.weighted(500000, 2),
    ],
  ),
];

/// Punkte zweier Karten beim Einundzwanzig (Rang 2 bis 14, Ass zählt 11).
int kartenPunkte(int a, int b) {
  int v(int r) => r == 14 ? 11 : min(r, 10);
  return v(a) + v(b);
}

/// [n] Beträge aus [pool], keiner öfter als zweimal; bei [win] ≠ null genau dreimal dieser Betrag.
List<int> _dreiZone(List<int> pool, int? win, int n, Random rng) {
  final v = <int>[if (win != null) ...[win, win, win]];
  while (v.length < n) {
    final x = pool[min(rng.nextInt(pool.length), rng.nextInt(pool.length))];
    if (x == win || v.where((y) => y == x).length >= 2) continue;
    v.add(x);
  }
  return v..shuffle(rng);
}

int _dreiGleicheIn(Iterable<int> v) {
  for (final x in v.toSet()) {
    if (v.where((y) => y == x).length >= 3) return x;
  }
  return 0;
}

/// Monatsbeträge und Laufzeiten der Traumrente.
const renteBetraege = [500, 1000, 5000, 100000];
const renteMonate = [1, 2, 3, 6, 12];

/// Kombinationen (Betrag, Faktor), die genau [prize] ergeben.
List<(int, int)> _faktoren(Iterable<int> amounts, Iterable<int> faktoren, int prize) =>
    [for (final a in amounts) for (final f in faktoren) if (a * f == prize) (a, f)];

RubbelLos _makeEu(RubbelSorte s, int prize, Random rng) {
  final amounts = s.table.map((p) => p.amount).toList();
  switch (s.kind) {
    case RubbelKind.sternzeichen:
      final own = rng.nextInt(12);
      final other = [for (var i = 0; i < 12; i++) if (i != own) i]..shuffle(rng);
      final hit = prize > 0 ? rng.nextInt(6) : -1;
      return RubbelLos(sorte: s, prize: prize, target: own, fields: [
        for (var i = 0; i < 6; i++)
          i == hit ? RubbelFeld(number: own, amount: prize, winning: true) : RubbelFeld(number: other[i], amount: _printedAmount(s, rng)),
      ]);
    case RubbelKind.einundzwanzig:
      final parts = prize > 0 ? _splitPrize(s, prize, 4, rng) : <int>[];
      final slots = [0, 1, 2, 3]..shuffle(rng);
      final win = {for (var i = 0; i < parts.length; i++) slots[i]: parts[i]};
      (int, int) hand(bool Function(int) ok) {
        while (true) {
          final a = 2 + rng.nextInt(13), b = 2 + rng.nextInt(13);
          final p = kartenPunkte(a, b);
          if (p <= 21 && ok(p)) return (a, b);
        }
      }
      final bank = hand((p) => p >= 14 && p <= 20);
      final bp = kartenPunkte(bank.$1, bank.$2);
      return RubbelLos(sorte: s, prize: prize, calls: [bank.$1, bank.$2], rows: [
        for (var i = 0; i < 4; i++)
          () {
            final h = hand((p) => (p > bp) == win.containsKey(i));
            return RubbelZeile(h.$1, h.$2, win[i] ?? _printedAmount(s, rng));
          }(),
      ]);
    case RubbelKind.kreuzwort:
      return _makeKreuzwort(s, prize, rng);
    case RubbelKind.zwanzigfach:
      final nums = [for (var i = 1; i <= 40; i++) i]..shuffle(rng);
      final win = nums.take(3).toList();
      final rest = nums.skip(3).toList();
      final hit = prize > 0 ? rng.nextInt(12) : -1;
      const faktoren = [1, 2, 5, 10, 20];
      final opts = _faktoren(amounts, faktoren, prize);
      return RubbelLos(sorte: s, prize: prize, winningNumbers: win, fields: [
        for (var i = 0; i < 12; i++)
          if (i == hit)
            () {
              final o = opts[rng.nextInt(opts.length)];
              return RubbelFeld(number: win[rng.nextInt(3)], amount: o.$1, factor: o.$2, winning: true);
            }()
          else
            RubbelFeld(number: rest[i], amount: _printedAmount(s, rng), factor: rng.nextDouble() < 0.25 ? faktoren[1 + rng.nextInt(4)] : 1),
      ]);
    case RubbelKind.doppelzone:
      final zone = prize > 0 ? rng.nextInt(2) : -1;
      return RubbelLos(sorte: s, prize: prize, fields: [
        for (var z = 0; z < 2; z++)
          for (final v in _dreiZone(amounts, z == zone ? prize : null, 6, rng)) RubbelFeld(amount: v, winning: z == zone && v == prize),
      ]);
    case RubbelKind.symbolkasse:
      final idx = [for (var i = 0; i < amounts.length; i++) i];
      final v = _dreiZone(idx, prize > 0 ? amounts.indexOf(prize) : null, 8, rng);
      return RubbelLos(sorte: s, prize: prize, grid: [for (final i in v) pullSymbole[i]]);
    case RubbelKind.viererpack:
      final parts = prize > 0 ? _splitPrize(s, prize, 4, rng) : <int>[];
      final slots = [0, 1, 2, 3]..shuffle(rng);
      final win = {for (var i = 0; i < parts.length; i++) slots[i]: parts[i]};
      final nums = [for (var i = 1; i <= 30; i++) i]..shuffle(rng);
      final h0 = win.containsKey(0) ? rng.nextInt(4) : -1;
      final h2 = win.containsKey(2) ? rng.nextInt(4) : -1;
      final zone = _dreiZone(amounts, win[1], 6, rng);
      return RubbelLos(sorte: s, prize: prize, winningNumbers: nums.take(2).toList(), fields: [
        for (var i = 0; i < 4; i++)
          i == h0 ? RubbelFeld(number: nums[rng.nextInt(2)], amount: win[0]!, winning: true) : RubbelFeld(number: nums[2 + i], amount: _printedAmount(s, rng)),
        for (final v in zone) RubbelFeld(amount: v, winning: v == win[1]),
        for (var i = 0; i < 4; i++)
          i == h2
              ? RubbelFeld(symbol: 'Krone', amount: win[2]!, winning: true)
              : RubbelFeld(symbol: const ['Ring', 'Glocke', 'Hufeisen', 'Kirsche'][rng.nextInt(4)], amount: _printedAmount(s, rng)),
      ], rows: [
        () {
          while (true) {
            final a = 1 + rng.nextInt(6) + rng.nextInt(6), b = 1 + rng.nextInt(6) + rng.nextInt(6);
            if ((a > b) == win.containsKey(3)) return RubbelZeile(a + 1, b + 1, win[3] ?? _printedAmount(s, rng));
          }
        }(),
      ]);
    case RubbelKind.glueckssieben:
      const blind = ['Kirsche', 'Zitrone', 'Glocke', 'Hufeisen', 'Krone'];
      var f = [for (var i = 0; i < 10; i++) RubbelFeld(symbol: blind[rng.nextInt(5)], amount: _printedAmount(s, rng))];
      if (prize > 0) {
        final hit = rng.nextInt(10);
        final x = rng.nextDouble();
        if (x < 0.4 && amounts.contains(prize ~/ 10)) {
          f = [for (var i = 0; i < 10; i++) RubbelFeld(symbol: i == hit ? 'Stern' : f[i].symbol, amount: prize ~/ 10, winning: true)];
        } else if (x < 0.75 && prize.isEven && amounts.contains(prize ~/ 2)) {
          f[hit] = RubbelFeld(symbol: 'Goldbarren', amount: prize ~/ 2, winning: true);
        } else {
          f[hit] = RubbelFeld(symbol: 'Sieben', amount: prize, winning: true);
        }
      }
      return RubbelLos(sorte: s, prize: prize, fields: f);
    case RubbelKind.traumrente:
      final opts = _faktoren(renteBetraege, renteMonate, prize);
      final o = prize > 0 ? opts[rng.nextInt(opts.length)] : null;
      return RubbelLos(
        sorte: s,
        prize: prize,
        target: o?.$2 ?? renteMonate[rng.nextInt(renteMonate.length)],
        fields: [for (final v in _dreiZone(renteBetraege, o?.$1, 6, rng)) RubbelFeld(amount: v, winning: v == o?.$1)],
      );
    case RubbelKind.adventskalender:
      // Kein Gewinn kommt in der Tabelle nicht vor (jeder Kalender gewinnt); 0 ergibt trotzdem ein gültiges Los
      final n = prize > 0 ? adventAb + amounts.indexOf(prize) : rng.nextInt(adventAb);
      return RubbelLos(sorte: s, prize: prize, grid: [
        for (var i = 0; i < n; i++) 'Stern',
        for (var i = n; i < 24; i++) const ['Glocke', 'Ring', 'Krone', 'Mond', 'Wolke'][rng.nextInt(5)],
      ]..shuffle(rng));
    default:
      throw ArgumentError(s.kind);
  }
}

/// Ein Wort im Kreuzwortgitter: Startfeld und Richtung (senkrecht oder waagerecht).
typedef _Platz = ({String wort, int start, bool senkrecht});

(List<String>, List<_Platz>) _kreuzGitter(Random rng) {
  const n = kreuzwortSeite;
  while (true) {
    final g = List.filled(n * n, '');
    final used = <_Platz>[];
    String at(int x, int y) => x >= 0 && x < n && y >= 0 && y < n ? g[y * n + x] : '';
    bool fits(String w, int x, int y, bool down) {
      final dx = down ? 0 : 1, dy = down ? 1 : 0;
      final ex = x + dx * (w.length - 1), ey = y + dy * (w.length - 1);
      if (x < 0 || y < 0 || ex >= n || ey >= n) return false;
      if (at(x - dx, y - dy).isNotEmpty || at(ex + dx, ey + dy).isNotEmpty) return false;
      for (var i = 0; i < w.length; i++) {
        final cx = x + dx * i, cy = y + dy * i;
        final o = at(cx, cy);
        if (o.isNotEmpty) {
          if (o != w[i]) return false;
        } else if (at(cx + dy, cy + dx).isNotEmpty || at(cx - dy, cy - dx).isNotEmpty) {
          return false;
        }
      }
      return true;
    }

    void put(String w, int x, int y, bool down) {
      for (var i = 0; i < w.length; i++) {
        g[(y + (down ? i : 0)) * n + x + (down ? 0 : i)] = w[i];
      }
      used.add((wort: w, start: y * n + x, senkrecht: down));
    }

    String word() => wortschatzWoerter[rng.nextInt(wortschatzWoerter.length)];
    final first = word();
    put(first, (n - first.length) ~/ 2, n ~/ 2, false);
    for (var t = 0; t < 400 && used.length < 9; t++) {
      final w = word();
      if (used.any((u) => u.wort == w)) continue;
      final cells = [for (var i = 0; i < n * n; i++) if (g[i].isNotEmpty) i];
      final c = cells[rng.nextInt(cells.length)];
      final k = w.indexOf(g[c]);
      if (k < 0) continue;
      final down = rng.nextBool();
      final x = c % n - (down ? 0 : k), y = c ~/ n - (down ? k : 0);
      if (fits(w, x, y, down)) put(w, x, y, down);
    }
    if (used.length == 9) return (g, used);
  }
}

RubbelLos _makeKreuzwort(RubbelSorte s, int prize, Random rng) {
  final want = prize > 0 ? kreuzwortAb + s.table.indexWhere((p) => p.amount == prize) : rng.nextInt(kreuzwortAb);
  while (true) {
    final (grid, used) = _kreuzGitter(rng);
    final words = [for (final u in used) u.wort];
    int full(Set<String> l) => words.where((w) => wortVollstaendig(w, l)).length;
    for (var t = 0; t < 20; t++) {
      final order = [...words]..shuffle(rng);
      final l = {for (final w in order.take(want)) ...w.split('')};
      if (l.length > 18) continue;
      final rest = _alphabet.split('').where((c) => !l.contains(c)).toList()..shuffle(rng);
      for (final c in rest) {
        if (l.length == 18) break;
        if (full({...l, c}) <= want) l.add(c);
      }
      if (l.length != 18 || full(l) != want) continue;
      return RubbelLos(
        sorte: s,
        prize: prize,
        grid: grid,
        words: words,
        letters: l.toList()..shuffle(rng),
        card: [for (final u in used) u.start],
        calls: [for (final u in used) u.senkrecht ? 1 : 0],
      );
    }
  }
}

/// Felder eines Kreuzwort-Wortes.
List<int> kreuzwortFelder(RubbelLos l, int i) =>
    [for (var k = 0; k < l.words[i].length; k++) l.card[i] + k * (l.calls[i] == 1 ? kreuzwortSeite : 1)];

int _evaluateEu(RubbelLos l) {
  final amounts = l.sorte.table.map((p) => p.amount).toList();
  int stufe(int n, int ab) => n < ab ? 0 : amounts[min(n - ab, amounts.length - 1)];
  int zone(Iterable<RubbelFeld> f) => _dreiGleicheIn(f.map((x) => x.amount));
  switch (l.sorte.kind) {
    case RubbelKind.sternzeichen:
      return l.fields.where((f) => f.number == l.target).fold(0, (a, f) => a + f.amount);
    case RubbelKind.einundzwanzig:
      final bank = kartenPunkte(l.calls[0], l.calls[1]);
      return l.rows.where((r) => kartenPunkte(r.a, r.b) > bank).fold(0, (a, r) => a + r.amount);
    case RubbelKind.kreuzwort:
      final set = l.letters.toSet();
      // Wörter so lesen, wie sie im Gitter stehen
      var n = 0;
      for (var i = 0; i < l.words.length; i++) {
        if (kreuzwortFelder(l, i).every((c) => set.contains(l.grid[c]))) n++;
      }
      return stufe(n, kreuzwortAb);
    case RubbelKind.zwanzigfach:
      return l.fields.where((f) => l.winningNumbers.contains(f.number)).fold(0, (a, f) => a + f.amount * f.factor);
    case RubbelKind.doppelzone:
      return zone(l.fields.take(6)) + zone(l.fields.skip(6));
    case RubbelKind.symbolkasse:
      final i = [for (var k = 0; k < amounts.length; k++) if (l.grid.where((x) => x == pullSymbole[k]).length >= 3) k];
      return i.fold(0, (a, k) => a + amounts[k]);
    case RubbelKind.viererpack:
      return l.fields.take(4).where((f) => l.winningNumbers.contains(f.number)).fold<int>(0, (a, f) => a + f.amount) +
          zone(l.fields.skip(4).take(6)) +
          l.fields.skip(10).where((f) => f.symbol == 'Krone').fold<int>(0, (a, f) => a + f.amount) +
          (l.rows.first.a > l.rows.first.b ? l.rows.first.amount : 0);
    case RubbelKind.glueckssieben:
      if (l.fields.any((f) => f.symbol == 'Stern')) return l.fields.fold(0, (a, f) => a + f.amount);
      return l.fields.fold(0, (a, f) => a + (f.symbol == 'Sieben' ? f.amount : f.symbol == 'Goldbarren' ? 2 * f.amount : 0));
    case RubbelKind.traumrente:
      return zone(l.fields) * l.target;
    case RubbelKind.adventskalender:
      return stufe(l.grid.where((x) => x == 'Stern').length, adventAb);
    default:
      throw ArgumentError(l.sorte.kind);
  }
}
