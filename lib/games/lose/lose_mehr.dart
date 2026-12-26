part of 'lose_engine.dart';

// Verteiler für die Sortenblöcke: Jeder Block liefert je Sorte einen Erzeuger ([_bau]), die gewinnenden Zeilen ([_treffer])
// und, wenn der Gewinn nicht einfach die Summe dieser Zeilen ist, eine eigene Wertung ([_wert]).

typedef _Bau = RubbelLos Function(RubbelSorte s, int prize, Random rng);

final Map<RubbelKind, _Bau> _bau = {..._bau1, ..._bau2, ..._bau3, ..._bau4, ..._bau5, ..._bau6, ..._bau7, ..._bau8};
final Map<RubbelKind, List<int> Function(RubbelLos)> _treffer = {..._treffer1, ..._treffer2, ..._treffer3, ..._treffer4, ..._treffer5, ..._treffer6, ..._treffer7, ..._treffer8};
final Map<RubbelKind, int Function(RubbelLos)> _wert = {..._wert1, ..._wert2, ..._wert3, ..._wert4, ..._wert5, ..._wert6, ..._wert7, ..._wert8};

List<int> _betraege(RubbelSorte s) => [for (final p in s.table) p.amount];

/// Gewinnstufe: [n] ab [ab] (erste Stufe), höher als die letzte Stufe gibt es nicht.
int _stufeAb(RubbelLos l, int n, int ab) => n < ab ? 0 : _betraege(l.sorte)[min(n - ab, l.sorte.table.length - 1)];

List<int> _wo(int n, bool Function(int) ok) => [for (var i = 0; i < n; i++) if (ok(i)) i];

/// Zahlen 1 bis [bis], gemischt.
List<int> _gemischt(int bis, Random rng) => [for (var i = 1; i <= bis; i++) i]..shuffle(rng);

T _aus<T>(List<T> v, Random rng) => v[rng.nextInt(v.length)];

/// [n] Zeilen mit Beträgen; Gewinnzeilen nach [win], die übrigen höchstens [bis].
List<RubbelZeile> _zeilen(RubbelSorte s, int n, Map<int, int> win, Random rng, {int? bis}) => [
      for (var i = 0; i < n; i++) RubbelZeile(0, 0, win[i] ?? _gedruckt(s, rng, bis: bis)),
    ];

/// Glaubwürdiger Betrag für eine Zeile ohne Gewinn, höchstens [bis].
int _gedruckt(RubbelSorte s, Random rng, {int? bis}) {
  while (true) {
    final a = _printedAmount(s, rng);
    if (bis == null || a <= bis) return a;
  }
}

/// Zerlegt [prize] in Betrag mal Faktor, beide so, dass der Betrag in der Tabelle steht.
(int, int) _malFaktor(RubbelSorte s, int prize, List<int> faktoren, Random rng) {
  final a = _betraege(s);
  return _aus([for (final f in faktoren) if (prize % f == 0 && a.contains(prize ~/ f)) (prize ~/ f, f)], rng);
}
