import 'dart:math';

// ---------------------------------------------------------------- Sudoku

class Sudoku {
  Sudoku(this.start, this.loesung)
      : werte = [...start],
        notizen = List.generate(81, (_) => <int>{});

  final List<int> start;
  final List<int> loesung;
  final List<int> werte;
  final List<Set<int>> notizen;
  int fehler = 0;

  bool get fertig => [for (var i = 0; i < 81; i++) werte[i] == loesung[i]].every((x) => x);

  Map<String, Object?> toJson() => {'s': start, 'l': loesung, 'w': werte, 'n': [for (final n in notizen) n.toList()], 'f': fehler};

  static Sudoku fromJson(Map<String, dynamic> j) {
    List<int> l(Object? x) => [for (final v in x as List) (v as num).toInt()];
    final s = Sudoku(l(j['s']), l(j['l']))..fehler = (j['f'] as num).toInt();
    if (s.start.length != 81 || s.loesung.length != 81) throw const FormatException('Sudoku');
    s.werte.setAll(0, l(j['w']));
    final n = j['n'] as List;
    for (var i = 0; i < 81; i++) {
      s.notizen[i].addAll(l(n[i]));
    }
    return s;
  }

  static Sudoku neu(Random rng, int vorgaben) {
    final voll = List.filled(81, 0);
    _loese(voll, rng, 1);
    final rest = [...voll];
    var offen = 81;
    for (final i in [for (var i = 0; i < 81; i++) i]..shuffle(rng)) {
      if (offen <= vorgaben) break;
      final alt = rest[i];
      rest[i] = 0;
      if (anzahlLoesungen(rest) != 1) {
        rest[i] = alt;
      } else {
        offen--;
      }
    }
    return Sudoku(rest, voll);
  }

  /// Anzahl der Lösungen, höchstens 2 gezählt.
  static int anzahlLoesungen(List<int> feld) => _loese([...feld], null, 2);

  /// Backtracking mit dem engsten Feld zuerst. Mit [limit] 1 bleibt die gefundene Lösung in [f] stehen.
  static int _loese(List<int> f, Random? rng, int limit) {
    final z = List.filled(9, 0), s = List.filled(9, 0), b = List.filled(9, 0);
    for (var i = 0; i < 81; i++) {
      if (f[i] == 0) continue;
      final m = 1 << f[i];
      z[i ~/ 9] |= m;
      s[i % 9] |= m;
      b[i ~/ 27 * 3 + i % 9 ~/ 3] |= m;
    }
    var n = 0;
    bool geh() {
      var best = -1, wenig = 10, maske = 0;
      for (var i = 0; i < 81; i++) {
        if (f[i] != 0) continue;
        final frei = 0x3FE & ~(z[i ~/ 9] | s[i % 9] | b[i ~/ 27 * 3 + i % 9 ~/ 3]);
        var k = 0;
        for (var x = frei; x != 0; x &= x - 1) {
          k++;
        }
        if (k < wenig) {
          wenig = k;
          best = i;
          maske = frei;
          if (k <= 1) break;
        }
      }
      if (best < 0) return ++n >= limit;
      if (wenig == 0) return false;
      final werte = [for (var v = 1; v <= 9; v++) if (maske & (1 << v) != 0) v];
      if (rng != null) werte.shuffle(rng);
      final bi = best ~/ 27 * 3 + best % 9 ~/ 3;
      for (final v in werte) {
        final m = 1 << v;
        f[best] = v;
        z[best ~/ 9] |= m;
        s[best % 9] |= m;
        b[bi] |= m;
        if (geh()) return true;
        f[best] = 0;
        z[best ~/ 9] &= ~m;
        s[best % 9] &= ~m;
        b[bi] &= ~m;
      }
      return false;
    }

    geh();
    return n;
  }
}

// ---------------------------------------------------------------- Minensucher

class Minen {
  Minen(this.breite, this.hoehe, this.anzahl) : mine = List.filled(breite * hoehe, false), offen = List.filled(breite * hoehe, false), fahne = List.filled(breite * hoehe, false);
  final int breite, hoehe, anzahl;
  final List<bool> mine, offen, fahne;
  bool gelegt = false;
  int explodiert = -1;

  bool get gewonnen => gelegt && explodiert < 0 && offen.where((x) => x).length == mine.length - anzahl;
  bool get vorbei => explodiert >= 0 || gewonnen;

  Iterable<int> nachbarn(int i) sync* {
    final x = i % breite, y = i ~/ breite;
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        final a = x + dx, b = y + dy;
        if ((dx != 0 || dy != 0) && a >= 0 && a < breite && b >= 0 && b < hoehe) yield b * breite + a;
      }
    }
  }

  int zahl(int i) => nachbarn(i).where((n) => mine[n]).length;

  /// Deckt auf. Beim ersten Mal werden die Minen so gelegt, dass Feld und Nachbarn frei sind.
  void oeffne(int i, Random rng) {
    if (vorbei || fahne[i]) return;
    if (!gelegt) {
      final tabu = {i, ...nachbarn(i)};
      final frei = [for (var k = 0; k < mine.length; k++) if (!tabu.contains(k)) k]..shuffle(rng);
      for (final k in frei.take(anzahl)) {
        mine[k] = true;
      }
      gelegt = true;
    }
    if (offen[i]) {
      // Zahl antippen: stimmt die Fahnenzahl, den Rest öffnen
      if (nachbarn(i).where((n) => fahne[n]).length == zahl(i)) {
        for (final n in nachbarn(i).toList()) {
          if (!offen[n] && !fahne[n]) _auf(n);
        }
      }
      return;
    }
    _auf(i);
  }

  void _auf(int i) {
    if (mine[i]) {
      if (explodiert < 0) explodiert = i;
      return;
    }
    final los = [i];
    while (los.isNotEmpty) {
      final k = los.removeLast();
      if (offen[k] || fahne[k]) continue;
      offen[k] = true;
      if (zahl(k) == 0) los.addAll(nachbarn(k).where((n) => !offen[n]));
    }
  }
}

// ---------------------------------------------------------------- 2048

class Zahlenschieber {
  Zahlenschieber([List<int>? feld]) : feld = feld ?? List.filled(16, 0);
  List<int> feld;
  int punkte = 0;

  void neueZahl(Random rng) {
    final frei = [for (var i = 0; i < 16; i++) if (feld[i] == 0) i];
    if (frei.isNotEmpty) feld[frei[rng.nextInt(frei.length)]] = rng.nextInt(10) == 0 ? 4 : 2;
  }

  /// Richtung 0 links, 1 hoch, 2 rechts, 3 runter. true, wenn sich etwas bewegt hat.
  bool schiebe(int richtung) {
    final neu = List.filled(16, 0);
    for (var l = 0; l < 4; l++) {
      final idx = [
        for (var k = 0; k < 4; k++)
          switch (richtung) { 0 => l * 4 + k, 1 => k * 4 + l, 2 => l * 4 + 3 - k, _ => (3 - k) * 4 + l },
      ];
      final v = [for (final i in idx) if (feld[i] != 0) feld[i]];
      final r = <int>[];
      for (var k = 0; k < v.length; k++) {
        if (k + 1 < v.length && v[k] == v[k + 1]) {
          r.add(v[k] * 2);
          punkte += v[k] * 2;
          k++;
        } else {
          r.add(v[k]);
        }
      }
      for (var k = 0; k < r.length; k++) {
        neu[idx[k]] = r[k];
      }
    }
    final anders = [for (var i = 0; i < 16; i++) neu[i] != feld[i]].any((x) => x);
    feld = neu;
    return anders;
  }

  bool get fest {
    if (feld.contains(0)) return false;
    for (var i = 0; i < 16; i++) {
      if (i % 4 < 3 && feld[i] == feld[i + 1]) return false;
      if (i < 12 && feld[i] == feld[i + 4]) return false;
    }
    return true;
  }
}

// ---------------------------------------------------------------- Schiebepuzzle

class Schiebefeld {
  Schiebefeld(this.n) : feld = [for (var i = 1; i < n * n; i++) i, 0];
  final int n;
  final List<int> feld;
  int zuege = 0;

  bool get fertig => [for (var i = 0; i < n * n - 1; i++) feld[i] == i + 1].every((x) => x);

  bool schiebe(int i) {
    final l = feld.indexOf(0);
    if (i == l || (i % n != l % n && i ~/ n != l ~/ n)) return false;
    // Alle Steine zwischen Tippfeld und Lücke rücken nach
    final d = i % n == l % n ? (i > l ? n : -n) : (i > l ? 1 : -1);
    var k = l;
    while (k != i) {
      feld[k] = feld[k + d];
      k += d;
    }
    feld[i] = 0;
    zuege++;
    return true;
  }

  /// Mischt mit echten Zügen, das Puzzle bleibt also immer lösbar.
  void mische(Random rng) {
    var alt = -1;
    for (var t = 0; t < n * n * 40 || fertig; t++) {
      final l = feld.indexOf(0);
      final m = [
        if (l % n > 0) l - 1,
        if (l % n < n - 1) l + 1,
        if (l >= n) l - n,
        if (l < n * n - n) l + n,
      ].where((x) => x != alt).toList();
      alt = l;
      schiebe(m[rng.nextInt(m.length)]);
    }
    zuege = 0;
  }
}

// ---------------------------------------------------------------- Farbcode

/// Bewertung: (richtige Farbe am richtigen Platz, richtige Farbe am falschen Platz).
(int, int) farbcodeBewerten(List<int> geheim, List<int> tipp) {
  var genau = 0;
  final a = <int, int>{}, b = <int, int>{};
  for (var i = 0; i < geheim.length; i++) {
    if (geheim[i] == tipp[i]) {
      genau++;
    } else {
      a[geheim[i]] = (a[geheim[i]] ?? 0) + 1;
      b[tipp[i]] = (b[tipp[i]] ?? 0) + 1;
    }
  }
  final farbe = b.entries.fold(0, (s, e) => s + min(e.value, a[e.key] ?? 0));
  return (genau, farbe);
}

// ---------------------------------------------------------------- Wortfünfer

/// 0 kommt nicht vor, 1 falscher Platz, 2 richtiger Platz. Doppelte Buchstaben werden richtig gezählt.
List<int> wortBewerten(String geheim, String tipp) {
  final r = List.filled(tipp.length, 0);
  final rest = <String, int>{};
  for (var i = 0; i < tipp.length; i++) {
    if (geheim[i] == tipp[i]) {
      r[i] = 2;
    } else {
      rest[geheim[i]] = (rest[geheim[i]] ?? 0) + 1;
    }
  }
  for (var i = 0; i < tipp.length; i++) {
    if (r[i] == 0 && (rest[tipp[i]] ?? 0) > 0) {
      r[i] = 1;
      rest[tipp[i]] = rest[tipp[i]]! - 1;
    }
  }
  return r;
}

/// Lösungswörter, fünf Buchstaben ohne Umlaute und ß.
final fuenfer = ('ABEND ADLER AFFEN AHORN AKTIE ALARM ALBUM ALTAR AMPEL AMSEL ANGEL ANGST ANKER APFEL APRIL ASCHE ATLAS AUTOR BACHE BADEN BAGEL BAUCH '
        'BAUER BEERE BEIGE BESEN BIBER BIENE BINGO BIRKE BIRNE BLATT BLECH BLICK BLITZ BLOCK BLUME BLUSE BODEN BOGEN BOHNE BRAND BRAUT BREMS BRIEF BRISE '
        'BUCHT BUDEN BUSCH BUTZE CHAOS CREME DACHS DAMPF DATUM DAUER DECKE DEICH DISCO DOSEN DRAHT DRUCK DUNST DURST EBENE EICHE EIMER EISEN ENKEL '
        'ENGEL ENTEN ERBSE ERNTE ESSIG ETAGE FABEL FADEN FAHNE FALKE FALTE FARBE FEDER FEIER FEIGE FERNE FEUER FILME FINAL FISCH FLUSS FOLGE FORST '
        'FRAGE FREMD FROST FUCHS FUNKE GABEL GASSE GEIGE GEIST GENIE GERNE GLANZ GLEIS GNOME GRUBE GRUND GURKE HAFEN HAGEL HAKEN HALLE HARFE HASEN '
        'HAUBE HEBEL HECHT HECKE HEIDE HELGE HERDE HERZE HITZE HOBBY HONIG HOSEN HOTEL HUMOR HUNDE HUPEN INSEL JACKE JUBEL KABEL KAFFE KAMEL KAMIN KANAL '
        'KANNE KARTE KASSE KATER KATZE KEGEL KELLE KERZE KETTE KIOSK KISTE KLANG KLEID KLIMA KNALL KNOPF KOALA KOMET KRAFT KRANZ KREIS KREUZ KRIMI KRONE '
        'KUGEL KUNST KURVE LABOR LACHS LAMPE LASER LATTE LAUBE LEDER LEHRE LEINE LICHT LILIE LINIE LINSE LIPPE LISTE LOCKE LOTTO LUNGE MAGEN MAGIE MAKEL '
        'MARKE MARKT MASKE MATTE MAUER MEISE MENGE METER MILCH MINZE MITTE MODUL MOTOR MUSIK NACHT NADEL NAGEL NASEN NEBEL NELKE NICHE NUDEL OASEN OLIVE '
        'ONKEL OPFER ORDEN ORGEL OTTER PALME PANDA PAPST PARTY PATIN PAUKE PAUSE PEDAL PERLE PFEIL PFERD PILOT PINIE PIRAT PIZZA PLATZ POKAL PREIS PRINZ '
        'PUDEL PUMPE PUNKT PUPPE QUARK QUARZ QUELL RADIO RAMPE RASEN RATTE RAUCH RAUPE RECHT REGAL REGEN REIFE REISE RINDE RINGE ROBBE ROMAN ROSEN RUDEL '
        'RUINE SACHE SAFRA SAHNE SALAT SALBE SAUNA SCHAF SCHAL SEGEL SEIFE SEILE SENSE SERIE SIEBE SIGNA SIRUP SOCKE SONNE SPATZ SPEER SPIEL SPORT SPUTE '
        'STAUB STEIN STERN STIFT STIRN STOLZ STROM STUFE STUHL STURM SUPPE TAFEL TALER TANGO TANNE TANTE TASSE TASTE TAUBE TEICH TEMPO THEMA TIGER TINTE '
        'TISCH TITEL TOAST TONNE TORTE TRANK TRAUM TREUE TROLL TRUHE TULPE TUNNE UNFUG UNION VASEN VATER VIDEO VILLA VOGEL WAAGE WACHE WAFFE WALZE WANGE '
        'WANNE WATTE WELLE WESPE WIESE WINDE WOCHE WOLKE WOLLE WURST WURZE ZANGE ZEBRA ZEILE ZELLE ZIEGE ZITAT ZOPFE ZUCHT ZUNGE ZWANG ZWEIG ZWERG')
    .split(' ')
    .where((w) => w.length == 5 && !_raus.contains(w))
    .toList();

/// Verschreiber und seltene Formen, die keine Lösung sein sollen.
const _raus = {'BACHE', 'BREMS', 'BUTZE', 'HELGE', 'HERZE', 'KAFFE', 'NICHE', 'QUELL', 'SAFRA', 'SIGNA', 'SPUTE', 'TUNNE', 'WURZE', 'ZOPFE', 'BUDEN', 'GERNE', 'FREMD', 'FINAL', 'BEIGE'};

/// Wörter fürs Buchstabenraten, nach Thema.
const rateWoerter = {
  'Tiere': ['ELEFANT', 'SCHILDKRÖTE', 'EICHHÖRNCHEN', 'PINGUIN', 'KROKODIL', 'SCHMETTERLING', 'NASHORN', 'MAULWURF', 'PAPAGEI', 'HAMSTER', 'FLEDERMAUS', 'GIRAFFE', 'IGEL', 'WASCHBÄR', 'TINTENFISCH', 'MURMELTIER'],
  'Essen': ['KARTOFFELSALAT', 'PFANNKUCHEN', 'SPAGHETTI', 'ERDBEERTORTE', 'ZWIEBELKUCHEN', 'BRATWURST', 'KÄSEBROT', 'APFELSTRUDEL', 'LINSENSUPPE', 'WAFFELN', 'MARMELADE', 'KNÖDEL', 'REIBEKUCHEN', 'HIMBEEREIS'],
  'Orte': ['LEUCHTTURM', 'BAHNHOF', 'BIBLIOTHEK', 'SCHWIMMBAD', 'JAHRMARKT', 'WEINBERG', 'BAUERNHOF', 'MUSEUM', 'STERNWARTE', 'FLUGHAFEN', 'WASSERFALL', 'BURGRUINE', 'SPIELPLATZ', 'WERKSTATT'],
  'Dinge': ['REGENSCHIRM', 'TASCHENLAMPE', 'KAFFEEMASCHINE', 'FAHRRADKLINGEL', 'SCHREIBTISCH', 'KOPFKISSEN', 'SCHLÜSSELBUND', 'ZAHNBÜRSTE', 'FERNGLAS', 'GITARRE', 'STAUBSAUGER', 'LUFTBALLON', 'KOMPASS', 'BRIEFMARKE'],
  'Berufe': ['FEUERWEHRMANN', 'GÄRTNERIN', 'TIERARZT', 'BÄCKERIN', 'KAPITÄN', 'LEHRERIN', 'SCHORNSTEINFEGER', 'UHRMACHER', 'PILOTIN', 'KÖCHIN', 'TISCHLER', 'POSTBOTE'],
};
