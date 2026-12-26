part of 'lose_mehr_art.dart';

const _tombolaNamen = ['2 Treffer', '3 Treffer', '4 Treffer', 'Reihe', 'Tombola'];

final Map<RubbelKind, _Bild> _bilder7 = {
  RubbelKind.drillingswurf: (
    hoch: 1.15,
    decke: const Rect.fromLTRB(0, 0.2, 1, 1),
    malen: (s) {
      for (var i = 0; i < 6; i++) {
        final r = s.zelle(s.teil(0, 0, 1, 0.19), 6, 1, i, 1.5);
        s.kasten(r, _blass, rand: const Color(0x00000000));
        if (s.treffer.any((t) => s.l.card[t * 3] == i + 1)) s.mark(r);
        paintWuerfel(s.canvas, Rect.fromLTWH(r.left, r.top + 1, r.width, r.height * 0.64), i + 1);
        s.betrag(Rect.fromLTWH(r.left + 2, r.top + r.height * 0.66, r.width - 4, r.height * 0.3), s.amounts[i], s: 0.8);
      }
      for (var i = 0; i < 3; i++) {
        final r = s.teil(0, 0.205 + i * 0.265, 1, 0.262).deflate(3);
        s.kasten(r, const Color(0xFF1B5E20), rund: 12);
        if (s.treffer.contains(i)) {
          s.kasten(r, const Color(0xFF9E7A00), rund: 12);
          s.mark(r);
        }
        s.text(Rect.fromLTWH(r.left + 4, r.top, s.w * 0.2, r.height), 'Wurf ${i + 1}', farbe: Colors.white, s: 0.24);
        for (var k = 0; k < 3; k++) {
          paintWuerfel(s.canvas, Rect.fromLTWH(s.w * (0.25 + k * 0.24), r.top + 4, s.w * 0.22, r.height - 8), s.l.card[i * 3 + k]);
        }
      }
    },
  ),
  RubbelKind.kartenhoch: (
    hoch: 1.35,
    decke: const Rect.fromLTRB(0, 0.13, 1, 1),
    malen: (s) {
      final n = s.treffer.length;
      s.stufen(s.teil(0.01, 0.005, 0.98, 0.115), (i) => '${i + hoeherAb} höher', n - hoeherAb);
      s.kopf(s.teil(0.12, 0.15, 0.3, 0.16).deflate(s.h * 0.05), 'BANK');
      s.karte(s.teil(0.42, 0.135, 0.2, 0.2), PlayingCard(s.l.target ~/ 4, Suit.values[s.l.target % 4]));
      s.linie(s.h * 0.345);
      for (final (i, k) in s.l.card.indexed) {
        final r = s.zelle(s.teil(0.04, 0.35, 0.92, 0.645), 3, 3, i, 2);
        if (s.treffer.contains(i)) s.kasten(r, n >= hoeherAb ? _gelb : const Color(0xFFFFECB3), rand: const Color(0xFFFF8F00), rund: 8);
        s.karte(r.deflate(2), PlayingCard(k ~/ 4, Suit.values[k % 4]));
      }
    },
  ),
  RubbelKind.edelsteinwaage: (
    hoch: 1.15,
    decke: null,
    malen: (s) {
      for (var i = 0; i < 4; i++) {
        final r = s.zelle(Offset.zero & s.size, 2, 2, i, 3);
        final z = s.l.rows[i];
        s.kasten(r, _blass, rand: const Color(0x00000000));
        if (s.treffer.contains(i)) s.mark(r);
        // Die schwerere Seite hängt tiefer
        final neig = ((z.a - z.b) / 40).clamp(-1.0, 1.0) * 0.2 + (z.a > z.b ? 0.08 : -0.08);
        final c = Offset(r.center.dx, r.top + r.height * 0.2), arm = r.width * 0.3;
        s.canvas.drawLine(c, Offset(c.dx, r.top + r.height * 0.76), strokeOf(const Color(0xFF6D4C41), 4));
        s.canvas.drawLine(Offset(c.dx - 18, r.top + r.height * 0.76), Offset(c.dx + 18, r.top + r.height * 0.76), strokeOf(const Color(0xFF6D4C41), 5));
        final li = c + Offset(-arm, arm * neig), re = c + Offset(arm, -arm * neig);
        s.canvas.drawLine(li, re, strokeOf(const Color(0xFFB8860B), 4));
        for (final (p, wert, stein) in [(li, z.a, true), (re, z.b, false)]) {
          final schale = p.translate(0, r.height * 0.3);
          for (final d in const [-1.0, 1.0]) {
            s.canvas.drawLine(p, schale.translate(d * r.width * 0.16, 0), strokeOf(const Color(0xFF8D6E63), 1.2));
          }
          gem(s.canvas, Rect.fromCenter(center: schale.translate(0, -r.height * 0.09), width: r.width * 0.19, height: r.width * 0.19),
              stein ? const Color(0xFFE1F5FE) : const Color(0xFFFFCDD2), stein ? const Color(0xFF0288D1) : const Color(0xFFC62828), sides: stein ? 8 : 6);
          s.canvas.drawArc(Rect.fromCenter(center: schale, width: r.width * 0.34, height: r.height * 0.13), 0, math.pi, true, fillOf(const Color(0xFFFFC107)));
          s.text(Rect.fromCenter(center: schale.translate(0, r.height * 0.12), width: r.width * 0.3, height: r.height * 0.11), '$wert g', s: 0.95);
        }
        s.betrag(Rect.fromLTWH(r.left, r.bottom - r.height * 0.18, r.width, r.height * 0.17), z.amount, s: 0.85);
      }
    },
  ),
  RubbelKind.sechsgleiche: (
    hoch: 1.0,
    decke: const Rect.fromLTRB(0, 0.21, 1, 1),
    malen: (s) {
      s.symbolStufen(s.teil(0, 0, 1, 0.2), pullSymbole, s.treffer);
      for (final (i, g) in s.l.grid.indexed) {
        final r = s.zelle(s.teil(0, 0.215, 1, 0.78), 6, 4, i, 2);
        final an = s.treffer.any((t) => pullSymbole[t] == g);
        s.kasten(r, an ? _gelb : Colors.white, rand: an ? const Color(0xFFFF8F00) : const Color(0x22241410));
        s.symbol(r.deflate(3), g);
      }
    },
  ),
  RubbelKind.wortfaktor: (
    hoch: 1.3,
    decke: const Rect.fromLTRB(0, 0, 1, 0.31),
    malen: (s) {
      for (final (i, c) in s.l.letters.indexed) {
        s.kugel(s.zelle(s.teil(0.01, 0.01, 0.7, 0.295), 4, 3, i, 2), c, farbe: const Color(0xFFFFF59D));
      }
      // Lupe mit dem Faktor
      final c = Offset(s.w * 0.845, s.h * 0.125), rad = s.w * 0.105;
      s.canvas.drawLine(c + Offset(rad * 0.7, rad * 0.7), c + Offset(rad * 1.25, rad * 1.75), strokeOf(const Color(0xFF5D4037), 9));
      s.canvas.drawCircle(c, rad, fillOf(const Color(0xFFE1F5FE)));
      s.canvas.drawCircle(c, rad, strokeOf(const Color(0xFF90A4AE), 5));
      s.text(Rect.fromCircle(center: c, radius: rad * 0.85), '× ${s.l.target}', farbe: const Color(0xFFBF360C), s: 0.5);
      final hat = s.zu ? const <String>{} : s.l.letters.toSet();
      for (var i = 0; i < 6; i++) {
        final r = s.teil(0, 0.32 + i * 0.113, 1, 0.112).deflate(2);
        s.kasten(r, _blass, rand: const Color(0x00000000));
        if (s.treffer.contains(i)) s.mark(r);
        for (final (k, b) in s.l.words[i].split('').indexed) {
          final f = Rect.fromLTWH(r.left + 4 + k * s.w * 0.108, r.top + r.height * 0.12, s.w * 0.1, r.height * 0.76);
          s.kasten(f, hat.contains(b) ? const Color(0xFFA5D6A7) : Colors.white);
          s.text(f, b, s: 0.62);
        }
        s.betrag(Rect.fromLTWH(s.w * 0.7, r.top, s.w * 0.29, r.height), s.l.rows[i].amount, s: 0.44);
      }
    },
  ),
  RubbelKind.tombola: (
    hoch: 1.05,
    decke: const Rect.fromLTRB(0, 0.18, 1, 0.52),
    malen: (s) {
      final n = tombolaStand(s.l);
      s.stufen(s.teil(0.01, 0.01, 0.98, 0.15), (i) => _tombolaNamen[i], n - tombolaAb);
      for (final (i, z) in s.l.calls.indexed) {
        s.kugel(s.zelle(s.teil(0.01, 0.185, 0.98, 0.33), 7, 3, i, 1.5), '$z', farbe: const Color(0xFFFFAB91));
      }
      for (var z = 0; z < 3; z++) {
        final r = s.teil(0, 0.535 + z * 0.153, 1, 0.152).deflate(2);
        final hit = s.zu ? 0 : s.l.card.skip(z * 5).take(5).where(s.ruf.contains).length;
        s.kasten(r, _blass, rand: const Color(0x00000000));
        if (hit >= tombolaAb && (n == 6 || hit == n)) s.mark(r);
        for (var k = 0; k < 5; k++) {
          final v = s.l.card[z * 5 + k];
          final c = Rect.fromLTWH(r.left + 5 + k * (r.width - 10) / 5, r.top + 3, (r.width - 10) / 5, r.height - 6).deflate(2);
          s.kasten(c, s.ruf.contains(v) ? _gelb : Colors.white, rund: 8);
          s.text(c, '$v', s: 0.62);
        }
      }
    },
  ),
  RubbelKind.ventti: (
    hoch: 1.3,
    decke: null,
    malen: (s) {
      for (var i = 0; i < 5; i++) {
        final r = s.teil(0, i * 0.2, 1, 0.2).deflate(2);
        s.kasten(r, _blass, rand: const Color(0x00000000));
        if (s.treffer.contains(i)) s.mark(r);
        var sum = 0;
        for (var k = 0; k < 3; k++) {
          final rang = s.l.card[i * 3 + k];
          sum += rang;
          s.karte(Rect.fromLTWH(s.w * (0.01 + k * 0.17), r.top + 1, s.w * 0.17, r.height - 2), PlayingCard(rang, Suit.values[(rang + i + k) % 4]));
        }
        s.text(Rect.fromLTWH(s.w * 0.53, r.top, s.w * 0.17, r.height), '= $sum', farbe: sum == 21 ? const Color(0xFF2E7D32) : _brown, s: 0.32);
        s.betrag(Rect.fromLTWH(s.w * 0.71, r.top, s.w * 0.28, r.height), s.l.rows[i].amount, s: 0.32);
      }
    },
  ),
};
