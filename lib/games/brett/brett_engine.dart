import 'dart:math';

import '../extra/netz.dart';

// ================================================================ Kalaha

/// Mulden 0–5 unten (Spieler 0), 6 Kalaha von Spieler 0, 7–12 oben (Spieler 1), 13 Kalaha von Spieler 1.
class Kalaha {
  Kalaha([int steine = 4]) : feld = [for (var i = 0; i < 14; i++) i == 6 || i == 13 ? 0 : steine];
  Kalaha.von(this.feld, this.dran);
  final List<int> feld;
  int dran = 0;

  int haus(int s) => s == 0 ? 6 : 13;
  List<int> zuege() => [for (var i = 0; i < 6; i++) if (feld[dran * 7 + i] > 0) dran * 7 + i];
  bool get vorbei => [for (var i = 0; i < 6; i++) feld[i]].every((x) => x == 0) || [for (var i = 7; i < 13; i++) feld[i]].every((x) => x == 0);
  Kalaha kopie() => Kalaha.von([...feld], dran);

  /// Zieht und liefert die Mulden in Säreihenfolge. Danach steht [dran] auf dem nächsten Spieler (oder bleibt).
  List<int> ziehe(int m) {
    var k = feld[m];
    feld[m] = 0;
    final weg = <int>[];
    var i = m;
    while (k > 0) {
      i = (i + 1) % 14;
      if (i == haus(1 - dran)) continue;
      feld[i]++;
      weg.add(i);
      k--;
    }
    final eigene = i ~/ 7 == dran && i != haus(dran);
    if (eigene && feld[i] == 1 && feld[12 - i] > 0) {
      feld[haus(dran)] += feld[12 - i] + 1;
      feld[i] = feld[12 - i] = 0;
    }
    if (i != haus(dran)) dran = 1 - dran;
    if (vorbei) {
      for (var s = 0; s < 2; s++) {
        for (var j = 0; j < 6; j++) {
          feld[haus(s)] += feld[s * 7 + j];
          feld[s * 7 + j] = 0;
        }
      }
    }
    return weg;
  }

  static int bot(Kalaha g, int stufe, Random rng) {
    final z = g.zuege();
    if (stufe == 0 && rng.nextInt(3) == 0) return z[rng.nextInt(z.length)];
    final tiefe = const [2, 5, 9][stufe];
    final ich = g.dran;
    double suche(Kalaha k, int t, double a, double b) {
      final d = (k.feld[k.haus(ich)] - k.feld[k.haus(1 - ich)]).toDouble();
      if (k.vorbei) return d * 10;
      if (t == 0) return d;
      final maxi = k.dran == ich;
      var best = maxi ? -1e9 : 1e9;
      for (final m in k.zuege()) {
        final c = k.kopie()..ziehe(m);
        final v = suche(c, t - 1, a, b);
        if (maxi) {
          best = max(best, v);
          a = max(a, v);
        } else {
          best = min(best, v);
          b = min(b, v);
        }
        if (a >= b) break;
      }
      return best;
    }

    var best = -1e18;
    var m = z.first;
    for (final x in z) {
      final v = suche(g.kopie()..ziehe(x), tiefe - 1, -1e9, 1e9) + rng.nextDouble() * 0.1;
      if (v > best) {
        best = v;
        m = x;
      }
    }
    return m;
  }
}

// ================================================================ Domino

class DominoStein {
  const DominoStein(this.a, this.b);
  final int a, b;
  int get augen => a + b;
  bool passt(int x) => a == x || b == x;
  @override
  bool operator ==(Object o) => o is DominoStein && ((o.a == a && o.b == b) || (o.a == b && o.b == a));
  @override
  int get hashCode => min(a, b) * 10 + max(a, b);
}

class Domino with Protokoll implements NetzSpiel {
  Domino(int spieler, Random rng) {
    final alle = [for (var a = 0; a <= 6; a++) for (var b = a; b <= 6; b++) DominoStein(a, b)]..shuffle(rng);
    final n = spieler == 2 ? 7 : 6;
    haende = [for (var s = 0; s < spieler; s++) alle.sublist(s * n, (s + 1) * n)];
    stapel = alle.sublist(spieler * n);
    // Höchster Pasch beginnt, sonst der schwerste Stein
    var best = -1;
    for (var s = 0; s < spieler; s++) {
      for (final d in haende[s]) {
        final w = d.a == d.b ? 100 + d.a : d.augen;
        if (w > best) {
          best = w;
          dran = s;
        }
      }
    }
  }

  late final List<List<DominoStein>> haende;
  late final List<DominoStein> stapel;

  /// Gelegte Steine von links nach rechts, so gedreht, wie sie liegen.
  final List<DominoStein> kette = [];
  int dran = 0;
  int _gepasst = 0;

  int get links => kette.first.a;
  int get rechts => kette.last.b;
  int get sieger {
    final leer = haende.indexWhere((h) => h.isEmpty);
    if (leer >= 0) return leer;
    if (_gepasst < haende.length) return -1;
    // Blockiert: wenigste Augen gewinnt
    var s = 0;
    for (var i = 1; i < haende.length; i++) {
      if (rest(i) < rest(s)) s = i;
    }
    return s;
  }

  bool get blockiert => _gepasst >= haende.length;
  int rest(int s) => haende[s].fold(0, (a, d) => a + d.augen);
  bool kann(DominoStein d) => kette.isEmpty || d.passt(links) || d.passt(rechts);
  bool kannZiehen(int s) => haende[s].any(kann);

  @override
  int get amZug => dran;
  @override
  bool get vorbei => sieger >= 0;

  @override
  bool tue(List<dynamic> a) => switch (a[0]) {
        'l' => lege(DominoStein((a[1] as num).toInt(), (a[2] as num).toInt()), anLinks: a[3] as bool),
        'z' => zieheOderPasse(),
        _ => false,
      };

  @override
  bool darfZug(int p, List<dynamic> a) => p == dran && switch (a[0]) {
        'l' => haende[p].any((d) => d == DominoStein((a[1] as num).toInt(), (a[2] as num).toInt()) && kann(d)),
        'z' => !kannZiehen(p),
        _ => false,
      };

  @override
  void botSchritt() {
    final z = bot();
    z == null ? zieheOderPasse() : lege(z.$1, anLinks: z.$2);
  }

  bool lege(DominoStein d, {required bool anLinks}) => tu(['l', d.a, d.b, anLinks], () => _lege(d, anLinks: anLinks));

  bool _lege(DominoStein d, {required bool anLinks}) {
    if (kette.isEmpty) {
      kette.add(d);
    } else if (anLinks) {
      if (!d.passt(links)) return false;
      kette.insert(0, d.b == links ? d : DominoStein(d.b, d.a));
    } else {
      if (!d.passt(rechts)) return false;
      kette.add(d.a == rechts ? d : DominoStein(d.b, d.a));
    }
    haende[dran].remove(d);
    _gepasst = 0;
    dran = (dran + 1) % haende.length;
    return true;
  }

  /// Zieht vom Stapel; ist er leer, wird gepasst.
  bool zieheOderPasse() => tu(['z'], () {
        if (stapel.isNotEmpty) {
          haende[dran].add(stapel.removeLast());
          return true;
        }
        _gepasst++;
        dran = (dran + 1) % haende.length;
        return true;
      });

  /// Computer: Stein und Seite; null, wenn nichts passt.
  (DominoStein, bool)? bot() {
    (DominoStein, bool)? best;
    var w = -1.0;
    for (final d in haende[dran]) {
      for (final li in [true, false]) {
        if (kette.isNotEmpty && !d.passt(li ? links : rechts)) continue;
        // Schwere Steine und Pasche früh, danach möglichst viele eigene Anschlüsse behalten
        final neu = kette.isEmpty ? d.a : (li ? (d.b == links ? d.a : d.b) : (d.a == rechts ? d.b : d.a));
        final folge = haende[dran].where((x) => x != d && x.passt(neu)).length;
        final v = d.augen + (d.a == d.b ? 6 : 0) + folge * 2.5;
        if (v > w) {
          w = v;
          best = (d, li);
        }
      }
    }
    return best;
  }
}

// ================================================================ Schiffe versenken

class Flotte {
  static const laengen = [5, 4, 3, 3, 2];
  static const n = 10;

  /// Schiffe als Feldlisten.
  final List<List<int>> schiffe = [];
  final Set<int> schuesse = {};

  static List<int>? felder(int start, int laenge, bool quer) {
    final x = start % n, y = start ~/ n;
    if ((quer ? x : y) + laenge > n) return null;
    return [for (var k = 0; k < laenge; k++) start + k * (quer ? 1 : n)];
  }

  static Iterable<int> umfeld(int f) sync* {
    final x = f % n, y = f ~/ n;
    for (var a = max(0, x - 1); a <= min(n - 1, x + 1); a++) {
      for (var b = max(0, y - 1); b <= min(n - 1, y + 1); b++) {
        yield b * n + a;
      }
    }
  }

  /// Passt ein Schiff hierher, ohne ein anderes zu berühren? [ohne] ist das Schiff, das gerade bewegt wird.
  bool frei(List<int> f, {int ohne = -1}) {
    final belegt = {for (final (i, s) in schiffe.indexed) if (i != ohne) for (final x in s) ...umfeld(x)};
    return !f.any(belegt.contains);
  }

  void zufall(Random rng) {
    while (true) {
      schiffe.clear();
      var ok = true;
      for (final l in laengen) {
        List<int>? f;
        for (var t = 0; t < 200; t++) {
          final k = felder(rng.nextInt(100), l, rng.nextBool());
          if (k != null && frei(k)) {
            f = k;
            break;
          }
        }
        if (f == null) {
          ok = false;
          break;
        }
        schiffe.add(f);
      }
      if (ok) return;
    }
  }

  int schiffAuf(int f) => schiffe.indexWhere((s) => s.contains(f));
  bool versenkt(int i) => schiffe[i].every(schuesse.contains);
  bool get alleWeg => [for (var i = 0; i < schiffe.length; i++) versenkt(i)].every((x) => x);

  /// 0 Wasser, 1 Treffer, 2 versenkt (dann wird das Wasser ringsum aufgedeckt).
  int schiesse(int f) {
    schuesse.add(f);
    final i = schiffAuf(f);
    if (i < 0) return 0;
    if (!versenkt(i)) return 1;
    for (final x in schiffe[i]) {
      schuesse.addAll(umfeld(x));
    }
    return 2;
  }

  /// Zielwahl des Computers. Nutzt nur, was ein Mensch auch sieht: Schüsse, Treffer und versenkte Schiffe.
  int zielen(int stufe, Random rng) {
    final offen = [for (var i = 0; i < 100; i++) if (!schuesse.contains(i)) i];
    final treffer = {for (final (i, s) in schiffe.indexed) if (!versenkt(i)) for (final x in s) if (schuesse.contains(x)) x};
    if (treffer.isEmpty && (stufe == 0 || (stufe == 1 && rng.nextInt(3) == 0))) return offen[rng.nextInt(offen.length)];
    final rest = [for (var i = 0; i < schiffe.length; i++) if (!versenkt(i)) laengen[i]];
    final wert = List.filled(100, 0.0);
    for (final l in rest) {
      for (var s = 0; s < 100; s++) {
        for (final q in [true, false]) {
          final f = felder(s, l, q);
          if (f == null || f.any((x) => schuesse.contains(x) && !treffer.contains(x))) continue;
          final t = f.where(treffer.contains).length;
          if (treffer.isNotEmpty && t == 0) continue;
          for (final x in f) {
            wert[x] += t == 0 ? 1 : pow(12, t).toDouble();
          }
        }
      }
    }
    var best = offen.first;
    var w = -1.0;
    for (final i in offen) {
      final v = wert[i] * (stufe == 1 ? 0.5 + rng.nextDouble() : 1 + rng.nextDouble() * 0.01);
      if (v > w) {
        w = v;
        best = i;
      }
    }
    return best;
  }
}

// ================================================================ Xiangqi

/// Steine: 1 Feldherr, 2 Leibwächter, 3 Elefant, 4 Pferd, 5 Wagen, 6 Kanone, 7 Soldat; Rot positiv, Schwarz negativ.
/// Feld i = Zeile * 9 + Spalte, Zeile 0 oben (Schwarz), Zeile 9 unten (Rot).
class Xiangqi {
  Xiangqi() : feld = List.filled(90, 0) {
    const r = [5, 4, 3, 2, 1, 2, 3, 4, 5];
    for (var s = 0; s < 9; s++) {
      feld[s] = -r[s];
      feld[81 + s] = r[s];
      if (s.isEven) {
        feld[27 + s] = -7;
        feld[54 + s] = 7;
      }
    }
    feld[19] = feld[25] = -6;
    feld[64] = feld[70] = 6;
  }
  Xiangqi.von(this.feld, this.rot);

  final List<int> feld;
  bool rot = true;
  final Map<String, int> _stellungen = {};
  int ohneSchlag = 0;

  static bool _palast(int z, int s, bool r) => s >= 3 && s <= 5 && (r ? z >= 7 && z <= 9 : z >= 0 && z <= 2);

  /// Züge des Steins auf [i], ohne Rücksicht auf Schach.
  List<int> roh(int i) {
    final p = feld[i];
    if (p == 0) return const [];
    final r = p > 0, z = i ~/ 9, s = i % 9;
    final out = <int>[];
    void add(int a, int b) {
      if (a < 0 || a > 9 || b < 0 || b > 8) return;
      final q = feld[a * 9 + b];
      if (q == 0 || (q > 0) != r) out.add(a * 9 + b);
    }

    switch (p.abs()) {
      case 1:
        for (final (dz, ds) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
          if (_palast(z + dz, s + ds, r)) add(z + dz, s + ds);
        }
      case 2:
        for (final (dz, ds) in const [(1, 1), (1, -1), (-1, 1), (-1, -1)]) {
          if (_palast(z + dz, s + ds, r)) add(z + dz, s + ds);
        }
      case 3:
        for (final (dz, ds) in const [(1, 1), (1, -1), (-1, 1), (-1, -1)]) {
          final a = z + 2 * dz, b = s + 2 * ds;
          if (a < 0 || a > 9 || b < 0 || b > 8 || (r ? a < 5 : a > 4)) continue;
          if (feld[(z + dz) * 9 + s + ds] == 0) add(a, b);
        }
      case 4:
        for (final (dz, ds) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
          final a = z + dz, b = s + ds;
          if (a < 0 || a > 9 || b < 0 || b > 8 || feld[a * 9 + b] != 0) continue;
          if (dz == 0) {
            add(a + 1, b + ds);
            add(a - 1, b + ds);
          } else {
            add(a + dz, b + 1);
            add(a + dz, b - 1);
          }
        }
      case 5:
      case 6:
        final kanone = p.abs() == 6;
        for (final (dz, ds) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
          var a = z + dz, b = s + ds;
          while (a >= 0 && a <= 9 && b >= 0 && b <= 8 && feld[a * 9 + b] == 0) {
            out.add(a * 9 + b);
            a += dz;
            b += ds;
          }
          if (kanone) {
            a += dz;
            b += ds;
            while (a >= 0 && a <= 9 && b >= 0 && b <= 8 && feld[a * 9 + b] == 0) {
              a += dz;
              b += ds;
            }
          }
          if (a >= 0 && a <= 9 && b >= 0 && b <= 8 && (feld[a * 9 + b] > 0) != r) out.add(a * 9 + b);
        }
      case 7:
        add(z + (r ? -1 : 1), s);
        if (r ? z <= 4 : z >= 5) {
          add(z, s - 1);
          add(z, s + 1);
        }
    }
    return out;
  }

  /// Steht der Feldherr der Seite [r] im Schach (auch durch direkten Blickkontakt der Feldherren)?
  bool schach(bool r) {
    final k = feld.indexOf(r ? 1 : -1);
    if (k < 0) return true;
    var z = k ~/ 9 + (r ? -1 : 1);
    while (z >= 0 && z <= 9) {
      final q = feld[z * 9 + k % 9];
      if (q == (r ? -1 : 1)) return true;
      if (q != 0) break;
      z += r ? -1 : 1;
    }
    for (var i = 0; i < 90; i++) {
      final q = feld[i];
      if (q != 0 && (q > 0) != r && roh(i).contains(k)) return true;
    }
    return false;
  }

  List<int> zuegeVon(int i) {
    if (feld[i] == 0 || (feld[i] > 0) != rot) return const [];
    return [
      for (final n in roh(i))
        if (() {
          final alt = feld[n];
          feld[n] = feld[i];
          feld[i] = 0;
          final ok = !schach(feld[n] > 0);
          feld[i] = feld[n];
          feld[n] = alt;
          return ok;
        }())
          n,
    ];
  }

  bool get matt => ![for (var i = 0; i < 90; i++) if (feld[i] != 0 && (feld[i] > 0) == rot) i].any((i) => zuegeVon(i).isNotEmpty);
  bool get remis => ohneSchlag >= 120 || _stellungen.values.any((x) => x >= 4);

  void ziehe(int von, int nach) {
    ohneSchlag = feld[nach] == 0 ? ohneSchlag + 1 : 0;
    feld[nach] = feld[von];
    feld[von] = 0;
    rot = !rot;
    final k = '${feld.join(',')}$rot';
    _stellungen[k] = (_stellungen[k] ?? 0) + 1;
  }

  static const _werte = [0, 10000, 200, 210, 420, 950, 460, 100];

  int _bewerte() {
    var w = 0;
    for (var i = 0; i < 90; i++) {
      final p = feld[i];
      if (p == 0) continue;
      final z = p > 0 ? 9 - i ~/ 9 : i ~/ 9, s = (i % 9 - 4).abs();
      var v = _werte[p.abs()];
      switch (p.abs()) {
        case 7:
          if (z >= 5) v += 70 + (z < 9 ? (z - 4) * 12 : 0) - s * 8;
        case 4:
          v += (4 - s) * 6 + min(z, 7) * 5;
        case 5:
          v += (4 - s) * 3 + min(z, 6) * 4;
        case 6:
          v += (4 - s) * 5;
        case 2:
        case 3:
          v -= s;
      }
      w += p > 0 ? v : -v;
    }
    return rot ? w : -w;
  }

  /// Bester Zug für die Seite am Zug. Stufe 0 bis 2.
  (int, int)? bot(int stufe, Random rng) {
    final tiefe = const [1, 2, 3][stufe];
    List<(int, int)> alle() {
      final l = <(int, int)>[];
      for (var i = 0; i < 90; i++) {
        if (feld[i] != 0 && (feld[i] > 0) == rot) {
          for (final n in roh(i)) {
            l.add((i, n));
          }
        }
      }
      int g((int, int) m) => feld[m.$2] == 0 ? 0 : _werte[feld[m.$2].abs()] * 10 - _werte[feld[m.$1].abs()];
      return l..sort((a, b) => g(b) - g(a));
    }

    int suche(int t, int a, int b, bool nurSchlag) {
      if (t <= 0 && !nurSchlag) return suche(3, a, b, true);
      if (nurSchlag) {
        final w = _bewerte();
        if (t <= 0 || w >= b) return w;
        a = max(a, w);
      }
      for (final (v, n) in alle()) {
        final alt = feld[n];
        if (nurSchlag && alt == 0) break;
        if (alt.abs() == 1) return 20000 + t;
        final p = feld[v];
        feld[n] = p;
        feld[v] = 0;
        rot = !rot;
        final w = -suche(t - 1, -b, -a, nurSchlag);
        rot = !rot;
        feld[v] = p;
        feld[n] = alt;
        if (w > a) a = w;
        if (a >= b) break;
      }
      return a;
    }

    (int, int)? best;
    var bw = -1000000;
    for (final (v, n) in alle()) {
      if (!zuegeVon(v).contains(n)) continue;
      final alt = feld[n], p = feld[v];
      feld[n] = p;
      feld[v] = 0;
      rot = !rot;
      final streu = stufe == 0 ? rng.nextInt(120) : rng.nextInt(8);
      final wieder = (_stellungen['${feld.join(',')}$rot'] ?? 0) * 60;
      final w = -suche(tiefe - 1, -1000000, -(bw - 130), false) + streu - wieder;
      rot = !rot;
      feld[v] = p;
      feld[n] = alt;
      if (w > bw || best == null) {
        bw = w;
        best = (v, n);
      }
    }
    return best;
  }
}
