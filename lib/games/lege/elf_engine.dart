import 'dart:math';

/// Karte mit Zahl 1 bis 20 in einer von vier Farben.
class ElfKarte {
  const ElfKarte(this.farbe, this.zahl);
  final int farbe, zahl;
  @override
  bool operator ==(Object o) => o is ElfKarte && o.farbe == farbe && o.zahl == zahl;
  @override
  int get hashCode => farbe * 32 + zahl;
}

/// Elf legen: 80 Karten, in jeder Farbe wird von der Elf aus nach oben und unten angelegt.
class ElfSpiel {
  ElfSpiel(int spieler, Random rng) {
    final d = [for (var f = 0; f < 4; f++) for (var z = 1; z <= 20; z++) ElfKarte(f, z)]..shuffle(rng);
    final n = 60 ~/ spieler;
    hand = [for (var s = 0; s < spieler; s++) d.sublist(s * n, (s + 1) * n)..sort((a, b) => a.farbe != b.farbe ? a.farbe - b.farbe : a.zahl - b.zahl)];
    stapel = d.sublist(60);
    // Wer die rote Elf hat, fängt an, sonst die nächste Farbe
    dran = 0;
    for (var f = 3; f >= 0; f--) {
      final p = hand.indexWhere((h) => h.contains(ElfKarte(f, 11)));
      if (p >= 0) dran = p;
    }
  }

  late final List<List<ElfKarte>> hand;
  late final List<ElfKarte> stapel;

  /// Je Farbe die niedrigste und höchste gelegte Zahl, 0 wenn noch keine Elf liegt.
  final List<int> tief = List.filled(4, 0), hoch = List.filled(4, 0);
  int dran = 0;
  int gelegt = 0; // in diesem Zug
  int gezogen = 0;
  int sieger = -1;

  bool passt(ElfKarte k) => hoch[k.farbe] == 0 ? k.zahl == 11 : (k.zahl == tief[k.farbe] - 1 || k.zahl == hoch[k.farbe] + 1);
  List<ElfKarte> passende(int p) => hand[p].where(passt).toList();

  bool lege(ElfKarte k) {
    if (!passt(k) || !hand[dran].remove(k)) return false;
    if (hoch[k.farbe] == 0) {
      tief[k.farbe] = hoch[k.farbe] = 11;
    } else if (k.zahl < 11) {
      tief[k.farbe] = k.zahl;
    } else {
      hoch[k.farbe] = k.zahl;
    }
    gelegt++;
    if (hand[dran].isEmpty) sieger = dran;
    return true;
  }

  /// Ziehen, wenn nichts passt: bis zu drei Karten.
  bool get darfZiehen => gelegt == 0 && gezogen < 3 && stapel.isNotEmpty && passende(dran).isEmpty;

  void ziehe() {
    if (!darfZiehen) return;
    hand[dran]
      ..add(stapel.removeLast())
      ..sort((a, b) => a.farbe != b.farbe ? a.farbe - b.farbe : a.zahl - b.zahl);
    gezogen++;
  }

  /// Weitergeben darf, wer gelegt hat oder nicht mehr ziehen kann. Eine Elf muss sofort gelegt werden.
  bool get darfWeiter => !hand[dran].any((k) => k.zahl == 11) && (gelegt > 0 || (passende(dran).isEmpty && !darfZiehen));

  void weiter() {
    if (!darfWeiter) return;
    dran = (dran + 1) % hand.length;
    gelegt = gezogen = 0;
  }

  int rest(int p) => hand[p].fold(0, (a, k) => a + k.zahl);

  /// Nächste Karte des Computers in diesem Zug, null: weitergeben.
  ElfKarte? bot() {
    final l = passende(dran);
    if (l.isEmpty) return null;
    final elf = l.where((k) => k.zahl == 11).firstOrNull;
    if (elf != null) return elf;
    // Karten bevorzugen, die eigene Karten dahinter freimachen; andere zurückhalten, wenn schon gelegt wurde
    int nutzen(ElfKarte k) => hand[dran].where((x) => x.farbe == k.farbe && (k.zahl > 11 ? x.zahl > k.zahl : x.zahl < k.zahl)).length;
    l.sort((a, b) => nutzen(b) - nutzen(a));
    if (gelegt > 0 && nutzen(l.first) == 0 && hand[dran].length > 5 && l.first.zahl != 1 && l.first.zahl != 20) return null;
    return l.first;
  }
}
