import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../ui/net_replay_mixin.dart';
import 'kit.dart';

/// Merkt sich gelungene Züge, damit andere Geräte dieselbe Partie nachspielen können. Ruft ein Zug intern einen
/// anderen auf, zählt nur der äußere.
mixin Protokoll {
  final List<List<Object?>> actionLog = [];
  bool _drin = false;

  bool tu(List<Object?> a, bool Function() f) {
    if (_drin) return f();
    _drin = true;
    try {
      if (!f()) return false;
    } finally {
      _drin = false;
    }
    actionLog.add(a);
    return true;
  }
}

/// Partie, die allein gegen Computer und im lokalen Netz gespielt werden kann.
abstract interface class NetzSpiel {
  List<List<Object?>> get actionLog;

  /// Platz am Zug.
  int get amZug;
  bool get vorbei;

  /// Zug aus dem Protokoll ausführen; false, wenn er nicht geht.
  bool tue(List<dynamic> a);

  /// Darf der Platz diesen Zug jetzt machen?
  bool darfZug(int platz, List<dynamic> a);

  /// Ein Schritt des Computers, der am Zug ist.
  void botSchritt();
}

List<int> zahlen(Object? l) => [for (final x in l as List) (x as num).toInt()];

/// Gemeinsamer Ablauf: eigene Züge, Computer, Netz. Der Gastgeber führt die Partie, jedes Gerät spielt sie nach.
mixin NetzTisch<T extends StatefulWidget> on State<T>, PraemienSpiel<T>, NetReplayScreen<T> {
  int token = 0;
  bool fertig = false;
  List<String> netzNamen = const [];

  NetzSpiel get spiel;

  /// Neue Partie aufbauen. [optionen] kommen vom Gastgeber (siehe replayOptions).
  void baue(math.Random rng, int spieler, Map<String, Object?> optionen);

  /// Runde ist zu Ende, wird genau einmal gerufen.
  void ende();

  /// Wieder allein: neue Partie gegen Computer.
  void allein();

  int get pause => 800;
  void vorZug() {}

  int get ich => replayActive ? replayMe : 0;
  bool istBot(int p) => replayActive ? replayIsHost && replayIsBot(p) : p != 0;
  bool get dran => !spiel.vorbei && spiel.amZug == ich;
  String name(int p) => p == ich ? 'Du' : (replayActive && p < netzNamen.length ? netzNamen[p] : const ['Du', 'Rosi', 'Klaus', 'Bärbel'][p]);

  /// Satz mit passender Verbform: „Du ziehst“, „Rosi zieht“.
  String satz(int p, String du, String andere) => '${name(p)} ${p == ich ? du : andere}';

  /// Eigenen Zug machen. Als Mitspieler geht er an den Gastgeber und kommt von dort zurück.
  bool ziehe(List<Object?> a) {
    if (replaySend(a)) return true;
    if (!spiel.tue(a)) return false;
    vorZug();
    replayBroadcast();
    app.sfx.play(Sound.card);
    setState(() => msg = '');
    lauf();
    return true;
  }

  Future<void> lauf() async {
    final t = ++token;
    while (!spiel.vorbei && istBot(spiel.amZug)) {
      await Future<void>.delayed(app.settings.botDelay(pause));
      if (!mounted || t != token) return;
      spiel.botSchritt();
      vorZug();
      replayBroadcast();
      app.sfx.play(Sound.card);
      setState(() {});
    }
    if (spiel.vorbei && !fertig) {
      fertig = true;
      ende();
    }
  }

  /// Knöpfe nach einer Runde: allein [weiter], im Netz startet der Gastgeber die nächste Runde.
  List<Widget> rundenKnoepfe(String label, VoidCallback weiter, {List<Widget> extra = const []}) => replayActive
      ? replayButtons(label: label, next: replayHostStart)
      : [ActionButton(primary: true, label: label, onPressed: weiter), ...extra, ActionButton(label: 'Im Netzwerk', onPressed: replayOpenPanel)];

  @override
  List<List<Object?>> get replayLog => spiel.actionLog;

  @override
  void replayNewGame(int seed, List<String> names, int me, Map<String, Object?> options) {
    token++;
    netzNamen = names;
    fertig = false;
    big = false;
    msg = '';
    baue(math.Random(seed), names.length, options);
    app.sfx.play(Sound.card);
    if (replayIsHost) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) lauf();
      });
    }
  }

  @override
  void replayApply(List<dynamic> a) {
    if (!spiel.tue(a)) throw StateError('Zug passt nicht: $a');
  }

  @override
  bool replayAllowed(int seat, List<dynamic> a) => a.isNotEmpty && !spiel.vorbei && spiel.darfZug(seat, a);

  @override
  void replayAfterRemote(List<List<dynamic>> acts) {
    if (acts.isNotEmpty) app.sfx.play(Sound.card);
    vorZug();
    setState(() => msg = '');
    lauf();
  }

  @override
  void replayClosed() {
    fertig = false;
    allein();
  }

  @override
  void dispose() {
    token++;
    replayDispose();
    super.dispose();
  }
}
