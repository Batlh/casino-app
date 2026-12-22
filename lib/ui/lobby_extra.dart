import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../games/cards/playing_card.dart';
import '../games/tisch/tisch_screens.dart';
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

final kartenExtra = <ExtraGame>[];
final brettExtra = <ExtraGame>[];
final wuerfelExtra = <ExtraGame>[];
final kirmesExtra = <ExtraGame>[];
final raetselExtra = <ExtraGame>[];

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
