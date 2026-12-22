import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../ui/widgets.dart' show paintSuit;
import '../cards/playing_card.dart';
import '../slots/art_kit.dart';
import 'lose_art.dart';
import 'lose_engine.dart';

const _ink = Color(0xFF241410);
const _brown = Color(0xFF6D4C41);

/// Sternbild eines Sternzeichens: feste Punkte mit Linien, je Zeichen eine eigene Form.
void paintSternbild(Canvas canvas, Rect rect, int sign, {Color color = const Color(0xFF4527A0)}) {
  final rng = math.Random(sign * 97 + 5);
  final r = squareIn(rect).deflate(rect.shortestSide * 0.14);
  final n = 5 + sign % 3;
  final pts = [
    for (var i = 0; i < n; i++)
      Offset(r.left + r.width * (i + 0.2 + 0.6 * rng.nextDouble()) / n, r.top + r.height * (0.1 + 0.8 * rng.nextDouble())),
  ];
  final line = strokeOf(color.withValues(alpha: 0.55), math.max(1, r.width * 0.025));
  for (var i = 0; i + 1 < n; i++) {
    canvas.drawLine(pts[i], pts[i + 1], line);
  }
  if (sign.isEven) canvas.drawLine(pts[1], pts[3], line);
  for (final (i, p) in pts.indexed) {
    canvas.drawPath(starPath(p, r.width * (i == sign % n ? 0.13 : 0.08)), fillOf(i == sign % n ? const Color(0xFFFFB300) : color));
  }
}

void _miniKarte(Canvas canvas, Rect r, int rank, Suit suit) {
  final c = Rect.fromCenter(center: r.center, width: math.min(r.width, r.height * 0.7), height: math.min(r.height, r.width / 0.7)).deflate(2);
  final rr = RRect.fromRectAndRadius(c, Radius.circular(c.width * 0.12));
  canvas.drawRRect(rr, fillOf(Colors.white));
  canvas.drawRRect(rr, strokeOf(const Color(0x88241410), 1.2));
  final ink = suit == Suit.hearts || suit == Suit.diamonds ? const Color(0xFFC62828) : _ink;
  final t = switch (rank) { 14 => 'A', 13 => 'K', 12 => 'D', 11 => 'B', _ => '$rank' };
  losText(canvas, Rect.fromLTWH(c.left, c.top + c.height * 0.04, c.width, c.height * 0.5), t, ink, size: 0.7);
  paintSuit(canvas, Rect.fromCenter(center: Offset(c.center.dx, c.top + c.height * 0.74), width: c.width * 0.45, height: c.width * 0.45), suit, ink);
}

/// Seitenverhältnis (Höhe/Breite) der Spielfläche.
double? euAspect(RubbelKind k) => switch (k) {
      RubbelKind.sternzeichen => 1.05,
      RubbelKind.einundzwanzig => 1.1,
      RubbelKind.kreuzwort => 1.42,
      RubbelKind.zwanzigfach => 1.1,
      RubbelKind.doppelzone => 1.05,
      RubbelKind.symbolkasse => 1.0,
      RubbelKind.viererpack => 1.25,
      RubbelKind.glueckssieben => 0.9,
      RubbelKind.traumrente => 0.95,
      RubbelKind.adventskalender => 1.05,
      _ => null,
    };

Rect? euCover(RubbelKind k) => switch (k) {
      RubbelKind.kreuzwort => const Rect.fromLTRB(0, 0.81, 1, 1),
      RubbelKind.symbolkasse => const Rect.fromLTRB(0, 0.3, 1, 1),
      RubbelKind.adventskalender => const Rect.fromLTRB(0, 0.2, 1, 1),
      _ => null,
    };

/// Zeichnet ein Los der Sorten nach Art von Frankreich, Luxemburg und Deutschland.
void paintEuLos(
  Canvas canvas,
  Size size,
  RubbelLos l, {
  required bool covered,
  required void Function(Rect, RubbelFeld, {bool showNumber}) field,
  required void Function(Rect) mark,
}) {
  final w = size.width, h = size.height;
  final dark = Color(l.sorte.colors[0]);
  void head(Rect r, String t, {double s = 0.7}) => losText(canvas, r, t, dark, size: s);
  void rule(double y) => canvas.drawLine(Offset(8, y), Offset(w - 8, y), strokeOf(const Color(0x33241410), 1));

  /// Kleine Gewinntabelle in einer Zeile, Stufe [hit] hervorgehoben.
  void stufen(Rect r, String Function(int) label, int hit) {
    final n = l.sorte.table.length;
    for (var i = 0; i < n; i++) {
      final c = Rect.fromLTWH(r.left + i * r.width / n, r.top, r.width / n, r.height).deflate(1.5);
      canvas.drawRRect(RRect.fromRectAndRadius(c, const Radius.circular(4)), fillOf(i == hit ? const Color(0xFFFFD54F) : const Color(0x14241410)));
      losText(canvas, Rect.fromLTWH(c.left, c.top, c.width, c.height * 0.5), label(i), dark, size: 0.7);
      _fit(canvas, Rect.fromLTWH(c.left, c.top + c.height * 0.5, c.width, c.height * 0.48), losAmount(l.sorte.table[i].amount));
    }
  }

  switch (l.sorte.kind) {
    case RubbelKind.sternzeichen:
      head(Rect.fromLTWH(0, 2, w, h * 0.07), 'DEIN STERNZEICHEN');
      paintSternbild(canvas, Rect.fromLTWH(w * 0.12, h * 0.07, w * 0.28, h * 0.22), l.target);
      losText(canvas, Rect.fromLTWH(w * 0.42, h * 0.07, w * 0.5, h * 0.2), sternzeichen[l.target], _ink, size: 0.42);
      rule(h * 0.3);
      for (final (i, f) in l.fields.indexed) {
        final r = Rect.fromLTWH((i % 3) * w / 3, h * 0.31 + (i ~/ 3) * h * 0.345, w / 3, h * 0.34).deflate(3);
        if (!covered && f.winning) mark(r);
        paintSternbild(canvas, Rect.fromLTWH(r.left, r.top, r.width, r.height * 0.55), f.number);
        losText(canvas, Rect.fromLTWH(r.left, r.top + r.height * 0.53, r.width, r.height * 0.2), sternzeichen[f.number], _ink, size: 0.75);
        losText(canvas, Rect.fromLTWH(r.left, r.top + r.height * 0.74, r.width, r.height * 0.24), losAmount(f.amount), _brown, size: 0.8);
      }
    case RubbelKind.einundzwanzig:
      final rh = h / 5;
      final bank = kartenPunkte(l.calls[0], l.calls[1]);
      void hand(double y, int a, int b, int seed) {
        _miniKarte(canvas, Rect.fromLTWH(w * 0.26, y + 2, w * 0.15, rh - 4), a, Suit.values[seed % 4]);
        _miniKarte(canvas, Rect.fromLTWH(w * 0.40, y + 2, w * 0.15, rh - 4), b, Suit.values[(seed + 1) % 4]);
        losText(canvas, Rect.fromLTWH(w * 0.55, y, w * 0.15, rh), '${kartenPunkte(a, b)}', _ink, size: 0.4);
      }
      canvas.drawRect(Rect.fromLTWH(0, 0, w, rh), fillOf(const Color(0x22000000)));
      losText(canvas, Rect.fromLTWH(0, 0, w * 0.25, rh), 'BANK', dark, size: 0.28);
      hand(0, l.calls[0], l.calls[1], l.calls[0]);
      for (final (i, r) in l.rows.indexed) {
        final y = rh * (i + 1);
        if (!covered && kartenPunkte(r.a, r.b) > bank) mark(Rect.fromLTWH(0, y, w, rh).deflate(2));
        losText(canvas, Rect.fromLTWH(0, y, w * 0.25, rh), 'HAND ${i + 1}', dark, size: 0.22);
        hand(y, r.a, r.b, r.a + r.b + i);
        losText(canvas, Rect.fromLTWH(w * 0.7, y, w * 0.3, rh), losAmount(r.amount), _brown, size: 0.32);
      }
    case RubbelKind.kreuzwort:
      final set = covered ? <String>{} : l.letters.toSet();
      final full = [for (var i = 0; i < l.words.length; i++) if (!covered && kreuzwortFelder(l, i).every((c) => set.contains(l.grid[c]))) i];
      final won = full.length >= kreuzwortAb;
      stufen(Rect.fromLTWH(4, 3, w - 8, h * 0.09), (i) => i + kreuzwortAb == 9 ? 'alle 9' : '${i + kreuzwortAb} W.', won ? full.length - kreuzwortAb : -1);
      final gold = {if (won) for (final i in full) ...kreuzwortFelder(l, i)};
      final cell = math.min(w * 0.94 / kreuzwortSeite, h * 0.7 / kreuzwortSeite);
      final ox = (w - cell * kreuzwortSeite) / 2, oy = h * 0.105;
      for (var i = 0; i < l.grid.length; i++) {
        if (l.grid[i].isEmpty) continue;
        final r = Rect.fromLTWH(ox + (i % kreuzwortSeite) * cell, oy + (i ~/ kreuzwortSeite) * cell, cell, cell);
        canvas.drawRect(r, fillOf(gold.contains(i) ? const Color(0xFFFFE082) : set.contains(l.grid[i]) ? const Color(0xFFBBDEFB) : Colors.white));
        canvas.drawRect(r, strokeOf(const Color(0x99241410), 1));
        losText(canvas, r, l.grid[i], _ink, size: 0.72);
      }
      final lh = h * 0.19 / 2;
      for (final (i, c) in l.letters.indexed) {
        final r = Rect.fromLTWH((i % 9) * w / 9, h * 0.81 + (i ~/ 9) * lh, w / 9, lh).deflate(2);
        canvas.drawCircle(r.center, r.shortestSide / 2, fillOf(const Color(0xFFFFF59D)));
        losText(canvas, r, c, _ink, size: 0.55);
      }
    case RubbelKind.zwanzigfach:
      head(Rect.fromLTWH(0, 2, w, h * 0.07), 'GEWINNZAHLEN');
      for (var i = 0; i < 3; i++) {
        final c = Offset(w * (0.27 + i * 0.23), h * 0.15);
        canvas.drawCircle(c, h * 0.065, fillOf(const Color(0xFFFFCC80)));
        losText(canvas, Rect.fromCircle(center: c, radius: h * 0.065), '${l.winningNumbers[i]}', _ink, size: 0.6);
      }
      rule(h * 0.23);
      for (final (i, f) in l.fields.indexed) {
        final r = Rect.fromLTWH((i % 4) * w / 4, h * 0.24 + (i ~/ 4) * h * 0.25, w / 4, h * 0.25).deflate(3);
        field(r, f, showNumber: true);
        if (f.factor > 1) {
          final b = Rect.fromLTWH(r.right - r.width * 0.42, r.top, r.width * 0.42, r.height * 0.27);
          canvas.drawRRect(RRect.fromRectAndRadius(b, const Radius.circular(4)), fillOf(const Color(0xFFBF360C)));
          losText(canvas, b, '${f.factor}×', Colors.white, size: 0.75);
        }
      }
    case RubbelKind.doppelzone:
      for (var z = 0; z < 2; z++) {
        final y = z * h / 2;
        head(Rect.fromLTWH(0, y + 2, w, h * 0.07), 'ZONE ${z + 1}');
        for (var i = 0; i < 6; i++) {
          final r = Rect.fromLTWH((i % 3) * w / 3, y + h * 0.075 + (i ~/ 3) * h * 0.21, w / 3, h * 0.21).deflate(3);
          final f = l.fields[z * 6 + i];
          if (!covered && f.winning) mark(r);
          final frei = f.amount == l.sorte.price;
          losText(canvas, r, frei ? 'Freilos' : losAmount(f.amount), frei ? const Color(0xFF00838F) : _ink, size: frei ? 0.33 : 0.36);
        }
        if (z == 0) rule(h / 2);
      }
    case RubbelKind.symbolkasse:
      final win = covered ? -1 : [for (var k = 0; k < l.sorte.table.length; k++) if (l.grid.where((x) => x == pullSymbole[k]).length >= 3) k].firstOrNull ?? -1;
      final n = l.sorte.table.length;
      for (var i = 0; i < n; i++) {
        final r = Rect.fromLTWH(i * w / n, 2, w / n, h * 0.27).deflate(2);
        if (i == win) mark(r);
        paintLosSymbol(canvas, Rect.fromLTWH(r.left, r.top, r.width, r.height * 0.6), pullSymbole[i]);
        _fit(canvas, Rect.fromLTWH(r.left, r.top + r.height * 0.62, r.width, r.height * 0.32), losAmount(l.sorte.table[i].amount));
      }
      rule(h * 0.29);
      for (final (i, g) in l.grid.indexed) {
        final r = Rect.fromLTWH((i % 4) * w / 4, h * 0.31 + (i ~/ 4) * h * 0.345, w / 4, h * 0.34).deflate(4);
        if (win >= 0 && g == pullSymbole[win]) mark(r);
        paintLosSymbol(canvas, r, g);
      }
    case RubbelKind.viererpack:
      // Spiel 1: Zahlen
      head(Rect.fromLTWH(0, 2, w * 0.6, h * 0.055), 'SPIEL 1: ZAHL TREFFEN');
      for (var i = 0; i < 2; i++) {
        final c = Offset(w * (0.7 + i * 0.17), h * 0.045);
        canvas.drawCircle(c, h * 0.038, fillOf(const Color(0xFFFFD54F)));
        losText(canvas, Rect.fromCircle(center: c, radius: h * 0.038), '${l.winningNumbers[i]}', _ink, size: 0.6);
      }
      for (var i = 0; i < 4; i++) {
        field(Rect.fromLTWH(i * w / 4, h * 0.09, w / 4, h * 0.14).deflate(2), l.fields[i], showNumber: true);
      }
      rule(h * 0.235);
      head(Rect.fromLTWH(0, h * 0.24, w, h * 0.055), 'SPIEL 2: 3 GLEICHE BETRÄGE');
      for (var i = 0; i < 6; i++) {
        final r = Rect.fromLTWH((i % 3) * w / 3, h * 0.295 + (i ~/ 3) * h * 0.1, w / 3, h * 0.1).deflate(2);
        if (!covered && l.fields[4 + i].winning) mark(r);
        losText(canvas, r, losAmount(l.fields[4 + i].amount), _ink, size: 0.5);
      }
      rule(h * 0.505);
      head(Rect.fromLTWH(0, h * 0.51, w, h * 0.055), 'SPIEL 3: KRONE FINDEN');
      for (var i = 0; i < 4; i++) {
        field(Rect.fromLTWH(i * w / 4, h * 0.565, w / 4, h * 0.19).deflate(2), l.fields[10 + i]);
      }
      rule(h * 0.765);
      head(Rect.fromLTWH(0, h * 0.77, w, h * 0.055), 'SPIEL 4: MEHR ALS DIE BANK');
      final z = l.rows.first;
      final r4 = Rect.fromLTWH(0, h * 0.83, w, h * 0.16).deflate(2);
      if (!covered && z.a > z.b) mark(r4);
      losText(canvas, Rect.fromLTWH(w * 0.02, r4.top, w * 0.3, r4.height), 'Du ${z.a}', _ink, size: 0.45);
      losText(canvas, Rect.fromLTWH(w * 0.34, r4.top, w * 0.3, r4.height), 'Bank ${z.b}', _ink, size: 0.45);
      losText(canvas, Rect.fromLTWH(w * 0.66, r4.top, w * 0.32, r4.height), losAmount(z.amount), _brown, size: 0.4);
    case RubbelKind.glueckssieben:
      for (final (i, f) in l.fields.indexed) {
        field(Rect.fromLTWH((i % 5) * w / 5, (i ~/ 5) * h / 2, w / 5, h / 2).deflate(3), f);
      }
    case RubbelKind.traumrente:
      head(Rect.fromLTWH(0, 2, w, h * 0.08), 'MONATSBETRÄGE');
      for (var i = 0; i < 6; i++) {
        final r = Rect.fromLTWH((i % 3) * w / 3, h * 0.1 + (i ~/ 3) * h * 0.29, w / 3, h * 0.29).deflate(4);
        if (!covered && l.fields[i].winning) mark(r);
        losText(canvas, r, losAmount(l.fields[i].amount), _ink, size: 0.32);
      }
      rule(h * 0.7);
      losText(canvas, Rect.fromLTWH(0, h * 0.71, w * 0.5, h * 0.28), 'SO LANGE:', dark, size: 0.26);
      losText(canvas, Rect.fromLTWH(w * 0.45, h * 0.71, w * 0.53, h * 0.28), l.target == 1 ? '1 Monat' : '${l.target} Monate', _ink, size: 0.38);
    case RubbelKind.adventskalender:
      final n = covered ? -1 : l.grid.where((x) => x == 'Stern').length;
      stufen(Rect.fromLTWH(4, 3, w - 8, h * 0.17), (i) => '${i + adventAb} St.', n - adventAb);
      for (final (i, g) in l.grid.indexed) {
        final r = Rect.fromLTWH((i % 6) * w / 6, h * 0.2 + (i ~/ 6) * h * 0.2, w / 6, h * 0.2).deflate(3);
        canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(5)), fillOf(g == 'Stern' && !covered ? const Color(0xFFFFECB3) : const Color(0x14241410)));
        canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(5)), strokeOf(const Color(0x66C62828), 1.2));
        paintLosSymbol(canvas, r.deflate(r.width * 0.12), g);
        losText(canvas, Rect.fromLTWH(r.left + 2, r.top + 1, r.width * 0.34, r.height * 0.26), '${i + 1}', dark, size: 0.85);
      }
    default:
      break;
  }
}

/// Text, der bei Bedarf schmaler wird, damit er ins Rechteck passt.
void _fit(Canvas canvas, Rect r, String text) => losText(canvas, r, text, _brown, size: math.min(0.8, r.width / (r.height * 0.52 * math.max(1, text.length))));
