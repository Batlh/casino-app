part of 'lose_mehr_art.dart';

/// Mahjong-Stein 0 bis 26: Kreise, Bambus und Zahlen, je 1 bis 9.
void _stein(_Stift s, Rect feld, int id, {bool an = false}) {
  final r = Rect.fromCenter(center: feld.center, width: math.min(feld.width, feld.height * 0.76), height: math.min(feld.height, feld.width / 0.76)).deflate(1.5);
  s.kasten(r.shift(const Offset(1.5, 2)), const Color(0xFF2E7D32), rund: 4);
  s.kasten(r, an ? const Color(0xFFFFECB3) : const Color(0xFFFFFDF5), rund: 4);
  final n = id % 9 + 1;
  final f = r.deflate(r.width * 0.12);
  if (id ~/ 9 == 2) {
    s.text(Rect.fromLTWH(f.left, f.top, f.width, f.height * 0.6), '$n', farbe: const Color(0xFFB71C1C), s: 0.95);
    s.canvas.drawLine(Offset(f.left + f.width * 0.2, f.bottom - f.height * 0.2), Offset(f.right - f.width * 0.2, f.bottom - f.height * 0.2), strokeOf(const Color(0xFF263238), 2));
    s.canvas.drawLine(Offset(f.center.dx, f.bottom - f.height * 0.32), Offset(f.center.dx, f.bottom - f.height * 0.04), strokeOf(const Color(0xFF263238), 2));
    return;
  }
  final sp = n <= 3 ? 1 : n <= 6 ? 2 : 3;
  final ze = (n / sp).ceil();
  for (var i = 0; i < n; i++) {
    final z = i ~/ sp;
    final inReihe = z == ze - 1 ? n - z * sp : sp;
    final c = Offset(f.left + f.width * ((i % sp) + 0.5) / inReihe, f.top + f.height * (z + 0.5) / ze);
    if (id ~/ 9 == 0) {
      final rad = math.min(f.width / sp, f.height / ze) * 0.4;
      s.canvas.drawCircle(c, rad, fillOf(const [Color(0xFF1565C0), Color(0xFFC62828), Color(0xFF2E7D32)][i % 3]));
      s.canvas.drawCircle(c, rad * 0.4, fillOf(Colors.white));
    } else {
      final hh = f.height / ze * 0.38;
      s.canvas.drawLine(c.translate(0, -hh), c.translate(0, hh), strokeOf(i.isEven ? const Color(0xFF2E7D32) : const Color(0xFF00796B), math.max(2, f.width * 0.09)));
      s.canvas.drawCircle(c, f.width * 0.06, fillOf(const Color(0xFFC62828)));
    }
  }
}

final Map<RubbelKind, _Bild> _bilder3 = {
  RubbelKind.dreitafeln: (
    hoch: 1.45,
    decke: const Rect.fromLTRB(0, 0, 1, 0.2),
    malen: (s) {
      for (final (i, z) in s.l.calls.indexed) {
        s.kugel(s.zelle(s.teil(0.01, 0.005, 0.98, 0.19), 8, 2, i, 2), '$z');
      }
      bool an(int i) => s.ruf.contains(s.l.card[i]);
      void zahl(Rect r, int i, bool gold) {
        s.kasten(r, gold ? _gelb : an(i) ? const Color(0xFFFFCC80) : Colors.white);
        s.text(r, '${s.l.card[i]}', s: 0.52);
      }

      // Tafel 1
      final a = s.teil(0, 0.21, 0.52, 0.5).deflate(3);
      s.kasten(a, _blass);
      if (s.treffer.contains(0)) s.mark(a);
      s.kopf(Rect.fromLTWH(a.left, a.top + 3, a.width, s.h * 0.04), 'TAFEL 1: REIHE');
      final gold = s.zu ? const <int>{} : {for (final li in sternenLinien) if (li.every(an)) ...li};
      for (var i = 0; i < 9; i++) {
        zahl(s.zelle(Rect.fromLTWH(a.left + 4, a.top + s.h * 0.05, a.width - 8, a.height - s.h * 0.115), 3, 3, i, 2), i, gold.contains(i));
      }
      s.betrag(Rect.fromLTWH(a.left, a.bottom - s.h * 0.06, a.width, s.h * 0.055), s.l.rows[0].amount, s: 0.72);
      // Tafel 2
      final b = s.teil(0.52, 0.21, 0.48, 0.5).deflate(3);
      s.kasten(b, _blass);
      s.kopf(Rect.fromLTWH(b.left, b.top + 3, b.width, s.h * 0.04), 'TAFEL 2: PAARE');
      for (var i = 1; i <= 3; i++) {
        final r = Rect.fromLTWH(b.left + 3, b.top + s.h * 0.05 + (i - 1) * (b.height - s.h * 0.055) / 3, b.width - 6, (b.height - s.h * 0.055) / 3).deflate(2);
        final g = s.treffer.contains(i);
        if (g) s.mark(r);
        for (var k = 0; k < 2; k++) {
          zahl(Rect.fromLTWH(r.left + 3 + k * r.width * 0.5, r.top + 3, r.width * 0.46, r.height * 0.56), 7 + i * 2 + k, g);
        }
        s.betrag(Rect.fromLTWH(r.left, r.top + r.height * 0.64, r.width, r.height * 0.34), s.l.rows[i].amount, s: 0.78);
      }
      // Tafel 3
      final c = s.teil(0, 0.72, 1, 0.275).deflate(3);
      s.kasten(c, _blass);
      if (s.treffer.contains(4)) s.mark(c);
      s.kopf(Rect.fromLTWH(c.left, c.top + 3, c.width, s.h * 0.04), 'TAFEL 3: AB $tafelDreiAb RICHTIGEN');
      for (var k = 0; k < 6; k++) {
        zahl(s.zelle(Rect.fromLTWH(c.left + 4, c.top + s.h * 0.05, c.width - 8, c.height - s.h * 0.12), 6, 1, k, 2), 15 + k, s.treffer.contains(4) && an(15 + k));
      }
      s.betrag(Rect.fromLTWH(c.left, c.bottom - s.h * 0.065, c.width, s.h * 0.06), s.l.rows[4].amount, s: 0.72);
    },
  ),
  RubbelKind.mahjongblatt: (
    hoch: 1.4,
    decke: const Rect.fromLTRB(0, 0, 1, 0.33),
    malen: (s) {
      s.kopf(s.teil(0, 0.005, 1, 0.045), 'DEINE STEINE');
      for (final (i, t) in s.l.calls.indexed) {
        _stein(s, s.zelle(s.teil(0.03, 0.05, 0.94, 0.275), 5, 2, i, 2), t);
      }
      for (var i = 0; i < 5; i++) {
        final r = s.teil(0, 0.34 + i * 0.131, 1, 0.13).deflate(2);
        s.kasten(r, _blass, rand: const Color(0x00000000));
        if (s.treffer.contains(i)) s.mark(r);
        for (var k = 0; k < 3; k++) {
          final t = s.l.card[i * 3 + k];
          _stein(s, Rect.fromLTWH(r.left + 8 + k * s.w * 0.155, r.top + 3, s.w * 0.14, r.height - 6), t, an: s.ruf.contains(t));
          // Gezogene Steine deutlich abhaken
          if (s.ruf.contains(t)) s.canvas.drawCircle(Offset(r.left + 8 + k * s.w * 0.155 + s.w * 0.115, r.top + 9), 5, fillOf(const Color(0xFFD84315)));
        }
        s.betrag(Rect.fromLTWH(s.w * 0.56, r.top, s.w * 0.42, r.height), s.l.rows[i].amount, s: 0.44);
      }
    },
  ),
  RubbelKind.ziehungsmaschine: (
    hoch: 1.4,
    decke: const Rect.fromLTRB(0, 0, 1, 0.24),
    malen: (s) {
      for (final (i, z) in s.l.calls.indexed) {
        s.kugel(s.zelle(s.teil(0.01, 0.005, 0.98, 0.23), 7, 3, i, 1.5), '$z', farbe: [const Color(0xFFFFD54F), const Color(0xFF81D4FA), const Color(0xFFA5D6A7), const Color(0xFFF48FB1)][z % 4]);
      }
      for (var i = 0; i < 6; i++) {
        final r = s.teil(0, 0.25 + i * 0.124, 1, 0.122).deflate(2);
        s.kasten(r, _blass, rand: const Color(0x00000000));
        if (s.treffer.contains(i)) s.mark(r);
        for (var k = 0; k < 5; k++) {
          final z = s.l.card[i * 5 + k];
          final c = Rect.fromLTWH(r.left + 3 + k * s.w * 0.128, r.top + r.height * 0.14, s.w * 0.12, r.height * 0.72);
          s.kasten(c, s.ruf.contains(z) ? (s.treffer.contains(i) ? _gelb : const Color(0xFFFFCC80)) : Colors.white, rund: 8);
          s.text(c, '$z', s: 0.58);
        }
        s.betrag(Rect.fromLTWH(s.w * 0.67, r.top, s.w * 0.31, r.height), s.l.rows[i].amount, s: 0.42);
      }
    },
  ),
  RubbelKind.meisterschuetze: (
    hoch: 1.0,
    decke: null,
    malen: (s) {
      for (var i = 0; i < 5; i++) {
        final r = s.teil(0, i * 0.2, 1, 0.2).deflate(2);
        final trifft = s.l.rows[i].a == 1;
        s.kasten(r, _blass, rand: const Color(0x00000000));
        if (s.treffer.contains(i)) s.mark(r);
        // Bogen
        final b = Rect.fromCenter(center: Offset(s.w * 0.08, r.center.dy), width: r.height * 0.5, height: r.height * 0.8);
        s.canvas.drawArc(b, -math.pi / 2, math.pi, false, strokeOf(const Color(0xFF6D4C41), 4));
        s.canvas.drawLine(b.topCenter, b.bottomCenter, strokeOf(_ink, 1));
        // Zielscheibe
        final z = Offset(s.w * 0.6, r.center.dy);
        for (final (k, f) in const [Colors.white, Color(0xFF1E88E5), Color(0xFFE53935), Color(0xFFFFEB3B)].indexed) {
          s.canvas.drawCircle(z, r.height * (0.42 - k * 0.1), fillOf(f));
        }
        s.canvas.drawCircle(z, r.height * 0.42, strokeOf(_ink, 1));
        if (trifft) {
          s.pfeil(Offset(s.w * 0.1, r.center.dy), Offset(s.w * 0.59, r.center.dy), const Color(0xFF33691E), 3);
        } else {
          final knick = Offset(s.w * 0.3, r.center.dy);
          s.canvas.drawLine(Offset(s.w * 0.1, r.center.dy), knick, strokeOf(const Color(0xFF795548), 3));
          s.pfeil(knick, Offset(s.w * 0.4, r.center.dy + (i.isEven ? 1 : -1) * r.height * 0.32), const Color(0xFF795548), 3);
        }
        s.betrag(Rect.fromLTWH(s.w * 0.7, r.top, s.w * 0.29, r.height), s.l.rows[i].amount, s: 0.38);
      }
    },
  ),
  RubbelKind.einszweidrei: (
    hoch: 0.95,
    decke: null,
    malen: (s) {
      for (var i = 0; i < 5; i++) {
        final r = s.teil(i * 0.2, 0, 0.2, 1).deflate(2);
        s.kasten(r, _blass);
        if (s.treffer.contains(i)) s.mark(r);
        for (var k = 0; k < 3; k++) {
          final c = Rect.fromLTWH(r.left + 5, r.top + 5 + k * r.height * 0.27, r.width - 10, r.height * 0.255);
          final z = s.l.card[i * 3 + k];
          s.kasten(c, !s.zu && z == k + 1 ? const Color(0xFFF8BBD0) : Colors.white, rund: 10);
          s.text(c, '$z', farbe: s.dark, s: 0.66);
        }
        s.betrag(Rect.fromLTWH(r.left + 2, r.bottom - r.height * 0.17, r.width - 4, r.height * 0.15), s.l.rows[i].amount, s: 0.5);
      }
    },
  ),
  RubbelKind.bilderraetsel: (
    hoch: 1.1,
    decke: null,
    malen: (s) {
      for (var i = 0; i < 5; i++) {
        final r = s.teil(0, i * 0.2, 1, 0.2).deflate(2);
        s.kasten(r, _blass, rand: const Color(0x00000000));
        if (s.treffer.contains(i)) s.mark(r);
        final bild = Rect.fromLTWH(r.left + 4, r.top + 4, r.height - 8, r.height - 8);
        s.kasten(bild, Colors.white);
        s.symbol(bild.deflate(2), s.l.grid[i]);
        final wort = s.l.words[i].split(''), soll = raetselWoerter[s.l.grid[i]]!;
        final x0 = bild.right + 6, platz = s.w * 0.75 - x0;
        final b = math.min(platz / wort.length, s.w * 0.1);
        for (final (k, c) in wort.indexed) {
          final f = Rect.fromLTWH(x0 + k * b, r.top + r.height * 0.22, b, r.height * 0.56).deflate(1);
          s.kasten(f, s.zu ? Colors.white : c == soll[k] ? const Color(0xFFC8E6C9) : const Color(0xFFFFCDD2));
          s.text(f, c, s: 0.68);
        }
        s.betrag(Rect.fromLTWH(s.w * 0.76, r.top, s.w * 0.23, r.height), s.l.rows[i].amount, s: 0.36);
      }
    },
  ),
};
