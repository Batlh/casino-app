part of 'lose_mehr_art.dart';

final Map<RubbelKind, _Bild> _bilder2 = {
  RubbelKind.baseball: (
    hoch: 1.1,
    decke: const Rect.fromLTRB(0, 0.17, 1, 1),
    malen: (s) {
      final alle = s.l.rows.fold(0, (a, r) => a + laeufe(r.a, r.b));
      s.stufen(s.teil(0.01, 0.01, 0.98, 0.14), (i) => i == 0 ? '1 Lauf' : '${i + 1}', math.min(alle, s.amounts.length) - 1);
      for (final (i, z) in s.l.rows.indexed) {
        final r = s.teil(0, 0.17 + i * 0.235, 1, 0.235).deflate(3);
        s.kasten(r, const Color(0xFFDCEDC8), rand: s.dark);
        // Raute mit den Bases
        final c = Offset(r.left + r.width * 0.17, r.center.dy);
        final a = r.height * 0.34;
        final ecken = [c.translate(0, a), c.translate(a, 0), c.translate(0, -a), c.translate(-a, 0)];
        s.canvas.drawPath(Path()..addPolygon(ecken, true), fillOf(const Color(0xFFD7A86E)));
        s.canvas.drawPath(Path()..addPolygon(ecken, true), strokeOf(Colors.white, 2));
        for (var b = 0; b < 4; b++) {
          final voll = b > 0 && b <= z.a;
          s.canvas.drawCircle(ecken[b], r.height * 0.1, fillOf(voll ? const Color(0xFFD50000) : Colors.white));
          s.canvas.drawCircle(ecken[b], r.height * 0.1, strokeOf(_ink, 1));
        }
        s.text(Rect.fromLTWH(s.w * 0.33, r.top, s.w * 0.38, r.height * 0.55), const ['Aus', 'Treffer', 'Homerun'][z.b],
            farbe: const [Color(0xFFB71C1C), Color(0xFF1B5E20), Color(0xFFE65100)][z.b], s: 0.7);
        s.text(Rect.fromLTWH(s.w * 0.33, r.top + r.height * 0.52, s.w * 0.38, r.height * 0.4), z.a == 1 ? '1 Läufer' : '${z.a} Läufer', farbe: _brown, s: 0.6);
        final n = laeufe(z.a, z.b);
        s.text(Rect.fromLTWH(s.w * 0.73, r.top, s.w * 0.25, r.height), '+$n', farbe: n > 0 ? s.dark : _brown, s: 0.5);
      }
      final r = s.teil(0, 0.88, 1, 0.115).deflate(3);
      if (!s.zu && alle > 0) s.mark(r);
      s.text(r, alle == 1 ? '1 Lauf' : '$alle Läufe', farbe: s.dark, s: 0.65);
    },
  ),
  RubbelKind.farbrichtung: (
    hoch: 0.95,
    decke: null,
    malen: (s) {
      final b = s.w * 0.235, t = s.h * 0.27;
      final gold = {for (final i in s.treffer) ...sternenLinien[i]};
      for (var i = 0; i < 9; i++) {
        final r = Rect.fromLTWH(3 + (i % 3) * b, 3 + (i ~/ 3) * t, b, t).deflate(3);
        s.kasten(r, gold.contains(i) ? _gelb : const Color(0xFFD7CCC8));
        final g = s.l.grid[i];
        if (g.isEmpty) continue;
        s.canvas.drawCircle(r.center, r.shortestSide * 0.36, fillOf(g == 'weiß' ? Colors.white : const Color(0xFF263238)));
        s.canvas.drawCircle(r.center, r.shortestSide * 0.36, strokeOf(g == 'weiß' ? const Color(0xFF90A4AE) : Colors.black, 2));
      }
      for (var i = 0; i < 6; i++) {
        final r = (i < 3 ? Rect.fromLTWH(b * 3 + 6, 3 + i * t, s.w - b * 3 - 8, t) : Rect.fromLTWH(3 + (i - 3) * b, t * 3 + 6, b, s.h - t * 3 - 9)).deflate(3);
        s.kasten(r, _blass, rand: const Color(0x00000000));
        if (s.treffer.contains(i)) s.mark(r);
        final punkt = i < 3 ? Offset(r.center.dx, r.top + r.height * 0.22) : Offset(r.left + r.width * 0.5, r.top + r.height * 0.24);
        s.canvas.drawCircle(punkt, 5, fillOf(i < 3 ? const Color(0xFF263238) : Colors.white));
        s.canvas.drawCircle(punkt, 5, strokeOf(_ink, 1));
        s.betrag(Rect.fromLTWH(r.left + 2, r.top + r.height * 0.38, r.width - 4, r.height * 0.56), s.l.rows[i].amount, s: i < 3 ? 0.42 : 0.6);
      }
    },
  ),
  RubbelKind.kartenpaare: (
    hoch: 1.15,
    decke: const Rect.fromLTRB(0, 0.17, 1, 1),
    malen: (s) {
      final paare = kartenPaare(s.l.card);
      s.stufen(s.teil(0.01, 0.01, 0.98, 0.14), (i) => '${i + paareAb} Paare', paare.length - paareAb);
      final sortiert = paare.toList()..sort();
      for (final (i, k) in s.l.card.indexed) {
        final r = s.zelle(s.teil(0, 0.18, 1, 0.81), 4, 3, i, 3);
        final p = s.zu ? -1 : sortiert.indexOf(k);
        // Zusammengehörige Karten haben dieselbe Farbe im Hintergrund
        if (p >= 0) s.kasten(r, _farben[p].withValues(alpha: 0.45), rand: _farben[p]);
        final erste = s.l.card.indexOf(k) == i;
        s.karte(r.deflate(4), PlayingCard(k, Suit.values[(k + (erste ? 0 : 1)) % 4]));
      }
    },
  ),
  RubbelKind.zahlenstapel: (
    hoch: 1.0,
    decke: null,
    malen: (s) {
      for (var i = 0; i < 5; i++) {
        final r = s.teil(0, i * 0.2, 1, 0.2).deflate(2);
        s.kasten(r, _blass, rand: const Color(0x00000000));
        if (s.treffer.contains(i)) s.mark(r);
        for (var k = 0; k < i + 2; k++) {
          final c = Rect.fromLTWH(r.left + 4 + k * s.w * 0.115, r.top + r.height * 0.16, s.w * 0.107, r.height * 0.68);
          final p = RRect.fromRectAndRadius(c, const Radius.circular(4));
          s.canvas.drawRRect(p, Paint()..shader = const LinearGradient(colors: [Color(0xFFFFF59D), Color(0xFFFFC107)], begin: Alignment.topCenter, end: Alignment.bottomCenter).createShader(c));
          s.canvas.drawRRect(p, strokeOf(const Color(0xFF8D6E00), 1));
          s.text(c, '${s.l.card[stapelStart[i] + k]}', s: 0.62);
        }
        s.betrag(Rect.fromLTWH(s.w * 0.73, r.top, s.w * 0.26, r.height), s.l.rows[i].amount, s: 0.4);
      }
    },
  ),
  RubbelKind.knappdaneben: (
    hoch: 1.0,
    decke: null,
    malen: (s) {
      String z4(int z) => '$z'.padLeft(4, '0');
      s.kopf(s.teil(0, 0.01, 1, 0.07), 'GEWINNZAHL');
      for (var k = 0; k < 4; k++) {
        s.kugel(s.zelle(s.teil(0.14, 0.09, 0.72, 0.17), 4, 1, k, 3), z4(s.l.target)[k], farbe: s.dark, schrift: Colors.white);
      }
      s.linie(s.h * 0.285);
      for (final (i, z) in s.l.rows.indexed) {
        final r = s.teil(0, 0.295 + i * 0.176, 1, 0.174).deflate(2);
        final n = richtigeZiffern(z.a, s.l.target);
        s.kasten(r, _blass, rand: const Color(0x00000000));
        if (s.treffer.contains(i)) s.mark(r);
        for (var k = 0; k < 4; k++) {
          final c = Rect.fromLTWH(r.left + 4 + k * s.w * 0.145, r.top + r.height * 0.12, s.w * 0.135, r.height * 0.76);
          final gleich = !s.zu && z4(z.a)[k] == z4(s.l.target)[k];
          s.kasten(c, gleich ? const Color(0xFFA5D6A7) : Colors.white);
          s.text(c, z4(z.a)[k], s: 0.64);
        }
        final rest = Rect.fromLTWH(s.w * 0.61, r.top, s.w * 0.37, r.height);
        if (!s.zu && n == 3) {
          s.text(Rect.fromLTWH(rest.left, rest.top, rest.width, rest.height * 0.5), 'Knapp daneben', farbe: const Color(0xFFBF360C), s: 0.55);
          s.betrag(Rect.fromLTWH(rest.left, rest.top + rest.height * 0.45, rest.width, rest.height * 0.5), s.l.sorte.price, s: 0.75);
        } else {
          s.betrag(rest, z.amount, s: 0.42);
        }
      }
    },
  ),
  RubbelKind.dreiinfolge: (
    hoch: 1.15,
    decke: const Rect.fromLTRB(0, 0.19, 1, 1),
    malen: (s) {
      final ab = folgeAb(s.l.grid);
      s.symbolStufen(s.teil(0, 0, 1, 0.18), pullSymbole, [if (!s.zu && ab >= 0) pullSymbole.indexOf(s.l.grid[ab])]);
      // Schlangenweg: Zeile 1 nach rechts, Zeile 2 nach links, Zeile 3 nach rechts
      Rect feld(int i) {
        final z = i ~/ 4, k = i % 4;
        return s.zelle(s.teil(0, 0.2, 1, 0.8), 4, 3, z * 4 + (z == 1 ? 3 - k : k), 8);
      }

      for (var i = 0; i < 11; i++) {
        s.pfeil(feld(i).center, Offset.lerp(feld(i).center, feld(i + 1).center, 0.56)!, s.dark.withValues(alpha: 0.4), 4);
        s.canvas.drawLine(feld(i).center, feld(i + 1).center, strokeOf(s.dark.withValues(alpha: 0.4), 4));
      }
      for (var i = 0; i < 12; i++) {
        final r = feld(i);
        final an = !s.zu && ab >= 0 && i >= ab && s.l.grid[i] == s.l.grid[ab] && s.l.grid.sublist(ab, i + 1).toSet().length == 1;
        s.kasten(r, an ? _gelb : Colors.white, rund: 10);
        if (an) s.mark(r);
        s.symbol(r.deflate(5), s.l.grid[i]);
        s.text(Rect.fromLTWH(r.left + 3, r.top + 2, r.width * 0.24, r.height * 0.2), '${i + 1}', farbe: s.dark, s: 0.8);
      }
    },
  ),
};
