import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../games/brett/brett_screens.dart';
import '../games/cards/playing_card.dart';
import '../games/extra/kit.dart' show malText;
import '../games/geschick/geschick_screens.dart';
import '../games/kirmes/kirmes_screens.dart';
import '../games/lege/lege_screens.dart';
import '../games/lose/lose_art.dart' show paintWuerfel;
import '../games/patience/patience_engine.dart';
import '../games/patience/patience_screens.dart';
import '../games/raetsel/raetsel_screens.dart';
import '../games/stich/stich_screen.dart';
import '../games/tisch/tisch_screens.dart';
import '../games/wuerfel/wuerfel_screens.dart';
import 'widgets.dart';

/// Spiel in der Lobby mit gemaltem Bild.
class ExtraGame {
  const ExtraGame(this.name, this.blurb, this.color, this.art, this.build);
  final String name;
  final String blurb;
  final Color color;
  final void Function(Canvas canvas, Size size) art;
  final Widget Function() build;
}

/// Spiele, die der Kindermodus außerhalb des Casino-Bereichs ausblendet.
const trinkspiele = {'Schocken', 'Mäxchen'};

/// Spiele aus dem Casino-Bereich, die im Kindermodus unter Kirmes stehen bleiben.
const kinderErlaubt = {'Greifautomat', 'Greifautomat 3D', 'Entchen angeln', 'Flipper'};

final casinoExtra = <ExtraGame>[
  ExtraGame('Karten-Krieg', 'Höchste Karte gewinnt, bei Gleichstand in den Krieg', const Color(0xFF5D1A1A), (c, s) {
    _karte(c, s, -0.2, 'K', Suit.spades, -0.12);
    _karte(c, s, 0.2, 'A', Suit.hearts, 0.12);
  }, () => const KriegScreen()),
  ExtraGame('Red Dog', 'Liegt die dritte Karte dazwischen?', const Color(0xFF8E2B1F), (c, s) {
    _karte(c, s, -0.28, '4', Suit.clubs, 0);
    _karte(c, s, 0.28, 'Q', Suit.diamonds, 0);
    _text(c, s, '?', 0.5, 0.56, 0.36, const Color(0xFFFFC95C));
  }, () => const RedDogScreen()),
  ExtraGame('Drache und Tiger', 'Eine Karte gegen eine, schneller geht es nicht', const Color(0xFF7A2E0E), (c, s) {
    _karte(c, s, -0.22, 'J', Suit.hearts, -0.1);
    _karte(c, s, 0.22, '9', Suit.spades, 0.1);
    _text(c, s, 'D', 0.12, 0.3, 0.2, const Color(0xFFFF8A65));
    _text(c, s, 'T', 0.88, 0.3, 0.2, const Color(0xFFFFB74D));
  }, () => const DracheTigerScreen()),
  ExtraGame('Lass es laufen', 'Drei Einsätze, zwei darfst du zurückholen', const Color(0xFF14506E), (c, s) {
    for (var i = 0; i < 3; i++) {
      _karte(c, s, (i - 1) * 0.2, ['10', 'J', 'Q'][i], Suit.hearts, (i - 1) * 0.14, y: 0.5);
    }
    for (var i = 0; i < 3; i++) {
      _chip(c, Offset(s.width * (0.34 + i * 0.16), s.height * 0.86), s.shortestSide * 0.08, i == 0 ? const Color(0x88EFE3C6) : const Color(0xFFD8402B));
    }
  }, () => const LaufenScreen()),
  ExtraGame('Pai Gow Poker', 'Sieben Karten, zwei Hände, viele Unentschieden', const Color(0xFF1E4D3A), (c, s) {
    for (var i = 0; i < 5; i++) {
      _karte(c, s, (i - 2) * 0.12, ['9', '10', 'J', 'Q', 'K'][i], Suit.clubs, (i - 2) * 0.08, y: 0.66, w: 0.17);
    }
    _karte(c, s, -0.07, 'A', Suit.hearts, -0.06, y: 0.32, w: 0.17);
    _karte(c, s, 0.07, 'A', Suit.spades, 0.06, y: 0.32, w: 0.17);
  }, () => const PaiGowScreen()),
  ExtraGame('Lotto 6 aus 49', 'Sechs Kreuze, eine Superzahl und die echten Chancen', const Color(0xFF9A1B1B), (c, s) {
    final u = s.shortestSide * 0.12;
    for (var i = 0; i < 24; i++) {
      final r = Rect.fromLTWH(s.width / 2 - u * 3 + (i % 6) * u, s.height * 0.28 + (i ~/ 6) * u, u, u).deflate(1.5);
      c.drawRect(r, Paint()..color = const Color(0xFFFFF8E7));
      if (const [2, 7, 10, 15, 18, 23].contains(i)) {
        final p = Paint()
          ..color = const Color(0xFF1A237E)
          ..strokeWidth = 3;
        c.drawLine(r.topLeft, r.bottomRight, p);
        c.drawLine(r.topRight, r.bottomLeft, p);
      }
    }
    _kugel(c, Offset(s.width * 0.84, s.height * 0.62), u * 0.9, Colors.white, '7');
  }, () => const LottoScreen()),
  ExtraGame('Kugelbrett', 'Kugeln durchs Nagelbrett, außen wartet das 170-Fache', const Color(0xFF2A1A66), (c, s) {
    final u = s.shortestSide * 0.13;
    for (var r = 0; r < 5; r++) {
      for (var i = 0; i <= r; i++) {
        c.drawCircle(Offset(s.width / 2 + (i - r / 2) * u, s.height * 0.26 + r * u), u * 0.14, Paint()..color = const Color(0xFFE1BEE7));
      }
    }
    _kugel(c, Offset(s.width / 2 + u * 0.6, s.height * 0.26 + u * 1.5), u * 0.36, const Color(0xFFFFC107), '');
    for (var i = 0; i < 6; i++) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(s.width / 2 + (i - 3) * u, s.height * 0.86, u, u * 0.6).deflate(1.5), const Radius.circular(3)),
          Paint()..color = [const Color(0xFFFF7043), const Color(0xFFAB47BC), const Color(0xFF7E57C2)][i < 3 ? i : 5 - i]);
    }
  }, () => const PlinkoScreen()),
];

final kartenExtra = <ExtraGame>[
  ExtraGame('Doppelkopf', 'Re oder Kontra? Mit Hochzeit, Solo, Fuchs und Karlchen', const Color(0xFF7A2A2A), (c, s) {
    _karte(c, s, -0.17, 'Q', Suit.clubs, -0.12);
    _karte(c, s, 0.0, 'Q', Suit.clubs, 0.0, y: 0.5);
    _karte(c, s, 0.17, '10', Suit.hearts, 0.12);
  }, () => StichScreen(doppelkopf)),
  ExtraGame('Schafkopf', 'Rufspiel, Wenz und Solo wie im Wirtshaus', const Color(0xFF1F4E7A), (c, s) {
    for (var i = 0; i < 4; i++) {
      _karte(c, s, (i - 1.5) * 0.15, const ['Q', 'Q', 'J', 'A'][i], const [Suit.clubs, Suit.spades, Suit.clubs, Suit.spades][i], (i - 1.5) * 0.12, w: 0.2);
    }
  }, () => StichScreen(schafkopf)),
  ExtraGame('Watten', 'Zwei gegen zwei: Schlag, Farbe und die drei Kritischen', const Color(0xFF3E5C2A), (c, s) {
    _karte(c, s, -0.18, 'K', Suit.hearts, -0.14);
    _karte(c, s, 0.0, '7', Suit.diamonds, 0.0, y: 0.5);
    _karte(c, s, 0.18, '7', Suit.clubs, 0.14);
  }, () => StichScreen(watten)),
  ExtraGame('Rommé', 'Sätze und Folgen, Erstauslage ab 30 Augen', const Color(0xFF2A5E6E), (c, s) {
    for (var i = 0; i < 4; i++) {
      _karte(c, s, (i - 1.5) * 0.15, const ['7', '8', '9', '10'][i], Suit.hearts, (i - 1.5) * 0.1, w: 0.2);
    }
  }, () => const RommeeScreen()),
  ExtraGame('Canasta', 'Zwei gegen zwei auf der Jagd nach sieben Gleichen', const Color(0xFF6E3A2A), (c, s) {
    for (var i = 0; i < 7; i++) {
      _karte(c, s, (i - 3) * 0.075, 'K', Suit.values[i % 4], (i - 3) * 0.07, y: 0.55 + (i - 3).abs() * 0.012, w: 0.2);
    }
  }, () => const CanastaScreen()),
  ExtraGame('Elf legen', 'Von der Elf aus nach oben und unten, wer blockiert gewinnt', const Color(0xFF4A3A6E), (c, s) {
    for (var i = 0; i < 4; i++) {
      final r = Rect.fromLTWH(s.width * (0.14 + i * 0.18), s.height * 0.36, s.width * 0.165, s.height * 0.42);
      c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(8)), Paint()..color = const Color(0xFFFFF8E7));
      c.drawRRect(RRect.fromRectAndRadius(r.deflate(4), const Radius.circular(6)), Paint()..color = elfFarben[i]);
      malText(c, r.center, '${[10, 11, 12, 13][i]}', r.width * 0.5, Colors.white);
    }
  }, () => const ElfScreen()),
  ExtraGame('FreeCell', 'Alle Karten offen, vier freie Zellen, fast immer lösbar', const Color(0xFF14506E), (c, s) {
    for (var i = 0; i < 4; i++) {
      _karte(c, s, (i - 1.5) * 0.17, ['A', '2', 'K', 'Q'][i], Suit.values[i], 0, y: 0.5 + i * 0.05, w: 0.16);
    }
  }, () => const FreeCellScreen()),
  ExtraGame('Pyramide', 'Paare mit Summe 13 abräumen', const Color(0xFF8A6A1F), (c, s) {
    for (var r = 0; r < 3; r++) {
      for (var i = 0; i <= r; i++) {
        _karte(c, s, (i - r / 2) * 0.17, const ['K', '8', '5', 'J', '9', '4'][r * (r + 1) ~/ 2 + i], Suit.values[(r + i) % 4], 0, y: 0.36 + r * 0.17, w: 0.15);
      }
    }
  }, () => const AbraeumScreen(AbraeumArt.pyramide)),
  ExtraGame('Drei Gipfel', 'Immer eins höher oder tiefer, bis die Gipfel weg sind', const Color(0xFF2F6B4F), (c, s) {
    for (var g = 0; g < 3; g++) {
      _karte(c, s, (g - 1) * 0.28, ['6', '7', '8'][g], Suit.values[g + 1], 0, y: 0.42, w: 0.15);
      _karte(c, s, (g - 1) * 0.28 - 0.08, ['9', '3', 'J'][g], Suit.values[g], 0, y: 0.62, w: 0.15);
      _karte(c, s, (g - 1) * 0.28 + 0.08, ['2', 'K', '5'][g], Suit.values[3 - g], 0, y: 0.62, w: 0.15);
    }
  }, () => const AbraeumScreen(AbraeumArt.gipfel)),
  ExtraGame('Golf', 'Sieben Spalten, ein Stapel, schnell gespielt', const Color(0xFF3B7A2A), (c, s) {
    for (var i = 0; i < 5; i++) {
      for (var r = 0; r < 3; r++) {
        _karte(c, s, (i - 2) * 0.16, '${2 + (i * 3 + r * 5) % 9}', Suit.values[(i + r) % 4], 0, y: 0.42 + r * 0.12, w: 0.14);
      }
    }
  }, () => const AbraeumScreen(AbraeumArt.golf)),
];
final brettExtra = <ExtraGame>[
  ExtraGame('Xiangqi', 'Chinesisches Schach mit Fluss, Palast und Kanonen', const Color(0xFF7A2E1F), (c, s) {
    final u = s.shortestSide * 0.26;
    for (final (i, t) in ['帥', '炮', '將'].indexed) {
      final o = Offset(s.width / 2 + (i - 1) * u * 1.25, s.height * (i == 1 ? 0.48 : 0.6));
      final f = i < 2 ? const Color(0xFFB71C1C) : const Color(0xFF1B1B1B);
      c.drawCircle(o + const Offset(3, 5), u * 0.55, Paint()..color = Colors.black38);
      c.drawCircle(o, u * 0.55, Paint()..color = const Color(0xFFFFF3DC));
      c.drawCircle(o, u * 0.47, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = f);
      final tp = TextPainter(text: TextSpan(text: t, style: TextStyle(fontFamily: 'Kanji', fontSize: u * 0.62, height: 1, color: f)), textDirection: TextDirection.ltr)..layout();
      tp.paint(c, o - Offset(tp.width / 2, tp.height / 2));
    }
  }, () => const XiangqiScreen()),
  ExtraGame('Schiffe versenken', 'Flotte aufstellen, zielen, versenken', const Color(0xFF0E4A6E), (c, s) {
    final u = s.shortestSide * 0.14, x0 = s.width / 2 - 3 * u, y0 = s.height * 0.26;
    for (var i = 0; i < 24; i++) {
      c.drawRect(Rect.fromLTWH(x0 + i % 6 * u, y0 + i ~/ 6 * u, u, u).deflate(1), Paint()..color = const Color(0xFF1E88C7));
    }
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x0 + u, y0 + u, u * 4, u).deflate(3), Radius.circular(u * 0.4)), Paint()..color = const Color(0xFF90A4AE));
    for (final (x, y, t) in [(1, 1, true), (2, 1, true), (4, 0, false), (0, 3, false), (3, 2, false)]) {
      final o = Offset(x0 + (x + 0.5) * u, y0 + (y + 0.5) * u);
      t ? malText(c, o, '×', u * 1.2, const Color(0xFFFF5252)) : c.drawCircle(o, u * 0.14, Paint()..color = Colors.white);
    }
  }, () => const SchiffeScreen()),
  ExtraGame('Kalaha', 'Steine säen, sammeln, schlagen', const Color(0xFF5A3A1F), (c, s) {
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(s.width / 2, s.height * 0.56), width: s.width * 0.84, height: s.height * 0.5), const Radius.circular(24)), Paint()..color = const Color(0xFFB97B45));
    const f = [Color(0xFFE53935), Color(0xFF1E88E5), Color(0xFFFDD835), Color(0xFF43A047)];
    for (var i = 0; i < 8; i++) {
      final o = Offset(s.width * (0.23 + (i % 4) * 0.18), s.height * (0.45 + (i ~/ 4) * 0.22));
      c.drawCircle(o, s.shortestSide * 0.095, Paint()..color = const Color(0xFF4A2A14));
      for (var k = 0; k < 3; k++) {
        c.drawCircle(o + Offset.fromDirection(k * 2.1 + i, s.shortestSide * 0.045), s.shortestSide * 0.026, Paint()..color = f[(i + k) % 4]);
      }
    }
  }, () => const KalahaScreen()),
  ExtraGame('Domino', 'Anlegen, ziehen, als Erster fertig sein', const Color(0xFF37474F), (c, s) {
    for (final (i, t) in [(6, 4), (4, 4), (4, 1)].indexed) {
      final d = s.shortestSide * 0.24, x = s.width / 2 + (i - 1) * d * 1.15;
      for (var k = 0; k < 2; k++) {
        paintWuerfel(c, Rect.fromLTWH(x - d / 2, s.height * 0.56 - d * 0.86 + k * d * 0.8, d, d), k == 0 ? t.$1 : t.$2);
      }
    }
  }, () => const DominoScreen()),
];
final wuerfelExtra = <ExtraGame>[
  ExtraGame('Zehntausend', 'Sechs Würfel: sichern oder alles riskieren', const Color(0xFF7A3B1F), (c, s) {
    _wuerfelreihe(c, s, const [1, 1, 5]);
  }, () => const ZehntausendScreen()),
  ExtraGame('Mäxchen', 'Lügen, glauben, zweifeln', const Color(0xFF4A2A6B), (c, s) {
    _wuerfelreihe(c, s, const [2, 1]);
    _text(c, s, '21?', 0.8, 0.3, 0.2, const Color(0xFFFFC95C));
  }, () => const MaexchenScreen()),
  ExtraGame('Schocken', 'Drei Würfel, 13 Deckel, einer bleibt drauf sitzen', const Color(0xFF5A3420), (c, s) {
    _wuerfelreihe(c, s, const [1, 1, 6], y: 0.48);
    for (var i = 0; i < 7; i++) {
      _chip(c, Offset(s.width * (0.23 + i * 0.09), s.height * 0.86), s.shortestSide * 0.05, const Color(0xFFC9A66B));
    }
  }, () => const SchockenScreen()),
];
final kirmesExtra = <ExtraGame>[
  ExtraGame('Hau den Lukas', 'Im richtigen Moment zuschlagen, dreimal', const Color(0xFF8E1B4E), (c, s) {
    final r = Rect.fromCenter(center: Offset(s.width * 0.5, s.height * 0.58), width: s.width * 0.12, height: s.height * 0.62);
    const f = [Color(0xFFD32F2F), Color(0xFFF57C00), Color(0xFFFBC02D), Color(0xFF7CB342), Color(0xFF4FC3F7)];
    for (var i = 0; i < 5; i++) {
      c.drawRect(Rect.fromLTWH(r.left, r.top + i * r.height / 5, r.width, r.height / 5), Paint()..color = f[i]);
    }
    _kugel(c, Offset(r.center.dx, r.top - 4), s.shortestSide * 0.075, const Color(0xFFFFC107), '');
    c.save();
    c.translate(s.width * 0.74, s.height * 0.62);
    c.rotate(0.6);
    c.drawRect(Rect.fromCenter(center: Offset.zero, width: s.width * 0.03, height: s.height * 0.42), Paint()..color = const Color(0xFFBCAAA4));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(0, -s.height * 0.2), width: s.width * 0.16, height: s.height * 0.14), const Radius.circular(6)), Paint()..color = const Color(0xFFD84315));
    c.restore();
  }, () => const LukasScreen()),
  ExtraGame('Dosenwerfen', 'Drei Bälle, eine Pyramide, unten zielen', const Color(0xFF4A2A6B), (c, s) {
    final w = s.shortestSide * 0.17, h = w * 1.25;
    const f = [Color(0xFFE53935), Color(0xFF1E88E5), Color(0xFFFDD835), Color(0xFF43A047)];
    for (var r = 0; r < 3; r++) {
      for (var i = 0; i < 3 - r; i++) {
        final q = Rect.fromLTWH(s.width / 2 + (i - (3 - r) / 2) * w, s.height * 0.82 - (r + 1) * h, w, h).deflate(1.5);
        c.drawRRect(RRect.fromRectAndRadius(q, const Radius.circular(4)), Paint()..color = const Color(0xFFCFD8DC));
        c.drawRect(Rect.fromLTWH(q.left, q.top + q.height * 0.28, q.width, q.height * 0.44), Paint()..color = f[(r + i) % 4]);
      }
    }
    _kugel(c, Offset(s.width * 0.2, s.height * 0.6), s.shortestSide * 0.08, const Color(0xFFFF7043), '');
  }, () => const DosenScreen()),
  ExtraGame('Schießbude', 'Enten, Sterne und eine Gans, die man besser verschont', const Color(0xFF1B3A5C), (c, s) {
    for (final (i, x) in [0.24, 0.5, 0.76].indexed) {
      final o = Offset(s.width * x, s.height * (i == 1 ? 0.5 : 0.58)), u = s.shortestSide * 0.12;
      final p = Paint()..color = i == 1 ? const Color(0xFFFFC107) : const Color(0xFF8BC34A);
      c.drawOval(Rect.fromCenter(center: o, width: u * 2, height: u * 1.2), p);
      c.drawCircle(o + Offset(u * 0.7, -u * 0.7), u * 0.52, p);
      c.drawRect(Rect.fromLTWH(o.dx + u * 1.1, o.dy - u * 0.8, u * 0.5, u * 0.24), Paint()..color = const Color(0xFFF57C00));
      c.drawCircle(o + Offset(u * 0.85, -u * 0.82), u * 0.1, Paint()..color = Colors.black);
    }
    c.drawRect(Rect.fromLTWH(0, s.height * 0.7, s.width, s.height * 0.3), Paint()..color = const Color(0xFF29B6F6));
  }, () => const SchiessbudeScreen()),
  ExtraGame('Kugelrollen', 'Die Bahn hinauf, in den Ecken warten 100 Punkte', const Color(0xFF1F4E8C), (c, s) {
    for (final (y, r, t) in [(0.72, 0.13, '20'), (0.5, 0.11, '30'), (0.31, 0.09, '50')]) {
      c.drawCircle(Offset(s.width / 2, s.height * y), s.shortestSide * (r + 0.02), Paint()..color = const Color(0xFFFFC95C));
      c.drawCircle(Offset(s.width / 2, s.height * y), s.shortestSide * r, Paint()..color = const Color(0xFF14102E));
      malText(c, Offset(s.width / 2, s.height * y), t, s.shortestSide * r, Colors.white);
    }
    _kugel(c, Offset(s.width * 0.28, s.height * 0.8), s.shortestSide * 0.08, const Color(0xFFBF6B30), '');
  }, () => const KugelrollenScreen()),
  ExtraGame('Kamelrennen', 'Kugeln rollen, damit dein Kamel läuft', const Color(0xFF9A6A2A), (c, s) {
    const f = [Color(0xFFFFC95C), Color(0xFFE53935), Color(0xFF1E88E5)];
    for (var i = 0; i < 3; i++) {
      c.drawRect(Rect.fromLTWH(0, s.height * (0.3 + i * 0.22), s.width, s.height * 0.21), Paint()..color = i.isEven ? const Color(0xFFE3B778) : const Color(0xFFD6A565));
      KamelBild.kamel(c, Offset(s.width * const [0.35, 0.62, 0.48][i], s.height * (0.5 + i * 0.22)), s.shortestSide * 0.24, f[i]);
    }
  }, () => const KamelScreen()),
  ExtraGame('Turmstapel', 'Reihe auf Reihe, oben wartet der Hauptpreis', const Color(0xFF2A1A66), (c, s) {
    final u = s.shortestSide * 0.11;
    for (final (r, (x, b)) in [(0, 3), (0, 3), (1, 2), (1, 2), (2, 1), (2, 1)].indexed) {
      for (var k = 0; k < b; k++) {
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(s.width / 2 + (x + k - 1.5) * u, s.height * 0.88 - (r + 1) * u, u, u).deflate(1.5), const Radius.circular(3)), Paint()..color = HSVColor.fromAHSV(1, r * 45.0, 0.75, 0.95).toColor());
      }
    }
  }, () => const TurmScreen()),
];
final raetselExtra = <ExtraGame>[
  ExtraGame('Sudoku', 'Drei Stufen, Notizen, immer genau eine Lösung', const Color(0xFF1F5C7A), (c, s) {
    const v = '5·7·2·9·4';
    _gitter(c, s, 3, 3, (i) => const Color(0xFFFFF8E7), (i) => v[i] == '·' ? '' : v[i], 0.24);
  }, () => const SudokuScreen()),
  ExtraGame('Minensucher', 'Zahlen lesen, Fahnen setzen, nicht danebentippen', const Color(0xFF455A64), (c, s) {
    const t = '1·221·112';
    _gitter(c, s, 3, 3, (i) => i == 1 || i == 5 ? const Color(0xFF7FB2CC) : const Color(0xFFEFE3C6), (i) => t[i] == '·' ? '' : t[i], 0.24);
    _fahne(c, Offset(s.width / 2, s.height * 0.31), s.shortestSide * 0.09);
  }, () => const MinenScreen()),
  ExtraGame('2048', 'Gleiche Steine zusammenschieben, immer größer', const Color(0xFF8A5A1F), (c, s) {
    const v = [2, 8, 64, 1024];
    const f = [Color(0xFFEFE3C6), Color(0xFFF2A33A), Color(0xFFC62828), Color(0xFF2E7D32)];
    _gitter(c, s, 2, 2, (i) => f[i], (i) => '${v[i]}', 0.34);
  }, () => const Schieber2048Screen()),
  ExtraGame('Schiebepuzzle', 'Steine sortieren oder ein Bild zusammensetzen', const Color(0xFF6B3A1F), (c, s) {
    _gitter(c, s, 3, 3, (i) => i == 5 ? const Color(0xFF3A2116) : const Color(0xFFE0A850), (i) => i == 5 ? '' : '${[1, 2, 3, 4, 5, 0, 7, 8, 6][i]}', 0.24);
  }, () => const SchiebeScreen()),
  ExtraGame('Farbcode', 'Vier versteckte Farben, zehn Versuche', const Color(0xFF4A2A6B), (c, s) {
    const f = [Color(0xFFE53935), Color(0xFFFDD835), Color(0xFF1E88E5), Color(0xFF43A047)];
    for (var r = 0; r < 2; r++) {
      for (var i = 0; i < 4; i++) {
        _kugel(c, Offset(s.width * (0.24 + i * 0.15), s.height * (0.42 + r * 0.28)), s.shortestSide * 0.1, f[(i + r * 3) % 4], '');
      }
    }
    for (var k = 0; k < 4; k++) {
      c.drawCircle(Offset(s.width * 0.84 + (k % 2) * 14, s.height * 0.39 + (k ~/ 2) * 14), 5, Paint()..color = k < 2 ? Colors.black : Colors.white);
    }
  }, () => const FarbcodeScreen()),
  ExtraGame('Wortfünfer', 'Fünf Buchstaben, sechs Versuche', const Color(0xFF1B5E4A), (c, s) {
    const f = [Color(0xFF66BB6A), Color(0xFF78909C), Color(0xFFFFCA28), Color(0xFF78909C), Color(0xFF66BB6A)];
    _gitter(c, s, 5, 1, (i) => f[i], (i) => 'WORTE'[i], 0.27);
  }, () => const WortfuenferScreen()),
  ExtraGame('Buchstabenraten', 'Rette die Katze, bevor alle Ballons platzen', const Color(0xFF1E7FB0), (c, s) {
    const f = [Color(0xFFE53935), Color(0xFFFDD835), Color(0xFF8E24AA)];
    for (var i = 0; i < 3; i++) {
      final o = Offset(s.width * (0.36 + i * 0.14), s.height * (i == 1 ? 0.3 : 0.38));
      c.drawLine(o, Offset(s.width / 2, s.height * 0.72), Paint()..color = Colors.white70);
      c.drawOval(Rect.fromCenter(center: o, width: s.shortestSide * 0.2, height: s.shortestSide * 0.25), Paint()..color = f[i]);
    }
    malText(c, Offset(s.width / 2, s.height * 0.84), 'K _ T Z E', s.shortestSide * 0.17, Colors.white);
  }, () => const BuchstabenScreen()),
  ExtraGame('Schlange', 'Äpfel fressen, wachsen, nicht in den Schwanz beißen', const Color(0xFF2E6B34), (c, s) {
    final u = s.shortestSide * 0.12;
    for (var i = 0; i < 9; i++) {
      c.drawCircle(Offset(s.width * 0.26 + i * u * 0.75, s.height * 0.56 + 18 * math.sin(i * 0.9)), u * (i == 8 ? 0.62 : 0.5), Paint()..color = i == 8 ? const Color(0xFF283593) : const Color(0xFF5C6BC0));
    }
    _kugel(c, Offset(s.width * 0.8, s.height * 0.42), u * 0.55, const Color(0xFFD32F2F), '');
  }, () => const SchlangeScreen()),
  ExtraGame('Steinbrecher', 'Ball, Schläger, Mauer: alles muss weg', const Color(0xFF2A1A66), (c, s) {
    const f = [Color(0xFFE53935), Color(0xFFFDD835), Color(0xFF43A047)];
    final w = s.width * 0.13;
    for (var i = 0; i < 18; i++) {
      if (i == 14 || i == 15) continue;
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(s.width * 0.11 + i % 6 * w, s.height * 0.26 + i ~/ 6 * s.height * 0.1, w, s.height * 0.1).deflate(2), const Radius.circular(3)), Paint()..color = f[i ~/ 6]);
    }
    c.drawCircle(Offset(s.width * 0.44, s.height * 0.66), s.shortestSide * 0.04, Paint()..color = Colors.white);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(s.width * 0.5, s.height * 0.86), width: s.width * 0.26, height: s.height * 0.05), const Radius.circular(6)), Paint()..color = const Color(0xFFFFC95C));
  }, () => const SteinbrecherScreen()),
  ExtraGame('Schlägerduell', 'Der Klassiker für zwei an einem Gerät oder gegen den Computer', const Color(0xFF0E3A52), (c, s) {
    for (final (x, y, f) in [(0.38, 0.26, const Color(0xFFFF7043)), (0.6, 0.86, const Color(0xFFFFC95C))]) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(s.width * x, s.height * y), width: s.width * 0.24, height: s.height * 0.05), const Radius.circular(6)), Paint()..color = f);
    }
    for (var i = 0; i < 12; i++) {
      c.drawRect(Rect.fromLTWH(s.width * (0.1 + i * 0.07), s.height * 0.555, s.width * 0.035, 2), Paint()..color = Colors.white54);
    }
    c.drawCircle(Offset(s.width * 0.5, s.height * 0.46), s.shortestSide * 0.045, Paint()..color = Colors.white);
  }, () => const SchlaegerScreen()),
];

// ---------------------------------------------------------------- Bildteile

/// Spielkarte im Lobbybild: [x] Versatz von der Mitte (Anteil der Breite).
void _karte(Canvas canvas, Size s, double x, String label, Suit suit, double angle, {double y = 0.55, double w = 0.24}) {
  final cw = math.min(s.width * w, s.height * 0.6 * cardAspect);
  final ch = cw / cardAspect;
  final ink = suit == Suit.hearts || suit == Suit.diamonds ? const Color(0xFFC8321F) : const Color(0xFF241410);
  canvas.save();
  canvas.translate(s.width * (0.5 + x), s.height * y);
  canvas.rotate(angle);
  final r = Rect.fromCenter(center: Offset.zero, width: cw, height: ch);
  canvas.drawRRect(RRect.fromRectAndRadius(r.shift(const Offset(2, 4)), Radius.circular(cw * 0.09)), Paint()..color = const Color(0x66000000));
  canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(cw * 0.09)), Paint()..color = const Color(0xFFFFF8E7));
  final tp = TextPainter(text: TextSpan(text: label, style: TextStyle(fontFamily: displayFont, fontSize: cw * 0.32, color: ink)), textDirection: TextDirection.ltr)..layout();
  tp.paint(canvas, r.topLeft + Offset(cw * 0.08, cw * 0.02));
  paintSuit(canvas, Rect.fromCenter(center: Offset(0, ch * 0.1), width: cw * 0.5, height: cw * 0.5), suit, ink);
  canvas.restore();
}

/// Text im Lobbybild, Mitte bei ([x], [y]) in Anteilen, [size] als Anteil der kurzen Seite.
void _text(Canvas canvas, Size s, String text, double x, double y, double size, Color color) {
  final tp = TextPainter(
    text: TextSpan(text: text, style: TextStyle(fontFamily: displayFont, fontSize: s.shortestSide * size, color: color, shadows: const [Shadow(offset: Offset(2, 2), color: Color(0x99000000))])),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(canvas, Offset(s.width * x - tp.width / 2, s.height * y - tp.height / 2));
}

void _chip(Canvas canvas, Offset c, double r, Color color) {
  canvas.drawCircle(c, r, Paint()..color = color);
  canvas.drawCircle(c, r * 0.7, Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = r * 0.14
    ..color = Colors.white70);
}

void _kugel(Canvas canvas, Offset c, double r, Color color, String text) {
  canvas.drawCircle(c + Offset(r * 0.1, r * 0.15), r, Paint()..color = const Color(0x55000000));
  canvas.drawCircle(c, r, Paint()..shader = RadialGradient(center: const Alignment(-0.4, -0.4), colors: [Color.lerp(color, Colors.white, 0.6)!, Color.lerp(color, Colors.black, 0.15)!]).createShader(Rect.fromCircle(center: c, radius: r)));
  if (text.isEmpty) return;
  final tp = TextPainter(text: TextSpan(text: text, style: TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w800, fontSize: r, color: const Color(0xFF241410))), textDirection: TextDirection.ltr)..layout();
  tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
}

/// Mittiges Gitter aus beschrifteten Feldern, [u] Feldgröße als Anteil der kurzen Seite.
void _gitter(Canvas canvas, Size s, int spalten, int zeilen, Color Function(int i) farbe, String Function(int i) text, double u) {
  final z = math.min(s.shortestSide * u, s.width * 0.9 / spalten);
  final o = Offset(s.width / 2 - spalten * z / 2, s.height * 0.55 - zeilen * z / 2);
  for (var i = 0; i < spalten * zeilen; i++) {
    final r = Rect.fromLTWH(o.dx + i % spalten * z, o.dy + i ~/ spalten * z, z, z).deflate(z * 0.04);
    canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(z * 0.1)), Paint()..color = farbe(i));
    malText(canvas, r.center, text(i), z * 0.62, farbe(i).computeLuminance() > 0.4 ? const Color(0xFF241410) : Colors.white, breite: z * 0.82);
  }
}

void _fahne(Canvas canvas, Offset c, double r) {
  canvas.drawLine(c + Offset(-r * 0.3, r), c + Offset(-r * 0.3, -r), Paint()
    ..color = const Color(0xFF241410)
    ..strokeWidth = r * 0.2);
  canvas.drawPath(
      Path()
        ..moveTo(c.dx - r * 0.3, c.dy - r)
        ..lineTo(c.dx + r, c.dy - r * 0.45)
        ..lineTo(c.dx - r * 0.3, c.dy + r * 0.1)
        ..close(),
      Paint()..color = const Color(0xFFD32F2F));
}

void _wuerfelreihe(Canvas canvas, Size s, List<int> augen, {double y = 0.56}) {
  final d = s.shortestSide * 0.3;
  for (var i = 0; i < augen.length; i++) {
    canvas.save();
    canvas.translate(s.width / 2 + (i - (augen.length - 1) / 2) * d * 1.12, s.height * y + (i.isOdd ? -d * 0.16 : 0));
    canvas.rotate((i - 1) * 0.16);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(3, 5), width: d * 0.82, height: d * 0.82), Radius.circular(d * 0.15)), Paint()..color = Colors.black38);
    paintWuerfel(canvas, Rect.fromCenter(center: Offset.zero, width: d, height: d), augen[i]);
    canvas.restore();
  }
}
