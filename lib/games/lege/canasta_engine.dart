import 'dart:math';

import '../cards/playing_card.dart';
import '../extra/netz.dart';
import '../pikdame/pd_engine.dart' show PdCard;

/// Canasta zu viert, Platz 0 und 2 gegen 1 und 3. 108 Karten, 11 je Spieler.

bool canWild(PdCard c) => c.joker || c.rank == 2;
bool canRote3(PdCard c) => c.rank == 3 && c.card.isRed;
bool canSchwarze3(PdCard c) => c.rank == 3 && !c.card.isRed;
int canWert(PdCard c) => c.joker ? 50 : (c.rank == 2 || c.rank == 14 ? 20 : (c.rank >= 8 ? 10 : 5));
int canErst(int punkte) => punkte < 0 ? 15 : (punkte < 1500 ? 50 : (punkte < 3000 ? 90 : 120));

class CanTeam {
  /// Auslagen nach Rang.
  final Map<int, List<PdCard>> auslagen = {};
  int rote3 = 0;
  bool offen = false;
  bool get hatCanasta => auslagen.values.any((m) => m.length >= 7);
}

class Canasta with Protokoll implements NetzSpiel {
  Canasta(this.rng, this.dran, this.stand) {
    var id = 0;
    stapel = [
      for (var d = 0; d < 2; d++)
        for (final s in Suit.values)
          for (var r = 2; r <= 14; r++) PdCard(r, s, id++),
      for (var j = 0; j < 4; j++) PdCard.joker(id++),
    ]..shuffle(rng);
    for (var p = 0; p < 4; p++) {
      hand.add([]);
      while (hand[p].length < 11) {
        _zieh(p);
      }
    }
    // Offene Startkarte: Joker, Zweien und Dreien kommen unter den Stapel
    while (canWild(stapel.last) || stapel.last.rank == 3) {
      stapel.insert(0, stapel.removeLast());
    }
    ablage.add(stapel.removeLast());
  }

  final Random rng;
  int dran;

  /// Punktestand der Teams vor dieser Runde, bestimmt die Erstauslage.
  final List<int> stand;
  late List<PdCard> stapel;
  final List<PdCard> ablage = [];
  final List<List<PdCard>> hand = [];
  final teams = [CanTeam(), CanTeam()];
  bool gezogen = false;
  @override
  bool vorbei = false;
  int aus = -1;
  int _zugWert = 0;
  bool _erstZug = false;
  ({List<PdCard> hand, Map<int, List<PdCard>> auslagen, List<PdCard>? ablage})? _vor;

  @override
  int get amZug => dran;
  @override
  void botSchritt() => bot();

  PdCard? _karte(Object? id) => hand[dran].where((c) => c.id == id).firstOrNull;

  @override
  bool tue(List<dynamic> a) {
    switch (a[0]) {
      case 's':
        return zieheStapel();
      case 'p':
        return nimmPaket();
      case 'l':
        final k = [for (final i in zahlen(a[1])) _karte(i)];
        return !k.contains(null) && lege(k.cast<PdCard>(), rang: (a[2] as num?)?.toInt());
      case 'u':
        return zurueck();
      case 'w':
        final c = _karte(a[1]);
        return c != null && wirf(c);
    }
    return false;
  }

  @override
  bool darfZug(int p, List<dynamic> a) => p == dran;

  CanTeam team(int p) => teams[p % 2];
  bool get gefroren => ablage.any(canWild);
  int get zugWert => _zugWert;
  int noetig(int p) => canErst(stand[p % 2]);

  /// Zieht eine Karte; rote Dreien werden sofort ausgelegt und ersetzt.
  bool _zieh(int p) {
    while (stapel.isNotEmpty) {
      final c = stapel.removeLast();
      if (canRote3(c)) {
        teams[p % 2].rote3++;
        continue;
      }
      hand[p].add(c);
      return true;
    }
    return false;
  }

  static bool gueltig(List<PdCard> k) {
    final echt = k.where((c) => !canWild(c)).toList();
    final w = k.length - echt.length;
    return k.length >= 3 && echt.length >= 2 && w <= 3 && echt.first.rank > 3 && echt.every((c) => c.rank == echt.first.rank);
  }

  void _merke({bool mitAblage = false}) {
    _vor = (hand: [...hand[dran]], auslagen: {for (final e in team(dran).auslagen.entries) e.key: [...e.value]}, ablage: mitAblage ? [...ablage] : null);
    _zugWert = 0;
    _erstZug = !team(dran).offen;
  }

  bool zieheStapel() => tu(['s'], () {
        if (gezogen || vorbei) return false;
        if (!_zieh(dran)) {
          vorbei = true;
          return true;
        }
        gezogen = true;
        _merke();
        return true;
      });

  /// Zwei gleiche Handkarten, mit denen das Paket genommen werden kann; leer: an eine eigene Auslage; null: geht nicht.
  List<PdCard>? paketMit(int p) {
    if (gezogen || vorbei || ablage.isEmpty) return null;
    final t = ablage.last;
    if (canWild(t) || t.rank == 3) return null;
    final paar = hand[p].where((c) => !c.joker && c.rank == t.rank).take(2).toList();
    if (paar.length == 2) {
      if (team(p).offen) return paar;
      // Vor der Erstauslage muss die Hand zusammen mit der obersten Karte reichen
      return _erstauslage([...hand[p], t], noetig(p), muss: t) == null ? null : paar;
    }
    if (!gefroren && team(p).offen && team(p).auslagen.containsKey(t.rank)) return const [];
    return null;
  }

  bool nimmPaket() => tu(['p'], _nimmPaket);

  bool _nimmPaket() {
    final mit = paketMit(dran);
    if (mit == null) return false;
    _merke(mitAblage: true);
    final t = ablage.removeLast();
    hand[dran].addAll(ablage);
    ablage.clear();
    hand[dran].add(t);
    gezogen = true;
    lege([...mit, t]);
    return true;
  }

  /// Neue Auslage oder Anlegen an die eigene Auslage gleichen Rangs. Joker und Zweien gehen mit, [rang] bestimmt sie allein.
  bool lege(List<PdCard> k, {int? rang}) => tu(['l', [for (final c in k) c.id], rang], () => _lege(k, rang));

  bool _lege(List<PdCard> k, int? rang) {
    if (!gezogen || k.isEmpty || !k.every(hand[dran].contains)) return false;
    final echt = k.where((c) => !canWild(c)).toList();
    if (echt.any((c) => c.rank != echt.first.rank)) return false;
    final r = echt.isEmpty ? rang : echt.first.rank;
    if (r == null) return false;
    final t = team(dran);
    final neu = [...?t.auslagen[r], ...k];
    if (!gueltig(neu)) return false;
    // Ohne Canasta muss man nach dem Ablegen noch eine Karte haben
    final canasta = t.hatCanasta || neu.length >= 7;
    if (hand[dran].length - k.length < (canasta ? 0 : 2)) return false;
    k.forEach(hand[dran].remove);
    t.auslagen[r] = neu;
    _zugWert += k.fold(0, (a, c) => a + canWert(c));
    if (hand[dran].isEmpty && sperre() == null) _fertig();
    return true;
  }

  bool get kannZurueck => gezogen && _vor != null && (hand[dran].length != _vor!.hand.length || _vor!.ablage != null);

  bool zurueck() => tu(['u'], _zurueck);

  bool _zurueck() {
    final v = _vor;
    if (v == null) return false;
    hand[dran] = [...v.hand];
    team(dran).auslagen
      ..clear()
      ..addAll(v.auslagen);
    _zugWert = 0;
    if (v.ablage != null) {
      ablage
        ..clear()
        ..addAll(v.ablage!);
      gezogen = false;
      _vor = null;
    } else {
      _merke();
    }
    return true;
  }

  String? sperre() {
    if (!gezogen) return 'Erst ziehen oder das Paket nehmen';
    if (_erstZug && _zugWert > 0 && _zugWert < noetig(dran)) return 'Die Erstauslage braucht ${noetig(dran)} Punkte, es sind $_zugWert';
    return null;
  }

  bool wirf(PdCard c) => tu(['w', c.id], () => _wirf(c));

  bool _wirf(PdCard c) {
    if (sperre() != null || !hand[dran].contains(c)) return false;
    if (hand[dran].length == 1 && !team(dran).hatCanasta) return false;
    hand[dran].remove(c);
    ablage.add(c);
    if (_zugWert > 0) team(dran).offen = true;
    if (hand[dran].isEmpty) {
      _fertig();
      return true;
    }
    gezogen = false;
    _vor = null;
    dran = (dran + 1) % 4;
    return true;
  }

  void _fertig() {
    team(dran).offen = true;
    aus = dran;
    vorbei = true;
  }

  /// Punkte der Runde für ein Team.
  int abrechnung(int t) {
    final x = teams[t];
    var p = 0;
    for (final m in x.auslagen.values) {
      p += m.fold(0, (a, c) => a + canWert(c));
      if (m.length >= 7) p += m.any(canWild) ? 300 : 500;
    }
    p += (x.rote3 == 4 ? 800 : 100 * x.rote3) * (x.auslagen.isEmpty ? -1 : 1);
    if (aus >= 0 && aus % 2 == t) p += 100;
    for (final s in [t, t + 2]) {
      p -= hand[s].fold(0, (a, c) => a + canWert(c));
    }
    return p;
  }

  /// Auslagen aus [h] mit mindestens [ziel] Punkten, oder null. Mit [muss] muss diese Karte dabei sein.
  static List<List<PdCard>>? _erstauslage(List<PdCard> h, int ziel, {PdCard? muss}) {
    final wild = h.where(canWild).toList()..sort((a, b) => canWert(a) - canWert(b));
    final out = <List<PdCard>>[];
    var p = 0;
    final gruppen = <int, List<PdCard>>{};
    for (final c in h) {
      if (!canWild(c) && c.rank > 3) gruppen.putIfAbsent(c.rank, () => []).add(c);
    }
    final reihe = gruppen.values.toList()
      ..sort((a, b) {
        if (muss != null && a.contains(muss) != b.contains(muss)) return a.contains(muss) ? -1 : 1;
        return b.length != a.length ? b.length - a.length : canWert(b.first) - canWert(a.first);
      });
    for (final g in reihe) {
      final pflicht = muss != null && g.contains(muss);
      if (g.length >= 3) {
        out.add([...g]);
      } else if (g.length == 2 && wild.isNotEmpty && (pflicht || p < ziel)) {
        out.add([...g, wild.removeLast()]);
      } else {
        if (pflicht) return null;
        continue;
      }
      p += out.last.fold(0, (a, c) => a + canWert(c));
      if (p >= ziel && muss == null && out.length > 1) break;
    }
    while (p < ziel && wild.isNotEmpty && out.isNotEmpty) {
      final m = out.firstWhere((m) => m.where(canWild).length < 3, orElse: () => const []);
      if (m.isEmpty) break;
      m.add(wild.removeLast());
      p += canWert(m.last);
    }
    final rest = h.length - out.fold(0, (a, m) => a + m.length);
    return p >= ziel && rest >= 2 ? out : null;
  }

  /// Ein ganzer Computerzug.
  void bot() {
    final p = dran, t = team(p);
    var h = hand[p];
    final mit = paketMit(p);
    if (mit != null && (ablage.length >= 3 || t.offen || h.length < 6)) {
      nimmPaket();
    } else {
      zieheStapel();
      if (vorbei) return;
    }
    if (!t.offen) {
      final e = _erstauslage(h, noetig(p) - _zugWert);
      if (_zugWert >= noetig(p) || e != null) {
        for (final m in e ?? const <List<PdCard>>[]) {
          lege(m);
        }
      } else if (_zugWert > 0) {
        // Paket genommen: die übrigen Auslagen sind schon geprüft, Wildkarten ergänzen
        for (final w in h.where(canWild).toList()) {
          if (_zugWert < noetig(p)) lege([w], rang: t.auslagen.keys.first);
        }
      }
      if (sperre() != null) {
        zurueck();
        if (!gezogen) zieheStapel();
        if (vorbei) return;
        h = hand[p];
      }
    }
    if ((t.offen || _zugWert > 0) && !vorbei) {
      for (final c in h.toList()) {
        if (!canWild(c) && h.contains(c) && t.auslagen.containsKey(c.rank)) lege([c]);
        if (vorbei) return;
      }
      for (final r in {for (final c in h) if (!canWild(c) && c.rank > 3) c.rank}) {
        final g = h.where((c) => !canWild(c) && c.rank == r).toList();
        if (g.length >= 3) lege(g);
        if (vorbei) return;
      }
      // Wildkarten nur, wenn sie eine Canasta fertig machen oder die Hand fast leer ist
      for (final e in t.auslagen.entries.toList()) {
        final fehlt = 7 - e.value.length;
        final w = h.where(canWild).toList();
        if (fehlt > 0 && fehlt <= 2 && w.length >= fehlt) lege(w.take(fehlt).toList(), rang: e.key);
        if (vorbei) return;
      }
      if (t.hatCanasta && h.length <= 3) {
        for (final c in h.where(canWild).toList()) {
          for (final r in t.auslagen.keys) {
            if (h.length > 1 && lege([c], rang: r)) break;
          }
        }
        if (vorbei) return;
      }
    }
    final gegner = teams[1 - p % 2].auslagen;
    int nutzen(PdCard c) {
      if (canWild(c)) return 500;
      if (canSchwarze3(c)) return -20;
      return h.where((x) => !x.joker && x.rank == c.rank).length * 30 + (gegner.containsKey(c.rank) ? 45 : 0) + canWert(c);
    }

    if (h.isEmpty) return;
    wirf(h.reduce((a, b) => nutzen(a) <= nutzen(b) ? a : b));
  }
}
