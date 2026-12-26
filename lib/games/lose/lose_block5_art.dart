part of 'lose_mehr_art.dart';

final Map<RubbelKind, _Bild> _bilder5 = {
  RubbelKind.goldzonen: (
    hoch: 1.3,
    decke: null,
    malen: (s) {
      s.kopf(s.teil(0, 0.005, 1, 0.05), 'GEWINNZAHLEN');
      for (final (i, z) in s.l.winningNumbers.indexed) {
        s.kugel(s.zelle(s.teil(0.14, 0.055, 0.72, 0.13), 4, 1, i, 2), '$z');
      }
      const gold = [Color(0xFFFFF8E1), Color(0xFFFFECB3), Color(0xFFFFE082), Color(0xFFFFD54F), Color(0xFFFFB300)];
      for (var z = 0; z < 5; z++) {
        final r = s.teil(0, 0.195 + z * 0.16, 1, 0.158).deflate(2);
        s.kasten(r, gold[z]);
        s.kugel(Rect.fromLTWH(r.left + 3, r.top, s.w * 0.15, r.height).deflate(3), '× ${zonenFaktoren[z]}', farbe: s.dark, schrift: Colors.white);
        for (var k = 0; k < 3; k++) {
          final f = s.l.fields[z * 3 + k];
          final c = Rect.fromLTWH(r.left + s.w * 0.18 + k * s.w * 0.27, r.top + 3, s.w * 0.26, r.height - 6);
          s.kasten(c, Colors.white);
          if (s.treffer.contains(z * 3 + k)) s.mark(c);
          s.text(Rect.fromLTWH(c.left, c.top, c.width, c.height * 0.58), '${f.number}', s: 0.8);
          s.betrag(Rect.fromLTWH(c.left + 2, c.top + c.height * 0.58, c.width - 4, c.height * 0.38), f.amount, s: 0.8);
        }
      }
    },
  ),
  RubbelKind.kreuzfeuer: (
    hoch: 1.1,
    decke: null,
    malen: (s) {
      s.kopf(s.teil(0, 0.005, 1, 0.055), 'GLÜCKSZAHLEN');
      for (final (i, z) in s.l.calls.indexed) {
        s.kugel(s.zelle(s.teil(0.06, 0.065, 0.88, 0.14), 5, 1, i, 2), '$z');
      }
      final t = s.teil(0, 0.22, 1, 0.78);
      Rect feld(int z, int sp) => s.zelle(t, 5, 5, z * 5 + sp, 2);
      final zeilen = {for (var i = 0; i < 4; i++) if (s.ruf.contains(s.l.card[i])) i};
      final spalten = {for (var i = 0; i < 4; i++) if (s.ruf.contains(s.l.card[4 + i])) i};
      for (var i = 0; i < 4; i++) {
        for (final (r, n, an) in [(feld(1 + i, 0), s.l.card[i], zeilen.contains(i)), (feld(0, 1 + i), s.l.card[4 + i], spalten.contains(i))]) {
          s.kasten(r, an ? const Color(0xFFFF7043) : s.dark);
          s.text(r, '$n', farbe: Colors.white, s: 0.55);
        }
      }
      for (var i = 0; i < 16; i++) {
        final r = feld(1 + i ~/ 4, 1 + i % 4);
        final linie = zeilen.contains(i ~/ 4) || spalten.contains(i % 4);
        s.kasten(r, linie ? const Color(0xFFFFCCBC) : _blass, rand: const Color(0x22241410));
        if (s.treffer.contains(i)) s.mark(r);
        s.betrag(r.deflate(3), s.l.rows[i].amount, s: 0.4);
      }
    },
  ),
  RubbelKind.doppelwuerfel: (
    hoch: 1.2,
    decke: const Rect.fromLTRB(0, 0, 1, 0.27),
    malen: (s) {
      s.kopf(s.teil(0, 0.005, 1, 0.05), 'DEINE ZAHLEN');
      for (final (i, z) in s.l.calls.indexed) {
        s.kugel(s.zelle(s.teil(0.02, 0.055, 0.96, 0.21), 6, 2, i, 2), '$z');
      }
      for (var i = 0; i < 6; i++) {
        final r = s.zelle(s.teil(0, 0.28, 1, 0.72), 2, 3, i, 3);
        s.kasten(r, _blass, rand: const Color(0x00000000));
        if (s.treffer.contains(i)) s.mark(r);
        final d = Rect.fromLTWH(r.left + r.width * 0.08, r.top + r.height * 0.1, r.width * 0.84, r.height * 0.54);
        for (var k = 0; k < 2; k++) {
          final z = s.l.card[i * 2 + k];
          final c = Rect.fromLTWH(d.left + k * d.width / 2, d.top, d.width / 2, d.height).deflate(2);
          s.kasten(c.shift(const Offset(1.5, 2)), const Color(0x44000000), rand: const Color(0x00000000), rund: 9);
          s.kasten(c, s.ruf.contains(z) ? _gelb : Colors.white, rund: 9);
          s.text(c, '$z', s: 0.6);
        }
        s.betrag(Rect.fromLTWH(r.left, r.top + r.height * 0.67, r.width, r.height * 0.3), s.l.rows[i].amount, s: 0.72);
      }
    },
  ),
  RubbelKind.rentenbeutel: (
    hoch: 1.4,
    decke: const Rect.fromLTRB(0, 0.43, 1, 1),
    malen: (s) {
      for (final (i, r) in rentenPlan.indexed) {
        final z = s.teil(0, 0.005 + i * 0.06, 1, 0.059).deflate(1);
        s.kasten(z, i.isEven ? _blass : const Color(0x08241410), rand: const Color(0x00000000));
        if (s.treffer.contains(i)) s.mark(z);
        s.kugel(Rect.fromLTWH(4, z.top + 1, z.height - 2, z.height - 2), '${i + 1}', farbe: _farben[i], schrift: Colors.white);
        s.text(Rect.fromLTWH(s.w * 0.1, z.top, s.w * 0.52, z.height), '${losAmount(r.$1)} × ${r.$2 == 1 ? '1 Monat' : '${r.$2} Monate'}', s: 0.62);
        s.betrag(Rect.fromLTWH(s.w * 0.64, z.top, s.w * 0.34, z.height), r.$1 * r.$2, s: 0.66);
      }
      for (final (i, n) in s.l.calls.indexed) {
        final r = s.zelle(s.teil(0, 0.44, 1, 0.56), 3, 3, i, 3);
        if (s.treffer.contains(n - 1)) s.mark(r);
        final c = r.center.translate(0, r.height * 0.08), b = r.shortestSide;
        final sack = Path()
          ..moveTo(c.dx - b * 0.12, c.dy - b * 0.26)
          ..quadraticBezierTo(c.dx - b * 0.48, c.dy + b * 0.05, c.dx - b * 0.36, c.dy + b * 0.36)
          ..lineTo(c.dx + b * 0.36, c.dy + b * 0.36)
          ..quadraticBezierTo(c.dx + b * 0.48, c.dy + b * 0.05, c.dx + b * 0.12, c.dy - b * 0.26)
          ..lineTo(c.dx + b * 0.2, c.dy - b * 0.44)
          ..lineTo(c.dx - b * 0.2, c.dy - b * 0.44)
          ..close();
        shaded(s.canvas, sack, const Color(0xFFD7A86E), const Color(0xFF8D5A2B));
        s.canvas.drawLine(c.translate(-b * 0.14, -b * 0.25), c.translate(b * 0.14, -b * 0.25), strokeOf(const Color(0xFFC62828), 4));
        s.kugel(Rect.fromCircle(center: c.translate(0, b * 0.07), radius: b * 0.19), '$n', farbe: _farben[n - 1], schrift: Colors.white);
      }
    },
  ),
  RubbelKind.farbbalken: (
    hoch: 1.45,
    decke: const Rect.fromLTRB(0, 0, 1, 0.19),
    malen: (s) {
      for (final (i, z) in s.l.calls.indexed) {
        final farbe = s.zu ? _gelb : _farben[int.parse(s.l.grid[s.l.card.indexOf(z)])];
        s.kugel(s.zelle(s.teil(0.01, 0.005, 0.98, 0.18), 7, 2, i, 2), '$z', farbe: farbe, schrift: s.zu ? _ink : Colors.white);
      }
      for (var f = 0; f < 30; f++) {
        final r = s.zelle(s.teil(0.02, 0.2, 0.96, 0.4), 6, 5, f, 1.5);
        final c = _farben[int.parse(s.l.grid[f])];
        final an = s.ruf.contains(s.l.card[f]);
        s.kasten(r, an ? c : c.withValues(alpha: 0.22), rand: c);
        s.text(r, '${s.l.card[f]}', farbe: an ? Colors.white : _ink, s: 0.55);
      }
      for (var i = 0; i < 5; i++) {
        final r = s.teil(0, 0.615 + i * 0.077, 1, 0.075).deflate(1.5);
        if (s.treffer.contains(i)) s.mark(r);
        final n = s.zu ? 0 : balkenStand(s.l, i);
        for (var k = 0; k < balkenLaenge[i]; k++) {
          s.kasten(Rect.fromLTWH(r.left + 4 + k * s.w * 0.11, r.top + 3, s.w * 0.1, r.height - 6), k < n ? _farben[i] : _farben[i].withValues(alpha: 0.12), rand: _farben[i]);
        }
        s.betrag(Rect.fromLTWH(s.w * 0.7, r.top, s.w * 0.29, r.height), s.l.rows[i].amount, s: 0.62);
      }
    },
  ),
  RubbelKind.mauerwerk: (
    hoch: 1.25,
    decke: const Rect.fromLTRB(0, 0, 1, 0.24),
    malen: (s) {
      String b(int i) => String.fromCharCode(65 + i);
      for (final (i, x) in s.l.calls.indexed) {
        final r = s.zelle(s.teil(0.01, 0.005, 0.98, 0.23), 6, 2, i, 2.5);
        s.kasten(r, const Color(0xFFFFE0B2), rund: 8);
        s.text(r, b(x), farbe: s.dark, s: 0.7);
      }
      for (var z = 0; z < mauerReihen.length; z++) {
        final r = s.teil(0, 0.25 + z * 0.125, 1, 0.124).deflate(1.5);
        if (s.treffer.contains(z)) s.mark(r);
        final n = mauerReihen[z], breit = s.w * 0.7;
        // Dreierreihen haben an den Rändern halbe Steine ohne Buchstaben, wie im echten Verband
        final x0 = n == 3 ? breit / 8 : 0.0;
        if (n == 3) {
          for (final x in [0.0, breit * 7 / 8]) {
            s.kasten(Rect.fromLTWH(r.left + x, r.top, breit / 8, r.height).deflate(1.5), const Color(0xFFBDBDBD), rund: 2);
          }
        }
        for (final (k, i) in mauerSteine(z).indexed) {
          final c = Rect.fromLTWH(r.left + x0 + k * breit / 4, r.top, breit / 4, r.height).deflate(1.5);
          final weg = s.ruf.contains(s.l.card[i]);
          s.kasten(c, weg ? const Color(0xFFFFF3E0) : const Color(0xFFBF5B3D), rand: weg ? const Color(0xFFBCAAA4) : const Color(0xFF5D2A18), rund: 2);
          s.text(c, b(s.l.card[i]), farbe: weg ? const Color(0xFFBCAAA4) : Colors.white, s: 0.6);
        }
        s.betrag(Rect.fromLTWH(s.w * 0.73, r.top, s.w * 0.26, r.height), s.l.rows[z].amount, s: 0.42);
      }
    },
  ),
  RubbelKind.lottoschein: (
    hoch: 1.05,
    decke: const Rect.fromLTRB(0, 0.18, 1, 1),
    malen: (s) {
      final n = s.treffer.length;
      s.stufen(s.teil(0.01, 0.01, 0.98, 0.15), (i) => '${i + richtigeAb} richtig', n - richtigeAb);
      s.kopf(s.teil(0, 0.185, 1, 0.055), 'ZIEHUNG');
      for (final (i, z) in s.l.calls.indexed) {
        s.kugel(s.zelle(s.teil(0.01, 0.24, 0.98, 0.27), 8, 2, i, 2), '$z');
      }
      s.linie(s.h * 0.525);
      s.kopf(s.teil(0, 0.535, 1, 0.055), 'DEINE ZAHLEN');
      for (final (i, z) in s.l.card.indexed) {
        final r = s.zelle(s.teil(0.04, 0.595, 0.92, 0.395), 4, 2, i, 3);
        final an = s.treffer.contains(i);
        s.kasten(r, an ? (n >= richtigeAb ? _gelb : const Color(0xFFFFECB3)) : Colors.white, rund: 9);
        s.text(r, '$z', s: 0.55);
        if (an) {
          final p = strokeOf(const Color(0xFFC62828), 3);
          final q = r.deflate(r.height * 0.14);
          s.canvas.drawLine(q.topLeft, q.bottomRight, p..color = const Color(0x88C62828));
          s.canvas.drawLine(q.topRight, q.bottomLeft, p);
        }
      }
    },
  ),
  RubbelKind.zielpunkte: (
    hoch: 1.15,
    decke: const Rect.fromLTRB(0, 0.17, 1, 1),
    malen: (s) {
      final p = zielSumme(s.l);
      s.stufen(s.teil(0.01, 0.01, 0.98, 0.14), (i) => 'ab ${zielAb + i * zielSchritt}', p < zielAb ? -1 : math.min((p - zielAb) ~/ zielSchritt, s.amounts.length - 1));
      s.kopf(s.teil(0.05, 0.18, 0.6, 0.12), 'DEIN ZIEL');
      s.symbol(s.teil(0.66, 0.17, 0.2, 0.14), zielSymbole[s.l.target]);
      s.linie(s.h * 0.32);
      for (final (i, f) in s.l.fields.indexed) {
        final r = s.zelle(s.teil(0, 0.33, 1, 0.54), 5, 2, i, 2.5);
        final an = !s.zu && f.symbol == zielSymbole[s.l.target];
        s.kasten(r, an ? _gelb : _blass, rand: an ? const Color(0xFFFF8F00) : const Color(0x22241410));
        s.symbol(Rect.fromLTWH(r.left + 3, r.top + 2, r.width - 6, r.height * 0.6), f.symbol);
        s.text(Rect.fromLTWH(r.left, r.top + r.height * 0.6, r.width, r.height * 0.38), '${f.number}', farbe: an ? _ink : _brown, s: 0.85);
      }
      final r = s.teil(0, 0.88, 1, 0.115).deflate(3);
      if (!s.zu && p >= zielAb) s.mark(r);
      s.text(r, p == 1 ? '1 Punkt' : '$p Punkte', farbe: s.dark, s: 0.62);
    },
  ),
};
