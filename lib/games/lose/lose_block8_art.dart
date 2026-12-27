part of 'lose_mehr_art.dart';

const _losFarben = [Color(0xFFC62828), Color(0xFF1565C0), Color(0xFF2E7D32)];

final Map<RubbelKind, _Bild> _bilder8 = {
  RubbelKind.dreifachkirsche: (
    hoch: 1.1,
    decke: null,
    malen: (s) {
      for (var i = 0; i < 5; i++) {
        final r = s.teil(0, i * 0.2, 1, 0.2).deflate(2);
        final an = s.treffer.contains(i);
        s.kasten(r, _blass, rand: const Color(0x00000000));
        if (an) s.mark(r);
        for (var k = 0; k < 3; k++) {
          final c = Rect.fromLTWH(r.left + 5 + k * s.w * 0.19, r.top + 4, s.w * 0.18, r.height - 8);
          s.kasten(c, Colors.white);
          s.symbol(c.deflate(2), s.l.grid[i * 3 + k]);
        }
        final kirschen = an && s.l.grid[i * 3] == 'Kirsche';
        s.betrag(Rect.fromLTWH(s.w * 0.61, r.top, s.w * 0.37, r.height), kirschen ? 3 * s.l.sorte.price : s.l.rows[i].amount, s: 0.36);
      }
    },
  ),
  RubbelKind.bildhaelften: (
    hoch: 0.95,
    decke: null,
    malen: (s) {
      for (var i = 0; i < 6; i++) {
        final r = s.zelle(Offset.zero & s.size, 3, 2, i, 4);
        s.kasten(r, _blass, rand: const Color(0x00000000));
        if (s.treffer.contains(i)) s.mark(r);
        final b = Rect.fromCenter(center: Offset(r.center.dx, r.top + r.height * 0.4), width: r.width * 0.88, height: r.height * 0.7);
        for (var k = 0; k < 2; k++) {
          final halb = Rect.fromLTWH(b.left + k * b.width / 2, b.top, b.width / 2, b.height);
          s.canvas.drawRect(halb, fillOf(Colors.white));
          s.canvas.save();
          s.canvas.clipRect(halb);
          s.symbol(b, s.l.grid[i * 2 + k]);
          s.canvas.restore();
        }
        s.canvas.drawRect(b, strokeOf(const Color(0x66241410), 1.5));
        for (var y = b.top; y < b.bottom; y += 9) {
          s.canvas.drawLine(Offset(b.center.dx, y), Offset(b.center.dx, math.min(b.bottom, y + 5)), strokeOf(const Color(0x88241410), 1.5));
        }
        s.betrag(Rect.fromLTWH(r.left, r.bottom - r.height * 0.22, r.width, r.height * 0.2), s.l.rows[i].amount, s: 0.8);
      }
    },
  ),
  RubbelKind.nachbarn: (
    hoch: 1.0,
    decke: null,
    malen: (s) {
      final p = s.zu ? const <int>{} : nachbarPaare(s.l.grid);
      for (final (i, g) in s.l.grid.indexed) {
        final r = s.zelle(s.teil(0, 0, 1, 0.82), 4, 3, i, 2.5);
        s.kasten(r, p.contains(i) ? _gelb : Colors.white);
        if (p.contains(i)) s.mark(r);
        s.symbol(r.deflate(4), g);
      }
      s.losgewinn(0.83, p.isNotEmpty);
    },
  ),
  RubbelKind.malgenommen: (
    hoch: 0.9,
    decke: const Rect.fromLTRB(0, 0.2, 1, 1),
    malen: (s) {
      final m = malErgebnis(s.l);
      s.stufen(s.teil(0.01, 0.01, 0.98, 0.17), (i) => 'ab ${malAb + i * malSchritt}', m < malAb ? -1 : math.min((m - malAb) ~/ malSchritt, s.amounts.length - 1));
      for (final (i, z) in s.l.card.indexed) {
        final r = s.zelle(s.teil(0.01, 0.23, 0.98, 0.25), 5, 1, i, 4);
        s.kasten(r, Colors.white, rund: 10);
        s.text(r, '$z', s: 0.62);
        if (i < 4) s.text(Rect.fromCenter(center: Offset(r.right + 4, r.center.dy), width: 14, height: 26), '+', farbe: s.dark, s: 0.9);
      }
      final sum = s.l.card.fold(0, (a, b) => a + b);
      s.text(s.teil(0.04, 0.52, 0.4, 0.2), 'Summe $sum', farbe: s.dark, s: 0.46);
      s.kugel(s.teil(0.52, 0.51, 0.4, 0.22), '× ${s.l.target}', farbe: const Color(0xFFD84315), schrift: Colors.white);
      final r = s.teil(0, 0.77, 1, 0.22).deflate(4);
      s.kasten(r, _blass);
      if (!s.zu && m >= malAb) s.mark(r);
      s.text(r, '$sum × ${s.l.target} = $m', farbe: s.dark, s: 0.55);
    },
  ),
  RubbelKind.kleevierer: (
    hoch: 1.0,
    decke: null,
    malen: (s) {
      final c = Offset(s.w / 2, s.h / 2);
      s.canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy)
          ..quadraticBezierTo(c.dx + s.w * 0.04, c.dy + s.h * 0.3, c.dx + s.w * 0.12, c.dy + s.h * 0.49),
        strokeOf(const Color(0xFF2E7D32), 9),
      );
      for (var i = 0; i < 4; i++) {
        final d = Offset(i.isEven ? -1 : 1, i < 2 ? -1 : 1);
        final m = c + Offset(d.dx * s.w * 0.225, d.dy * s.h * 0.235);
        final an = s.treffer.contains(i);
        // Herzförmiges Blatt mit der Spitze zur Mitte
        s.canvas.save();
        s.canvas.translate(m.dx, m.dy);
        s.canvas.rotate(math.atan2(d.dy, d.dx) + math.pi / 2);
        final b = s.w * 0.25;
        final blatt = Path()
          ..moveTo(0, b * 1.1)
          ..cubicTo(-b * 1.45, b * 0.15, -b * 0.85, -b * 1.25, 0, -b * 0.8)
          ..cubicTo(b * 0.85, -b * 1.25, b * 1.45, b * 0.15, 0, b * 1.1)
          ..close();
        s.canvas.drawPath(blatt, fillOf(an ? const Color(0xFFFFD54F) : const Color(0xFFA5D6A7)));
        s.canvas.drawPath(blatt, strokeOf(an ? const Color(0xFFFF8F00) : const Color(0xFF2E7D32), an ? 4 : 2));
        s.canvas.restore();
        s.symbol(Rect.fromCenter(center: m.translate(0, -s.h * 0.035), width: s.w * 0.2, height: s.w * 0.2), s.l.grid[i]);
        s.betrag(Rect.fromCenter(center: m.translate(0, s.h * 0.095), width: s.w * 0.28, height: s.h * 0.08), s.l.rows[i].amount, s: 0.85);
      }
      s.canvas.drawCircle(c, s.w * 0.115, fillOf(const Color(0xFFFFF8E1)));
      s.canvas.drawCircle(c, s.w * 0.115, strokeOf(const Color(0xFFFF8F00), 4));
      s.symbol(Rect.fromCircle(center: c, radius: s.w * 0.092), kleeSymbole[s.l.target]);
    },
  ),
  RubbelKind.farbdrilling: (
    hoch: 1.0,
    decke: null,
    malen: (s) {
      for (final (i, f) in s.l.fields.indexed) {
        final r = s.zelle(Offset.zero & s.size, 3, 4, i, 4);
        final farbe = _losFarben[f.number];
        s.kasten(r, farbe, rund: 10);
        s.kasten(r.deflate(5), Colors.white, rund: 7);
        if (!s.zu && f.winning) s.mark(r);
        // Farbe zusätzlich als Punkte, damit man sie auch ohne Farbsehen unterscheiden kann
        for (var k = 0; k <= f.number; k++) {
          s.canvas.drawCircle(Offset(r.left + 14 + k * 9, r.top + 14), 3, fillOf(farbe));
        }
        s.text(r.deflate(8), losAmount(f.amount), farbe: farbe, s: 0.46);
      }
    },
  ),
  RubbelKind.pokerblatt: (
    hoch: 1.05,
    decke: const Rect.fromLTRB(0, 0.57, 1, 1),
    malen: (s) {
      final st = s.zu ? -1 : pokerStufe(s.l.card);
      const namen = ['Paar', 'Zwei Paare', 'Drilling', 'Straße', 'Flush', 'Full House', 'Vierling'];
      for (var i = 0; i < 7; i++) {
        final r = s.teil(0.02, 0.01 + i * 0.078, 0.96, 0.077).deflate(1);
        s.kasten(r, i.isEven ? _blass : const Color(0x08241410), rand: const Color(0x00000000));
        if (i == st) s.mark(r);
        s.text(Rect.fromLTWH(r.left + 6, r.top, r.width * 0.5, r.height), namen[i], farbe: s.dark, s: 0.72);
        s.betrag(Rect.fromLTWH(r.left + r.width * 0.55, r.top, r.width * 0.42, r.height), s.amounts[i], s: 0.72);
      }
      final zahl = {for (final k in s.l.card) k % 13: s.l.card.where((x) => x % 13 == k % 13).length};
      for (final (i, k) in s.l.card.indexed) {
        final r = s.zelle(s.teil(0, 0.58, 1, 0.41), 5, 1, i, 1);
        // Bei Straße, Flush und Full House zählen alle Karten, sonst nur die gleichen
        if (st >= 0 && (st >= 3 && st <= 5 || zahl[k % 13]! > 1)) s.kasten(Rect.fromCenter(center: r.center, width: r.width, height: math.min(r.height, r.width / 0.7 + 4)), _gelb, rand: const Color(0xFFFF8F00), rund: 8);
        s.karte(r.deflate(2), pokerKarte(k));
      }
    },
  ),
};
