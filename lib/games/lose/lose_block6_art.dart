part of 'lose_mehr_art.dart';

/// Karte mit Wert 1 (Ass) bis 10.
PlayingCard _zahlKarte(int wert, int farbe) => PlayingCard(wert == 1 ? 14 : wert, Suit.values[farbe % 4]);

String _halb(int doppelt) => doppelt.isEven ? '${doppelt ~/ 2}' : doppelt == 1 ? '½' : '${doppelt ~/ 2}½';

const _dartFolge = [20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5];

final Map<RubbelKind, _Bild> _bilder6 = {
  RubbelKind.bluetenlos: (
    hoch: 1.0,
    decke: null,
    malen: (s) {
      final c = Offset(s.w / 2, s.h / 2), rad = s.w * 0.305;
      for (var i = 0; i < 8; i++) {
        final a = -math.pi / 2 + i * math.pi / 4;
        final m = c + Offset(math.cos(a), math.sin(a)) * rad;
        final an = s.treffer.contains(i);
        s.canvas.save();
        s.canvas.translate(m.dx, m.dy);
        s.canvas.rotate(a + math.pi / 2);
        final blatt = Rect.fromCenter(center: Offset.zero, width: s.w * 0.225, height: s.w * 0.35);
        s.canvas.drawOval(blatt, fillOf(an ? _gelb : Colors.white));
        s.canvas.drawOval(blatt, strokeOf(an ? const Color(0xFFFF8F00) : const Color(0xFFBCAAA4), an ? 3 : 1.5));
        s.canvas.restore();
        final ja = s.l.rows[i].a == 1;
        s.text(Rect.fromCenter(center: m.translate(0, -11), width: s.w * 0.18, height: 22), ja ? 'JA' : 'nein', farbe: ja ? const Color(0xFF2E7D32) : _brown, s: ja ? 0.95 : 0.7);
        s.betrag(Rect.fromCenter(center: m.translate(0, 11), width: s.w * 0.17, height: 20), s.l.rows[i].amount, s: 0.8);
      }
      s.canvas.drawCircle(c, s.w * 0.145, fillOf(const Color(0xFFFFC107)));
      s.canvas.drawCircle(c, s.w * 0.145, strokeOf(const Color(0xFFB26A00), 2));
      for (var i = 0; i < 12; i++) {
        s.canvas.drawCircle(c + Offset.fromDirection(i * 2.4, s.w * 0.035 * math.sqrt(i + 1)), 2, fillOf(const Color(0xFFB26A00)));
      }
    },
  ),
  RubbelKind.scoparunde: (
    hoch: 1.35,
    decke: null,
    malen: (s) {
      s.kopf(s.teil(0.02, 0.005, 0.2, 0.05), 'TISCH');
      s.kopf(s.teil(0.3, 0.005, 0.36, 0.05), 'DEINE KARTEN');
      for (var i = 0; i < 5; i++) {
        final r = s.teil(0, 0.06 + i * 0.188, 1, 0.186).deflate(2);
        s.kasten(r, _blass, rand: const Color(0x00000000));
        if (s.treffer.contains(i)) s.mark(r);
        final t = s.l.card[i * 3], a = s.l.card[i * 3 + 1], b = s.l.card[i * 3 + 2];
        s.karte(Rect.fromLTWH(s.w * 0.03, r.top + 1, s.w * 0.18, r.height - 2), _zahlKarte(t, t + i));
        s.karte(Rect.fromLTWH(s.w * 0.29, r.top + 1, s.w * 0.18, r.height - 2), _zahlKarte(a, a + i + 1));
        s.text(Rect.fromLTWH(s.w * 0.465, r.top, s.w * 0.04, r.height), '+', farbe: s.dark, s: 0.36);
        s.karte(Rect.fromLTWH(s.w * 0.5, r.top + 1, s.w * 0.18, r.height - 2), _zahlKarte(b, b + i + 2));
        s.betrag(Rect.fromLTWH(s.w * 0.7, r.top, s.w * 0.28, r.height), s.l.rows[i].amount, s: 0.32);
      }
    },
  ),
  RubbelKind.siebeneinhalb: (
    hoch: 1.25,
    decke: null,
    malen: (s) {
      for (var i = 0; i < 5; i++) {
        final r = s.teil(0, i * 0.2, 1, 0.2).deflate(2);
        s.kasten(r, i == 0 ? const Color(0x33000000) : _blass, rand: const Color(0x00000000));
        if (i > 0 && s.treffer.contains(i - 1)) s.mark(r);
        s.kopf(Rect.fromLTWH(s.w * 0.02, r.top, s.w * 0.17, r.height * 0.36).translate(0, r.height * 0.32), i == 0 ? 'BANK' : 'HAND $i');
        for (var k = 0; k < 2; k++) {
          final rang = s.l.card[i * 2 + k];
          s.karte(Rect.fromLTWH(s.w * (0.2 + k * 0.17), r.top + 1, s.w * 0.17, r.height - 2), PlayingCard(rang, Suit.values[(rang + i + k) % 4]));
        }
        final p = halbeSumme(s.l, i);
        s.text(Rect.fromLTWH(s.w * 0.55, r.top, s.w * 0.15, r.height), _halb(p), farbe: p > 15 ? const Color(0xFFC62828) : _ink, s: 0.36);
        if (i > 0) s.betrag(Rect.fromLTWH(s.w * 0.71, r.top, s.w * 0.27, r.height), s.l.rows[i - 1].amount, s: 0.32);
      }
    },
  ),
  RubbelKind.zehnerfreunde: (
    hoch: 1.1,
    decke: null,
    malen: (s) {
      for (final (i, z) in s.l.rows.indexed) {
        final r = s.zelle(Offset.zero & s.size, 2, 5, i, 3);
        s.kasten(r, _blass, rand: const Color(0x00000000));
        if (s.treffer.contains(i)) s.mark(r);
        for (final (k, v) in [z.a, z.b].indexed) {
          s.kugel(Rect.fromLTWH(r.left + 3 + k * r.width * 0.29, r.top + 4, r.width * 0.24, r.height - 8), '$v', farbe: s.dark, schrift: Colors.white);
        }
        s.text(Rect.fromLTWH(r.left + r.width * 0.255, r.top, r.width * 0.06, r.height), '+', farbe: s.dark, s: 0.45);
        s.betrag(Rect.fromLTWH(r.left + r.width * 0.57, r.top, r.width * 0.41, r.height), z.amount, s: 0.36);
      }
    },
  ),
  RubbelKind.sonnenwoche: (
    hoch: 1.0,
    decke: const Rect.fromLTRB(0, 0.18, 1, 1),
    malen: (s) {
      final n = s.treffer.length;
      s.stufen(s.teil(0.01, 0.01, 0.98, 0.15), (i) => '${i + sonneAb} Tage', n - sonneAb);
      const tage = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];
      for (var i = 0; i < 7; i++) {
        // Vier Tage oben, drei unten
        final r = i < 4 ? s.zelle(s.teil(0, 0.19, 1, 0.4), 4, 1, i, 3) : s.zelle(s.teil(0.125, 0.59, 0.75, 0.4), 3, 1, i - 4, 3);
        final sonne = s.treffer.contains(i);
        s.kasten(r, sonne ? const Color(0xFFB3E5FC) : const Color(0xFFCFD8DC));
        if (sonne && n >= sonneAb) s.mark(r);
        s.text(Rect.fromLTWH(r.left, r.top + 2, r.width, r.height * 0.24), tage[i], farbe: s.dark, s: 0.8);
        final b = Rect.fromLTWH(r.left + 3, r.top + r.height * 0.24, r.width - 6, r.height * 0.74);
        s.symbol(b, s.l.grid[i] == 'Sonne' ? 'Sonne' : 'Wolke');
        if (s.l.grid[i] == 'Regen') {
          for (var k = 0; k < 3; k++) {
            final o = Offset(b.center.dx - 12 + k * 12, b.center.dy + b.shortestSide * 0.24);
            s.canvas.drawLine(o, o.translate(-4, 11), strokeOf(const Color(0xFF1565C0), 2.5));
          }
        }
      }
    },
  ),
  RubbelKind.dartrunde: (
    hoch: 1.35,
    decke: const Rect.fromLTRB(0, 0.13, 1, 1),
    malen: (s) {
      final p = dartPunkte(s.l);
      s.stufen(s.teil(0.01, 0.005, 0.98, 0.115), (i) => 'ab ${dartAb + i * dartSchritt}', p < dartAb ? -1 : math.min((p - dartAb) ~/ dartSchritt, s.amounts.length - 1));
      final c = Offset(s.w / 2, s.h * 0.485), rad = s.w * 0.43;
      s.canvas.drawCircle(c, rad, fillOf(const Color(0xFF212121)));
      const ringe = [(0.84, 0.76), (0.76, 0.5), (0.5, 0.42), (0.42, 0.1)];
      for (var i = 0; i < 20; i++) {
        final a = -math.pi / 2 + (i - 0.5) * math.pi / 10;
        for (final (k, (aussen, innen)) in ringe.indexed) {
          final feld = Path()
            ..arcTo(Rect.fromCircle(center: c, radius: rad * aussen), a, math.pi / 10, true)
            ..arcTo(Rect.fromCircle(center: c, radius: rad * innen), a + math.pi / 10, -math.pi / 10, false)
            ..close();
          final f = k.isEven ? (i.isEven ? const Color(0xFFC62828) : const Color(0xFF2E7D32)) : (i.isEven ? const Color(0xFF37474F) : const Color(0xFFFFF3E0));
          s.canvas.drawPath(feld, fillOf(f));
        }
        s.text(Rect.fromCenter(center: c + Offset.fromDirection(a + math.pi / 20, rad * 0.92), width: 22, height: 17), '${_dartFolge[i]}', farbe: Colors.white, s: 0.85);
      }
      s.canvas.drawCircle(c, rad * 0.1, fillOf(const Color(0xFF2E7D32)));
      s.canvas.drawCircle(c, rad * 0.045, fillOf(const Color(0xFFC62828)));
      for (final (i, z) in s.l.rows.indexed) {
        // Pfeile im selben Feld stecken nebeneinander
        final gleich = s.l.rows.take(i).where((x) => x.a == z.a && x.b == z.b).length;
        final a = -math.pi / 2 + _dartFolge.indexOf(z.a) * math.pi / 10 + (gleich - 0.5) * 0.09;
        final o = c + Offset.fromDirection(a, rad * const [0.0, 0.62, 0.8, 0.46][z.b]);
        s.canvas.drawLine(o, o.translate(20, -26), strokeOf(const Color(0xFFFFD54F), 4));
        s.canvas.drawLine(o.translate(14, -18), o.translate(26, -34), strokeOf(_farben[i + 3], 8));
        s.canvas.drawCircle(o, 3.5, fillOf(Colors.white));
        s.canvas.drawCircle(o, 3.5, strokeOf(_ink, 1.5));
      }
      for (final (i, z) in s.l.rows.indexed) {
        final r = s.zelle(s.teil(0, 0.815, 0.68, 0.18), 3, 1, i, 3);
        s.kasten(r, _farben[i + 3].withValues(alpha: 0.2), rand: _farben[i + 3]);
        s.text(Rect.fromLTWH(r.left, r.top, r.width, r.height * 0.5), const ['', 'einfach', 'doppelt', 'dreifach'][z.b], farbe: _brown, s: 0.52);
        s.text(Rect.fromLTWH(r.left, r.top + r.height * 0.42, r.width, r.height * 0.55), '${z.a * z.b}', s: 0.85);
      }
      final r = s.teil(0.69, 0.815, 0.31, 0.18).deflate(3);
      if (!s.zu && p >= dartAb) s.mark(r);
      s.text(r, '= $p', farbe: s.dark, s: 0.5);
    },
  ),
  RubbelKind.angelglueck: (
    hoch: 1.0,
    decke: null,
    malen: (s) {
      s.canvas.drawRect(s.teil(0, 0.2, 1, 0.6), fillOf(const Color(0xFFB3E5FC)));
      final welle = Path()..moveTo(0, s.h * 0.2);
      for (var i = 0; i < 10; i++) {
        welle.relativeQuadraticBezierTo(s.w * 0.05, i.isEven ? -7 : 7, s.w * 0.1, 0);
      }
      s.canvas.drawPath(welle, strokeOf(const Color(0xFF0277BD), 3));
      for (var i = 0; i < 5; i++) {
        final r = s.teil(i * 0.2, 0, 0.2, 1).deflate(2);
        if (s.treffer.contains(i)) s.mark(r);
        final x = r.center.dx;
        s.canvas.drawLine(Offset(x - 16, 6), Offset(x, 26), strokeOf(const Color(0xFF6D4C41), 3));
        final tief = s.h * (0.36 + 0.12 * (i % 2));
        s.canvas.drawLine(Offset(x, 26), Offset(x, tief), strokeOf(const Color(0xFF455A64), 1.5));
        s.canvas.drawCircle(Offset(x, s.h * 0.2), 5, fillOf(const Color(0xFFD50000)));
        final g = s.l.grid[i];
        if (g.isEmpty) {
          s.canvas.drawArc(Rect.fromCenter(center: Offset(x - 5, tief), width: 11, height: 14), 0, math.pi, false, strokeOf(const Color(0xFF455A64), 2.5));
        } else {
          s.symbol(Rect.fromCenter(center: Offset(x, tief + s.w * 0.08), width: s.w * 0.17, height: s.w * 0.17), g);
        }
        s.betrag(Rect.fromLTWH(r.left + 2, s.h * 0.83, r.width - 4, s.h * 0.14), s.l.rows[i].amount, s: 0.5);
      }
    },
  ),
  RubbelKind.allezehne: (
    hoch: 1.1,
    decke: const Rect.fromLTRB(0, 0.17, 1, 1),
    malen: (s) {
      final n = s.treffer.length;
      s.stufen(s.teil(0.01, 0.01, 0.98, 0.14), (i) => '${i + kegelAb}', n - kegelAb);
      final bahn = Path()
        ..moveTo(s.w * 0.12, s.h * 0.18)
        ..lineTo(s.w * 0.88, s.h * 0.18)
        ..lineTo(s.w * 0.98, s.h * 0.98)
        ..lineTo(s.w * 0.02, s.h * 0.98)
        ..close();
      s.canvas.drawPath(bahn, fillOf(const Color(0xFFE8C38E)));
      s.canvas.drawPath(bahn, strokeOf(const Color(0xFF8D5A2B), 2));
      var i = 0;
      for (var reihe = 0; reihe < 4; reihe++) {
        for (var k = 0; k < 4 - reihe; k++, i++) {
          final m = Offset(s.w * (0.5 + (k - (3 - reihe) / 2) * 0.2), s.h * (0.29 + reihe * 0.155));
          final um = s.l.calls[i] == 1;
          s.canvas.save();
          s.canvas.translate(m.dx, m.dy);
          if (um) s.canvas.rotate(i.isEven ? 1.45 : -1.45);
          final h = s.h * 0.075;
          final kegel = Path()
            ..moveTo(-h * 0.3, h)
            ..quadraticBezierTo(-h * 0.62, h * 0.1, -h * 0.2, -h * 0.35)
            ..quadraticBezierTo(-h * 0.36, -h * 0.95, 0, -h)
            ..quadraticBezierTo(h * 0.36, -h * 0.95, h * 0.2, -h * 0.35)
            ..quadraticBezierTo(h * 0.62, h * 0.1, h * 0.3, h)
            ..close();
          shaded(s.canvas, kegel, um && !s.zu && n >= kegelAb ? const Color(0xFFFFECB3) : Colors.white, um && !s.zu && n >= kegelAb ? const Color(0xFFFFB300) : const Color(0xFFB0BEC5), width: 1.4);
          s.canvas.drawLine(Offset(-h * 0.2, -h * 0.35), Offset(h * 0.2, -h * 0.35), strokeOf(const Color(0xFFC62828), 3));
          s.canvas.restore();
        }
      }
      final r = s.teil(0.2, 0.885, 0.6, 0.105).deflate(2);
      s.kasten(r, const Color(0xEEFFF8E7));
      if (!s.zu && n >= kegelAb) s.mark(r);
      s.text(r, n == 1 ? '1 Kegel um' : '$n Kegel um', farbe: s.dark, s: 0.6);
    },
  ),
};
