import 'dart:math';

// ================================================================ Zehntausend

/// Punkte eines Wurfs, wenn alle [w] zählen sollen. 0, wenn ein Würfel übrig bleibt, der nichts zählt.
int zehntausendPunkte(List<int> w) {
  if (w.isEmpty) return 0;
  final n = List.filled(7, 0);
  for (final x in w) {
    n[x]++;
  }
  if (w.length == 6) {
    if (n.skip(1).every((x) => x == 1)) return 1500;
    if (n.where((x) => x == 2).length == 3) return 1000;
  }
  var p = 0;
  for (var i = 1; i <= 6; i++) {
    if (n[i] >= 3) {
      p += (i == 1 ? 1000 : i * 100) << (n[i] - 3);
    } else if (i == 1) {
      p += 100 * n[i];
    } else if (i == 5) {
      p += 50 * n[i];
    } else if (n[i] > 0) {
      return 0;
    }
  }
  return p;
}

/// Beste Auswahl aus einem Wurf: alle zählenden Würfel (Indizes) mit den meisten Punkten, bei Gleichstand weniger Würfel.
List<int> zehntausendBeste(List<int> w) {
  var best = <int>[];
  var p = 0;
  for (var m = 1; m < 1 << w.length; m++) {
    final i = [for (var k = 0; k < w.length; k++) if (m & (1 << k) != 0) k];
    final q = zehntausendPunkte([for (final k in i) w[k]]);
    if (q > p || (q == p && q > 0 && i.length < best.length)) {
      p = q;
      best = i;
    }
  }
  return best;
}

/// Computer: weiterwürfeln mit [frei] Würfeln bei [offen] ungesicherten Punkten?
bool zehntausendWeiter(int offen, int frei, int stand, int ziel, int bester) {
  if (stand + offen >= ziel) return false;
  if (offen < 350) return true;
  final druck = ziel - bester < 1500 ? 1.5 : 1.0;
  return offen < const [0, 250, 400, 450, 800, 1800, 3500][frei] * druck;
}

// ================================================================ Mäxchen

/// Reihenfolge der Ansagen: 31, 32, 41 … 65, Pasche 11 bis 66, Mäxchen 21.
final maexchenFolge = [
  for (var a = 3; a <= 6; a++)
    for (var b = 1; b < a; b++) a * 10 + b,
  for (var a = 1; a <= 6; a++) a * 11,
  21,
];

int maexchenWert(int a, int b) => max(a, b) * 10 + min(a, b);
int maexchenRang(int w) => maexchenFolge.indexOf(w);
String maexchenName(int w) => w == 21 ? 'Mäxchen' : (w % 11 == 0 ? '${w % 10}er-Pasch' : '$w');

/// Ansage des Computers: Wahrheit, wenn sie reicht, sonst eine glaubwürdige Lüge. [min] ist der kleinste erlaubte Rang.
int maexchenAnsage(int wahr, int min, Random rng) {
  final r = maexchenRang(wahr);
  if (r >= min) return rng.nextInt(9) == 0 && r + 2 < 20 ? r + 1 + rng.nextInt(2) : r;
  final spiel = maexchenFolge.length - min;
  if (spiel <= 1) return min;
  return min + (rng.nextDouble() * rng.nextDouble() * (min < 14 ? 5 : 3)).floor().clamp(0, spiel - 2);
}

/// Zweifelt der Computer eine Ansage mit Rang [r] an, wenn davor [vorher] angesagt war?
bool maexchenZweifel(int r, int vorher, Random rng) {
  // Chance, dass ein ehrlicher Wurf mindestens so hoch ist
  final gut = maexchenFolge.skip(r).fold(0, (a, w) => a + (w % 11 == 0 ? 1 : 2)) / 36;
  final knapp = r - vorher <= 2 ? 0.12 : 0.0;
  return rng.nextDouble() < (0.95 - gut * 1.75 + knapp).clamp(0.03, 0.92);
}

// ================================================================ Schocken

/// Wert eines Wurfs mit drei Würfeln: höher ist besser. Dazu Deckel und Name.
({int wert, int deckel, String name}) schockWert(List<int> w) {
  final s = [...w]..sort((a, b) => b.compareTo(a));
  final einser = s.where((x) => x == 1).length;
  if (einser == 3) return (wert: 10000, deckel: 13, name: 'Schock aus');
  if (einser == 2) return (wert: 9000 + s[0], deckel: s[0], name: 'Schock ${s[0]}');
  if (s[0] == s[2]) return (wert: 8000 + s[0], deckel: 3, name: 'General ${s[0]}');
  if (s[0] == s[1] + 1 && s[1] == s[2] + 1) return (wert: 7000 + s[0], deckel: 2, name: 'Straße ${s.reversed.join('-')}');
  return (wert: s[0] * 100 + s[1] * 10 + s[2], deckel: 1, name: s.join('-'));
}

/// Vergleicht zwei Ergebnisse: Wert, dann weniger Würfe, dann wer früher dran war. true, wenn a besser ist.
bool schockBesser(({List<int> w, int wuerfe, int platz}) a, ({List<int> w, int wuerfe, int platz}) b) {
  final x = schockWert(a.w).wert, y = schockWert(b.w).wert;
  if (x != y) return x > y;
  if (a.wuerfe != b.wuerfe) return a.wuerfe < b.wuerfe;
  return a.platz < b.platz;
}

/// Welche Würfel der Computer liegen lässt.
List<bool> schockHalten(List<int> w) {
  final v = schockWert(w);
  if (v.wert >= 7000) return [true, true, true];
  if (w.contains(1)) return [for (final x in w) x == 1];
  for (var i = 0; i < 3; i++) {
    if (w.where((x) => x == w[i]).length == 2 && w[i] >= 4) return [for (final x in w) x == w[i]];
  }
  if (w.contains(6)) {
    final i = w.indexOf(6);
    return [for (var k = 0; k < 3; k++) k == i];
  }
  return [false, false, false];
}
