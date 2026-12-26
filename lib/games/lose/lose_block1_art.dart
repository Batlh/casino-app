part of 'lose_mehr_art.dart';

final Map<RubbelKind, _Bild> _bilder1 = {
  RubbelKind.zeilenpaar: (
    hoch: 1.1,
    decke: null,
    malen: (s) {
      for (var i = 0; i < 6; i++) {
        final r = s.teil(0, i / 6, 1, 1 / 6).deflate(2);
        s.kasten(r, _blass, rand: const Color(0x00000000));
        if (s.treffer.contains(i)) s.mark(r);
        for (final (k, x) in const [0.03, 0.79].indexed) {
          final c = Rect.fromLTWH(s.w * x, r.top + 3, s.w * 0.18, r.height - 6);
          s.kasten(c, Colors.white);
          s.symbol(c, s.l.grid[i * 2 + k]);
        }
        s.betrag(Rect.fromLTWH(s.w * 0.24, r.top, s.w * 0.52, r.height), s.l.rows[i].amount, s: 0.48);
      }
    },
  ),
  RubbelKind.sternfaktor: (
    hoch: 1.05,
    decke: null,
    malen: (s) {
      s.kopf(s.teil(0, 0.01, 0.66, 0.06), 'GEWINNZAHLEN');
      for (final (i, z) in s.l.winningNumbers.indexed) {
        s.kugel(s.zelle(s.teil(0.03, 0.08, 0.6, 0.18), 3, 1, i, 3), '$z');
      }
      final f = s.l.target;
      final c = Offset(s.w * 0.83, s.h * 0.15);
      s.canvas.drawPath(starPath(c, s.w * 0.17), fillOf(f > 1 && !s.zu ? const Color(0xFFFF8F00) : const Color(0xFFBCAAA4)));
      s.text(Rect.fromCenter(center: c.translate(0, s.h * 0.01), width: s.w * 0.17, height: s.h * 0.1), f > 1 ? '× $f' : '× 1', farbe: Colors.white, s: 0.62);
      s.linie(s.h * 0.31);
      for (final (i, x) in s.l.fields.indexed) {
        final r = s.zelle(s.teil(0, 0.32, 1, 0.68), 4, 2, i, 3);
        s.kasten(r, _blass, rand: const Color(0x00000000));
        if (s.treffer.contains(i)) s.mark(r);
        s.text(Rect.fromLTWH(r.left, r.top, r.width, r.height * 0.6), '${x.number}', s: 0.6);
        s.betrag(Rect.fromLTWH(r.left + 2, r.top + r.height * 0.6, r.width - 4, r.height * 0.34), x.amount, s: 0.62);
      }
    },
  ),
  RubbelKind.linienprodukt: (
    hoch: 1.0,
    decke: null,
    malen: (s) {
      // 5 × 5: innen die Symbole, am Rand zu jeder Linie der Betrag (Anfang) und der Faktor (Ende)
      Rect feld(int z, int sp) => s.zelle(Offset.zero & s.size, 5, 5, z * 5 + sp, 2);
      final gold = {for (final t in s.treffer) ...sternenLinien[t]};
      for (var i = 0; i < 9; i++) {
        final r = feld(1 + i ~/ 3, 1 + i % 3);
        s.kasten(r, gold.contains(i) ? _gelb : Colors.white);
        s.symbol(r.deflate(3), s.l.grid[i]);
      }
      const anfang = [(1, 0), (2, 0), (3, 0), (0, 1), (0, 2), (0, 3), (0, 0), (0, 4)];
      const ende = [(1, 4), (2, 4), (3, 4), (4, 1), (4, 2), (4, 3), (4, 4), (4, 0)];
      for (var i = 0; i < 8; i++) {
        final a = feld(anfang[i].$1, anfang[i].$2), e = feld(ende[i].$1, ende[i].$2);
        s.kasten(a, _blass, rand: const Color(0x00000000));
        if (s.treffer.contains(i)) {
          s.mark(a);
          s.mark(e);
        }
        s.betrag(a.deflate(3), s.l.rows[i].amount, s: 0.4);
        s.kugel(e.deflate(s.treffer.contains(i) ? 5 : 3), '× ${s.l.rows[i].a}', farbe: s.dark, schrift: Colors.white);
      }
    },
  ),
  RubbelKind.zahlenkette: (
    hoch: 1.15,
    decke: null,
    malen: (s) {
      s.kopf(s.teil(0.06, 0.01, 0.55, 0.12), 'STARTZAHL');
      s.kugel(s.teil(0.66, 0.01, 0.16, 0.13), '${s.l.target}', farbe: s.dark, schrift: Colors.white);
      final weg = s.zu ? const <int>[] : zahlenKette(s.l);
      final gut = !s.zu && s.l.calls[weg.last - 1] == ketteStern;
      Rect feld(int i) => s.zelle(s.teil(0, 0.15, 1, 0.68), 4, 3, i, 3);
      for (var i = 0; i < 12; i++) {
        final r = feld(i);
        final n = weg.indexOf(i + 1);
        s.kasten(r, n >= 0 ? (gut ? _gelb : const Color(0xFFFFCCBC)) : _blass);
        s.text(Rect.fromLTWH(r.left + 4, r.top + 2, r.width * 0.3, r.height * 0.3), '${i + 1}', farbe: s.dark, s: 0.8);
        final v = s.l.calls[i];
        final mitte = Rect.fromLTWH(r.left, r.top + r.height * 0.24, r.width, r.height * 0.72);
        if (v < 0) {
          s.symbol(mitte, v == ketteStern ? 'Stern' : 'Fels');
        } else {
          s.pfeil(Offset(r.left + r.width * 0.16, mitte.center.dy), Offset(r.left + r.width * 0.42, mitte.center.dy), s.dark, 2.5);
          s.text(Rect.fromLTWH(r.left + r.width * 0.46, mitte.top, r.width * 0.46, mitte.height), '$v', s: 0.52);
        }
        if (n >= 0) s.kugel(Rect.fromLTWH(r.right - r.width * 0.32, r.top + 2, r.width * 0.28, r.width * 0.28), '${n + 1}', farbe: const Color(0xFFD84315), schrift: Colors.white);
      }
      s.losgewinn(0.85, gut);
    },
  ),
  RubbelKind.neunoderweniger: (
    hoch: 0.95,
    decke: null,
    malen: (s) {
      for (var i = 0; i < 4; i++) {
        final r = s.teil(0, i / 4, 1, 0.25).deflate(2);
        if (s.treffer.contains(i)) s.mark(r);
        for (var k = 0; k < 3; k++) {
          final c = Rect.fromLTWH(r.left + 4 + k * s.w * 0.155, r.top + r.height * 0.12, s.w * 0.14, r.height * 0.76);
          s.kasten(c, Colors.white);
          s.text(c, '${s.l.card[i * 3 + k]}', s: 0.62);
        }
        final sum = s.l.card[i * 3] + s.l.card[i * 3 + 1] + s.l.card[i * 3 + 2];
        s.text(Rect.fromLTWH(s.w * 0.49, r.top, s.w * 0.18, r.height), '= $sum', farbe: sum <= 9 ? const Color(0xFF2E7D32) : const Color(0xFFC62828), s: 0.36);
        s.betrag(Rect.fromLTWH(s.w * 0.68, r.top, s.w * 0.3, r.height), s.l.rows[i].amount, s: 0.34);
        if (i > 0) s.linie(i * s.h / 4);
      }
    },
  ),
  RubbelKind.scherestein: (
    hoch: 1.1,
    decke: const Rect.fromLTRB(0, 0.17, 1, 1),
    malen: (s) {
      final n = s.treffer.length;
      s.stufen(s.teil(0.01, 0.01, 0.98, 0.14), (i) => '${i + siegeAb} Siege', n - siegeAb);
      s.kopf(s.teil(0.05, 0.17, 0.35, 0.05), 'DU');
      s.kopf(s.teil(0.6, 0.17, 0.35, 0.05), 'BANK');
      for (final (i, z) in s.l.rows.indexed) {
        final r = s.teil(0, 0.22 + i * 0.13, 1, 0.13).deflate(1.5);
        final sieg = s.treffer.contains(i);
        s.kasten(r, sieg ? const Color(0xFFC5E1A5) : _blass, rand: const Color(0x00000000));
        if (sieg && n >= siegeAb) s.mark(r);
        s.symbol(Rect.fromLTWH(s.w * 0.12, r.top, s.w * 0.22, r.height), handzeichen[z.a]);
        s.symbol(Rect.fromLTWH(s.w * 0.66, r.top, s.w * 0.22, r.height), handzeichen[z.b]);
        s.text(Rect.fromLTWH(s.w * 0.36, r.top, s.w * 0.28, r.height), z.a == z.b ? 'Gleich' : schlaegt(z.a, z.b) ? 'Sieg' : 'Verloren',
            farbe: z.a == z.b ? _brown : schlaegt(z.a, z.b) ? const Color(0xFF1B5E20) : const Color(0xFFB71C1C), s: 0.42);
      }
    },
  ),
};
