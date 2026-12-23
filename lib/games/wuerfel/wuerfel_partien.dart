import 'dart:math';

import '../extra/netz.dart';
import 'wuerfel_engine.dart';

/// Meldung zu einem Zug: Platz und Text, wenn man es selbst ist oder ein anderer.
typedef Satz = ({int p, String du, String er});

/// Gemeinsames der drei Würfelpartien. Die Würfel kommen aus dem Startwert der Partie, der Computer
/// entscheidet mit eigenem Zufall. So fallen im Netz auf jedem Gerät dieselben Würfe.
abstract class WuerfelPartie with Protokoll implements NetzSpiel {
  WuerfelPartie(this.spieler, this.rng);
  final int spieler;
  final Random rng;
  final Random bot = Random();
  int dran = 0;
  int sieger = -1; // Mäxchen und Zehntausend: Gewinner, Schocken: Verlierer
  int wurf = 0; // zählt alle Würfe, für die Bewegung
  List<Satz> meldung = const [];

  int w6() => 1 + rng.nextInt(6);

  @override
  int get amZug => dran;
  @override
  bool get vorbei => sieger != -1;
  @override
  bool darfZug(int platz, List<dynamic> a) => platz == dran;
}

/// Zehntausend. Züge: ['w', Auswahl] rauslegen und werfen, ['a', Auswahl] nur zeigen, ['s', Auswahl] sichern.
class Zehntausend extends WuerfelPartie {
  Zehntausend(super.spieler, super.rng);
  static const ziel = 10000, mindest = 350;
  late final List<int> stand = List.filled(spieler, 0);
  int offen = 0;
  List<int> w = List.filled(6, 0);
  final Set<int> weg = {}, wahl = {};
  bool geworfen = false;

  List<int> get frei => [for (var i = 0; i < 6; i++) if (!weg.contains(i)) i];
  int punkte(Iterable<int> i) => zehntausendPunkte([for (final k in i) w[k]]);

  @override
  bool tue(List<dynamic> a) => switch (a[0]) {
        'w' => wirf(zahlen(a[1])),
        'a' => zeige(zahlen(a[1])),
        's' => sichere(zahlen(a[1])),
        _ => false,
      };

  bool _gueltig(List<int> i) => geworfen && i.toSet().length == i.length && i.every((k) => k >= 0 && k < 6 && !weg.contains(k)) && punkte(i) > 0;

  bool wirf(List<int> i) => tu(['w', i], () {
        if (vorbei || (geworfen ? !_gueltig(i) : i.isNotEmpty)) return false;
        if (geworfen) {
          offen += punkte(i);
          weg.addAll(i);
        }
        if (weg.length == 6) weg.clear();
        wahl.clear();
        meldung = const [];
        wurf++;
        for (final k in frei) {
          w[k] = w6();
        }
        geworfen = true;
        if (zehntausendBeste([for (final k in frei) w[k]]).isEmpty) {
          meldung = [(p: dran, du: 'hast nichts dabei, $offen Punkte futsch', er: 'hat nichts dabei, $offen Punkte futsch')];
          _weiter();
        }
        return true;
      });

  bool zeige(List<int> i) => tu(['a', i], () {
        if (!_gueltig(i)) return false;
        wahl
          ..clear()
          ..addAll(i);
        meldung = [(p: dran, du: 'legst ${punkte(i)} raus', er: 'legt ${punkte(i)} raus')];
        return true;
      });

  bool sichere(List<int> i) => tu(['s', i], () {
        if (vorbei || !_gueltig(i) || offen + punkte(i) < mindest) return false;
        final p = offen + punkte(i);
        stand[dran] += p;
        meldung = [(p: dran, du: 'sicherst $p Punkte', er: 'sichert $p Punkte')];
        if (stand[dran] >= ziel) {
          sieger = dran;
        } else {
          _weiter();
        }
        return true;
      });

  void _weiter() {
    dran = (dran + 1) % spieler;
    offen = 0;
    weg.clear();
    wahl.clear();
    geworfen = false;
  }

  @override
  void botSchritt() {
    if (!geworfen) {
      wirf(const []);
    } else if (wahl.isEmpty) {
      final f = frei;
      zeige([for (final i in zehntausendBeste([for (final k in f) w[k]])) f[i]]);
    } else {
      final i = wahl.toList(), p = offen + punkte(i);
      var rest = 6 - weg.length - i.length;
      if (rest == 0) rest = 6;
      p < mindest || zehntausendWeiter(p, rest, stand[dran], ziel, stand.reduce(max)) ? wirf(i) : sichere(i);
    }
  }
}

/// Mäxchen. Züge: ['w'] glauben und würfeln, ['a', Rang] ansagen, ['z'] zweifeln, ['h'] Mäxchen hinnehmen.
class Maexchen extends WuerfelPartie {
  Maexchen(super.spieler, super.rng, {this.solo = false}) {
    dran = rng.nextInt(spieler);
    meldung = [(p: dran, du: 'fängst an', er: 'fängt an')];
  }

  /// Allein gegen Computer ist Schluss, sobald Platz 0 raus ist.
  final bool solo;
  late final List<int> leben = List.filled(spieler, 3);
  int angesagt = -1, ansager = -1;
  List<int> w = [0, 0];

  /// [aufgedeckt]: der letzte Wurf liegt nach einem Zweifel offen da.
  bool geworfen = false, aufgedeckt = false;

  static final hoechster = maexchenFolge.length - 1;
  int get wahr => maexchenWert(w[0], w[1]);

  int _naechst(int i) {
    do {
      i = (i + 1) % spieler;
    } while (leben[i] <= 0);
    return i;
  }

  @override
  bool tue(List<dynamic> a) => switch (a[0]) {
        'w' => wirf(),
        'a' => sage((a[1] as num).toInt()),
        'z' => zweifle(),
        'h' => nimmHin(),
        _ => false,
      };

  bool wirf() => tu(['w'], () {
        if (vorbei || geworfen || angesagt == hoechster) return false;
        meldung = [angesagt < 0 ? (p: dran, du: 'würfelst', er: 'würfelt') : (p: dran, du: 'glaubst es und würfelst', er: 'glaubt es und würfelt')];
        w = [w6(), w6()];
        wurf++;
        geworfen = true;
        aufgedeckt = false;
        return true;
      });

  bool sage(int rang) => tu(['a', rang], () {
        if (vorbei || !geworfen || rang <= angesagt || rang > hoechster) return false;
        final n = maexchenName(maexchenFolge[rang]);
        meldung = [(p: dran, du: 'sagst $n', er: 'sagt $n')];
        angesagt = rang;
        ansager = dran;
        geworfen = false;
        dran = _naechst(dran);
        return true;
      });

  bool zweifle() => tu(['z'], () {
        if (vorbei || geworfen || angesagt < 0) return false;
        final stimmt = maexchenRang(wahr) >= angesagt;
        final v = stimmt ? dran : ansager, kosten = stimmt && angesagt == hoechster ? 2 : 1;
        final k = kosten == 1 ? 'ein Leben' : 'zwei Leben';
        aufgedeckt = true;
        meldung = [
          (p: dran, du: 'zweifelst, darunter liegt ${maexchenName(wahr)}', er: 'zweifelt, darunter liegt ${maexchenName(wahr)}'),
          (p: v, du: 'verlierst $k', er: 'verliert $k'),
        ];
        _verliert(v, kosten);
        return true;
      });

  bool nimmHin() => tu(['h'], () {
        if (vorbei || geworfen || angesagt != hoechster) return false;
        aufgedeckt = false;
        meldung = [(p: dran, du: 'glaubst das Mäxchen und verlierst ein Leben', er: 'glaubt das Mäxchen und verliert ein Leben')];
        _verliert(dran, 1);
        return true;
      });

  void _verliert(int v, int kosten) {
    leben[v] = max(0, leben[v] - kosten);
    angesagt = ansager = -1;
    final uebrig = [for (var i = 0; i < spieler; i++) if (leben[i] > 0) i];
    if (uebrig.length == 1) {
      sieger = uebrig.first;
    } else if (solo && leben[0] == 0) {
      sieger = -2;
    } else {
      dran = leben[v] > 0 ? v : _naechst(v);
    }
  }

  @override
  void botSchritt() {
    if (geworfen) {
      sage(maexchenAnsage(wahr, angesagt + 1, bot));
    } else if (angesagt < 0) {
      wirf();
    } else {
      final top = angesagt == hoechster;
      if (maexchenZweifel(angesagt, -5, bot) || (top && bot.nextBool())) {
        zweifle();
      } else {
        top ? nimmHin() : wirf();
      }
    }
  }
}

typedef SchockWurf = ({List<int> w, int wuerfe, int platz});

/// Schocken. Züge: ['w', liegende Würfel] werfen, ['s'] stehen lassen. [sieger] ist hier der Verlierer der Partie.
class Schocken extends WuerfelPartie {
  Schocken(super.spieler, super.rng) {
    dran = rng.nextInt(spieler);
    dabei = [for (var i = 0; i < spieler; i++) i];
    meldung = [(p: dran, du: 'legst vor', er: 'legt vor')];
  }
  static const deckelGesamt = 13;
  late List<int> deckel = List.filled(spieler, 0);
  late final List<int> haelften = List.filled(spieler, 0);
  late List<int> dabei;
  int stapel = deckelGesamt, wuerfe = 0, limit = 3;
  List<int> w = [0, 0, 0];
  Set<int> fest = {};
  Map<int, SchockWurf> erg = {};

  /// Ergebnisse der vorigen Runde, stehen da, bis wieder gewürfelt wird.
  Map<int, SchockWurf> letzte = {};
  bool finale = false;

  bool get neueRunde => erg.isEmpty && wuerfe == 0;
  Map<int, SchockWurf> get zeigeErg => neueRunde ? letzte : erg;

  @override
  bool tue(List<dynamic> a) => switch (a[0]) {
        'w' => wirf(zahlen(a[1])),
        's' => stehe(),
        _ => false,
      };

  bool wirf(List<int> liegt) => tu(['w', liegt], () {
        final l = liegt.toSet();
        if (vorbei || wuerfe >= limit || l.length > 2 || l.any((i) => i < 0 || i > 2) || (wuerfe == 0 && l.isNotEmpty)) return false;
        fest = l;
        for (var i = 0; i < 3; i++) {
          if (!l.contains(i)) w[i] = w6();
        }
        wuerfe++;
        wurf++;
        final n = schockWert(w).name;
        meldung = [(p: dran, du: 'hast $n', er: 'hat $n')];
        return true;
      });

  bool stehe() => tu(['s'], () {
        if (vorbei || wuerfe == 0) return false;
        erg[dran] = (w: [...w], wuerfe: wuerfe, platz: erg.length);
        if (erg.length == 1) limit = wuerfe;
        final t = '${schockWert(w).name} im ${const ['', 'ersten', 'zweiten', 'dritten'][wuerfe]} Wurf';
        meldung = [(p: dran, du: 'bleibst bei $t', er: 'bleibt bei $t')];
        if (erg.length < dabei.length) {
          dran = dabei[(dabei.indexOf(dran) + 1) % dabei.length];
          _zug();
        } else {
          _werte();
        }
        return true;
      });

  void _zug() {
    wuerfe = 0;
    w = [0, 0, 0];
    fest = {};
  }

  void _werte() {
    final reihe = dabei.toList()..sort((a, b) => schockBesser(erg[a]!, erg[b]!) ? -1 : 1);
    final hoch = reihe.first, tief = reihe.last, v = schockWert(erg[hoch]!.w);
    int zahl;
    if (v.deckel >= deckelGesamt) {
      zahl = deckelGesamt;
      deckel = List.filled(spieler, 0)..[tief] = deckelGesamt;
      stapel = 0;
    } else {
      zahl = min(v.deckel, stapel > 0 ? stapel : deckel[hoch]);
      stapel > 0 ? stapel -= zahl : deckel[hoch] -= zahl;
      deckel[tief] += zahl;
    }
    meldung = [
      (p: hoch, du: 'liegst oben mit ${v.name}', er: 'liegt oben mit ${v.name}'),
      (p: tief, du: 'bekommst $zahl Deckel', er: 'bekommt $zahl Deckel'),
    ];
    letzte = erg;
    erg = {};
    limit = 3;
    dran = tief;
    _zug();
    if (deckel[tief] < deckelGesamt) {
      // Wer keine Deckel mehr hat und der Stapel leer ist, ist für diese Hälfte raus
      if (stapel == 0) dabei = [for (final i in dabei) if (deckel[i] > 0 || i == tief) i];
      return;
    }
    haelften[tief]++;
    if (finale || haelften[tief] == 2) {
      sieger = tief;
      return;
    }
    final verlierer = [for (var i = 0; i < spieler; i++) if (haelften[i] > 0) i];
    finale = verlierer.length == 2;
    dabei = finale ? verlierer : [for (var i = 0; i < spieler; i++) i];
    deckel = List.filled(spieler, 0);
    stapel = deckelGesamt;
    meldung = [meldung.first, (p: tief, du: 'verlierst die Hälfte${finale ? ', jetzt kommt das Finale' : ''}', er: 'verliert die Hälfte${finale ? ', jetzt kommt das Finale' : ''}')];
  }

  @override
  void botSchritt() {
    if (wuerfe == 0) {
      wirf(const []);
      return;
    }
    final h = schockHalten(w), ich = (w: w, wuerfe: wuerfe, platz: erg.length), wert = schockWert(w).wert;
    // Vorlegen: ab dem zweiten Wurf mit einer ordentlichen Zahl stehen bleiben. Sonst: sobald jemand geschlagen ist
    final reicht = erg.isEmpty ? wuerfe > 1 && wert >= 640 : wert >= 600 && erg.values.any((e) => schockBesser(ich, e));
    if (wuerfe >= limit || h.every((x) => x) || reicht) {
      stehe();
    } else {
      wirf([for (var i = 0; i < 3; i++) if (h[i]) i]);
    }
  }
}
