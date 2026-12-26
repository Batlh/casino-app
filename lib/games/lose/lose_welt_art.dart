import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../ui/widgets.dart' show paintSuit;
import '../cards/hand_eval.dart';
import '../cards/playing_card.dart';
import '../slots/art_kit.dart';
import 'lose_art.dart';
import 'lose_engine.dart';

const _ink = Color(0xFF241410);
const _brown = Color(0xFF6D4C41);
const _gelb = Color(0xFFFFD54F);
const _blass = Color(0x14241410);
const _wegFarben = [Color(0xFFC62828), Color(0xFF1565C0), Color(0xFF2E7D32), Color(0xFFEF6C00), Color(0xFF6A1B9A)];
const _haende = ['Höchste Karte', 'Paar', 'Zwei Paare', 'Drilling', 'Straße', 'Flush', 'Full House', 'Vierling', 'Straight Flush', 'Royal Flush'];

/// Seitenverhältnis (Höhe/Breite) der Spielfläche.
double? weltAspect(RubbelKind k) => switch (k) {
      RubbelKind.farbrouten => 1.3,
      RubbelKind.hochdruck => 0.75,
      RubbelKind.pokalleiter => 0.95,
      RubbelKind.segmentrad => 1.0,
      RubbelKind.wunschzahl => 1.1,
      RubbelKind.grossesrad => 1.3,
      RubbelKind.zeilensumme => 1.05,
      RubbelKind.tresorknacker => 1.3,
      RubbelKind.sammelkalender => 1.25,
      RubbelKind.siebenjagd => 1.05,
      RubbelKind.pferderennen => 1.25,
      RubbelKind.schatzkarte => 1.45,
      RubbelKind.bingofiguren => 1.5,
      RubbelKind.muenzsumme => 0.9,
      RubbelKind.puzzlebild => 1.35,
      RubbelKind.schluesselkammer => 1.1,
      RubbelKind.kugelfall => 1.15,
      RubbelKind.preistoepfe => 0.95,
      RubbelKind.rezeptbuch => 1.35,
      RubbelKind.koordinatenfund => 1.4,
      RubbelKind.bildertafel => 1.45,
      RubbelKind.geisterlabyrinth => 1.05,
      RubbelKind.pokertisch => 1.05,
      RubbelKind.lospaeckchen => 1.1,
      RubbelKind.dreieckslos => 1.05,
      RubbelKind.ballonjagd => 0.95,
      RubbelKind.viererreihen => 1.4,
      RubbelKind.golfrunde => 1.05,
      _ => null,
    };

/// Teil unter der Rubbelschicht; Tafeln, Karten und Gewinnlisten bleiben sichtbar.
Rect? weltCover(RubbelKind k) => switch (k) {
      RubbelKind.farbrouten => const Rect.fromLTRB(0, 0, 1, 0.33),
      RubbelKind.pokalleiter => const Rect.fromLTRB(0, 0.2, 1, 1),
      RubbelKind.tresorknacker => const Rect.fromLTRB(0, 0, 1, 0.3),
      RubbelKind.sammelkalender => const Rect.fromLTRB(0, 0.21, 1, 1),
      RubbelKind.siebenjagd => const Rect.fromLTRB(0, 0.18, 1, 1),
      RubbelKind.pferderennen => const Rect.fromLTRB(0, 0.74, 1, 1),
      RubbelKind.schatzkarte => const Rect.fromLTRB(0, 0, 1, 0.19),
      RubbelKind.bingofiguren => const Rect.fromLTRB(0, 0, 1, 0.24),
      RubbelKind.puzzlebild => const Rect.fromLTRB(0, 0, 1, 0.2),
      RubbelKind.rezeptbuch => const Rect.fromLTRB(0, 0, 1, 0.36),
      RubbelKind.koordinatenfund => const Rect.fromLTRB(0, 0.18, 1, 1),
      RubbelKind.bildertafel => const Rect.fromLTRB(0, 0, 1, 0.27),
      RubbelKind.ballonjagd => const Rect.fromLTRB(0, 0.2, 1, 1),
      RubbelKind.viererreihen => const Rect.fromLTRB(0, 0.11, 1, 0.37),
      _ => null,
    };

/// Rechteck der Zelle [i] in einem Raster mit [n] Spalten und [m] Zeilen.
Rect _zelle(Rect r, int n, int m, int i, [double rand = 2]) =>
    Rect.fromLTWH(r.left + (i % n) * r.width / n, r.top + (i ~/ n) * r.height / m, r.width / n, r.height / m).deflate(rand);

String _feldName(int f) => '${'ABCDEF'[f % kartenSeite]}${f ~/ kartenSeite + 1}';

void _karte(Canvas canvas, Rect r, PlayingCard k) {
  final c = Rect.fromCenter(center: r.center, width: math.min(r.width, r.height * 0.7), height: math.min(r.height, r.width / 0.7)).deflate(2);
  final rr = RRect.fromRectAndRadius(c, Radius.circular(c.width * 0.12));
  canvas.drawRRect(rr, fillOf(Colors.white));
  canvas.drawRRect(rr, strokeOf(const Color(0x88241410), 1.2));
  final ink = k.isRed ? const Color(0xFFC62828) : _ink;
  final t = switch (k.rank) { 14 => 'A', 13 => 'K', 12 => 'D', 11 => 'B', _ => '${k.rank}' };
  losText(canvas, Rect.fromLTWH(c.left, c.top + c.height * 0.04, c.width, c.height * 0.5), t, ink, size: 0.7);
  paintSuit(canvas, Rect.fromCenter(center: Offset(c.center.dx, c.top + c.height * 0.74), width: c.width * 0.45, height: c.width * 0.45), k.suit, ink);
}

/// Zeichnet ein Los der Sorten aus aller Welt.
void paintWeltLos(Canvas canvas, Size size, RubbelLos l, {required bool covered, required void Function(Rect) mark, double lauf = 1}) {
  final w = size.width, h = size.height;
  final dark = Color(l.sorte.colors[0]);
  final amounts = [for (final p in l.sorte.table) p.amount];
  final treffer = covered ? const <int>[] : weltTreffer(l);
  final ruf = covered ? const <int>{} : l.calls.toSet();

  void kopf(Rect r, String t) => losText(canvas, r, t, dark, size: 0.72);
  void text(Rect r, String t, {Color farbe = _ink, double s = 0.5}) => losText(canvas, r, t, farbe, size: s);
  void betrag(Rect r, int v, {double s = 0.5}) => losText(canvas, r, losAmount(v), _brown, size: s);
  void linie(double y) => canvas.drawLine(Offset(8, y), Offset(w - 8, y), strokeOf(const Color(0x33241410), 1));
  void kasten(Rect r, Color c, {Color rand = const Color(0x44241410), double rund = 5}) {
    final rr = RRect.fromRectAndRadius(r, Radius.circular(rund));
    canvas.drawRRect(rr, fillOf(c));
    canvas.drawRRect(rr, strokeOf(rand, 1));
  }

  void kugel(Rect r, String t, {Color farbe = _gelb, Color schrift = _ink}) {
    final o = Rect.fromCircle(center: r.center, radius: r.shortestSide / 2);
    canvas.drawCircle(o.center, o.width / 2, fillOf(farbe));
    canvas.drawCircle(o.center, o.width / 2, strokeOf(const Color(0x55241410), 1));
    losText(canvas, o.deflate(o.width * 0.1), t, schrift, size: 0.62);
  }

  /// Gewinnliste in einer Zeile, Stufe [hit] hervorgehoben.
  void stufen(Rect r, String Function(int) label, int hit) {
    for (var i = 0; i < amounts.length; i++) {
      final c = _zelle(r, amounts.length, 1, i, 1.5);
      kasten(c, !covered && i == hit ? _gelb : _blass, rand: const Color(0x00000000));
      losText(canvas, Rect.fromLTWH(c.left + 3, c.top, c.width - 6, c.height * 0.5), label(i), dark, size: 0.68);
      betrag(Rect.fromLTWH(c.left + 2, c.top + c.height * 0.5, c.width - 4, c.height * 0.48), amounts[i], s: 0.68);
    }
  }

  /// Losgewinn am unteren Rand.
  void losgewinn(double y, bool gewonnen) {
    final r = Rect.fromLTWH(0, y, w, h - y).deflate(4);
    if (!covered && gewonnen) mark(r);
    linie(y);
    text(Rect.fromLTWH(r.left, r.top, r.width * 0.45, r.height), 'LOSGEWINN', farbe: _brown, s: 0.34);
    text(Rect.fromLTWH(r.left + r.width * 0.45, r.top, r.width * 0.55, r.height), losAmount(l.value));
  }

  switch (l.sorte.kind) {
    case RubbelKind.farbrouten:
      kopf(Rect.fromLTWH(0, 2, w, h * 0.045), 'DEINE 21 GLÜCKSZAHLEN');
      for (final (i, z) in l.calls.indexed) {
        kugel(_zelle(Rect.fromLTWH(4, h * 0.05, w - 8, h * 0.275), 7, 3, i, 1.5), '$z');
      }
      for (var i = 0; i < farbWege; i++) {
        final r = Rect.fromLTWH(0, h * 0.345 + i * h * 0.13, w, h * 0.125).deflate(2);
        if (treffer.contains(i)) mark(r);
        final y = r.center.dy;
        canvas.drawLine(Offset(r.left + 14, y), Offset(w * 0.68, y), strokeOf(_wegFarben[i].withValues(alpha: 0.5), 6));
        for (var k = 0; k < 4; k++) {
          final z = l.card[i * 4 + k];
          final an = ruf.contains(z);
          kugel(Rect.fromCenter(center: Offset(w * (0.1 + k * 0.165), y), width: r.height * 0.86, height: r.height * 0.86), '$z',
              farbe: an ? _wegFarben[i] : Colors.white, schrift: an ? Colors.white : _wegFarben[i]);
        }
        betrag(Rect.fromLTWH(w * 0.7, r.top, w * 0.28, r.height), l.rows[i].amount);
      }
    case RubbelKind.hochdruck:
      for (final (i, f) in l.fields.indexed) {
        final r = _zelle(Offset.zero & size, 3, 2, i, 4);
        kasten(r, _blass);
        if (!covered && f.winning) mark(r);
        if (f.symbol == 'Joker') {
          canvas.drawPath(starPath(r.center.translate(0, -r.height * 0.1), r.width * 0.26), fillOf(const Color(0xFFFF6F00)));
          text(Rect.fromLTWH(r.left, r.bottom - r.height * 0.3, r.width, r.height * 0.26), 'JOKER', farbe: const Color(0xFFBF360C), s: 0.75);
        } else {
          final frei = f.amount == l.sorte.price;
          text(r, frei ? 'Freilos' : losAmount(f.amount), farbe: frei ? const Color(0xFF00695C) : _ink, s: 0.27);
        }
      }
    case RubbelKind.pokalleiter:
      final n = l.grid.where((x) => x == 'Pokal').length;
      stufen(Rect.fromLTWH(4, 3, w - 8, h * 0.17), (i) => '${i + pokalAb} Pokale', n - pokalAb);
      for (final (i, g) in l.grid.indexed) {
        final r = _zelle(Rect.fromLTWH(0, h * 0.2, w, h * 0.8), 3, 2, i, 4);
        kasten(r, _blass);
        if (!covered && n >= pokalAb && g == 'Pokal') mark(r);
        paintLosSymbol(canvas, r.deflate(6), g);
      }
    case RubbelKind.segmentrad:
      final c = Offset(w / 2, h / 2), rad = math.min(w, h) / 2 - 4;
      for (var i = 0; i < 6; i++) {
        final a = -math.pi / 2 + i * math.pi / 3;
        final p = Path()
          ..moveTo(c.dx, c.dy)
          ..arcTo(Rect.fromCircle(center: c, radius: rad), a, math.pi / 3, false)
          ..close();
        final an = treffer.contains(i);
        canvas.drawPath(p, fillOf(an ? _gelb : i.isEven ? const Color(0xFFFCE4EC) : const Color(0xFFFFF3E0)));
        canvas.drawPath(p, strokeOf(an ? const Color(0xFFFF8F00) : dark.withValues(alpha: 0.5), an ? 3 : 1.5));
        final m = a + math.pi / 6;
        for (var k = 0; k < 3; k++) {
          final q = m + (k - 1) * 0.3;
          final o = c + Offset(math.cos(q), math.sin(q)) * rad * 0.8;
          paintLosSymbol(canvas, Rect.fromCircle(center: o, radius: rad * 0.125), l.grid[i * 3 + k]);
        }
        betrag(Rect.fromCenter(center: c + Offset(math.cos(m), math.sin(m)) * rad * 0.49, width: rad * 0.42, height: rad * 0.16), l.rows[i].amount, s: 0.8);
      }
      kugel(Rect.fromCircle(center: c, radius: rad * 0.23), '× ${l.target}', farbe: dark, schrift: Colors.white);
    case RubbelKind.wunschzahl:
      kopf(Rect.fromLTWH(0, 2, w * 0.68, h * 0.12), 'DEINE WUNSCHZAHL');
      kugel(Rect.fromLTWH(w * 0.72, 3, h * 0.12, h * 0.12), '${l.target}', farbe: dark, schrift: Colors.white);
      linie(h * 0.14);
      for (var i = 0; i < 5; i++) {
        final r = Rect.fromLTWH(0, h * 0.145 + i * h * 0.17, w, h * 0.168).deflate(2);
        final an = treffer.contains(i);
        if (an) mark(r);
        for (var k = 0; k < 4; k++) {
          final z = l.card[i * 4 + k];
          final c = Rect.fromLTWH(r.left + 4 + k * w * 0.155, r.top + 3, w * 0.145, r.height - 6);
          kasten(c, !covered && z == l.target ? _gelb : Colors.white);
          text(c, '$z', s: 0.6);
        }
        final n = l.card.skip(i * 4).take(4).where((x) => x == l.target).length;
        betrag(Rect.fromLTWH(w * 0.65, r.top, w * 0.33, r.height), l.rows[i].amount, s: 0.38);
        if (an && n > 2) text(Rect.fromLTWH(w * 0.86, r.top, w * 0.12, r.height * 0.36), '× ${wunschFaktor[n]}', farbe: const Color(0xFFBF360C), s: 0.8);
      }
    case RubbelKind.grossesrad:
      final dreht = l.grid.where((x) => x == 'Rad').length >= 3;
      for (final (i, g) in l.grid.indexed) {
        final r = _zelle(Rect.fromLTWH(0, 0, w, h * 0.27), 6, 1, i, 3);
        kasten(r, _blass);
        if (dreht && !covered && g == 'Rad') mark(r);
        paintLosSymbol(canvas, r.deflate(2), g);
      }
      final c = Offset(w / 2, h * 0.66), rad = h * 0.295;
      final n = amounts.length;
      // Bei drei Rädern dreht es sich nach dem Aufrubbeln ([lauf] 0 bis 1) und bleibt mit dem ausgelosten Feld unter dem Zeiger stehen
      final ruhe = covered || (dreht && lauf <= 0);
      final stand = ruhe ? 0.0 : dreht ? (l.target + 4.0 * n) * Curves.easeOutCubic.transform(lauf) : 0.0;
      final steht = !covered && lauf >= 1;
      for (var i = 0; i < n; i++) {
        final a = -math.pi / 2 + (i - stand - 0.5) * 2 * math.pi / n;
        final p = Path()
          ..moveTo(c.dx, c.dy)
          ..arcTo(Rect.fromCircle(center: c, radius: rad), a, 2 * math.pi / n, false)
          ..close();
        canvas.drawPath(p, fillOf(steht && treffer.contains(i) ? _gelb : _wegFarben[i % 5].withValues(alpha: 0.28 + 0.12 * (i % 2))));
        canvas.drawPath(p, strokeOf(dark, 1.5));
        final m = a + math.pi / n;
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(m + math.pi / 2);
        text(Rect.fromCenter(center: Offset(0, -rad * 0.72), width: rad * 0.6, height: rad * 0.2), losAmount(amounts[i]), s: 0.85);
        canvas.restore();
      }
      canvas.drawCircle(c, rad * 0.14, fillOf(dark));
      canvas.drawPath(
        Path()
          ..moveTo(c.dx - 12, c.dy - rad - 10)
          ..lineTo(c.dx + 12, c.dy - rad - 10)
          ..lineTo(c.dx, c.dy - rad + 12)
          ..close(),
        fillOf(const Color(0xFFD50000)),
      );
    case RubbelKind.zeilensumme:
      for (var i = 0; i < 6; i++) {
        final r = Rect.fromLTWH(0, i * h / 6, w, h / 6).deflate(2);
        if (treffer.contains(i)) mark(r);
        for (var k = 0; k < 3; k++) {
          final c = Rect.fromLTWH(r.left + 4 + k * w * 0.15, r.top + 3, w * 0.13, r.height - 6);
          kasten(c, Colors.white);
          text(c, '${l.card[i * 3 + k]}', s: 0.6);
        }
        final sum = l.card[i * 3] + l.card[i * 3 + 1] + l.card[i * 3 + 2];
        text(Rect.fromLTWH(w * 0.48, r.top, w * 0.18, r.height), '= $sum', farbe: dark, s: 0.42);
        betrag(Rect.fromLTWH(w * 0.67, r.top, w * 0.31, r.height), l.rows[i].amount, s: 0.4);
        if (i > 0) linie(i * h / 6);
      }
    case RubbelKind.tresorknacker:
      kopf(Rect.fromLTWH(0, 2, w, h * 0.05), 'DEINE SYMBOLE');
      for (final (i, g) in l.letters.indexed) {
        paintLosSymbol(canvas, _zelle(Rect.fromLTWH(w * 0.1, h * 0.055, w * 0.8, h * 0.24), 4, 2, i, 2), g);
      }
      for (var i = 0; i < 5; i++) {
        final r = Rect.fromLTWH(0, h * 0.31 + i * h * 0.137, w, h * 0.135).deflate(2);
        kasten(r, const Color(0xFFECEFF1), rand: dark);
        if (treffer.contains(i)) mark(r);
        for (var k = 0; k < 3; k++) {
          final c = Rect.fromLTWH(r.left + 6 + k * w * 0.19, r.top + 3, w * 0.17, r.height - 6);
          final g = l.grid[i * 3 + k];
          kasten(c, !covered && l.letters.contains(g) ? const Color(0xFFFFECB3) : Colors.white);
          paintLosSymbol(canvas, c, g);
        }
        betrag(Rect.fromLTWH(w * 0.62, r.top, w * 0.35, r.height), l.rows[i].amount, s: 0.45);
      }
    case RubbelKind.sammelkalender:
      for (var i = 0; i < 7; i++) {
        final r = _zelle(Rect.fromLTWH(0, 0, w, h * 0.2), 7, 1, i, 1.5);
        kasten(r, _blass, rand: const Color(0x00000000));
        if (treffer.contains(i)) mark(r);
        losText(canvas, Rect.fromLTWH(r.left, r.top, r.width, r.height * 0.27), '${kalenderZiel[i]} ×', dark, size: 0.85);
        paintLosSymbol(canvas, Rect.fromLTWH(r.left, r.top + r.height * 0.25, r.width, r.height * 0.45), kalenderSymbole[i]);
        betrag(Rect.fromLTWH(r.left, r.top + r.height * 0.72, r.width, r.height * 0.26), amounts[i], s: 0.75);
      }
      for (final (i, g) in l.grid.indexed) {
        final r = _zelle(Rect.fromLTWH(2, h * 0.215, w - 4, h * 0.78), 7, 5, i, 2);
        final an = treffer.any((t) => kalenderSymbole[t] == g);
        kasten(r, an ? const Color(0xFFFFE082) : _blass, rand: dark.withValues(alpha: 0.4));
        paintLosSymbol(canvas, Rect.fromLTWH(r.left + 3, r.top + r.height * 0.2, r.width - 6, r.height * 0.78), g);
        text(Rect.fromLTWH(r.left + 2, r.top + 1, r.width * 0.36, r.height * 0.28), '${i + 1}', farbe: dark, s: 0.8);
      }
    case RubbelKind.siebenjagd:
      final n = l.card.where((x) => x == 7).length;
      stufen(Rect.fromLTWH(4, 3, w - 8, h * 0.15), (i) => '${i + siebenAb} × 7', n - siebenAb);
      for (final (i, z) in l.card.indexed) {
        final r = _zelle(Rect.fromLTWH(2, h * 0.185, w - 4, h * 0.81), 6, 5, i, 2);
        kasten(r, !covered && z == 7 ? (n >= siebenAb ? _gelb : const Color(0xFFFFECB3)) : _blass, rand: const Color(0x00000000));
        text(r, '$z', farbe: z == 7 ? const Color(0xFFC62828) : _ink, s: 0.6);
      }
    case RubbelKind.pferderennen:
      for (var i = 0; i < 6; i++) {
        final r = Rect.fromLTWH(0, i * h * 0.12, w, h * 0.118).deflate(2);
        if (treffer.contains(i)) mark(r);
        final n = covered ? 0 : l.calls.where((x) => x == i + 1).length;
        final c = Rect.fromLTWH(r.left + 2, r.top + 2, r.height - 4, r.height - 4);
        kugel(c, '${i + 1}', farbe: _wegFarben[i % 5], schrift: Colors.white);
        final x0 = r.left + r.height + 2, b = w * 0.105;
        // Rechtsbündig: Alle Pferde haben dasselbe Ziel, die mit längerem Weg starten weiter hinten
        final start = x0 + (5 - pferdBahn[i]) * b;
        for (var k = 0; k <= pferdBahn[i]; k++) {
          final f = Rect.fromLTWH(start + k * b, r.top + 2, b, r.height - 4).deflate(1);
          kasten(f, k == pferdBahn[i] ? const Color(0xFFFFF59D) : k.isEven ? const Color(0xFFC8E6C9) : const Color(0xFFDCEDC8));
          if (k == pferdBahn[i]) text(Rect.fromLTWH(f.left, f.top, f.width, f.height), 'ZIEL', farbe: dark, s: 0.3);
        }
        final p = math.min(n, pferdBahn[i]);
        paintLosSymbol(canvas, Rect.fromLTWH(start + p * b, r.top + 1, b, r.height - 2), 'Pferd');
        betrag(Rect.fromLTWH(w * 0.77, r.top, w * 0.22, r.height), l.rows[i].amount, s: 0.42);
      }
      kopf(Rect.fromLTWH(0, h * 0.74, w, h * 0.045), 'STARTNUMMERN');
      for (final (i, z) in l.calls.indexed) {
        kugel(_zelle(Rect.fromLTWH(4, h * 0.788, w - 8, h * 0.205), 8, 2, i, 2), '$z', farbe: _wegFarben[(z - 1) % 5], schrift: Colors.white);
      }
    case RubbelKind.schatzkarte:
      for (final (i, f) in l.calls.indexed) {
        final r = _zelle(Rect.fromLTWH(3, 2, w - 6, h * 0.185), 7, 2, i, 2);
        kasten(r, const Color(0xFFFFF3E0));
        text(r, _feldName(f), s: 0.55);
      }
      final kante = math.min((w - 24) / 6, h * 0.57 / 6.4);
      final ox = (w - kante * 6) / 2 + 6, oy = h * 0.235;
      for (var i = 0; i < 6; i++) {
        text(Rect.fromLTWH(ox + i * kante, oy - h * 0.035, kante, h * 0.033), 'ABCDEF'[i], farbe: dark, s: 0.95);
        text(Rect.fromLTWH(ox - 18, oy + i * kante, 14, kante), '${i + 1}', farbe: dark, s: 0.42);
      }
      for (var f = 0; f < 36; f++) {
        final r = Rect.fromLTWH(ox + (f % 6) * kante, oy + (f ~/ 6) * kante, kante, kante).deflate(0.7);
        final fig = l.card[f];
        canvas.drawRect(r, fillOf(fig < 0 ? const Color(0xFFB3E5FC) : _wegFarben[fig].withValues(alpha: treffer.contains(fig) ? 1 : 0.45)));
        if (fig >= 0) text(r, '${fig + 1}', farbe: Colors.white, s: 0.5);
        if (ruf.contains(f)) {
          final p = strokeOf(fig < 0 ? const Color(0xFF455A64) : _ink, 2.5);
          final q = r.deflate(kante * 0.22);
          canvas.drawLine(q.topLeft, q.bottomRight, p);
          canvas.drawLine(q.topRight, q.bottomLeft, p);
        }
      }
      for (final (i, f) in schatzFiguren.indexed) {
        final r = _zelle(Rect.fromLTWH(2, h * 0.85, w - 4, h * 0.145), 5, 1, i, 2);
        kasten(r, _wegFarben[i].withValues(alpha: 0.18));
        if (treffer.contains(i)) mark(r);
        text(Rect.fromLTWH(r.left + 1, r.top + 1, r.width - 2, r.height * 0.45), '${i + 1} ${f.$1}', farbe: _wegFarben[i], s: 0.62);
        betrag(Rect.fromLTWH(r.left, r.top + r.height * 0.48, r.width, r.height * 0.46), l.rows[i].amount, s: 0.68);
      }
    case RubbelKind.bingofiguren:
      for (final (i, z) in l.calls.indexed) {
        kugel(_zelle(Rect.fromLTWH(3, 2, w - 6, h * 0.235), 8, 3, i, 1.5), '$z', farbe: const Color(0xFFD1C4E9));
      }
      bool an(int f) => !covered && (f == 12 || ruf.contains(l.card[f]));
      final figur = treffer.isEmpty ? -1 : treffer.last;
      final gold = switch (figur) {
        0 => {for (final li in bingoLinien) if (li.every(an)) ...li},
        1 => bingoEcken.toSet(),
        2 => bingoX.toSet(),
        _ => const <int>{},
      };
      for (var i = 0; i < 5; i++) {
        text(Rect.fromLTWH(w * 0.08 + i * w * 0.168, h * 0.25, w * 0.168, h * 0.045), 'BINGO'[i], farbe: dark, s: 0.95);
      }
      for (var f = 0; f < 25; f++) {
        final r = _zelle(Rect.fromLTWH(w * 0.08, h * 0.297, w * 0.84, h * 0.53), 5, 5, f, 1.5);
        kasten(r, gold.contains(f) ? _gelb : an(f) ? const Color(0xFFB39DDB) : Colors.white);
        text(r, f == 12 ? 'FREI' : '${l.card[f]}', farbe: f == 12 ? dark : _ink, s: f == 12 ? 0.3 : 0.52);
      }
      for (final (i, n) in const ['Linie', '4 Ecken', 'X'].indexed) {
        final r = _zelle(Rect.fromLTWH(w * 0.04, h * 0.84, w * 0.92, h * 0.155), 3, 1, i, 3);
        kasten(r, _blass);
        if (figur == i) mark(r);
        text(Rect.fromLTWH(r.left, r.top, r.width, r.height * 0.48), n, farbe: dark, s: 0.66);
        betrag(Rect.fromLTWH(r.left, r.top + r.height * 0.48, r.width, r.height * 0.48), l.rows[i].amount, s: 0.7);
      }
    case RubbelKind.muenzsumme:
      for (final (i, m) in l.card.indexed) {
        final r = _zelle(Rect.fromLTWH(0, 0, w, h * 0.66), 3, 2, i, 6);
        final q = squareIn(r);
        goldCoin(canvas, q);
        text(q, '$m', s: 0.4);
      }
      final sum = l.card.fold(0, (a, b) => a + b);
      text(Rect.fromLTWH(0, h * 0.67, w, h * 0.13), 'Summe $sum', farbe: dark, s: 0.6);
      losgewinn(h * 0.81, sum > 100);
    case RubbelKind.puzzlebild:
      for (final (i, z) in l.calls.indexed) {
        kugel(_zelle(Rect.fromLTWH(3, 2, w - 6, h * 0.195), 8, 2, i, 2), '$z', farbe: const Color(0xFFB3E5FC));
      }
      for (var b = 0; b < 4; b++) {
        final r = _zelle(Rect.fromLTWH(0, h * 0.205, w, h * 0.79), 2, 2, b, 3);
        kasten(r, _blass);
        if (treffer.contains(b)) mark(r);
        final bild = Rect.fromLTWH(r.left + 5, r.top + 5, r.width - 10, r.height * 0.76);
        for (var k = 0; k < 6; k++) {
          final t = _zelle(bild, 3, 2, k, 0.8);
          final offen = ruf.contains(l.card[b * 6 + k]);
          canvas.drawRect(t, fillOf(offen ? const Color(0xFFFFFDE7) : const Color(0xFFCFD8DC)));
          if (offen) {
            canvas.save();
            canvas.clipRect(t);
            paintLosSymbol(canvas, bild, l.grid[b]);
            canvas.restore();
          }
        }
        for (var k = 0; k < 6; k++) {
          final t = _zelle(bild, 3, 2, k, 0.8);
          final z = l.card[b * 6 + k];
          canvas.drawRect(t, strokeOf(const Color(0x66241410), 1));
          if (!ruf.contains(z)) text(t, '$z', farbe: const Color(0xFF455A64), s: 0.42);
        }
        betrag(Rect.fromLTWH(r.left, r.bottom - r.height * 0.2, r.width, r.height * 0.18), l.rows[b].amount, s: 0.85);
      }
    case RubbelKind.schluesselkammer:
      final n = l.calls.where((x) => x == 1).length;
      for (var i = 0; i < 5; i++) {
        final zu = !covered && i - 2 > n;
        final r = Rect.fromLTWH(i * w / 5, 0, w / 5, h * 0.8).deflate(2);
        kasten(r, i < 3 ? _blass : const Color(0x33FFB300), rand: i < 3 ? const Color(0x44241410) : const Color(0xFFFF8F00));
        if (treffer.contains(i)) mark(r);
        for (var k = 0; k < 3; k++) {
          paintLosSymbol(canvas, Rect.fromLTWH(r.left, r.top + 3 + k * r.height * 0.265, r.width, r.height * 0.25), l.grid[i * 3 + k]);
        }
        betrag(Rect.fromLTWH(r.left, r.bottom - r.height * 0.19, r.width, r.height * 0.17), l.rows[i].amount, s: 0.42);
        if (zu) {
          canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(5)), fillOf(const Color(0xAA455A64)));
          text(Rect.fromLTWH(r.left, r.center.dy - 14, r.width, 28), 'ZU', farbe: Colors.white, s: 0.8);
        }
      }
      for (var i = 0; i < 3; i++) {
        final r = Rect.fromLTWH(i * w / 5, h * 0.81, w / 5, h * 0.18).deflate(2);
        kasten(r, l.calls[i] == 1 ? const Color(0xFFFFECB3) : _blass);
        if (l.calls[i] == 1) {
          paintLosSymbol(canvas, r, 'Schlüssel');
        } else {
          text(r, '–', farbe: _brown);
        }
      }
      text(Rect.fromLTWH(w * 0.61, h * 0.81, w * 0.38, h * 0.18), n == 1 ? '1 Schlüssel' : '$n Schlüssel', farbe: dark, s: 0.34);
    case RubbelKind.kugelfall:
      final b = w / kugelFaecher;
      double x(int reihe, int rechts) => w / 2 + (rechts - reihe / 2) * b;
      double y(int reihe) => h * (0.07 + reihe * 0.165);
      for (var r = 0; r < 4; r++) {
        for (var k = 0; k <= r; k++) {
          canvas.drawCircle(Offset(x(r, k), y(r) + h * 0.06), 5, fillOf(dark.withValues(alpha: 0.65)));
        }
      }
      for (final (i, weg) in l.calls.indexed) {
        final farbe = [..._wegFarben, const Color(0xFF00838F), const Color(0xFF4E342E)][i];
        final v = (i - 3) * 2.6;
        final p = Path()..moveTo(w / 2 + v, 0);
        var rechts = 0;
        for (var r = 0; r < 4; r++) {
          p.lineTo(x(r, rechts) + v, y(r));
          rechts += weg >> r & 1;
        }
        p.lineTo(x(4, rechts) + v, h * 0.72);
        canvas.drawPath(p, strokeOf(farbe.withValues(alpha: 0.6), 2));
        final platz = l.calls.take(i).where((q) => kugelFach(q) == rechts).length;
        final m = Offset(rechts * b + b * (0.24 + platz * 0.26), h * 0.79);
        canvas.drawCircle(m, b * 0.12, fillOf(farbe));
      }
      for (var i = 0; i < kugelFaecher; i++) {
        final r = Rect.fromLTWH(i * b, h * 0.725, b, h * 0.27).deflate(2);
        canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(5)), strokeOf(dark, 1.5));
        if (treffer.contains(i)) mark(r);
        betrag(Rect.fromLTWH(r.left, r.top + r.height * 0.5, r.width, r.height * 0.45), l.rows[i].amount, s: 0.48);
      }
    case RubbelKind.preistoepfe:
      kopf(Rect.fromLTWH(0, 3, w, h * 0.08), 'GEWINNZAHLEN');
      for (final (i, z) in l.winningNumbers.indexed) {
        kugel(_zelle(Rect.fromLTWH(w * 0.05, h * 0.095, w * 0.9, h * 0.2), 5, 1, i, 3), '$z');
      }
      linie(h * 0.315);
      for (var i = 0; i < 3; i++) {
        final r = Rect.fromLTWH(i * w / 3, h * 0.33, w / 3, h * 0.65).deflate(4);
        if (treffer.contains(i)) mark(r);
        final topf = Path()
          ..moveTo(r.left + r.width * 0.12, r.top + r.height * 0.3)
          ..quadraticBezierTo(r.left - r.width * 0.02, r.bottom - 4, r.center.dx, r.bottom - 4)
          ..quadraticBezierTo(r.right + r.width * 0.02, r.bottom - 4, r.right - r.width * 0.12, r.top + r.height * 0.3)
          ..close();
        shaded(canvas, topf, const Color(0xFFFFAB91), const Color(0xFFBF360C));
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(r.left + r.width * 0.04, r.top + r.height * 0.22, r.width * 0.92, r.height * 0.11), const Radius.circular(6)), fillOf(const Color(0xFF8D2F0F)));
        text(Rect.fromLTWH(r.left, r.top, r.width, r.height * 0.21), losAmount(l.rows[i].amount), s: 0.7);
        for (final (k, z) in [l.rows[i].a, l.rows[i].b].indexed) {
          final o = Rect.fromCenter(center: Offset(r.left + r.width * (0.3 + k * 0.4), r.top + r.height * 0.6), width: r.width * 0.36, height: r.width * 0.36);
          kugel(o, '$z', farbe: !covered && l.winningNumbers.contains(z) ? _gelb : Colors.white);
        }
      }
    case RubbelKind.rezeptbuch:
      kopf(Rect.fromLTWH(0, 2, w, h * 0.055), 'DEINE ZUTATEN');
      for (final (i, z) in l.letters.indexed) {
        final r = _zelle(Rect.fromLTWH(3, h * 0.06, w - 6, h * 0.295), 3, 3, i, 2);
        kasten(r, const Color(0xFFF1F8E9), rund: 10);
        text(r.deflate(3), z, s: 0.6);
      }
      for (var i = 0; i < 5; i++) {
        final r = Rect.fromLTWH(0, h * 0.37 + i * h * 0.125, w, h * 0.123).deflate(2);
        kasten(r, const Color(0xFFFFFDE7));
        if (treffer.contains(i)) mark(r);
        final z = rezepte.firstWhere((x) => x.$1 == l.words[i]).$2;
        losText(canvas, Rect.fromLTWH(r.left + 4, r.top + 1, w * 0.66, r.height * 0.5), l.words[i], dark, size: 0.75);
        for (var k = 0; k < 3; k++) {
          final hat = !covered && l.letters.contains(z[k]);
          final c = Rect.fromLTWH(r.left + 4 + k * w * 0.225, r.top + r.height * 0.52, w * 0.22, r.height * 0.42);
          kasten(c, hat ? const Color(0xFFAED581) : _blass, rand: const Color(0x00000000));
          text(Rect.fromLTWH(c.left + 2, c.top, c.width - 4, c.height), z[k], s: 0.78);
        }
        betrag(Rect.fromLTWH(w * 0.71, r.top, w * 0.27, r.height), l.rows[i].amount, s: 0.4);
      }
    case RubbelKind.koordinatenfund:
      for (var i = 0; i < 7; i++) {
        final r = _zelle(Rect.fromLTWH(0, 0, w, h * 0.17), 7, 1, i, 1.5);
        kasten(r, _blass, rand: const Color(0x00000000));
        if (treffer.contains(i)) mark(r);
        paintLosSymbol(canvas, Rect.fromLTWH(r.left, r.top, r.width, r.height * 0.66), pullSymbole[i]);
        betrag(Rect.fromLTWH(r.left, r.top + r.height * 0.67, r.width, r.height * 0.3), amounts[i], s: 0.75);
      }
      for (final (i, f) in l.calls.indexed) {
        final r = _zelle(Rect.fromLTWH(3, h * 0.185, w - 6, h * 0.15), 6, 2, i, 2);
        kasten(r, const Color(0xFFF0F4C3));
        text(r, _feldName(f), s: 0.6);
      }
      final kante = math.min((w - 24) / 6, h * 0.61 / 6);
      final ox = (w - kante * 6) / 2 + 6, oy = h * 0.375;
      for (var i = 0; i < 6; i++) {
        text(Rect.fromLTWH(ox + i * kante, oy - h * 0.034, kante, h * 0.032), 'ABCDEF'[i], farbe: dark, s: 0.95);
        text(Rect.fromLTWH(ox - 18, oy + i * kante, 14, kante), '${i + 1}', farbe: dark, s: 0.42);
      }
      for (var f = 0; f < 36; f++) {
        final r = Rect.fromLTWH(ox + (f % 6) * kante, oy + (f ~/ 6) * kante, kante, kante).deflate(1);
        final an = ruf.contains(f);
        final gewinnt = an && treffer.any((t) => pullSymbole[t] == l.grid[f]);
        kasten(r, gewinnt ? _gelb : an ? const Color(0xFFF0F4C3) : _blass, rand: an ? dark : const Color(0x22241410));
        paintLosSymbol(canvas, r, l.grid[f]);
        // Felder ohne Koordinate zählen nicht: abblenden
        if (!covered && !an) canvas.drawRect(r, fillOf(const Color(0xBBFFF8E7)));
      }
    case RubbelKind.bildertafel:
      kopf(Rect.fromLTWH(0, 1, w, h * 0.04), 'GERUFENE BILDER');
      for (final (i, b) in l.calls.indexed) {
        paintLosSymbol(canvas, _zelle(Rect.fromLTWH(3, h * 0.042, w - 6, h * 0.225), 5, 2, i, 2), tafelBilder[b]);
      }
      final kw = w * 0.79 / 4, kh = h * 0.625 / 4;
      final gold = {for (final t in treffer) ...rasterLinien[t]};
      for (var f = 0; f < 16; f++) {
        final r = Rect.fromLTWH((f % 4) * kw, h * 0.28 + (f ~/ 4) * kh, kw, kh).deflate(2);
        final an = ruf.contains(l.card[f]);
        kasten(r, gold.contains(f) ? _gelb : an ? const Color(0xFFFFE0B2) : Colors.white, rand: dark.withValues(alpha: 0.5));
        paintLosSymbol(canvas, r.deflate(3), tafelBilder[l.card[f]]);
      }
      for (var i = 0; i < 4; i++) {
        final a = Rect.fromLTWH(w * 0.795, h * 0.28 + i * kh, w * 0.205, kh).deflate(2);
        if (treffer.contains(i)) mark(a);
        betrag(a, l.rows[i].amount, s: 0.32);
        final b = Rect.fromLTWH(i * kw, h * 0.91, kw, h * 0.085).deflate(2);
        if (treffer.contains(4 + i)) mark(b);
        betrag(b, l.rows[4 + i].amount, s: 0.5);
      }
    case RubbelKind.geisterlabyrinth:
      final kw = w * 0.92 / 5, kh = h / 5;
      final wege = [for (final s in labyrinthStart) geisterWeg(l.grid, s)];
      for (var f = 0; f < 25; f++) {
        final r = Rect.fromLTWH(w * 0.08 + (f % 5) * kw, (f ~/ 5) * kh, kw, kh).deflate(1.5);
        final i = covered ? -1 : wege.indexWhere((x) => x.contains(f));
        kasten(r, i < 0 ? const Color(0xFFEDE7F6) : _wegFarben[i].withValues(alpha: 0.35), rand: const Color(0x33241410));
        final v = l.card[f];
        if (i >= 0 && v > 0) mark(r);
        paintLosSymbol(canvas, v > 0 ? Rect.fromLTWH(r.left, r.top, r.width, r.height * 0.6) : r.deflate(4), l.grid[f]);
        if (v > 0) {
          final m = Rect.fromLTWH(r.left + 2, r.top + r.height * 0.6, r.width - 4, r.height * 0.35);
          canvas.drawRRect(RRect.fromRectAndRadius(m, const Radius.circular(8)), fillOf(_gelb));
          text(m, losAmount(v), s: 0.72);
        }
      }
      for (final (i, s) in labyrinthStart.indexed) {
        final y = (s ~/ 5 + 0.5) * kh;
        canvas.drawPath(
          Path()
            ..moveTo(2, y - 12)
            ..lineTo(w * 0.07, y)
            ..lineTo(2, y + 12)
            ..close(),
          fillOf(_wegFarben[i]),
        );
      }
    case RubbelKind.pokertisch:
      final (du, er) = pokerHaende(l);
      final k = [for (final i in l.card) pokerKarte(i)];
      final kw = w * 0.17, kh = h * 0.235;
      void hand(double y, String n, PlayingCard a, PlayingCard b, HandValue v, bool best) {
        final r = Rect.fromLTWH(0, y, w, kh + 6).deflate(2);
        if (best) mark(r);
        text(Rect.fromLTWH(4, y, w * 0.22, kh), n, farbe: dark, s: 0.22);
        _karte(canvas, Rect.fromLTWH(w * 0.24, y + 3, kw, kh), a);
        _karte(canvas, Rect.fromLTWH(w * 0.41, y + 3, kw, kh), b);
        text(Rect.fromLTWH(w * 0.6, y, w * 0.39, kh), _haende[v.category.index], farbe: _brown, s: 0.24);
      }

      hand(0, 'GEGNER', k[2], k[3], er, false);
      for (var i = 0; i < 5; i++) {
        _karte(canvas, Rect.fromLTWH(w * (0.05 + i * 0.18), h * 0.265, kw, kh), k[4 + i]);
      }
      hand(h * 0.52, 'DU', k[0], k[1], du, !covered && du.compareTo(er) > 0);
      losgewinn(h * 0.8, du.compareTo(er) > 0);
    case RubbelKind.lospaeckchen:
      for (var i = 0; i < 9; i++) {
        final r = _zelle(Offset.zero & size, 3, 3, i, 4);
        kasten(r, const [Color(0xFFFFEBEE), Color(0xFFE8F5E9), Color(0xFFFFF8E1)][i % 3], rand: dark);
        if (treffer.contains(i)) mark(r);
        for (var k = 0; k < 3; k++) {
          paintLosSymbol(canvas, Rect.fromLTWH(r.left + 2 + k * (r.width - 4) / 3, r.top + r.height * 0.1, (r.width - 4) / 3, r.height * 0.5), l.grid[i * 3 + k]);
        }
        betrag(Rect.fromLTWH(r.left, r.top + r.height * 0.66, r.width, r.height * 0.28), l.rows[i].amount, s: 0.75);
      }
    case RubbelKind.dreieckslos:
      final m = [
        Offset(w * 0.5, h * 0.13),
        Offset(w * 0.33, h * 0.4), Offset(w * 0.67, h * 0.4),
        Offset(w * 0.16, h * 0.67), Offset(w * 0.5, h * 0.67), Offset(w * 0.84, h * 0.67),
      ];
      for (final s in dreieckSeiten) {
        canvas.drawLine(m[s.first], m[s.last], strokeOf(treffer.contains(dreieckSeiten.indexOf(s)) ? const Color(0xFFFF8F00) : dark.withValues(alpha: 0.3), 6));
      }
      final gold = {for (final t in treffer) ...dreieckSeiten[t]};
      for (var i = 0; i < 6; i++) {
        canvas.drawCircle(m[i], w * 0.115, fillOf(gold.contains(i) ? _gelb : Colors.white));
        canvas.drawCircle(m[i], w * 0.115, strokeOf(dark, 1.5));
        paintLosSymbol(canvas, Rect.fromCircle(center: m[i], radius: w * 0.095), l.grid[i]);
      }
      losgewinn(h * 0.82, treffer.isNotEmpty);
    case RubbelKind.ballonjagd:
      final sum = l.calls.fold(0, (a, b) => a + b);
      stufen(Rect.fromLTWH(4, 3, w - 8, h * 0.17), (i) => 'ab ${ballonAb + i * 10}', sum < ballonAb ? -1 : math.min((sum - ballonAb) ~/ 10, amounts.length - 1));
      for (final (i, p) in l.calls.indexed) {
        final r = _zelle(Rect.fromLTWH(0, h * 0.2, w, h * 0.64), 4, 2, i, 3);
        paintLosSymbol(canvas, r, 'Ballon');
        text(Rect.fromCenter(center: r.center.translate(0, -r.shortestSide * 0.13), width: r.width * 0.5, height: r.shortestSide * 0.4), '$p', farbe: Colors.white, s: 0.9);
      }
      final r = Rect.fromLTWH(0, h * 0.85, w, h * 0.14).deflate(3);
      if (!covered && sum >= ballonAb) mark(r);
      text(r, '$sum Punkte', farbe: dark, s: 0.6);
    case RubbelKind.viererreihen:
      final reihen = covered ? const <List<int>>[] : viererTreffer((f) => ruf.contains(l.card[f]));
      stufen(Rect.fromLTWH(4, 2, w - 8, h * 0.1), (i) => i == 0 ? '1 Reihe' : '${i + viererAb} R.', reihen.length - viererAb);
      for (final (i, z) in l.calls.indexed) {
        kugel(_zelle(Rect.fromLTWH(3, h * 0.115, w - 6, h * 0.25), 8, 3, i, 1.5), '$z');
      }
      final gold = {for (final r in reihen) ...r};
      for (var f = 0; f < 36; f++) {
        final r = _zelle(Rect.fromLTWH(w * 0.03, h * 0.38, w * 0.94, h * 0.61), 6, 6, f, 1.5);
        kasten(r, gold.contains(f) ? _gelb : ruf.contains(l.card[f]) ? const Color(0xFFA5D6A7) : Colors.white);
        text(r, '${l.card[f]}', s: 0.5);
      }
    case RubbelKind.golfrunde:
      final n = treffer.length;
      stufen(Rect.fromLTWH(4, 3, w - 8, h * 0.15), (i) => '${i + golfAb} Löcher', n - golfAb);
      for (final (i, z) in l.rows.indexed) {
        final r = _zelle(Rect.fromLTWH(0, h * 0.165, w, h * 0.83), 3, 3, i, 3);
        final gut = treffer.contains(i);
        kasten(r, gut ? const Color(0xFFC5E1A5) : const Color(0xFFF1F8E9));
        if (gut && n >= golfAb) mark(r);
        final fahne = Offset(r.left + r.width * 0.2, r.top + r.height * 0.78);
        canvas.drawOval(Rect.fromCenter(center: fahne, width: r.width * 0.26, height: r.height * 0.1), fillOf(const Color(0xFF33691E)));
        canvas.drawLine(fahne, fahne.translate(0, -r.height * 0.55), strokeOf(_ink, 2));
        canvas.drawPath(
          Path()
            ..moveTo(fahne.dx, fahne.dy - r.height * 0.55)
            ..lineTo(fahne.dx + r.width * 0.2, fahne.dy - r.height * 0.44)
            ..lineTo(fahne.dx, fahne.dy - r.height * 0.33)
            ..close(),
          fillOf(const Color(0xFFD32F2F)),
        );
        text(Rect.fromLTWH(r.left + r.width * 0.4, r.top + r.height * 0.1, r.width * 0.58, r.height * 0.5), '${z.a}', s: 0.85);
        text(Rect.fromLTWH(r.left + r.width * 0.4, r.top + r.height * 0.62, r.width * 0.58, r.height * 0.26), 'Par ${z.b}', farbe: _brown, s: 0.75);
      }
    default:
      break;
  }
}
