part of 'lose_mehr_art.dart';

/// Sechs Beträge, drei gleiche hervorgehoben, in den oberen [teil] der Fläche.
void _sechsBetraege(_Stift s, double teil) {
  for (final (i, f) in s.l.fields.indexed) {
    final r = s.zelle(s.teil(0, 0, 1, teil), 3, 2, i, 4);
    s.kasten(r, _blass);
    if (!s.zu && f.winning) s.mark(r);
    s.betrag(r, f.amount, s: 0.3);
  }
}

/// Feld aus Symbolen mit fünf Spalten; [gold] wird hervorgehoben.
void _symbolFeld(_Stift s, Rect flaeche, List<String> g, int reihen, Set<int> gold) {
  for (var i = 0; i < g.length; i++) {
    final r = s.zelle(flaeche, gruppenSpalten, reihen, i, 2);
    s.kasten(r, gold.contains(i) ? _gelb : g[i] == 'S' ? const Color(0xFFFFE0B2) : Colors.white);
    if (gold.contains(i)) s.mark(r);
    s.symbol(r.deflate(3), g[i]);
  }
}

final Map<RubbelKind, _Bild> _bilder4 = {
  RubbelKind.gluecksnummer: (
    hoch: 1.0,
    decke: const Rect.fromLTRB(0, 0, 1, 0.68),
    malen: (s) {
      _sechsBetraege(s, 0.68);
      s.linie(s.h * 0.69);
      s.kopf(s.teil(0, 0.7, 1, 0.07), 'DEINE GLÜCKSNUMMER');
      final n = '${s.l.target}'.padLeft(4, '0');
      for (var k = 0; k < 4; k++) {
        s.kugel(s.zelle(s.teil(0.16, 0.77, 0.68, 0.16), 4, 1, k, 3), n[k], farbe: s.dark, schrift: Colors.white);
      }
      s.text(s.teil(0, 0.935, 1, 0.055), 'Ziehung ab morgen', farbe: _brown, s: 0.8);
    },
  ),
  RubbelKind.risikoleiter: (hoch: 0.72, decke: null, malen: (s) => _sechsBetraege(s, 1)),
  RubbelKind.wachsendesfeld: (
    hoch: 1.4,
    decke: const Rect.fromLTRB(0, 0.15, 1, 1),
    malen: (s) {
      final alle = s.l.grid.length ~/ gruppenSpalten;
      final reihen = s.zu ? 3 : math.min(alle, 3 + s.phase);
      final fertig = !s.zu && reihen == alle;
      final g = s.l.grid.sublist(0, reihen * gruppenSpalten);
      final gruppen = fertig ? symbolGruppen(g) : const <Set<int>>[];
      s.symbolStufen(s.teil(0, 0, 1, 0.14), pullSymbole, [for (final x in gruppen) pullSymbole.indexOf(g[x.first])]);
      final feld = s.teil(0, 0.155, 1, 0.84);
      for (var i = reihen * gruppenSpalten; i < 7 * gruppenSpalten; i++) {
        s.kasten(s.zelle(feld, gruppenSpalten, 7, i, 3), const Color(0x0A241410), rand: const Color(0x18241410));
      }
      _symbolFeld(s, feld, g, 7, {for (final x in gruppen) ...x});
    },
  ),
  RubbelKind.kettenfall: (
    hoch: 1.2,
    decke: const Rect.fromLTRB(0, 0.17, 1, 1),
    malen: (s) {
      final p = s.zu ? 0 : math.min(s.phase, s.l.bretter.length - 1);
      s.stufen(s.teil(0.01, 0.01, 0.98, 0.14), (i) => i == 0 ? '1 Kette' : '${i + 1}', p - 1);
      final g = s.l.bretter[p];
      _symbolFeld(s, s.teil(0, 0.175, 1, 0.82), g, 5, s.zu ? const {} : {for (final x in symbolGruppen(g)) ...x});
    },
  ),
};
