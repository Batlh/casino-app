import 'dart:math';

import '../cards/playing_card.dart';
import '../extra/netz.dart';

/// Eine wählbare Ansage: Beschriftung und Wert.
class Ansage {
  const Ansage(this.text, this.wert);
  final String text;
  final Object wert;
}

enum StichPhase { ansage, spiel, ende }

/// Grundgerüst für Stichspiele zu viert. Platz 0 ist der Mensch, gespielt wird im Uhrzeigersinn.
abstract class StichSpiel with Protokoll implements NetzSpiel {
  StichSpiel(this.rng, this.geber);

  final Random rng;
  int geber;
  static const n = 4;
  final List<List<PlayingCard>> hand = List.generate(n, (_) => []);
  final List<List<PlayingCard>> gewonnen = List.generate(n, (_) => []);
  final List<int> stiche = List.filled(n, 0);
  List<(int, PlayingCard)> stich = [];
  List<(int, PlayingCard)> letzter = [];
  int letzterSieger = -1;
  int dran = 0;
  StichPhase phase = StichPhase.ansage;

  /// Gutschrift je Platz nach der Runde, Summe 0 (außer beim Watten, dort zählen Teams).
  List<int> delta = List.filled(n, 0);
  String ergebnis = '';

  /// Karten, die schon gespielt wurden.
  final List<PlayingCard> weg = [];

  // ---- je Spiel

  /// Stechkraft einer Karte. Ab 100 ist es Trumpf.
  int kraft(PlayingCard c);
  int punkte(PlayingCard c);
  List<Ansage> ansagen(int platz);
  void sage(int platz, Object wert);
  Object botAnsage(int platz);

  /// Zurufe während des Spiels (Re, Kontra, Erhöhen).
  List<Ansage> zurufe(int platz) => const [];
  void rufe(int platz, Object wert) {}
  Object? botZuruf(int platz) => null;

  /// Was am Tisch bekannt ist, z. B. „Kreuz Solo von Rosi“.
  String get titel;

  /// Zusatz am Namensschild.
  String schild(int platz) => '';

  /// Weiß [ich], ob [andere] zum eigenen Team gehört? null: unbekannt.
  bool? partner(int ich, int andere);

  void stichFertig(int sieger) {}
  void rundeFertig();

  /// Muss Farbe bedient werden?
  bool get bedienen => true;

  // ---- Netz: Züge als Protokoll

  /// Plätze, die gerade etwas tun dürfen oder müssen (beim Erhöhen auch außerhalb der Reihe).
  @override
  int get amZug => dran;
  @override
  bool get vorbei => phase == StichPhase.ende;

  bool sageNr(int p, int i) => tu(['s', p, i], () {
        final l = ansagen(p);
        if (phase != StichPhase.ansage || p != dran || i < 0 || i >= l.length) return false;
        sage(p, l[i].wert);
        return true;
      });

  bool rufeNr(int p, int i) => tu(['r', p, i], () {
        final l = zurufe(p);
        if (phase != StichPhase.spiel || i < 0 || i >= l.length) return false;
        rufe(p, l[i].wert);
        return true;
      });

  bool legeKarte(int p, PlayingCard c) => tu(['k', p, c.rank, c.suit.index], () {
        if (phase != StichPhase.spiel || p != dran || !erlaubt(p).contains(c)) return false;
        spiele(c);
        return true;
      });

  @override
  bool tue(List<dynamic> a) {
    int z(int i) => (a[i] as num).toInt();
    return switch (a[0]) {
      's' => sageNr(z(1), z(2)),
      'r' => rufeNr(z(1), z(2)),
      'k' => legeKarte(z(1), PlayingCard(z(2), Suit.values[z(3)])),
      _ => false,
    };
  }

  @override
  bool darfZug(int p, List<dynamic> a) => a.length > 1 && a[1] == p;

  /// Computer am Zug: ansagen oder eine Karte spielen.
  @override
  void botSchritt() {
    final p = dran;
    if (phase == StichPhase.ansage) {
      final a = botAnsage(p);
      sageNr(p, ansagen(p).indexWhere((x) => x.wert == a));
    } else {
      legeKarte(p, botKarte(p));
    }
  }

  // ---- gemeinsam

  /// Keine Karte erlaubt, weil erst jemand antworten muss.
  bool get gesperrt => false;

  bool trumpf(PlayingCard c) => kraft(c) >= 100;
  Suit? farbe(PlayingCard c) => trumpf(c) ? null : c.suit;

  List<PlayingCard> erlaubt(int p) {
    if (gesperrt) return const [];
    final h = hand[p];
    if (stich.isEmpty || !bedienen) return h;
    final f = farbe(stich.first.$2);
    final passt = h.where((c) => farbe(c) == f).toList();
    return passt.isEmpty ? h : passt;
  }

  bool schlaegt(PlayingCard neu, PlayingCard alt) {
    if (trumpf(neu) || trumpf(alt)) return kraft(neu) > kraft(alt);
    return neu.suit == alt.suit && kraft(neu) > kraft(alt);
  }

  int fuehrt(List<(int, PlayingCard)> s) {
    var b = 0;
    for (var i = 1; i < s.length; i++) {
      if (schlaegt(s[i].$2, s[b].$2)) b = i;
    }
    return b;
  }

  /// Spielt eine Karte. true, wenn der Stich damit fertig ist.
  bool spiele(PlayingCard c) {
    hand[dran].remove(c);
    weg.add(c);
    stich.add((dran, c));
    if (stich.length < n) {
      dran = (dran + 1) % n;
      return false;
    }
    final s = stich[fuehrt(stich)].$1;
    gewonnen[s].addAll(stich.map((x) => x.$2));
    stiche[s]++;
    letzter = stich;
    letzterSieger = s;
    stich = [];
    dran = s;
    stichFertig(s);
    if (phase == StichPhase.spiel && hand.every((h) => h.isEmpty)) {
      phase = StichPhase.ende;
      rundeFertig();
    }
    return true;
  }

  int augen(Iterable<int> plaetze) => plaetze.fold(0, (a, p) => a + gewonnen[p].fold(0, (b, c) => b + punkte(c)));

  /// Handkarten sortiert: Trumpf nach Stärke, dann die Farben.
  List<PlayingCard> sortiert(int p) => [...hand[p]]..sort((a, b) {
      final ta = trumpf(a), tb = trumpf(b);
      if (ta != tb) return ta ? -1 : 1;
      if (!ta && a.suit != b.suit) return a.suit.index - b.suit.index;
      return kraft(b) - kraft(a);
    });

  /// Kartenwahl des Computers: Partner schmieren, Stiche mit Punkten holen, sonst billig bleiben.
  PlayingCard botKarte(int p) {
    final l = erlaubt(p);
    if (l.length == 1) return l.first;
    int billig(PlayingCard a, PlayingCard b) => (punkte(a) * 12 + kraft(a)) - (punkte(b) * 12 + kraft(b));
    if (stich.isEmpty) {
      // Fehl-Asse zuerst, sonst als Spielpartei Trumpf ziehen, sonst kleine Karte einer kurzen Farbe
      final asse = [
        for (final c in l)
          if (!trumpf(c) && !l.any((x) => !trumpf(x) && x.suit == c.suit && kraft(x) > kraft(c)) && _hoechste(c) && weg.where((w) => farbe(w) == c.suit).length < 4) c,
      ];
      if (asse.isNotEmpty) return (asse..sort((a, b) => hand[p].where((x) => farbe(x) == a.suit).length - hand[p].where((x) => farbe(x) == b.suit).length)).first;
      final tr = l.where(trumpf).toList()..sort((a, b) => kraft(b) - kraft(a));
      if (tr.length >= max(3, hand[p].length ~/ 2) && spielpartei(p)) return tr.first;
      final fehl = l.where((c) => !trumpf(c)).toList()..sort(billig);
      if (fehl.isNotEmpty) return fehl.first;
      return (l.toList()..sort(billig)).first;
    }
    final b = stich[fuehrt(stich)];
    final letzte = stich.length == n - 1;
    final pt = stich.fold(0, (a, x) => a + punkte(x.$2));
    final freund = partner(p, b.$1) == true;
    final stechen = l.where((c) => schlaegt(c, b.$2)).toList()..sort((a, c) => kraft(a) - kraft(c));
    if (freund && (letzte || kraft(b.$2) >= 111 || (!trumpf(b.$2) && _hoechste(b.$2)))) {
      // Schmieren: viele Punkte, aber keine hohen Trümpfe
      final s = l.toList()..sort((a, c) => (punkte(c) * 20 - (trumpf(c) ? kraft(c) : 0)) - (punkte(a) * 20 - (trumpf(a) ? kraft(a) : 0)));
      return s.first;
    }
    if (stechen.isNotEmpty && !freund) {
      if (letzte) {
        if (pt + 2 >= 4 || !trumpf(stechen.first)) {
          final fehl = stechen.where((c) => !trumpf(c)).toList();
          if (fehl.isNotEmpty) return (fehl..sort((a, c) => punkte(c) - punkte(a))).first;
          return (stechen..sort((a, c) => (kraft(a) - punkte(a) * 2) - (kraft(c) - punkte(c) * 2))).first;
        }
      } else {
        final f = stechen.last;
        if (!trumpf(f) && _hoechste(f)) return f;
        final tr = stechen.where(trumpf).toList();
        if (tr.isNotEmpty && (pt >= 10 || (pt >= 4 && stich.length == 2))) return pt >= 14 ? tr.last : tr[tr.length ~/ 2];
      }
    }
    return (l.toList()..sort(billig)).first;
  }

  /// Ist noch eine höhere Karte derselben Farbe (oder Trumpf) im Spiel?
  bool _hoechste(PlayingCard c) => !_alle.any((x) => farbe(x) == farbe(c) && kraft(x) > kraft(c) && weg.where((w) => w == x).length < _mal);
  Iterable<PlayingCard> get _alle => {for (final h in hand) ...h, ...weg};
  int get _mal => 1;
  bool spielpartei(int p) => true;
}

String farbName(Suit s) => const {Suit.clubs: 'Kreuz', Suit.spades: 'Pik', Suit.hearts: 'Herz', Suit.diamonds: 'Karo'}[s]!;

int _augen(PlayingCard c) => switch (c.rank) { 14 => 11, 10 => 10, 13 => 4, 12 => 3, 11 => 2, _ => 0 };
int _fehl(int rang) => const {14: 8, 10: 7, 13: 6, 12: 5, 11: 4, 9: 3, 8: 2, 7: 1}[rang]!;
int _bild(Suit s) => const {Suit.clubs: 4, Suit.spades: 3, Suit.hearts: 2, Suit.diamonds: 1}[s]!;

// ================================================================ Doppelkopf

enum DokoArt { normal, hochzeit, damen, buben, fleischlos, solo }

class Doppelkopf extends StichSpiel {
  Doppelkopf(super.rng, super.geber) {
    final d = [
      for (var k = 0; k < 2; k++)
        for (final s in Suit.values)
          for (final r in const [9, 10, 11, 12, 13, 14]) PlayingCard(r, s),
    ]..shuffle(rng);
    for (var i = 0; i < 48; i++) {
      hand[i % 4].add(d[i]);
    }
    dran = (geber + 1) % 4;
    re = {for (var p = 0; p < 4; p++) if (hand[p].contains(_alte)) p};
  }

  static const _alte = PlayingCard(12, Suit.clubs);
  static const _dulle = PlayingCard(10, Suit.hearts), _fuchs = PlayingCard(14, Suit.diamonds), _karl = PlayingCard(11, Suit.clubs);

  DokoArt art = DokoArt.normal;
  late Set<int> re;
  int solist = -1;
  int _gefragt = 0;

  /// Wer sich durch eine Kreuz Dame oder eine Ansage gezeigt hat.
  final Set<int> gezeigt = {};
  bool reGesagt = false, kontraGesagt = false;
  int _stichNr = 0;
  final List<String> _extras = [];
  int _extraRe = 0;

  @override
  int get _mal => 2;

  @override
  int kraft(PlayingCard c) {
    switch (art) {
      case DokoArt.damen:
        if (c.rank == 12) return 100 + _bild(c.suit);
      case DokoArt.buben:
        if (c.rank == 11) return 100 + _bild(c.suit);
      case DokoArt.fleischlos:
        break;
      default:
        if (c == _dulle) return 130;
        if (c.rank == 12) return 120 + _bild(c.suit);
        if (c.rank == 11) return 110 + _bild(c.suit);
        if (c.suit == Suit.diamonds) return 100 + _fehl(c.rank);
    }
    return _fehl(c.rank);
  }

  @override
  int punkte(PlayingCard c) => _augen(c);

  @override
  List<Ansage> ansagen(int platz) => [
        const Ansage('Gesund, normal spielen', DokoArt.normal),
        if (re.length == 1 && re.contains(platz)) const Ansage('Hochzeit', DokoArt.hochzeit),
        const Ansage('Damensolo', DokoArt.damen),
        const Ansage('Bubensolo', DokoArt.buben),
        const Ansage('Fleischlos', DokoArt.fleischlos),
        const Ansage('Karo-Solo', DokoArt.solo),
      ];

  @override
  void sage(int platz, Object wert) {
    final a = wert as DokoArt;
    // Das erste Solo zählt; eine Hochzeit gilt nur, wenn niemand ein Solo spielt
    if (a.index >= DokoArt.damen.index && art.index < DokoArt.damen.index) {
      art = a;
      solist = platz;
    } else if (a == DokoArt.hochzeit && art == DokoArt.normal) {
      art = a;
      solist = platz;
    }
    _gefragt++;
    dran = (dran + 1) % 4;
    if (_gefragt < 4) return;
    phase = StichPhase.spiel;
    if (art.index >= DokoArt.damen.index) {
      re = {solist};
      gezeigt.addAll([0, 1, 2, 3]);
    } else if (art == DokoArt.hochzeit) {
      gezeigt.add(solist);
    }
    dran = (geber + 1) % 4;
  }

  @override
  Object botAnsage(int platz) {
    final h = hand[platz];
    int z(int r) => h.where((c) => c.rank == r).length;
    if (z(12) >= 5 && z(14) >= 3) return DokoArt.damen;
    if (z(11) >= 5 && z(14) >= 3) return DokoArt.buben;
    if (z(14) >= 6 && z(10) >= 3) return DokoArt.fleischlos;
    final alte = DokoArt.normal == art || art == DokoArt.hochzeit;
    if (alte && h.where((c) => c == _dulle || c.rank == 12 || c.rank == 11 || c.suit == Suit.diamonds).length >= 11 && h.contains(_alte) && h.contains(_dulle)) return DokoArt.solo;
    if (re.length == 1 && re.contains(platz)) return DokoArt.hochzeit;
    return DokoArt.normal;
  }

  /// Vor der eigenen zweiten Karte darf angesagt werden.
  @override
  List<Ansage> zurufe(int p) {
    if (phase != StichPhase.spiel || hand[p].length < 11) return const [];
    if (art == DokoArt.hochzeit && re.length == 1 && p != solist) return const [];
    final r = re.contains(p);
    if (r ? reGesagt : kontraGesagt) return const [];
    return [Ansage(r ? 'Re ansagen' : 'Kontra ansagen', r)];
  }

  @override
  void rufe(int p, Object wert) {
    wert as bool ? reGesagt = true : kontraGesagt = true;
    gezeigt.add(p);
  }

  @override
  Object? botZuruf(int p) {
    final z = zurufe(p);
    if (z.isEmpty) return null;
    final h = hand[p];
    final k = h.fold(0, (a, c) => a + (kraft(c) >= 130 ? 5 : kraft(c) >= 120 ? 3 : kraft(c) >= 100 ? 1 : (c.rank == 14 ? 2 : 0)));
    return k >= (art.index >= DokoArt.damen.index ? 30 : 25) ? z.first.wert : null;
  }

  @override
  bool? partner(int a, int b) {
    if (a == b) return true;
    if (gezeigt.contains(b)) return re.contains(a) == re.contains(b);
    // Beide Re-Spieler bekannt: der Rest ist klar
    if (re.every((r) => r == a || gezeigt.contains(r)) && (re.length == 2 || art != DokoArt.hochzeit)) return re.contains(a) == re.contains(b);
    return null;
  }

  @override
  bool spielpartei(int p) => re.contains(p);

  @override
  String get titel {
    final wer = solist;
    return switch (art) {
      DokoArt.normal => 'Normalspiel',
      DokoArt.hochzeit => re.length == 1 ? 'Hochzeit von Platz $wer, Partner gesucht' : 'Hochzeit von Platz $wer',
      DokoArt.damen => 'Damensolo von Platz $wer',
      DokoArt.buben => 'Bubensolo von Platz $wer',
      DokoArt.fleischlos => 'Fleischlos von Platz $wer',
      DokoArt.solo => 'Karo-Solo von Platz $wer',
    };
  }

  @override
  String schild(int p) => gezeigt.contains(p) ? (re.contains(p) ? (reGesagt ? 'Re!' : 'Re') : (kontraGesagt ? 'Kontra!' : 'Kontra')) : '';

  @override
  bool spiele(PlayingCard c) {
    if (c == _alte && art.index < DokoArt.damen.index) gezeigt.add(dran);
    return super.spiele(c);
  }

  @override
  void stichFertig(int s) {
    _stichNr++;
    if (art == DokoArt.hochzeit && re.length == 1) {
      if (s != solist) {
        re = {solist, s};
        gezeigt.addAll([0, 1, 2, 3]);
      } else if (_stichNr == 3) {
        // Kein Partner in drei Stichen: Er spielt allein
        art = DokoArt.solo;
        gezeigt.addAll([0, 1, 2, 3]);
      }
    }
    if (art.index >= DokoArt.damen.index) return;
    final sRe = re.contains(s);
    void extra(String t) {
      _extras.add('$t für ${sRe ? 'Re' : 'Kontra'}');
      _extraRe += sRe ? 1 : -1;
    }

    if (letzter.fold(0, (a, x) => a + punkte(x.$2)) >= 40) extra('Doppelkopf');
    for (final (p, c) in letzter) {
      if (c == _fuchs && re.contains(p) != sRe) extra('Fuchs gefangen');
    }
    if (_stichNr == 12 && letzter[fuehrt(letzter)].$2 == _karl) extra('Karlchen');
  }

  @override
  void rundeFertig() {
    final a = augen(re);
    final solo = re.length == 1;
    final reSiegt = a >= 121;
    final teile = <String>['${reSiegt ? 'Re' : 'Kontra'} gewinnt $a zu ${240 - a}'];
    var w = 1;
    if (!reSiegt && !solo) {
      w++;
      teile.add('gegen die Alten');
    }
    final verlierer = reSiegt ? 240 - a : a;
    for (final g in const [90, 60, 30]) {
      if (verlierer < g) {
        w++;
        if (verlierer >= g - 30 || g == 30) teile.add('keine $g');
      }
    }
    if ((reSiegt ? [0, 1, 2, 3].where((p) => !re.contains(p)) : re).every((p) => stiche[p] == 0)) {
      w++;
      teile.add('schwarz');
    }
    if (reGesagt) w *= 2;
    if (kontraGesagt) w *= 2;
    var wert = reSiegt ? w : -w;
    if (!solo) wert += _extraRe;
    teile.addAll(solo ? const [] : _extras);
    delta = [for (var p = 0; p < 4; p++) re.contains(p) ? wert * (solo ? 3 : 1) : -wert];
    ergebnis = '${teile.join(', ')}. ${wert.abs()} ${wert.abs() == 1 ? 'Punkt' : 'Punkte'}';
  }
}

// ================================================================ Schafkopf

enum SchafArt { weiter, ruf, wenz, solo }

/// Kurzes Blatt mit 32 Karten: Kreuz = Eichel, Pik = Gras, Herz = Herz, Karo = Schellen, Dame = Ober, Bube = Unter.
/// Bayerischer Name mit dem französischen in Klammern, Herz heißt in beiden gleich.
String farbeDoppelt(Suit s) => s == Suit.hearts ? 'Herz' : '${schafFarben[s]} (${farbName(s)})';

const schafFarben = {Suit.clubs: 'Eichel', Suit.spades: 'Gras', Suit.hearts: 'Herz', Suit.diamonds: 'Schellen'};

class Schafkopf extends StichSpiel {
  Schafkopf(super.rng, super.geber) {
    final d = [for (final s in Suit.values) for (var r = 7; r <= 14; r++) PlayingCard(r, s)]..shuffle(rng);
    for (var i = 0; i < 32; i++) {
      hand[i % 4].add(d[i]);
    }
    dran = (geber + 1) % 4;
  }

  SchafArt art = SchafArt.weiter;

  /// Trumpffarbe beim Solo oder gerufene Farbe beim Rufspiel.
  Suit suit = Suit.hearts;
  int spieler = -1, freund = -1, _gefragt = 0;
  bool gesucht = false;
  int _laufende = 0;

  PlayingCard get rufAss => PlayingCard(14, suit);

  int _kraftIn(PlayingCard c, SchafArt a, Suit tr) {
    if (a == SchafArt.wenz) return c.rank == 11 ? 110 + _bild(c.suit) : _fehl(c.rank);
    if (c.rank == 12) return 120 + _bild(c.suit);
    if (c.rank == 11) return 110 + _bild(c.suit);
    return c.suit == tr ? 100 + _fehl(c.rank) : _fehl(c.rank);
  }

  @override
  int kraft(PlayingCard c) => _kraftIn(c, art, art == SchafArt.solo ? suit : Suit.hearts);
  @override
  int punkte(PlayingCard c) => _augen(c);

  /// Farben, deren Ass gerufen werden darf: man braucht eine Karte der Farbe, aber nicht das Ass selbst.
  List<Suit> rufbar(int p) => [
        for (final s in const [Suit.clubs, Suit.spades, Suit.diamonds])
          if (!hand[p].contains(PlayingCard(14, s)) && hand[p].any((c) => c.suit == s && c.rank != 12 && c.rank != 11)) s,
      ];

  int _rang(SchafArt a) => a.index;

  @override
  List<Ansage> ansagen(int p) => [
        const Ansage('Weiter', (SchafArt.weiter, Suit.hearts)),
        if (art == SchafArt.weiter)
          for (final s in rufbar(p)) Ansage('Auf die ${schafFarben[s]}-Sau (${farbName(s)} Ass)', (SchafArt.ruf, s)),
        if (_rang(art) < SchafArt.wenz.index) const Ansage('Wenz', (SchafArt.wenz, Suit.hearts)),
        if (_rang(art) < SchafArt.solo.index)
          for (final s in const [Suit.clubs, Suit.spades, Suit.hearts, Suit.diamonds]) Ansage('${schafFarben[s]}-Solo', (SchafArt.solo, s)),
      ];

  @override
  void sage(int p, Object wert) {
    final (a, s) = wert as (SchafArt, Suit);
    if (a.index > art.index) {
      art = a;
      suit = s;
      spieler = p;
    }
    _gefragt++;
    dran = (dran + 1) % 4;
    if (_gefragt < 4) return;
    if (art == SchafArt.weiter) {
      phase = StichPhase.ende;
      ergebnis = 'Alle sagen weiter, neu geben';
      return;
    }
    if (art == SchafArt.ruf) freund = [0, 1, 2, 3].firstWhere((x) => hand[x].contains(rufAss));
    // Laufende: oberste Trümpfe in einer Hand der Partei, mit oder ohne
    final team = [for (var x = 0; x < 4; x++) if (_partei(x)) ...hand[x]];
    final tr = [for (final s in Suit.values) for (var r = 7; r <= 14; r++) PlayingCard(r, s)].where(trumpf).toList()..sort((a, b) => kraft(b) - kraft(a));
    final mit = team.contains(tr.first);
    _laufende = tr.takeWhile((c) => team.contains(c) == mit).length;
    phase = StichPhase.spiel;
    dran = (geber + 1) % 4;
  }

  bool _partei(int p) => p == spieler || p == freund;

  @override
  Object botAnsage(int p) {
    final h = hand[p];
    final ober = h.where((c) => c.rank == 12).length, unter = h.where((c) => c.rank == 11).length, asse = h.where((c) => c.rank == 14).length;
    if (art.index < SchafArt.solo.index) {
      for (final s in Suit.values) {
        final t = h.where((c) => _kraftIn(c, SchafArt.solo, s) >= 100).length;
        if (t >= 7 && ober >= 2 || t >= 6 && ober >= 3) return (SchafArt.solo, s);
      }
    }
    if (art.index < SchafArt.wenz.index && ((unter >= 3 && asse >= 2) || (unter >= 2 && asse >= 3 && h.contains(const PlayingCard(11, Suit.clubs))))) return (SchafArt.wenz, Suit.hearts);
    if (art == SchafArt.weiter) {
      final t = h.where((c) => _kraftIn(c, SchafArt.ruf, Suit.hearts) >= 100).length;
      final r = rufbar(p);
      if (r.isNotEmpty && (t >= 5 && ober + unter >= 2 || t >= 4 && ober >= 2 && asse >= 1)) {
        r.sort((a, b) => h.where((c) => c.suit == a && c.rank != 12 && c.rank != 11).length - h.where((c) => c.suit == b && c.rank != 12 && c.rank != 11).length);
        return (SchafArt.ruf, r.first);
      }
    }
    return (SchafArt.weiter, Suit.hearts);
  }

  @override
  List<PlayingCard> erlaubt(int p) {
    final l = super.erlaubt(p);
    if (art != SchafArt.ruf || !hand[p].contains(rufAss) || gesucht || hand[p].length == 1) return l;
    final inFarbe = hand[p].where((c) => farbe(c) == suit).length;
    if (stich.isEmpty) {
      // Ruffarbe anspielen nur mit dem Ass, es sei denn, man läuft mit vier Karten davon
      if (inFarbe >= 4) return l;
      return l.where((c) => farbe(c) != suit || c == rufAss).toList();
    }
    if (farbe(stich.first.$2) == suit) return [rufAss];
    // Das Ass darf nicht abgeworfen werden, solange nicht gesucht wurde
    final ohne = l.where((c) => c != rufAss).toList();
    return ohne.isEmpty ? l : ohne;
  }

  @override
  void stichFertig(int s) {
    if (art == SchafArt.ruf && (farbe(letzter.first.$2) == suit || letzter.any((x) => x.$2 == rufAss))) gesucht = true;
  }

  @override
  bool? partner(int a, int b) {
    if (a == b) return true;
    if (art != SchafArt.ruf || a == freund || weg.contains(rufAss)) return _partei(a) == _partei(b);
    if (b == spieler) return false;
    return null;
  }

  @override
  bool spielpartei(int p) => _partei(p);

  @override
  String get titel => switch (art) {
        SchafArt.weiter => 'Wer spielt?',
        SchafArt.ruf => 'Platz $spieler ruft die ${schafFarben[suit]}-Sau',
        SchafArt.wenz => 'Wenz von Platz $spieler',
        SchafArt.solo => '${schafFarben[suit]}-Solo von Platz $spieler',
      };

  @override
  String schild(int p) => p == spieler ? 'Spieler' : (p == freund && weg.contains(rufAss) ? 'Mitspieler' : '');

  @override
  void rundeFertig() {
    final team = [for (var p = 0; p < 4; p++) if (_partei(p)) p];
    final a = augen(team);
    final sieg = a >= 61;
    final schneider = sieg ? a >= 91 : a <= 30;
    final schwarz = (sieg ? [0, 1, 2, 3].where((p) => !_partei(p)) : team).every((p) => stiche[p] == 0);
    final lauf = _laufende >= (art == SchafArt.wenz ? 2 : 3) ? _laufende : 0;
    final wert = (art == SchafArt.ruf ? 2 : 5) + (schneider ? 1 : 0) + (schwarz ? 1 : 0) + lauf;
    final v = sieg ? wert : -wert;
    delta = [for (var p = 0; p < 4; p++) _partei(p) ? v * (art == SchafArt.ruf ? 1 : 3) : -v];
    ergebnis = '${sieg ? 'Die Spieler gewinnen' : 'Die Gegner gewinnen'} mit ${sieg ? a : 120 - a} Augen${schwarz ? ', schwarz' : schneider ? ', Schneider' : ''}${lauf > 0 ? ', $lauf Laufende' : ''}. $wert Punkte';
  }
}

// ================================================================ Watten

/// Zu viert, je fünf Karten, Platz 0 mit 2 gegen 1 mit 3. Kritische: Herz König (Max), Karo 7 (Belli), Kreuz 7 (Spitz).
class Watten extends StichSpiel {
  Watten(super.rng, super.geber) {
    final d = [for (final s in Suit.values) for (var r = 7; r <= 14; r++) PlayingCard(r, s)]..shuffle(rng);
    for (var i = 0; i < 20; i++) {
      hand[i % 4].add(d[i]);
    }
    dran = (geber + 1) % 4;
  }

  static const max_ = PlayingCard(13, Suit.hearts), belli = PlayingCard(7, Suit.diamonds), spitz = PlayingCard(7, Suit.clubs);
  int? schlag;
  Suit? trumpfFarbe;
  int wert = 2;

  /// Team, das zuletzt erhöht hat (0: Plätze 0 und 2).
  int erhoehtVon = -1;

  /// Offene Erhöhung: Das andere Team muss antworten.
  int frage = -1;
  @override
  bool get gesperrt => frage >= 0;
  int sieger = -1;

  @override
  bool get bedienen => false;
  @override
  int punkte(PlayingCard c) => 0;

  @override
  int kraft(PlayingCard c) {
    if (c == max_) return 200;
    if (c == belli) return 199;
    if (c == spitz) return 198;
    if (c.rank == schlag) return c.suit == trumpfFarbe ? 180 : 170;
    final r = const {14: 8, 13: 7, 12: 6, 11: 5, 10: 4, 9: 3, 8: 2, 7: 1}[c.rank]!;
    return c.suit == trumpfFarbe ? 100 + r : r;
  }

  static const raenge = {14: 'Ass', 13: 'König', 12: 'Ober (Dame)', 11: 'Unter (Bube)', 10: 'Zehn', 9: 'Neun', 8: 'Acht', 7: 'Sieben'};

  /// Vorhand sagt den Schlag an, der Geber die Farbe.
  @override
  List<Ansage> ansagen(int p) => schlag == null ? [for (final e in raenge.entries) Ansage(e.value, e.key)] : [for (final s in Suit.values) Ansage(farbeDoppelt(s), s)];

  @override
  void sage(int p, Object w) {
    if (schlag == null) {
      schlag = w as int;
      dran = geber;
    } else {
      trumpfFarbe = w as Suit;
      phase = StichPhase.spiel;
      dran = (geber + 1) % 4;
    }
  }

  @override
  Object botAnsage(int p) {
    final h = hand[p];
    if (schlag == null) {
      final z = {for (final r in raenge.keys) r: h.where((c) => c.rank == r).length * 10 + (r == 13 || r == 7 ? -4 : 0) + rng.nextInt(3)};
      return z.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    }
    final z = {for (final s in Suit.values) s: h.where((c) => c.suit == s).fold(0, (a, c) => a + (c.rank == schlag ? 25 : c.rank))};
    return z.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  int stichTeam(int t) => stiche[t] + stiche[t + 2];

  @override
  List<Ansage> zurufe(int p) {
    if (phase != StichPhase.spiel) return const [];
    if (frage >= 0) return p % 2 != frage ? [Ansage('Halten (${wert + 1})', 'halten'), Ansage('Gehen, $wert abgeben', 'gehen')] : const [];
    if (erhoehtVon == p % 2 || p != dran || wert >= 5) return const [];
    return [Ansage('Erhöhen auf ${wert + 1}', 'mehr')];
  }

  @override
  void rufe(int p, Object w) {
    switch (w) {
      case 'mehr':
        frage = p % 2;
      case 'halten':
        wert++;
        erhoehtVon = frage;
        frage = -1;
      case 'gehen':
        sieger = frage;
        frage = -1;
        phase = StichPhase.ende;
        rundeFertig();
    }
  }

  double _staerke(int p) {
    final h = hand[p];
    final s = h.fold(0.0, (a, c) => a + (kraft(c) >= 198 ? 1 : kraft(c) >= 170 ? 0.8 : kraft(c) >= 106 ? 0.5 : kraft(c) >= 100 ? 0.3 : c.rank == 14 ? 0.15 : 0));
    return stichTeam(p % 2) + s * 0.9 + 0.55 - stichTeam(1 - p % 2) * 0.55;
  }

  @override
  Object? botZuruf(int p) {
    final z = zurufe(p);
    if (z.isEmpty) return null;
    final s = _staerke(p) + rng.nextDouble() * 0.5;
    if (frage >= 0) return s > 1.35 ? 'halten' : 'gehen';
    return s > 2.75 && rng.nextInt(3) == 0 ? 'mehr' : null;
  }

  @override
  PlayingCard botKarte(int p) {
    final l = [...hand[p]]..sort((a, b) => kraft(a) - kraft(b));
    if (stich.isEmpty) return stichTeam(p % 2) >= stichTeam(1 - p % 2) && l.length > 2 ? l[l.length ~/ 2] : l.last;
    final b = stich[fuehrt(stich)];
    if (b.$1 % 2 == p % 2 && (stich.length == 3 || kraft(b.$2) >= 106)) return l.first;
    final st = l.where((c) => schlaegt(c, b.$2)).toList();
    if (st.isEmpty) return l.first;
    return stich.length == 3 ? st.first : st[st.length ~/ 2];
  }

  @override
  bool? partner(int a, int b) => a % 2 == b % 2;

  @override
  void stichFertig(int s) {
    if (stichTeam(s % 2) == 3) {
      sieger = s % 2;
      phase = StichPhase.ende;
      rundeFertig();
    }
  }

  @override
  void rundeFertig() {
    delta = [for (var p = 0; p < 4; p++) p % 2 == sieger ? wert : 0];
    ergebnis = 'Es ging um $wert Punkte';
  }

  @override
  String get titel => schlag == null
      ? 'Schlag wird angesagt'
      : 'Schlag ${raenge[schlag]}${trumpfFarbe == null ? '' : ' · Farbe ${farbeDoppelt(trumpfFarbe!)}'} · es geht um $wert ';

}
