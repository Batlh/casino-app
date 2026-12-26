part of 'lose_engine.dart';

// Block 3: Drei Tafeln, Mahjong-Blatt, Ziehungsmaschine, Meisterschütze, Eins zwei drei, Bilderrätsel.

/// Drei Tafeln: Treffer, die in der dritten Tafel (6 Zahlen) für den Gewinn nötig sind.
const tafelDreiAb = 4;

/// Ziehungsmaschine: Richtige je Spiel (5 Zahlen).
const maschineAb = 4;

/// Bilderrätsel: Bild und das Wort dazu.
const raetselWoerter = {
  'Klee': 'KLEE', 'Herz': 'HERZ', 'Ring': 'RING', 'Mond': 'MOND', 'Stern': 'STERN', 'Krone': 'KRONE', 'Glocke': 'GLOCKE', 'Fisch': 'FISCH',
  'Pilz': 'PILZ', 'Anker': 'ANKER', 'Sonne': 'SONNE', 'Ballon': 'BALLON', 'Geist': 'GEIST', 'Pokal': 'POKAL', 'Wolke': 'WOLKE', 'Zitrone': 'ZITRONE',
};

const _sorten3 = [
  RubbelSorte(
    id: 'dreitafeln',
    name: 'Drei Tafeln',
    price: 500,
    land: 'Taiwan',
    kind: RubbelKind.dreitafeln,
    rule: 'Deine 15 Zahlen zählen in allen drei Spielen gleichzeitig. Alle Gewinne zählen zusammen.',
    colors: [0xFF7F1D1D, 0xFFFACC15],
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
    id: 'mahjongblatt',
    name: 'Mahjong-Blatt',
    price: 300,
    land: 'Taiwan',
    kind: RubbelKind.mahjongblatt,
    rule: 'Hast du alle drei Steine eines Blatts gezogen, gewinnst du seinen Betrag. Gewinne zählen zusammen.',
    colors: [0xFF065F46, 0xFFA7F3D0],
    table: [
      LosPrize.weighted(300, 18000),
      LosPrize.weighted(600, 9000),
      LosPrize.weighted(1500, 2500),
      LosPrize.weighted(3000, 900),
      LosPrize.weighted(7500, 250),
      LosPrize.weighted(30000, 50),
      LosPrize.weighted(150000, 8),
    ],
  ),
  RubbelSorte(
    id: 'ziehungsmaschine',
    name: 'Ziehungsmaschine',
    price: 500,
    land: 'Taiwan',
    kind: RubbelKind.ziehungsmaschine,
    rule: '20 Kugeln gelten für alle sechs Spiele: Ab 4 Richtigen in einem Spiel gewinnst du seinen Betrag.',
    colors: [0xFF1E3A8A, 0xFFF59E0B],
    table: [
      LosPrize.weighted(500, 18000),
      LosPrize.weighted(1000, 9000),
      LosPrize.weighted(2500, 2500),
      LosPrize.weighted(5000, 900),
      LosPrize.weighted(12500, 250),
      LosPrize.weighted(50000, 50),
      LosPrize.weighted(250000, 8),
    ],
  ),
  RubbelSorte(
    id: 'meisterschuetze',
    name: 'Meisterschütze',
    price: 100,
    land: 'Japan',
    kind: RubbelKind.meisterschuetze,
    rule: 'Fünf Schützen: Ist der Pfeil gerade, trifft er und du gewinnst den Betrag. Geknickte Pfeile gehen daneben.',
    colors: [0xFF3F6212, 0xFFFDE68A],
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
    id: 'einszweidrei',
    name: 'Eins, zwei, drei',
    price: 100,
    land: 'Japan',
    kind: RubbelKind.einszweidrei,
    rule: 'Steht in einer Spalte von oben nach unten 1, 2, 3, gewinnst du ihren Betrag. Nur die richtige Folge zählt.',
    colors: [0xFF9D174D, 0xFFFBCFE8],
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
  RubbelSorte(
    id: 'bilderraetsel',
    name: 'Bilderrätsel',
    price: 200,
    land: 'Japan',
    kind: RubbelKind.bilderraetsel,
    rule: 'Ergeben die Buchstaben genau das Wort zum Bild, gewinnst du den Betrag der Zeile.',
    colors: [0xFF155E75, 0xFFFCD34D],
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
];

final Map<RubbelKind, _Bau> _bau3 = {
  RubbelKind.dreitafeln: (s, prize, rng) {
    while (true) {
      final win = _plaetze(s, prize, 5, rng, teile: 3);
      final z = _gemischt(40, rng);
      final calls = z.take(15).toList();
      List<int> neun() => _gemischt(40, rng);
      final l = RubbelLos(sorte: s, prize: prize, calls: calls..sort(), rows: _zeilen(s, 5, win, rng), card: [
        ...neun().take(9),
        ...neun().take(6),
        ...neun().take(6),
      ]);
      final t = weltTreffer(l);
      // Tafeln so lange neu mischen, bis genau die gewünschten gewinnen; Gewinnfelder gezielt mit eigenen Zahlen füllen
      final card = [...l.card];
      final eigen = [...calls]..shuffle(rng);
      if (win.containsKey(0) && !t.contains(0)) {
        final li = _aus(sternenLinien, rng);
        for (final (k, f) in li.indexed) {
          card[f] = eigen[k];
        }
      }
      for (var i = 1; i <= 3; i++) {
        if (win.containsKey(i)) {
          card[7 + i * 2] = eigen[i * 2 + 1];
          card[8 + i * 2] = eigen[i * 2 + 2];
        }
      }
      if (win.containsKey(4)) {
        for (var k = 0; k < tafelDreiAb; k++) {
          card[15 + k] = eigen[9 + k];
        }
        final c = card.sublist(15)..shuffle(rng);
        card.setAll(15, c);
      }
      if (card.sublist(0, 9).toSet().length < 9 || card.sublist(9, 15).toSet().length < 6 || card.sublist(15).toSet().length < 6) continue;
      final f = RubbelLos(sorte: s, prize: prize, calls: calls, rows: l.rows, card: card);
      final u = weltTreffer(f);
      if (u.length == win.length && u.every(win.containsKey)) return f;
    }
  },
  RubbelKind.mahjongblatt: (s, prize, rng) {
    final win = _plaetze(s, prize, 5, rng);
    final alle = [for (var i = 0; i < 27; i++) i];
    while (true) {
      final blatt = [for (var i = 0; i < 5; i++) (([...alle]..shuffle(rng)).take(3).toList()..sort())];
      final calls = _aufrufe(blatt, win.keys, alle, 10, rng);
      if (calls != null) return RubbelLos(sorte: s, prize: prize, card: [for (final b in blatt) ...b], calls: calls, rows: _zeilen(s, 5, win, rng));
    }
  },
  RubbelKind.ziehungsmaschine: (s, prize, rng) {
    final win = _plaetze(s, prize, 6, rng);
    final z = _gemischt(60, rng);
    final calls = z.take(20).toList(), rest = z.skip(20).toList();
    return RubbelLos(sorte: s, prize: prize, calls: [...calls]..sort(), rows: _zeilen(s, 6, win, rng), card: [
      for (var i = 0; i < 6; i++)
        ...() {
          final n = win.containsKey(i) ? maschineAb + (rng.nextInt(5) == 0 ? 1 : 0) : _aus(const [0, 1, 1, 2, 2, 3], rng);
          return [...(calls..shuffle(rng)).take(n), ...(rest..shuffle(rng)).take(5 - n)]..sort();
        }(),
    ]);
  },
  RubbelKind.meisterschuetze: (s, prize, rng) {
    final win = _plaetze(s, prize, 5, rng);
    return RubbelLos(sorte: s, prize: prize, rows: [
      for (final (i, r) in _zeilen(s, 5, win, rng).indexed) RubbelZeile(win.containsKey(i) ? 1 : 0, 0, r.amount),
    ]);
  },
  RubbelKind.einszweidrei: (s, prize, rng) {
    final win = _plaetze(s, prize, 5, rng);
    return RubbelLos(sorte: s, prize: prize, rows: _zeilen(s, 5, win, rng), card: [
      for (var i = 0; i < 5; i++)
        ...() {
          if (win.containsKey(i)) return const [1, 2, 3];
          while (true) {
            final v = [for (var k = 0; k < 3; k++) 1 + rng.nextInt(3)];
            if (v[0] != 1 || v[1] != 2 || v[2] != 3) return v;
          }
        }(),
    ]);
  },
  RubbelKind.bilderraetsel: (s, prize, rng) {
    final win = _plaetze(s, prize, 5, rng);
    final bilder = (raetselWoerter.keys.toList()..shuffle(rng)).take(5).toList();
    return RubbelLos(sorte: s, prize: prize, grid: bilder, rows: _zeilen(s, 5, win, rng), words: [
      for (var i = 0; i < 5; i++)
        () {
          final wort = raetselWoerter[bilder[i]]!;
          if (win.containsKey(i)) return wort;
          final b = wort.split('');
          for (var k = 1 + rng.nextInt(2); k > 0; k--) {
            b[rng.nextInt(b.length)] = 'ABDEGHIKLMNORSTU'[rng.nextInt(16)];
          }
          if (b.join() == wort) b[0] = b[0] == 'X' ? 'Y' : 'X';
          return b.join();
        }(),
    ]);
  },
};

final Map<RubbelKind, List<int> Function(RubbelLos)> _treffer3 = {
  RubbelKind.dreitafeln: (l) {
    bool an(int i) => l.calls.contains(l.card[i]);
    return [
      if (sternenLinien.any((li) => li.every(an))) 0,
      for (var i = 1; i <= 3; i++) if (an(7 + i * 2) && an(8 + i * 2)) i,
      if (_wo(6, (i) => an(15 + i)).length >= tafelDreiAb) 4,
    ];
  },
  RubbelKind.mahjongblatt: (l) => _wo(5, (i) => l.card.skip(i * 3).take(3).every(l.calls.contains)),
  RubbelKind.ziehungsmaschine: (l) => _wo(6, (i) => l.card.skip(i * 5).take(5).where(l.calls.contains).length >= maschineAb),
  RubbelKind.meisterschuetze: (l) => _wo(5, (i) => l.rows[i].a == 1),
  RubbelKind.einszweidrei: (l) => _wo(5, (i) => l.card[i * 3] == 1 && l.card[i * 3 + 1] == 2 && l.card[i * 3 + 2] == 3),
  RubbelKind.bilderraetsel: (l) => _wo(5, (i) => raetselWoerter[l.grid[i]] == l.words[i]),
};

final Map<RubbelKind, int Function(RubbelLos)> _wert3 = {};
