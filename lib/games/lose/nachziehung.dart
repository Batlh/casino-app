import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'lose_engine.dart';

/// Ergebnis einer Tagesziehung der Glücksnummer.
class Ziehung {
  const Ziehung(this.tag, this.zahl, this.lose);
  final String tag;
  final int zahl;

  /// Nummer und Gewinn jedes Loses dieses Tages.
  final List<(int, int)> lose;
  int get summe => lose.fold(0, (a, l) => a + l.$2);
}

/// Merkt sich gekaufte Glücksnummern. Ab dem nächsten Tag wird je Kauftag eine Zahl gezogen.
class Nachziehung {
  Nachziehung(this._prefs, {DateTime Function()? uhr}) : _uhr = uhr ?? DateTime.now;
  final SharedPreferences _prefs;
  final DateTime Function() _uhr;

  static const _key = 'lose.gluecksnummern';

  static String _tag(DateTime d) => '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';
  List<String> get _alle => _prefs.getStringList(_key) ?? const [];

  /// Nummern, die noch auf ihre Ziehung warten.
  int get offen => _alle.length;

  void merken(int nummer) => _prefs.setStringList(_key, [..._alle, '${_tag(_uhr())}:$nummer']);

  /// Zieht für alle vergangenen Kauftage und vergisst diese Nummern. Den Gewinn schreibt der Aufrufer gut.
  List<Ziehung> auswerten(Random rng) {
    final heute = _tag(_uhr());
    final jeTag = <String, List<int>>{};
    final bleibt = <String>[];
    for (final e in _alle) {
      final t = e.split(':');
      final nummer = t.length == 2 ? int.tryParse(t[1]) : null;
      if (nummer == null) continue;
      if (t[0].compareTo(heute) >= 0) {
        bleibt.add(e);
      } else {
        jeTag.putIfAbsent(t[0], () => []).add(nummer);
      }
    }
    if (jeTag.isEmpty) return const [];
    _prefs.setStringList(_key, bleibt);
    return [
      for (final e in jeTag.entries)
        () {
          final zahl = rng.nextInt(10000);
          return Ziehung(e.key, zahl, [for (final n in e.value) (n, nachziehungGewinne[endziffern(n, zahl)] ?? 0)]);
        }(),
    ];
  }
}
