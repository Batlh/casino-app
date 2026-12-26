part of 'lose_engine.dart';

// Sorten nach Spielideen von Rubbellosen aus aller Welt (Dez. 2026). Übernommen ist nur die Idee der Spielregel;
// Namen, Bilder, Preise und Gewinntabellen sind eigene.

/// Farbrouten: Wege, Zahlen je Weg und aufgedeckte Glückszahlen.
const farbWege = 5;

/// Symbole, die auf dem Tresor liegen können.
const tresorSymbole = [
  'Kirsche', 'Zitrone', 'Glocke', 'Hufeisen', 'Sieben', 'Krone', 'Diamant', 'Goldbarren', 'Spitzhacke', 'Laterne', 'Stern', 'Mond', 'Wolke', 'Ring',
];

/// Bilder für die Bildertafel (24 Stück, 16 davon auf der Tafel).
const tafelBilder = [
  'Kirsche', 'Zitrone', 'Glocke', 'Hufeisen', 'Krone', 'Diamant', 'Laterne', 'Stern', 'Mond', 'Wolke', 'Ring', 'Goldbarren',
  'Herz', 'Klee', 'Sonne', 'Fisch', 'Pilz', 'Anker', 'Pokal', 'Ballon', 'Schlüssel', 'Geist', 'Rad', 'Spitzhacke',
];

/// Rezepte mit je drei Zutaten.
const rezepte = [
  ('Pfannkuchen', ['Mehl', 'Milch', 'Ei']),
  ('Tomatensuppe', ['Tomate', 'Zwiebel', 'Sahne']),
  ('Obstsalat', ['Apfel', 'Banane', 'Orange']),
  ('Käsebrot', ['Brot', 'Butter', 'Käse']),
  ('Apfelkuchen', ['Apfel', 'Mehl', 'Zucker']),
  ('Kartoffelpuffer', ['Kartoffel', 'Zwiebel', 'Ei']),
  ('Milchreis', ['Reis', 'Milch', 'Zimt']),
  ('Pilzpfanne', ['Pilze', 'Sahne', 'Butter']),
  ('Karamell', ['Zucker', 'Sahne', 'Salz']),
  ('Bananenshake', ['Banane', 'Milch', 'Honig']),
];

/// Pferderennen: Länge der Bahn je Pferd und Zahl der aufgedeckten Startnummern.
const pferdBahn = [3, 3, 4, 4, 5, 5];
const pferdZuege = 15;

/// Schatzkarte: Figuren als Felder (Zeile, Spalte) ab der linken oberen Ecke, auf einer Karte mit 6 × 6 Feldern.
const kartenSeite = 6;
const schatzFiguren = [
  ('Truhe', [(0, 0), (0, 1)]),
  ('Boot', [(0, 0), (0, 1), (0, 2)]),
  ('Palme', [(0, 0), (1, 0), (2, 0)]),
  ('Insel', [(0, 0), (0, 1), (1, 0), (1, 1)]),
  ('Schlange', [(0, 0), (1, 0), (1, 1), (2, 1)]),
];

/// Bingo-Figuren: Felder der Karte (5 × 5, zeilenweise, Mitte frei).
const bingoEcken = [0, 4, 20, 24];
const bingoX = [0, 4, 6, 8, 12, 16, 18, 20, 24];
final bingoLinien = [
  for (var i = 0; i < 5; i++) [for (var k = 0; k < 5; k++) i * 5 + k],
  for (var i = 0; i < 5; i++) [for (var k = 0; k < 5; k++) k * 5 + i],
];

/// Dreieckslos: Felder von oben nach unten (1, 2 und 3 in einer Zeile), die drei Seiten.
const dreieckSeiten = [
  [0, 1, 3], [0, 2, 5], [3, 4, 5],
];

/// Mindestzahl für die kleinste Gewinnstufe.
const pokalAb = 2, siebenAb = 4, golfAb = 5, ballonAb = 40, viererAb = 1;

/// Sammelkalender: so oft muss Symbol i (Reihenfolge wie [kalenderSymbole]) vorkommen.
const kalenderSymbole = ['Glocke', 'Klee', 'Herz', 'Sonne', 'Hufeisen', 'Stern', 'Krone'];
const kalenderZiel = [3, 4, 5, 5, 6, 7, 8];

/// Kugelfall: Fächer unter vier Stiftreihen; der Weg einer Kugel sind vier Bits (1 = rechts), das Fach ist deren Anzahl.
const kugelFaecher = 5;
int kugelFach(int weg) => [for (var i = 0; i < 4; i++) weg >> i & 1].fold(0, (a, b) => a + b);

/// Wunschzahl: Faktor je Anzahl in einer Zeile.
const wunschFaktor = {2: 1, 3: 2, 4: 5};

/// Viererreihen: Reihen und Spalten im 6 × 6-Feld, in denen vier Treffer nebeneinander liegen (Felder je Reihe).
List<List<int>> viererTreffer(bool Function(int) getroffen) => [
      for (var l = 0; l < 12; l++)
        for (final felder in [
          [for (var k = 0; k < 6; k++) l < 6 ? l * 6 + k : k * 6 + l - 6],
        ])
          for (final ab in [0, 1, 2].where((a) => felder.skip(a).take(4).every(getroffen)).take(1)) felder.sublist(ab, ab + 4),
    ];

/// Karte beim Pokertisch: 0 bis 51.
PlayingCard pokerKarte(int i) => PlayingCard(2 + i % 13, Suit.values[i ~/ 13]);
(HandValue, HandValue) pokerHaende(RubbelLos l) {
  final k = [for (final i in l.card) pokerKarte(i)];
  return (bestHand([k[0], k[1], ...k.skip(4)]), bestHand([k[2], k[3], ...k.skip(4)]));
}

/// Wege im Geisterlabyrinth (5 × 5), je Startfeld bis zum Geist.
const labyrinthStart = [0, 10, 20];
List<int> geisterWeg(List<String> g, int start) {
  final weg = [start];
  while (true) {
    final d = pfadSchritte[g[weg.last]];
    if (d == null) return weg;
    final r = weg.last ~/ 5 + d.$1, c = weg.last % 5 + d.$2;
    if (r < 0 || r > 4 || c < 0 || c > 4 || weg.contains(r * 5 + c)) return weg;
    weg.add(r * 5 + c);
  }
}

const _weltSorten = [
  RubbelSorte(
    id: 'farbrouten',
    name: 'Farbrouten',
    price: 200,
    land: 'Deutschland',
    kind: RubbelKind.farbrouten,
    rule: 'Fünf farbige Wege: Triffst du alle vier Zahlen eines Weges, gewinnst du seinen Betrag. Gewinne zählen zusammen.',
    colors: [0xFF1B4965, 0xFFF4A259],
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
    id: 'hochdruck',
    name: 'Hochdruck',
    price: 100,
    land: 'Deutschland',
    kind: RubbelKind.hochdruck,
    rule: '3 gleiche Beträge gewinnen den Betrag, 2 gleiche und ein Joker das Doppelte. 3 × Freilos gibt den Lospreis zurück.',
    colors: [0xFF4A148C, 0xFFFFB300],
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
    id: 'pokalleiter',
    name: 'Pokalleiter',
    price: 50,
    land: 'Deutschland',
    kind: RubbelKind.pokalleiter,
    rule: 'Zähl die Pokale: Ab 2 Pokalen gewinnst du, jeder weitere bringt eine Stufe mehr.',
    colors: [0xFF0D47A1, 0xFFFFCA28],
    table: [
      LosPrize.weighted(50, 19000),
      LosPrize.weighted(100, 9000),
      LosPrize.weighted(250, 3000),
      LosPrize.weighted(1000, 700),
      LosPrize.weighted(25000, 14),
    ],
  ),
  RubbelSorte(
    id: 'segmentrad',
    name: 'Segmentrad',
    price: 100,
    land: 'Frankreich',
    kind: RubbelKind.segmentrad,
    rule: '3 gleiche Symbole in einem Tortenstück gewinnen seinen Betrag, mal dem Faktor in der Mitte.',
    colors: [0xFF880E4F, 0xFFF48FB1],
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
    id: 'wunschzahl',
    name: 'Wunschzahl',
    price: 200,
    land: 'Frankreich',
    kind: RubbelKind.wunschzahl,
    rule: 'Steht deine Wunschzahl 2-mal in einer Zeile, gewinnst du den Betrag, 3-mal das Doppelte, 4-mal das Fünffache.',
    colors: [0xFF004D40, 0xFF4DB6AC],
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
    id: 'grossesrad',
    name: 'Großes Rad',
    price: 300,
    land: 'Frankreich',
    kind: RubbelKind.grossesrad,
    rule: 'Findest du 3 Räder, dreht sich das Glücksrad: Du gewinnst den Betrag, bei dem es stehen bleibt.',
    colors: [0xFF4E1A3D, 0xFFFF8A65],
    table: [
      LosPrize.weighted(300, 17000),
      LosPrize.weighted(600, 8500),
      LosPrize.weighted(1500, 3000),
      LosPrize.weighted(3000, 1000),
      LosPrize.weighted(15000, 150),
      LosPrize.weighted(60000, 20),
      LosPrize.weighted(600000, 2),
    ],
  ),
  RubbelSorte(
    id: 'zeilensumme',
    name: 'Zeilensumme',
    price: 200,
    land: 'Luxemburg',
    kind: RubbelKind.zeilensumme,
    rule: 'Ergeben die drei Zahlen einer Zeile zusammen 7, 11 oder 21, gewinnst du ihren Betrag. Gewinne zählen zusammen.',
    colors: [0xFF263238, 0xFFEF5350],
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
    id: 'tresorknacker',
    name: 'Tresorknacker',
    price: 300,
    land: 'Luxemburg',
    kind: RubbelKind.tresorknacker,
    rule: 'Hast du alle drei Symbole eines Tresorfachs, gewinnst du seinen Betrag. Gewinne zählen zusammen.',
    colors: [0xFF37474F, 0xFF90A4AE],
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
    id: 'sammelkalender',
    name: 'Sammelkalender',
    price: 250,
    land: 'Belgien',
    kind: RubbelKind.sammelkalender,
    rule: '31 Türchen: Findest du ein Symbol so oft, wie oben steht, gewinnst du seinen Betrag. Wolken zählen nichts.',
    colors: [0xFF1A237E, 0xFFE57373],
    table: [
      LosPrize.weighted(250, 18000),
      LosPrize.weighted(500, 9000),
      LosPrize.weighted(1250, 2500),
      LosPrize.weighted(2500, 900),
      LosPrize.weighted(6250, 250),
      LosPrize.weighted(25000, 50),
      LosPrize.weighted(125000, 8),
    ],
  ),
  RubbelSorte(
    id: 'siebenjagd',
    name: 'Siebenjagd',
    price: 100,
    land: 'Niederlande',
    kind: RubbelKind.siebenjagd,
    rule: 'Zähl alle Siebenen: Ab 4 gewinnst du, jede weitere bringt eine Stufe mehr.',
    colors: [0xFFBF360C, 0xFFFFB74D],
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
    id: 'pferderennen',
    name: 'Pferderennen',
    price: 250,
    land: 'Schweiz',
    kind: RubbelKind.pferderennen,
    rule: 'Jede Startnummer rückt ihr Pferd ein Feld vor. Kommt ein Pferd ins Ziel, gewinnst du seinen Betrag.',
    colors: [0xFF2E4F1F, 0xFFA5D46A],
    table: [
      LosPrize.weighted(250, 17500),
      LosPrize.weighted(500, 8500),
      LosPrize.weighted(750, 3800),
      LosPrize.weighted(2000, 1000),
      LosPrize.weighted(5000, 260),
      LosPrize.weighted(25000, 45),
      LosPrize.weighted(250000, 5),
    ],
  ),
  RubbelSorte(
    id: 'schatzkarte',
    name: 'Schatzkarte',
    price: 250,
    land: 'Schweiz',
    kind: RubbelKind.schatzkarte,
    rule: 'Decke Koordinaten auf. Sind alle Felder einer Figur getroffen, gewinnst du ihren Betrag. Gewinne zählen zusammen.',
    colors: [0xFF4E342E, 0xFFD7B98E],
    table: [
      LosPrize.weighted(250, 18000),
      LosPrize.weighted(500, 8000),
      LosPrize.weighted(1000, 3000),
      LosPrize.weighted(2500, 900),
      LosPrize.weighted(7500, 200),
      LosPrize.weighted(25000, 40),
      LosPrize.weighted(250000, 6),
    ],
  ),
  RubbelSorte(
    id: 'bingofiguren',
    name: 'Bingo-Figuren',
    price: 350,
    land: 'Schweiz',
    kind: RubbelKind.bingofiguren,
    rule: 'Eine volle Reihe oder Spalte, alle vier Ecken oder das ganze X gewinnen. Nur die höchste Figur zählt.',
    colors: [0xFF311B92, 0xFF4FC3F7],
    table: [
      LosPrize.weighted(350, 17000),
      LosPrize.weighted(700, 8500),
      LosPrize.weighted(1750, 3000),
      LosPrize.weighted(3500, 1000),
      LosPrize.weighted(17500, 150),
      LosPrize.weighted(70000, 20),
      LosPrize.weighted(700000, 2),
    ],
  ),
  RubbelSorte(
    id: 'muenzsumme',
    name: 'Münzsumme',
    price: 150,
    land: 'Italien',
    kind: RubbelKind.muenzsumme,
    rule: 'Sind die sechs Münzen zusammen mehr als 100 wert, gewinnst du den Losgewinn.',
    colors: [0xFF5D4037, 0xFFFFD54F],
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
    id: 'puzzlebild',
    name: 'Puzzlebild',
    price: 200,
    land: 'Italien',
    kind: RubbelKind.puzzlebild,
    rule: 'Jede Zahl öffnet ein Puzzleteil. Ein fertiges Bild gewinnt seinen Betrag. Gewinne zählen zusammen.',
    colors: [0xFF01579B, 0xFF81D4FA],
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
    id: 'schluesselkammer',
    name: 'Schlüsselkammer',
    price: 500,
    land: 'Spanien',
    kind: RubbelKind.schluesselkammer,
    rule: '3 gleiche Symbole in einer Spalte gewinnen ihren Betrag. Spalte 4 zählt ab einem Schlüssel, Spalte 5 ab zwei.',
    colors: [0xFF3E2723, 0xFFFFB300],
    table: [
      LosPrize.weighted(500, 17000),
      LosPrize.weighted(1000, 8500),
      LosPrize.weighted(2500, 3000),
      LosPrize.weighted(5000, 1000),
      LosPrize.weighted(25000, 150),
      LosPrize.weighted(100000, 20),
      LosPrize.weighted(1000000, 2),
    ],
  ),
  RubbelSorte(
    id: 'kugelfall',
    name: 'Kugelfall',
    price: 250,
    land: 'Spanien',
    kind: RubbelKind.kugelfall,
    rule: 'Sieben Kugeln fallen durch die Stifte. Landen 3 im selben Fach, gewinnst du seinen Betrag.',
    colors: [0xFF0F2027, 0xFF26A69A],
    table: [
      LosPrize.weighted(250, 18000),
      LosPrize.weighted(500, 9000),
      LosPrize.weighted(1250, 2500),
      LosPrize.weighted(2500, 900),
      LosPrize.weighted(6250, 250),
      LosPrize.weighted(25000, 50),
      LosPrize.weighted(125000, 8),
    ],
  ),
  RubbelSorte(
    id: 'preistoepfe',
    name: 'Preistöpfe',
    price: 150,
    land: 'Spanien',
    kind: RubbelKind.preistoepfe,
    rule: 'Jeder Topf hat zwei Zahlen. Steht eine davon bei den Gewinnzahlen, gewinnst du den Topf. Gewinne zählen zusammen.',
    colors: [0xFF6A1B1A, 0xFFFF7043],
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
    id: 'rezeptbuch',
    name: 'Rezeptbuch',
    price: 200,
    land: 'Tschechien',
    kind: RubbelKind.rezeptbuch,
    rule: 'Hast du alle drei Zutaten eines Rezepts, gewinnst du seinen Betrag. Gewinne zählen zusammen.',
    colors: [0xFF558B2F, 0xFFFFF176],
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
    id: 'koordinatenfund',
    name: 'Koordinatenfund',
    price: 300,
    land: 'Bulgarien',
    kind: RubbelKind.koordinatenfund,
    rule: 'Nur die Felder deiner elf Koordinaten zählen. 3 gleiche Symbole darin gewinnen den Betrag aus der Liste.',
    colors: [0xFF00363A, 0xFFC0CA33],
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
    id: 'bildertafel',
    name: 'Bildertafel',
    price: 200,
    land: 'USA',
    kind: RubbelKind.bildertafel,
    rule: 'Hak die gerufenen Bilder auf der Tafel ab. Jede volle Reihe oder Spalte gewinnt ihren Betrag.',
    colors: [0xFFB23A48, 0xFFFCB97D],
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
    id: 'geisterlabyrinth',
    name: 'Geisterlabyrinth',
    price: 300,
    land: 'USA',
    kind: RubbelKind.geisterlabyrinth,
    rule: 'Drei Wege, immer den Pfeilen nach: Jede Münze auf dem Weg gehört dir, beim Geist ist Schluss.',
    colors: [0xFF12002F, 0xFF7C4DFF],
    table: [
      LosPrize.weighted(300, 17500),
      LosPrize.weighted(600, 8500),
      LosPrize.weighted(900, 3800),
      LosPrize.weighted(2400, 1000),
      LosPrize.weighted(6000, 260),
      LosPrize.weighted(30000, 45),
      LosPrize.weighted(300000, 5),
    ],
  ),
  RubbelSorte(
    id: 'pokertisch',
    name: 'Pokertisch',
    price: 500,
    land: 'USA',
    kind: RubbelKind.pokertisch,
    rule: 'Zwei Karten für dich, zwei für den Gegner, fünf für beide. Ist deine Hand besser, gewinnst du den Losgewinn.',
    colors: [0xFF0B3D20, 0xFF66BB6A],
    table: [
      LosPrize.weighted(500, 17000),
      LosPrize.weighted(1000, 8500),
      LosPrize.weighted(2500, 3000),
      LosPrize.weighted(5000, 1000),
      LosPrize.weighted(25000, 150),
      LosPrize.weighted(100000, 20),
      LosPrize.weighted(1000000, 2),
    ],
  ),
  RubbelSorte(
    id: 'lospaeckchen',
    name: 'Lospäckchen',
    price: 1000,
    land: 'Kanada',
    kind: RubbelKind.lospaeckchen,
    rule: 'Neun kleine Lose in einem Päckchen: 3 gleiche Symbole auf einem Los gewinnen seinen Betrag. Alles zählt zusammen.',
    colors: [0xFFB71C1C, 0xFF81C784],
    table: [
      LosPrize.weighted(1000, 17500),
      LosPrize.weighted(2000, 8500),
      LosPrize.weighted(3000, 3800),
      LosPrize.weighted(8000, 1000),
      LosPrize.weighted(20000, 260),
      LosPrize.weighted(100000, 45),
      LosPrize.weighted(1000000, 5),
    ],
  ),
  RubbelSorte(
    id: 'dreieckslos',
    name: 'Dreieckslos',
    price: 100,
    land: 'Japan',
    kind: RubbelKind.dreieckslos,
    rule: '3 gleiche Symbole auf einer Seite des Dreiecks gewinnen den Losgewinn.',
    colors: [0xFFAD1457, 0xFFFFCDD2],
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
    id: 'ballonjagd',
    name: 'Ballonjagd',
    price: 100,
    land: 'Taiwan',
    kind: RubbelKind.ballonjagd,
    rule: 'Zähl die Punkte aller Ballons zusammen. Ab 40 Punkten gewinnst du, alle 10 Punkte eine Stufe mehr.',
    colors: [0xFF0277BD, 0xFFF06292],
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
    id: 'viererreihen',
    name: 'Viererreihen',
    price: 150,
    land: 'Südafrika',
    kind: RubbelKind.viererreihen,
    rule: 'Vier Treffer nebeneinander machen eine der 12 Reihen und Spalten voll. Je mehr davon, desto höher der Gewinn.',
    colors: [0xFF1B5E20, 0xFFFBC02D],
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
    id: 'golfrunde',
    name: 'Golfrunde',
    price: 100,
    land: 'Australien',
    kind: RubbelKind.golfrunde,
    rule: 'Neun Löcher: Ab 5 Löchern mit höchstens so vielen Schlägen wie Par gewinnst du, jedes weitere eine Stufe mehr.',
    colors: [0xFF33691E, 0xFFB2DFDB],
    table: [
      LosPrize.weighted(100, 19000),
      LosPrize.weighted(200, 9000),
      LosPrize.weighted(500, 3000),
      LosPrize.weighted(2000, 700),
      LosPrize.weighted(50000, 14),
    ],
  ),
];

/// Verteilt den Gewinn auf höchstens [teile] von [n] Plätzen: Platz → Betrag.
Map<int, int> _plaetze(RubbelSorte s, int prize, int n, Random rng, {int teile = 2}) {
  if (prize == 0) return {};
  final parts = _splitPrize(s, prize, teile, rng);
  final slots = [for (var i = 0; i < n; i++) i]..shuffle(rng);
  return {for (var i = 0; i < parts.length; i++) slots[i]: parts[i]};
}

/// Zieht [n] verschiedene Werte aus [vorrat], sodass genau die Gruppen [gewinnt] vollständig sind. Null, wenn es nicht aufgeht.
List<int>? _aufrufe(List<List<int>> gruppen, Iterable<int> gewinnt, List<int> vorrat, int n, Random rng) {
  final set = {for (final g in gewinnt) ...gruppen[g]};
  bool ok() {
    for (var i = 0; i < gruppen.length; i++) {
      if (!gewinnt.contains(i) && gruppen[i].every(set.contains)) return false;
    }
    return true;
  }

  if (set.length > n || !ok()) return null;
  for (final v in [...vorrat]..shuffle(rng)) {
    if (set.length == n) break;
    if (set.contains(v)) continue;
    set.add(v);
    if (!ok()) set.remove(v);
  }
  return set.length == n ? (set.toList()..shuffle(rng)) : null;
}

/// Drei Symbole, die nicht alle gleich sind; mit [gleich] drei gleiche.
List<String> _dreier(List<String> pool, bool gleich, Random rng) {
  if (gleich) return List.filled(3, pool[rng.nextInt(pool.length)]);
  while (true) {
    final v = [for (var i = 0; i < 3; i++) pool[rng.nextInt(pool.length)]];
    if (v.toSet().length > 1) return v;
  }
}

RubbelLos _makeWelt(RubbelSorte s, int prize, Random rng, int wunsch) {
  final amounts = s.table.map((p) => p.amount).toList();
  final stufe = amounts.indexOf(prize);
  List<int> zahlen(int bis) => [for (var i = 1; i <= bis; i++) i]..shuffle(rng);
  List<RubbelZeile> zeilen(int n, Map<int, int> win) => [for (var i = 0; i < n; i++) RubbelZeile(0, 0, win[i] ?? _printedAmount(s, rng))];
  final losgewinn = prize > 0 ? prize : _printedAmount(s, rng);
  switch (s.kind) {
    case RubbelKind.farbrouten:
      final win = _plaetze(s, prize, farbWege, rng);
      while (true) {
        final card = zahlen(60).take(farbWege * 4).toList();
        final calls = _aufrufe([for (var i = 0; i < farbWege; i++) card.sublist(i * 4, i * 4 + 4)], win.keys, zahlen(60), 21, rng);
        if (calls != null) return RubbelLos(sorte: s, prize: prize, card: card, calls: calls..sort(), rows: zeilen(farbWege, win));
      }
    case RubbelKind.hochdruck:
      final mitJoker = prize.isEven && amounts.contains(prize ~/ 2) && rng.nextBool();
      final List<int> werte;
      var joker = false;
      if (prize > 0 && mitJoker) {
        joker = true;
        final rest = [...amounts]
          ..remove(prize ~/ 2)
          ..shuffle(rng);
        werte = [prize ~/ 2, prize ~/ 2, ...rest.take(3)];
      } else if (prize == 0 && rng.nextInt(3) == 0) {
        joker = true;
        werte = ([...amounts]..shuffle(rng)).take(5).toList();
      } else {
        werte = _dreiZone(amounts, prize > 0 ? prize : null, 6, rng);
      }
      return RubbelLos(sorte: s, prize: prize, fields: [
        if (joker) RubbelFeld(symbol: 'Joker', winning: prize > 0),
        for (final v in werte) RubbelFeld(amount: v, winning: prize > 0 && v == (joker ? prize ~/ 2 : prize)),
      ]..shuffle(rng));
    case RubbelKind.pokalleiter:
      final n = prize > 0 ? pokalAb + stufe : rng.nextInt(pokalAb);
      return RubbelLos(sorte: s, prize: prize, grid: [
        for (var i = 0; i < n; i++) 'Pokal',
        for (var i = n; i < 6; i++) const ['Glocke', 'Hufeisen', 'Klee', 'Ring', 'Laterne'][rng.nextInt(5)],
      ]..shuffle(rng));
    case RubbelKind.segmentrad:
      final f = prize > 0 ? [for (final f in [1, 1, 2, 3, 5]) if (prize % f == 0 && amounts.contains(prize ~/ f)) f] : [1, 1, 2, 3, 5];
      final faktor = f[rng.nextInt(f.length)];
      final win = _plaetze(s, prize ~/ faktor, 6, rng);
      return RubbelLos(
        sorte: s,
        prize: prize,
        target: faktor,
        rows: _zeilen(s, 6, win, rng, bis: s.topPrize ~/ faktor),
        grid: [for (var i = 0; i < 6; i++) ..._dreier(pullSymbole, win.containsKey(i), rng)],
      );
    case RubbelKind.wunschzahl:
      final opts = [for (final e in wunschFaktor.entries) if (prize % e.value == 0 && amounts.contains(prize ~/ e.value) && prize ~/ e.value * 5 <= s.topPrize) e];
      final hit = prize > 0 ? rng.nextInt(5) : -1;
      final o = prize > 0 ? opts[rng.nextInt(opts.length)] : null;
      final andere = [for (var i = 1; i <= 9; i++) if (i != wunsch) i];
      return RubbelLos(
        sorte: s,
        prize: prize,
        target: wunsch,
        rows: _zeilen(s, 5, {if (o != null) hit: prize ~/ o.value}, rng, bis: s.topPrize ~/ 5),
        card: [
          for (var i = 0; i < 5; i++)
            ...() {
              final n = i == hit ? o!.key : rng.nextInt(2);
              return [for (var k = 0; k < 4; k++) k < n ? wunsch : andere[rng.nextInt(8)]]..shuffle(rng);
            }(),
        ],
      );
    case RubbelKind.grossesrad:
      final n = prize > 0 ? 3 : rng.nextInt(3);
      return RubbelLos(sorte: s, prize: prize, target: prize > 0 ? stufe : rng.nextInt(amounts.length), grid: [
        for (var i = 0; i < n; i++) 'Rad',
        for (var i = n; i < 6; i++) const ['Kirsche', 'Glocke', 'Zitrone', 'Stern', 'Krone'][rng.nextInt(5)],
      ]..shuffle(rng));
    case RubbelKind.zeilensumme:
      final win = _plaetze(s, prize, 6, rng, teile: 3);
      return RubbelLos(sorte: s, prize: prize, rows: zeilen(6, win), card: [
        for (var i = 0; i < 6; i++)
          ...() {
            while (true) {
              final z = [for (var k = 0; k < 3; k++) 1 + rng.nextInt(9)];
              if (const [7, 11, 21].contains(z[0] + z[1] + z[2]) == win.containsKey(i)) return z;
            }
          }(),
      ]);
    case RubbelKind.tresorknacker:
      final win = _plaetze(s, prize, 5, rng);
      final alle = [for (var i = 0; i < tresorSymbole.length; i++) i];
      while (true) {
        final fach = [for (var i = 0; i < 5; i++) ([...alle]..shuffle(rng)).take(3).toList()];
        final calls = _aufrufe(fach, win.keys, alle, 7, rng);
        if (calls == null) continue;
        return RubbelLos(
          sorte: s,
          prize: prize,
          rows: zeilen(5, win),
          grid: [for (final f in fach) for (final i in f) tresorSymbole[i]],
          letters: [for (final i in calls) tresorSymbole[i]],
        );
      }
    case RubbelKind.sammelkalender:
      final n = [for (var i = 0; i < 7; i++) i == stufe ? kalenderZiel[i] : 0];
      final g = [for (var i = 0; i < 7; i++) for (var k = 0; k < n[i]; k++) kalenderSymbole[i]];
      while (g.length < 31) {
        final i = rng.nextInt(9);
        if (i < 7 && i != stufe && n[i] < kalenderZiel[i] - 1) {
          n[i]++;
          g.add(kalenderSymbole[i]);
        } else if (i >= 7) {
          g.add('Wolke');
        }
      }
      return RubbelLos(sorte: s, prize: prize, grid: g..shuffle(rng));
    case RubbelKind.siebenjagd:
      final n = prize > 0 ? siebenAb + stufe : rng.nextInt(siebenAb);
      return RubbelLos(sorte: s, prize: prize, card: [
        for (var i = 0; i < n; i++) 7,
        for (var i = n; i < 30; i++) const [0, 1, 2, 3, 4, 5, 6, 8, 9][rng.nextInt(9)],
      ]..shuffle(rng));
    case RubbelKind.pferderennen:
      final win = _plaetze(s, prize, 6, rng);
      final n = [for (var i = 0; i < 6; i++) win.containsKey(i) ? pferdBahn[i] : 0];
      var rest = pferdZuege - n.fold(0, (a, b) => a + b);
      while (rest > 0) {
        final i = rng.nextInt(6);
        if (win.containsKey(i) || n[i] == pferdBahn[i] - 1) continue;
        n[i]++;
        rest--;
      }
      return RubbelLos(
        sorte: s,
        prize: prize,
        rows: zeilen(6, win),
        calls: [for (var i = 0; i < 6; i++) for (var k = 0; k < n[i]; k++) i + 1]..shuffle(rng),
      );
    case RubbelKind.schatzkarte:
      final win = _plaetze(s, prize, schatzFiguren.length, rng);
      while (true) {
        final card = List.filled(kartenSeite * kartenSeite, -1);
        final gruppen = <List<int>>[];
        for (final (i, f) in schatzFiguren.indexed) {
          for (var t = 0; t < 40; t++) {
            final r = rng.nextInt(kartenSeite), c = rng.nextInt(kartenSeite);
            final z = [for (final d in f.$2) (r + d.$1, c + d.$2)];
            if (z.any((p) => p.$1 >= kartenSeite || p.$2 >= kartenSeite || card[p.$1 * kartenSeite + p.$2] >= 0)) continue;
            gruppen.add([for (final p in z) p.$1 * kartenSeite + p.$2]);
            for (final k in gruppen.last) {
              card[k] = i;
            }
            break;
          }
          if (gruppen.length != i + 1) break;
        }
        if (gruppen.length != schatzFiguren.length) continue;
        final calls = _aufrufe(gruppen, win.keys, [for (var i = 0; i < card.length; i++) i], 14, rng);
        if (calls != null) return RubbelLos(sorte: s, prize: prize, card: card, calls: calls, rows: zeilen(schatzFiguren.length, win));
      }
    case RubbelKind.bingofiguren:
      final fig = prize > 0 ? rng.nextInt(3) : -1;
      while (true) {
        final spalten = [for (var c = 0; c < 5; c++) ([for (var i = 1; i <= 15; i++) c * 15 + i]..shuffle(rng)).take(5).toList()];
        final card = [for (var i = 0; i < 25; i++) i == 12 ? 0 : spalten[i % 5][i ~/ 5]];
        final felder = fig == 0 ? bingoLinien[rng.nextInt(10)] : fig == 1 ? bingoEcken : fig == 2 ? bingoX : const <int>[];
        final calls = {for (final f in felder) if (f != 12) card[f]};
        calls.addAll(zahlen(75).where((z) => !calls.contains(z)).take(24 - calls.length));
        // Beträge steigen von der Linie über die Ecken zum X
        final b = [_printedAmount(s, rng), _printedAmount(s, rng), _printedAmount(s, rng)]..sort();
        if (fig >= 0) {
          b[fig] = prize;
          for (var k = 0; k < fig; k++) {
            b[k] = min(b[k], prize);
          }
          for (var k = fig + 1; k < 3; k++) {
            b[k] = max(b[k], prize);
          }
        }
        final l = RubbelLos(sorte: s, prize: prize, card: card, calls: calls.toList()..sort(), rows: [for (final x in b) RubbelZeile(0, 0, x)]);
        if (_evaluateWelt(l) == prize) return l;
      }
    case RubbelKind.muenzsumme:
      while (true) {
        final m = [for (var i = 0; i < 6; i++) const [5, 10, 10, 15, 20, 25, 30, 50][rng.nextInt(8)]];
        if ((m.fold(0, (a, b) => a + b) > 100) == prize > 0) return RubbelLos(sorte: s, prize: prize, card: m, value: losgewinn);
      }
    case RubbelKind.puzzlebild:
      final win = _plaetze(s, prize, 4, rng);
      final bilder = ([...tafelBilder]..shuffle(rng)).take(4).toList();
      while (true) {
        final card = zahlen(40).take(24).toList();
        final calls = _aufrufe([for (var i = 0; i < 4; i++) card.sublist(i * 6, i * 6 + 6)], win.keys, zahlen(40), 16, rng);
        if (calls != null) return RubbelLos(sorte: s, prize: prize, card: card, calls: calls..sort(), grid: bilder, rows: zeilen(4, win));
      }
    case RubbelKind.schluesselkammer:
      final win = _plaetze(s, prize, 5, rng);
      final noetig = win.containsKey(4) ? 2 : win.containsKey(3) ? 1 : 0;
      final n = noetig + rng.nextInt(3 - noetig);
      return RubbelLos(
        sorte: s,
        prize: prize,
        rows: zeilen(5, win),
        grid: [for (var i = 0; i < 5; i++) ..._dreier(pullSymbole, win.containsKey(i), rng)],
        calls: [for (var i = 0; i < 3; i++) i < n ? 1 : 0]..shuffle(rng),
      );
    case RubbelKind.kugelfall:
      final ziel = prize > 0 ? rng.nextInt(kugelFaecher) : -1;
      final n = List.filled(kugelFaecher, 0);
      final wege = <int>[];
      while (wege.length < 7) {
        final weg = rng.nextInt(16);
        final f = ziel >= 0 && wege.length < 3 ? ziel : kugelFach(weg);
        if (n[f] >= (f == ziel ? 3 : 2)) {
          // Randfächer trifft der Zufall selten: gleichmäßig nachziehen, damit immer sieben Kugeln Platz finden
          final frei = [for (var i = 0; i < kugelFaecher; i++) if (i != ziel && n[i] < 2) i];
          final x = frei[rng.nextInt(frei.length)];
          n[x]++;
          wege.add(_kugelWeg(x, rng));
          continue;
        }
        n[f]++;
        wege.add(_kugelWeg(f, rng));
      }
      return RubbelLos(sorte: s, prize: prize, calls: wege..shuffle(rng), rows: zeilen(kugelFaecher, {if (prize > 0) ziel: prize}));
    case RubbelKind.preistoepfe:
      final win = _plaetze(s, prize, 3, rng);
      final z = zahlen(50);
      final gz = z.take(5).toList();
      final rest = z.skip(5).toList();
      final treffer = [...gz]..shuffle(rng);
      return RubbelLos(sorte: s, prize: prize, winningNumbers: gz, rows: [
        for (var i = 0; i < 3; i++)
          () {
            var a = rest.removeLast(), b = rest.removeLast();
            if (win.containsKey(i)) {
              if (rng.nextBool()) {
                a = treffer.removeLast();
              } else {
                b = treffer.removeLast();
              }
            }
            return RubbelZeile(a, b, win[i] ?? _printedAmount(s, rng));
          }(),
      ]);
    case RubbelKind.rezeptbuch:
      final win = _plaetze(s, prize, 5, rng);
      final alle = {for (final r in rezepte) ...r.$2}.toList();
      while (true) {
        final r = ([...rezepte]..shuffle(rng)).take(5).toList();
        final calls = _aufrufe([for (final x in r) [for (final z in x.$2) alle.indexOf(z)]], win.keys, [for (var i = 0; i < alle.length; i++) i], 9, rng);
        if (calls == null) continue;
        return RubbelLos(sorte: s, prize: prize, words: [for (final x in r) x.$1], letters: [for (final i in calls) alle[i]], rows: zeilen(5, win));
      }
    case RubbelKind.koordinatenfund:
      final offen = _dreiZone([for (var i = 0; i < 7; i++) i], prize > 0 ? stufe : null, 11, rng);
      final felder = ([for (var i = 0; i < 36; i++) i]..shuffle(rng)).take(11).toList();
      final g = [for (var i = 0; i < 36; i++) pullSymbole[rng.nextInt(7)]];
      for (var i = 0; i < 11; i++) {
        g[felder[i]] = pullSymbole[offen[i]];
      }
      return RubbelLos(sorte: s, prize: prize, grid: g, calls: felder..sort());
    case RubbelKind.bildertafel:
      final win = _plaetze(s, prize, 8, rng);
      final alle = [for (var i = 0; i < tafelBilder.length; i++) i];
      while (true) {
        final tafel = ([...alle]..shuffle(rng)).take(16).toList();
        final calls = _aufrufe([for (final li in rasterLinien.take(8)) [for (final f in li) tafel[f]]], win.keys, alle, 10, rng);
        if (calls != null) return RubbelLos(sorte: s, prize: prize, card: tafel, calls: calls, rows: zeilen(8, win));
      }
    case RubbelKind.geisterlabyrinth:
      return _makeLabyrinth(s, prize, rng);
    case RubbelKind.pokertisch:
      while (true) {
        final k = ([for (var i = 0; i < 52; i++) i]..shuffle(rng)).take(9).toList();
        final l = RubbelLos(sorte: s, prize: prize, card: k, value: losgewinn);
        if (_evaluateWelt(l) == prize) return l;
      }
    case RubbelKind.lospaeckchen:
      final win = _plaetze(s, prize, 9, rng, teile: 4);
      return RubbelLos(sorte: s, prize: prize, rows: zeilen(9, win), grid: [for (var i = 0; i < 9; i++) ..._dreier(pullSymbole, win.containsKey(i), rng)]);
    case RubbelKind.dreieckslos:
      while (true) {
        final g = [for (var i = 0; i < 6; i++) const ['Klee', 'Fisch', 'Sonne', 'Glocke'][rng.nextInt(4)]];
        if (prize > 0) {
          final seite = dreieckSeiten[rng.nextInt(3)];
          for (final i in seite) {
            g[i] = g[seite.first];
          }
        }
        final l = RubbelLos(sorte: s, prize: prize, grid: g, value: losgewinn);
        if (_evaluateWelt(l) == prize) return l;
      }
    case RubbelKind.ballonjagd:
      final summe = prize > 0 ? ballonAb + stufe * 10 + rng.nextInt(10) : 20 + rng.nextInt(ballonAb - 20);
      final p = List.filled(8, 1);
      for (var rest = summe - 8; rest > 0;) {
        final i = rng.nextInt(8);
        if (p[i] == 15) continue;
        p[i]++;
        rest--;
      }
      return RubbelLos(sorte: s, prize: prize, calls: p);
    case RubbelKind.viererreihen:
      final want = prize > 0 ? viererAb + stufe : 0;
      while (true) {
        final an = <int>{};
        int n() => viererTreffer(an.contains).length;
        while (n() < want) {
          final l = rng.nextInt(12), ab = rng.nextInt(3);
          for (var k = ab; k < ab + 4; k++) {
            an.add(l < 6 ? l * 6 + k : k * 6 + l - 6);
          }
        }
        if (n() != want || an.length > 22) continue;
        final soll = max(an.length, 12 + rng.nextInt(4));
        for (final f in [for (var i = 0; i < 36; i++) i]..shuffle(rng)) {
          if (an.length >= soll) break;
          if (an.add(f) && n() != want) an.remove(f);
        }
        final z = zahlen(80);
        final card = z.take(36).toList();
        final calls = [for (final f in an) card[f], ...z.skip(36).take(24 - an.length)]..sort();
        return RubbelLos(sorte: s, prize: prize, card: card, calls: calls);
      }
    case RubbelKind.golfrunde:
      final gut = prize > 0 ? golfAb + stufe : 1 + rng.nextInt(golfAb - 1);
      final reihe = [for (var i = 0; i < 9; i++) i < gut]..shuffle(rng);
      return RubbelLos(sorte: s, prize: prize, rows: [
        for (final g in reihe)
          () {
            final par = const [3, 4, 4, 5][rng.nextInt(4)];
            return RubbelZeile(g ? par - rng.nextInt(par == 3 ? 2 : 3) : par + 1 + rng.nextInt(3), par, 0);
          }(),
      ]);
    default:
      return _bau[s.kind]!(s, prize, rng);
  }
}

/// Zufälliger Weg in das Fach [f]: von vier Abprallern gehen genau [f] nach rechts.
int _kugelWeg(int f, Random rng) => ([0, 1, 2, 3]..shuffle(rng)).take(f).fold(0, (a, b) => a | 1 << b);

RubbelLos _makeLabyrinth(RubbelSorte s, int prize, Random rng) {
  while (true) {
    final g = List.filled(25, '');
    final frei = <int>[];
    var ok = true;
    for (final start in labyrinthStart) {
      final weg = [start];
      final len = 3 + rng.nextInt(4);
      while (weg.length <= len) {
        final next = [
          for (final d in pfadSchritte.entries)
            for (final (r, c) in [(weg.last ~/ 5 + d.value.$1, weg.last % 5 + d.value.$2)])
              if (r >= 0 && r < 5 && c >= 0 && c < 5 && g[r * 5 + c].isEmpty && !weg.contains(r * 5 + c) && !labyrinthStart.contains(r * 5 + c)) (d.key, r * 5 + c),
        ];
        if (next.isEmpty) break;
        final (dir, f) = next[rng.nextInt(next.length)];
        g[weg.last] = dir;
        weg.add(f);
      }
      if (weg.length < 4) {
        ok = false;
        break;
      }
      g[weg.last] = 'Geist';
      frei.addAll(weg.sublist(1, weg.length - 1));
    }
    if (!ok) continue;
    final card = List.filled(25, 0);
    final parts = prize > 0 ? _splitPrize(s, prize, 3, rng) : <int>[];
    frei.shuffle(rng);
    for (final (i, p) in parts.indexed) {
      card[frei[i]] = p;
    }
    // Felder abseits der Wege: Pfeile, Geister und Münzen, die man nicht erreicht
    for (var i = 0; i < 25; i++) {
      if (g[i].isNotEmpty) continue;
      g[i] = rng.nextInt(4) == 0 ? 'Geist' : const ['N', 'O', 'S', 'W'][rng.nextInt(4)];
      if (g[i] != 'Geist' && rng.nextInt(2) == 0) card[i] = _printedAmount(s, rng);
    }
    return RubbelLos(sorte: s, prize: prize, grid: g, card: card);
  }
}

/// Zeilen des Loses, deren Bedingung erfüllt ist: für die Auswertung und zum Markieren.
List<int> weltTreffer(RubbelLos l) {
  final c = l.calls.toSet();
  List<int> wo(int n, bool Function(int) ok) => [for (var i = 0; i < n; i++) if (ok(i)) i];
  bool drei(int i) => l.grid[i * 3] == l.grid[i * 3 + 1] && l.grid[i * 3] == l.grid[i * 3 + 2];
  int rad() => l.grid.where((x) => x == 'Rad').length;
  return switch (l.sorte.kind) {
    RubbelKind.farbrouten => wo(farbWege, (i) => l.card.skip(i * 4).take(4).every(c.contains)),
    RubbelKind.segmentrad || RubbelKind.lospaeckchen => wo(l.rows.length, drei),
    RubbelKind.wunschzahl => wo(5, (i) => l.card.skip(i * 4).take(4).where((x) => x == l.target).length >= 2),
    RubbelKind.grossesrad => [if (rad() >= 3) l.target],
    RubbelKind.zeilensumme => wo(6, (i) => const [7, 11, 21].contains(l.card[i * 3] + l.card[i * 3 + 1] + l.card[i * 3 + 2])),
    RubbelKind.tresorknacker => wo(5, (i) => l.grid.skip(i * 3).take(3).every(l.letters.contains)),
    RubbelKind.sammelkalender => wo(7, (i) => l.grid.where((x) => x == kalenderSymbole[i]).length >= kalenderZiel[i]),
    RubbelKind.pferderennen => wo(6, (i) => l.calls.where((x) => x == i + 1).length >= pferdBahn[i]),
    RubbelKind.schatzkarte => wo(schatzFiguren.length, (i) => wo(l.card.length, (f) => l.card[f] == i).every(c.contains)),
    RubbelKind.puzzlebild => wo(4, (i) => l.card.skip(i * 6).take(6).every(c.contains)),
    RubbelKind.schluesselkammer => wo(5, (i) => drei(i) && l.calls.where((x) => x == 1).length >= i - 2),
    RubbelKind.kugelfall => wo(kugelFaecher, (i) => l.calls.where((w) => kugelFach(w) == i).length >= 3),
    RubbelKind.preistoepfe => wo(3, (i) => l.winningNumbers.contains(l.rows[i].a) || l.winningNumbers.contains(l.rows[i].b)),
    RubbelKind.rezeptbuch => wo(5, (i) => rezepte.firstWhere((r) => r.$1 == l.words[i]).$2.every(l.letters.contains)),
    RubbelKind.koordinatenfund => wo(7, (i) => l.calls.where((f) => l.grid[f] == pullSymbole[i]).length >= 3),
    RubbelKind.bildertafel => wo(8, (i) => rasterLinien[i].every((f) => c.contains(l.card[f]))),
    RubbelKind.golfrunde => wo(9, (i) => l.rows[i].a <= l.rows[i].b),
    RubbelKind.dreieckslos => wo(3, (i) => dreieckSeiten[i].every((f) => l.grid[f] == l.grid[dreieckSeiten[i].first])),
    RubbelKind.bingofiguren => () {
        bool an(int f) => f == 12 || c.contains(l.card[f]);
        return [if (bingoLinien.any((li) => li.every(an))) 0, if (bingoEcken.every(an)) 1, if (bingoX.every(an)) 2];
      }(),
    _ => _treffer[l.sorte.kind]?.call(l) ?? const <int>[],
  };
}

int _evaluateWelt(RubbelLos l) {
  final amounts = l.sorte.table.map((p) => p.amount).toList();
  int stufe(int n, int ab) => n < ab ? 0 : amounts[min(n - ab, amounts.length - 1)];
  int summe(Iterable<int> x) => x.fold(0, (a, b) => a + b);
  final t = weltTreffer(l);
  switch (l.sorte.kind) {
    case RubbelKind.hochdruck:
      final drei = _dreiGleicheIn([for (final f in l.fields) if (f.symbol != 'Joker') f.amount]);
      if (drei > 0) return drei;
      if (l.fields.every((f) => f.symbol != 'Joker')) return 0;
      final werte = [for (final f in l.fields) if (f.symbol != 'Joker') f.amount];
      return summe({for (final v in werte) if (werte.where((x) => x == v).length == 2) 2 * v});
    case RubbelKind.pokalleiter:
      return stufe(l.grid.where((x) => x == 'Pokal').length, pokalAb);
    case RubbelKind.segmentrad:
      return l.target * summe([for (final i in t) l.rows[i].amount]);
    case RubbelKind.wunschzahl:
      return summe([for (final i in t) l.rows[i].amount * wunschFaktor[l.card.skip(i * 4).take(4).where((x) => x == l.target).length]!]);
    case RubbelKind.grossesrad:
    case RubbelKind.sammelkalender:
    case RubbelKind.koordinatenfund:
      return summe([for (final i in t) amounts[i]]);
    case RubbelKind.siebenjagd:
      return stufe(l.card.where((x) => x == 7).length, siebenAb);
    case RubbelKind.bingofiguren:
      return t.isEmpty ? 0 : t.map((i) => l.rows[i].amount).reduce(max);
    case RubbelKind.muenzsumme:
      return summe(l.card) > 100 ? l.value : 0;
    case RubbelKind.geisterlabyrinth:
      return summe([for (final st in labyrinthStart) for (final f in geisterWeg(l.grid, st)) l.card[f]]);
    case RubbelKind.pokertisch:
      final (du, er) = pokerHaende(l);
      return du.compareTo(er) > 0 ? l.value : 0;
    case RubbelKind.dreieckslos:
      return t.isEmpty ? 0 : l.value;
    case RubbelKind.ballonjagd:
      final p = summe(l.calls);
      return p < ballonAb ? 0 : amounts[min((p - ballonAb) ~/ 10, amounts.length - 1)];
    case RubbelKind.viererreihen:
      return stufe(viererTreffer((f) => l.calls.contains(l.card[f])).length, viererAb);
    case RubbelKind.golfrunde:
      return stufe(t.length, golfAb);
    default:
      return _wert[l.sorte.kind]?.call(l) ?? summe([for (final i in t) l.rows[i].amount]);
  }
}
