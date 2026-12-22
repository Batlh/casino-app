import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../ui/net_replay_mixin.dart';
import '../cards/card_widgets.dart' show CardFan, showChoiceSheet;
import '../extra/kit.dart';
import '../extra/netz.dart';
import '../pikdame/pd_engine.dart' show PdCard, PdMeld;
import '../pikdame/pd_screen.dart' show PdCardView;
import 'canasta_engine.dart';
import 'elf_engine.dart';
import 'rommee_engine.dart';

int _ordnung(PdCard a, PdCard b) {
  if (a.joker != b.joker) return a.joker ? 1 : -1;
  if (a.joker) return a.id - b.id;
  return a.suit != b.suit ? a.suit!.index - b.suit!.index : a.rank - b.rank;
}

int _nachRang(PdCard a, PdCard b) {
  int r(PdCard c) => c.joker ? 99 : (c.rank == 2 ? 98 : c.rank);
  return r(a) != r(b) ? r(a) - r(b) : a.id - b.id;
}

Widget _gegner(String name, String detail, bool dran) => Container(
      margin: const EdgeInsets.all(3),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: dran ? const Color(0xFFFFC95C) : const Color(0xAA000000), borderRadius: BorderRadius.circular(10)),
      child: Text('$name · $detail', style: TextStyle(color: dran ? const Color(0xFF2A160E) : const Color(0xFFF6E7C8), fontWeight: FontWeight.w700, fontSize: 14)),
    );

/// Rahmen für Legespiele: Tisch zum Scrollen, Meldung, Knöpfe, Hand.
class _LegeSeite extends StatelessWidget {
  const _LegeSeite({required this.titel, required this.guide, required this.farben, required this.tisch, required this.status, required this.big, required this.knoepfe, required this.hand, this.network, this.actions = const [], this.ersatz});
  final VoidCallback? network;
  final List<Widget> actions;
  final Widget? ersatz;
  final String titel;
  final GameGuide guide;
  final List<Color> farben;
  final Widget Function(double kartenbreite) tisch;
  final String status;
  final bool big;
  final List<Widget> knoepfe;
  final Widget Function(double kartenbreite) hand;

  @override
  Widget build(BuildContext context) => GameFrame(
        title: titel,
        guide: guide,
        background: BoxDecoration(gradient: RadialGradient(radius: 1.2, colors: farben)),
        network: network,
        actions: actions,
        child: ersatz ?? LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth, h = box.maxHeight;
          final kw = (w > h * 1.3 ? math.min(h * 0.24 * cardAspect, 100.0) : math.min(w / 5.6, h * 0.15 * cardAspect)).clamp(28.0, 110.0);
          return Column(children: [
            Expanded(child: SingleChildScrollView(padding: const EdgeInsets.all(6), child: SizedBox(width: double.infinity, child: tisch(kw * 0.72)))),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: ResultBanner(text: status, highlight: big, maxLines: 2)),
            Padding(padding: const EdgeInsets.fromLTRB(6, 2, 6, 6), child: Wrap(spacing: 8, runSpacing: 6, alignment: WrapAlignment.center, children: knoepfe)),
            Padding(padding: const EdgeInsets.fromLTRB(6, 0, 6, 8), child: hand(kw)),
          ]);
        }),
      );
}

// ================================================================ Rommé

class RommeeScreen extends StatefulWidget {
  const RommeeScreen({super.key});
  @override
  State<RommeeScreen> createState() => _RommeeState();
}

class _RommeeState extends State<RommeeScreen> with PraemienSpiel, NetReplayScreen, NetzTisch {
  static const _ende = 200;
  final _rng = math.Random();
  int _n = 3, _start = 0;
  late Rommee _g = Rommee(3, _rng, 0);
  List<int> _punkte = [0, 0, 0];
  final Set<PdCard> _wahl = {};
  bool _aus = false;
  int _ausgelegt = 0;

  @override
  Rommee get spiel => _g;
  @override
  String get replayGame => 'rommee';
  @override
  String get replayTitle => 'Rommé';
  @override
  int get replaySeats => 4;
  @override
  List<String> get replayBotNames => const [];
  @override
  int get pause => 900;

  /// Punktestand und Startplatz gehen mit jeder Runde an alle Geräte.
  @override
  Map<String, Object?> get replayOptions => {'stand': replayPlaying && !_aus ? _punkte : const <int>[], 'start': replayPlaying ? _start + 1 : 0};

  @override
  void baue(math.Random rng, int spieler, Map<String, Object?> optionen) {
    final s = zahlen(optionen['stand'] ?? const <int>[]);
    _punkte = s.length == spieler ? s : List.filled(spieler, 0);
    _aus = false;
    _start = ((optionen['start'] as num?)?.toInt() ?? 0) % spieler;
    _g = Rommee(spieler, rng, _start);
    _wahl.clear();
    _ausgelegt = 0;
  }

  @override
  void allein() => _runde(neu: true);

  void _runde({bool neu = false}) {
    setState(() {
      baue(_rng, _n, {'stand': neu ? const <int>[] : _punkte, 'start': neu ? 0 : _start + 1});
      fertig = false;
      big = false;
      msg = '';
    });
    app.sfx.play(Sound.card);
    lauf();
  }

  Future<void> _frage() async {
    final i = await showChoiceSheet(context, title: 'Wie viele Gegner?', options: const ['Ein Gegner', 'Zwei Gegner', 'Drei Gegner']);
    if (i == null || !mounted) return;
    _n = i + 2;
    _runde(neu: true);
  }

  @override
  void vorZug() {
    _wahl.removeWhere((c) => !_g.hand[ich].contains(c));
    if (_g.tisch.length > _ausgelegt && _g.tisch.last.owner != ich) {
      final wer = name(_g.tisch.last.owner);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_g.vorbei) setState(() => msg = '$wer legt aus');
      });
    }
    _ausgelegt = _g.tisch.length;
  }

  @override
  void ende() {
    final s = _g.sieger, f = _g.handRommee ? 2 : 1;
    if (s >= 0) {
      for (var p = 0; p < _g.n; p++) {
        if (p != s) _punkte[p] += _g.augen(p) * f;
      }
    }
    final wer = s < 0 ? 'Der Stapel ist leer, die Runde zählt nicht.' : '${satz(s, 'machst', 'macht')} aus${_g.handRommee ? ', Hand-Rommé, alles doppelt' : ''}.';
    if (_punkte.any((p) => p >= _ende)) {
      _aus = true;
      final best = _punkte.reduce(math.min);
      final sieg = _punkte[ich] == best;
      praemie(sieg ? 120 * _g.n : (s == ich ? 40 : 0), '$wer ${sieg ? 'Du gewinnst die Partie!' : '${name(_punkte.indexOf(best))} gewinnt die Partie.'}');
    } else {
      praemie(s == ich ? 60 * f : 0, wer);
    }
  }

  void _lege() {
    final k = _wahl.toList();
    if (_g.hand[ich].length > k.length && rommeeAuslage(k, ich) != null) {
      ziehe(['l', [for (final c in k) c.id]]);
      return;
    }
    setState(() => msg = _g.hand[ich].length - k.length < 1 ? 'Eine Karte musst du zum Ablegen behalten' : 'Das ist kein Satz und keine Folge');
  }

  void _aufTisch(int i) {
    if (!dran || !_g.gezogen || _wahl.isEmpty) return;
    if (!_g.darfAnlegen(ich)) return setState(() => msg = 'Erst selbst auslegen, mindestens 30 Augen');
    if (_g.hand[ich].length < 2) return;
    // Der Gastgeber und das eigene Gerät prüfen; was nicht passt, bleibt auf der Hand
    var ok = false;
    for (final c in _wahl.toList()..sort(_ordnung)) {
      if (replayIsGuest ? (_g.passtAn(i, c) || _g.tisch[i].jokerCount > 0) : true) ok = ziehe(['x', i, c.id]) || ok;
    }
    if (!ok) setState(() => msg = 'Das passt dort nicht');
  }

  void _wirf() {
    final c = _wahl.first;
    final s = _g.sperre();
    if (s != null) return setState(() => msg = s);
    ziehe(['w', c.id]);
  }

  Widget _auslage(int i, double w) {
    final PdMeld m = _g.tisch[i];
    return GestureDetector(
      onTap: () => _aufTisch(i),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var k = 0; k < m.cards.length; k++) Align(widthFactor: k == m.cards.length - 1 ? 1 : 0.42, child: PdCardView(card: m.cards[k], width: w)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = _g;
    final hand = [...g.hand[ich]]..sort(_ordnung);
    final amZug = dran;
    return _LegeSeite(
      ersatz: replayScreen(),
      network: replayActive ? null : replayOpenPanel,
      actions: replayActions(context),
      titel: 'Rommé',
      farben: const [Color(0xFF2A5E6E), Color(0xFF0C232B)],
      guide: const GameGuide('Rommé', [
        GuideSection('Ziel', 'Werde als Erster alle Karten los. Gespielt wird mit zwei Kartenspielen und sechs Jokern, jeder bekommt 13 Karten.'),
        GuideSection('Ein Zug', 'Zieh vom Stapel oder nimm die oberste Karte der Ablage. Die von der Ablage musst du im selben Zug auslegen. Dann darfst du auslegen und anlegen, am Ende wirfst du eine Karte ab.'),
        GuideSection('Auslegen', 'Sätze sind drei oder vier Karten mit gleichem Wert in verschiedenen Farben, Folgen mindestens drei Karten hintereinander in einer Farbe. Das Ass geht vor der Zwei oder nach dem König. Deine erste Auslage braucht zusammen 30 Augen: Bildkarten zählen 10, das Ass 11 (vor der Zwei 1).'),
        GuideSection('Anlegen und Joker', 'Hast du ausgelegt, darfst du an alle Auslagen anlegen: Karten markieren, dann die Auslage antippen. Passt deine Karte an die Stelle eines Jokers, tauschst du ihn so auf die Hand.'),
        GuideSection('Abrechnung', 'Macht jemand aus, zählen die Karten der anderen als Minuspunkte (Joker 20). Wer alles in einem Zug auslegt, ohne vorher ausgelegt zu haben, hat Hand-Rommé: alles doppelt. Hat jemand 200 Punkte, gewinnt, wer die wenigsten hat.'),
        GuideSection('Münzen', 'Ausmachen bringt 60, Hand-Rommé 120, die gewonnene Partie 240 bis 480. Im WLAN spielen zwei bis vier Leute, jeder am eigenen Gerät.'),
      ]),
      status: msg.isNotEmpty
          ? msg
          : !amZug
              ? '${name(g.dran)} ist dran'
              : g.gezogen
                  ? 'Auslegen, anlegen oder eine Karte abwerfen'
                  : 'Zieh eine Karte',
      big: big,
      tisch: (w) => Column(children: [
        Wrap(alignment: WrapAlignment.center, children: [
          for (var p = 0; p < g.n; p++) if (p != ich) _gegner(name(p), '${g.hand[p].length} Karten · ${_punkte[p]} Punkte', g.dran == p && !g.vorbei),
          _gegner('Du', '${_punkte[ich]} Punkte', amZug),
        ]),
        const SizedBox(height: 6),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          GestureDetector(onTap: amZug && !g.gezogen ? () => ziehe(['s']) : null, child: PdCardView(card: null, width: w * 1.3)),
          const SizedBox(width: 14),
          GestureDetector(
              onTap: amZug && !g.gezogen ? () => ziehe(['a']) : null,
              child: g.ablage.isEmpty ? SizedBox(width: w * 1.3, height: w * 1.3 / cardAspect) : PdCardView(card: g.ablage.last, width: w * 1.3)),
        ]),
        Text('Stapel ${g.stapel.length} · Ablage', style: tischText(context, 13)),
        const SizedBox(height: 8),
        Wrap(spacing: 14, runSpacing: 8, alignment: WrapAlignment.center, children: [for (var i = 0; i < g.tisch.length; i++) _auslage(i, w)]),
      ]),
      knoepfe: [
        if (g.vorbei) ...[
          ...rundenKnoepfe(_aus ? 'Neue Partie' : 'Nächste Runde', () => _runde(neu: _aus), extra: [ActionButton(label: 'Gegner ändern', onPressed: _frage)]),
        ] else if (amZug && !g.gezogen) ...[
          ActionButton(primary: true, label: 'Vom Stapel', onPressed: () => ziehe(['s'])),
          ActionButton(label: 'Von der Ablage', onPressed: g.ablage.isEmpty ? null : () => ziehe(['a'])),
          if (!replayActive) ActionButton(label: 'Neue Partie', onPressed: _frage),
        ] else if (amZug) ...[
          ActionButton(label: 'Auslegen', onPressed: _wahl.length >= 3 ? _lege : null),
          ActionButton(primary: true, label: 'Abwerfen', onPressed: _wahl.length == 1 ? _wirf : null),
          if (g.kannZurueck) ActionButton(label: 'Zurücknehmen', onPressed: () => ziehe(['u'])),
        ],
      ],
      hand: (kw) => CardFan<PdCard>(
        items: hand,
        maxCardWidth: kw,
        isRaised: _wahl.contains,
        onTap: (c) => setState(() {
          if (!_wahl.remove(c)) _wahl.add(c);
          app.sfx.play(Sound.tick);
        }),
        cardBuilder: (c, w, r) => PdCardView(card: c, width: w, highlighted: r),
      ),
    );
  }
}

// ================================================================ Canasta

class CanastaScreen extends StatefulWidget {
  const CanastaScreen({super.key});
  @override
  State<CanastaScreen> createState() => _CanastaState();
}

class _CanastaState extends State<CanastaScreen> with PraemienSpiel, NetReplayScreen, NetzTisch {
  static const _ziel = 5000;
  final _rng = math.Random();

  /// Punkte der Teams: Plätze 0 und 2, Plätze 1 und 3.
  List<int> _stand = [0, 0];
  int _start = 0;
  late Canasta _g = Canasta(_rng, 0, _stand);
  final Set<PdCard> _wahl = {};
  bool _aus = false, _geladen = false;
  int _paket = 1;

  @override
  Canasta get spiel => _g;
  @override
  String get replayGame => 'canasta';
  @override
  String get replayTitle => 'Canasta';
  @override
  int get replaySeats => 4;
  @override
  List<String> get replayBotNames => const ['Rosi', 'Klaus', 'Bärbel'];
  @override
  int get pause => 900;
  @override
  Map<String, Object?> get replayOptions => {'stand': replayPlaying && !_aus ? _stand : const [0, 0], 'start': replayPlaying ? _start + 1 : 0};

  /// Eigenes Team.
  int get _wir => ich % 2;

  @override
  void baue(math.Random rng, int spieler, Map<String, Object?> optionen) {
    final s = zahlen(optionen['stand'] ?? const [0, 0]);
    _stand = s.length == 2 ? s : [0, 0];
    _start = ((optionen['start'] as num?)?.toInt() ?? 0) % 4;
    _g = Canasta(rng, _start, [..._stand]);
    _wahl.clear();
    _aus = false;
    _paket = 1;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_geladen) return;
    _geladen = true;
    _lade();
  }

  void _lade() {
    final s = app.settings.loadGame('canasta')?['stand'];
    baue(_rng, 4, {'stand': s is List && s.length == 2 ? zahlen(s) : const [0, 0], 'start': 0});
  }

  @override
  void allein() {
    setState(() {
      _lade();
      big = false;
      msg = '';
    });
    lauf();
  }

  void _runde() {
    setState(() {
      baue(_rng, 4, {'stand': _aus ? const [0, 0] : _stand, 'start': _start + 1});
      fertig = false;
      big = false;
      msg = '';
    });
    lauf();
  }

  @override
  void vorZug() {
    _wahl.removeWhere((c) => !_g.hand[ich].contains(c));
    final vor = _paket;
    _paket = _g.ablage.length;
    if (_paket < vor && !_g.vorbei) {
      // Beim Computer ist der Zug hier schon zu Ende, beim Menschen noch nicht
      final wer = _g.gezogen ? _g.dran : (_g.dran + 3) % 4;
      if (wer == ich) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_g.vorbei) setState(() => msg = '${name(wer)} nimmt das Paket ($vor Karten)');
      });
    }
  }

  @override
  void ende() {
    final a = _g.abrechnung(_wir), b = _g.abrechnung(1 - _wir);
    _stand = [_stand[0] + _g.abrechnung(0), _stand[1] + _g.abrechnung(1)];
    final wer = _g.aus < 0 ? 'Der Stapel ist leer.' : '${satz(_g.aus, 'machst', 'macht')} aus.';
    final t = '$wer Ihr ${formatCoins(a)}, Gegner ${formatCoins(b)}.';
    if (_stand.any((s) => s >= _ziel) && _stand[0] != _stand[1]) {
      _aus = true;
      final sieg = _stand[_wir] > _stand[1 - _wir];
      praemie(sieg ? 600 : 0, '$t ${sieg ? 'Partie gewonnen!' : 'Partie verloren.'}');
    } else {
      praemie(a > b ? 80 : 0, t);
    }
    if (!replayActive) app.settings.saveGame('canasta', {'stand': _aus ? [0, 0] : _stand});
  }

  void _lege([int? rang]) {
    if (!dran || !_g.gezogen || _wahl.isEmpty) return;
    final k = _wahl.toList();
    if (rang != null && k.any((c) => !canWild(c) && c.rank != rang)) return setState(() => msg = 'Das passt dort nicht');
    final echt = k.where((c) => !canWild(c)).toList();
    final r = echt.isEmpty ? rang : echt.first.rank;
    final neu = r == null ? k : [...?_g.team(ich).auslagen[r], ...k];
    final zuWenig = !_g.team(ich).hatCanasta && neu.length < 7 && _g.hand[ich].length - k.length < 2;
    if (r != null && !zuWenig && neu.length >= 3 && Canasta.gueltig(neu)) {
      ziehe(['l', [for (final c in k) c.id], rang]);
      return;
    }
    setState(() => msg = zuWenig ? 'Ohne Canasta musst du zwei Karten behalten' : 'So geht das nicht: mindestens zwei echte gleiche, höchstens drei Joker oder Zweien');
  }

  void _wirf() {
    final s = _g.sperre();
    if (s != null) return setState(() => msg = s);
    final c = _wahl.first;
    if (_g.hand[ich].length == 1 && !_g.team(ich).hatCanasta) return setState(() => msg = 'Ausmachen geht erst mit einer Canasta');
    ziehe(['w', c.id]);
  }

  Widget _stapel(double w, bool hell) {
    final g = _g;
    return Row(mainAxisSize: MainAxisSize.min, children: [
          PdCardView(card: null, width: w * 1.2),
          const SizedBox(width: 12),
          if (g.ablage.isEmpty) SizedBox(width: w * 1.2, height: w * 1.2 / cardAspect) else PdCardView(card: g.ablage.last, width: w * 1.2, highlighted: hell),
          const SizedBox(width: 10),
          Text('Stapel ${g.stapel.length}\nPaket ${g.ablage.length}${g.gefroren ? '\ngefroren' : ''}', style: tischText(context, 13)),
        ]);
  }

  Widget _team(int t, double w) {
    final x = _g.teams[t];
    final wir = t == _wir;
    return Column(children: [
      Text('${wir ? 'Ihr' : 'Gegner'} ${formatCoins(_stand[t])}${x.rote3 > 0 ? ' · rote Dreien ${x.rote3}' : ''}', style: tischText(context, 15)),
      const SizedBox(height: 3),
      if (x.auslagen.isEmpty)
        Text(wir ? 'Erstauslage ab ${_g.noetig(ich)} Punkten' : 'noch nichts ausgelegt', style: tischText(context, 13, weight: FontWeight.w500))
      else
        Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
          for (final e in (x.auslagen.entries.toList()..sort((a, b) => a.key - b.key)))
            GestureDetector(
              onTap: wir ? () => _lege(e.key) : null,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                PdCardView(card: e.value.firstWhere((c) => !canWild(c)), width: w, highlighted: e.value.length >= 7),
                Text('${e.value.length}${e.value.any(canWild) ? ' (${e.value.where(canWild).length} J)' : ''}', style: tischText(context, 13)),
              ]),
            ),
        ]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final g = _g;
    final amZug = dran;
    final paket = amZug ? g.paketMit(ich) : null;
    return _LegeSeite(
      ersatz: replayScreen(),
      network: replayActive ? null : replayOpenPanel,
      actions: replayActions(context),
      titel: 'Canasta',
      farben: const [Color(0xFF6E3A2A), Color(0xFF2A120B)],
      guide: const GameGuide('Canasta', [
        GuideSection('Worum es geht', 'Zwei gegen zwei, dein Partner sitzt dir gegenüber. Ihr sammelt gleiche Karten auf gemeinsamen Auslagen. Sieben gleiche sind eine Canasta. Wer mit seinem Team zuerst 5.000 Punkte hat, gewinnt.'),
        GuideSection('Ein Zug', 'Zieh eine Karte vom Stapel oder nimm das ganze Paket (die Ablage). Dann darfst du auslegen und wirfst eine Karte ab. Auslagen brauchen mindestens drei gleiche Karten, davon zwei echte; Joker und Zweien ersetzen andere, höchstens drei je Auslage.'),
        GuideSection('Paket nehmen', 'Dafür brauchst du zwei echte Karten, die zur obersten passen; sie werden gleich mit ihr ausgelegt. Hat euer Team schon ausgelegt und ist das Paket nicht gefroren, reicht auch eine passende eigene Auslage. Gefroren ist es, sobald ein Joker oder eine Zwei darin liegt. Auf einer schwarzen Drei ist es gesperrt.'),
        GuideSection('Erstauslage', 'Die erste Auslage eures Teams braucht je nach Punktestand 50, ab 1.500 dann 90, ab 3.000 dann 120 Punkte (bei Minus 15). Joker 50, Zwei und Ass 20, König bis Acht 10, Sieben bis Vier und schwarze Drei 5.'),
        GuideSection('Rote Dreien', 'Werden von selbst ausgelegt und ersetzt. Sie zählen je 100, alle vier 800, aber minus, wenn ihr nichts ausgelegt habt.'),
        GuideSection('Ausmachen', 'Geht erst, wenn euer Team eine Canasta hat, und bringt 100. Echte Canasta (ohne Joker und Zweien) 500, gemischte 300. Karten auf der Hand zählen minus. Ist der Stapel leer, endet die Runde.'),
        GuideSection('Münzen', 'Eine gewonnene Runde bringt 80, die Partie 600 Münzen. Der Punktestand bleibt gespeichert. Im WLAN spielen bis zu vier Leute, leere Plätze übernehmen Computer; der Gastgeber und der zweite Mitspieler sind ein Team.'),
      ]),
      status: msg.isNotEmpty
          ? msg
          : !amZug
              ? '${name(g.dran)} ist dran'
              : g.gezogen
                  ? 'Auslegen oder eine Karte abwerfen'
                  : 'Zieh eine Karte${paket != null ? ' oder nimm das Paket' : ''}',
      big: big,
      tisch: (w) => Column(children: [
        Wrap(alignment: WrapAlignment.center, children: [for (final p in [for (var k = 1; k < 4; k++) (ich + k) % 4]) _gegner(p == (ich + 2) % 4 ? '${name(p)} (Partner)' : name(p), '${g.hand[p].length}', g.dran == p && !g.vorbei)]),
        const SizedBox(height: 4),
        // Quer nebeneinander, damit Stapel und Paket sichtbar bleiben
        if (MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height * 1.3)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: _team(1 - _wir, w)), _stapel(w, paket != null), Expanded(child: _team(_wir, w))])
        else ...[
          _team(1 - _wir, w),
          const SizedBox(height: 6),
          _stapel(w, paket != null),
          const SizedBox(height: 6),
          _team(_wir, w),
        ],
      ]),
      knoepfe: [
        if (g.vorbei)
          ...rundenKnoepfe(_aus ? 'Neue Partie' : 'Nächste Runde', _runde)
        else if (amZug && !g.gezogen) ...[
          ActionButton(primary: true, label: 'Vom Stapel', onPressed: () => ziehe(['s'])),
          ActionButton(label: 'Paket nehmen', onPressed: paket == null ? null : () => ziehe(['p'])),
        ] else if (amZug) ...[
          ActionButton(label: 'Auslegen', onPressed: _wahl.isEmpty ? null : _lege),
          ActionButton(primary: true, label: 'Abwerfen', onPressed: _wahl.length == 1 ? _wirf : null),
          if (g.kannZurueck) ActionButton(label: 'Zurücknehmen', onPressed: () => ziehe(['u'])),
        ],
      ],
      hand: (kw) => CardFan<PdCard>(
        items: [...g.hand[ich]]..sort(_nachRang),
        maxCardWidth: kw,
        isRaised: _wahl.contains,
        onTap: (c) => setState(() {
          if (!_wahl.remove(c)) _wahl.add(c);
          app.sfx.play(Sound.tick);
        }),
        cardBuilder: (c, w, r) => PdCardView(card: c, width: w, highlighted: r),
      ),
    );
  }
}

// ================================================================ Elf legen

const elfFarben = [Color(0xFFD32F2F), Color(0xFF1E88E5), Color(0xFFF9A825), Color(0xFF388E3C)];

class ElfScreen extends StatefulWidget {
  const ElfScreen({super.key});
  @override
  State<ElfScreen> createState() => _ElfState();
}

class _ElfState extends State<ElfScreen> with PraemienSpiel, NetReplayScreen, NetzTisch {
  final _rng = math.Random();
  int _n = 3;
  late ElfSpiel _g = ElfSpiel(3, _rng);

  @override
  ElfSpiel get spiel => _g;
  @override
  String get replayGame => 'elf';
  @override
  String get replayTitle => 'Elf legen';
  @override
  int get replaySeats => 4;
  @override
  List<String> get replayBotNames => const ['Rosi', 'Klaus', 'Bärbel'];
  @override
  int get pause => 420;

  @override
  void baue(math.Random rng, int spieler, Map<String, Object?> optionen) => _g = ElfSpiel(spieler, rng);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) lauf();
    });
  }

  @override
  void allein() {
    setState(() {
      baue(_rng, _n, const {});
      fertig = false;
      big = false;
      msg = '';
    });
    lauf();
  }

  Future<void> _frage() async {
    final i = await showChoiceSheet(context, title: 'Wie viele Gegner?', options: const ['Zwei Gegner', 'Drei Gegner']);
    if (i == null || !mounted) return;
    _n = i + 3;
    allein();
  }

  @override
  void ende() {
    final s = _g.sieger;
    praemie(s == ich ? 60 * _g.hand.length : 0, s == ich ? 'Alle Karten weg, gewonnen!' : '${name(s)} ist fertig. Du hast noch ${_g.hand[ich].length} Karten.');
  }

  void _tipp(ElfKarte k) {
    if (!dran) return;
    if (!_g.passt(k)) return setState(() => msg = 'Passt noch nicht');
    ziehe(['l', k.farbe, k.zahl]);
  }

  @override
  Widget build(BuildContext context) {
    final g = _g;
    final amZug = dran;
    return SpielSeite(
      ersatz: replayScreen(),
      network: replayActive ? null : replayOpenPanel,
      actions: replayActions(context),
      title: 'Elf legen',
      background: const BoxDecoration(gradient: RadialGradient(radius: 1.2, colors: [Color(0xFF4A3A6E), Color(0xFF1A1230)])),
      guide: const GameGuide('Elf legen', [
        GuideSection('Ziel', 'Werde als Erster alle Karten los. Es gibt vier Farben mit den Zahlen 1 bis 20.'),
        GuideSection('Legen', 'Jede Farbe beginnt mit der Elf. Von dort geht es lückenlos nach unten bis 1 und nach oben bis 20. Du darfst in einem Zug so viele Karten legen, wie passen, oder nach der ersten aufhören und die Gegner warten lassen. Eine Elf muss sofort gelegt werden.'),
        GuideSection('Ziehen', 'Passt nichts, ziehst du bis zu drei Karten, bis eine passt. Dann gibst du weiter.'),
        GuideSection('Münzen', 'Ein Sieg bringt 180 oder 240 Münzen. Im WLAN sitzen immer vier am Tisch, leere Plätze übernehmen Computer.'),
      ]),
      info: '${[for (var p = 0; p < g.hand.length; p++) if (p != ich) '${g.dran == p && g.sieger < 0 ? '› ' : ''}${name(p)} ${g.hand[p].length}'].join(' · ')} · Stapel ${g.stapel.length}',
      message: msg.isNotEmpty
          ? msg
          : amZug
              ? (g.passende(ich).isEmpty && g.gelegt == 0 ? 'Nichts passt' : (g.gelegt > 0 ? 'Weiter legen oder weitergeben' : 'Du bist dran'))
              : '',
      big: big,
      field: (context, platz) => CustomPaint(size: Size(math.min(platz.width, 900), math.min(platz.height, 420)), painter: ArtPaint(_male)),
      panel: LayoutBuilder(builder: (context, b) {
        final w = math.min(44.0, (b.maxWidth - 4) / math.max(10, math.min(14, (b.maxWidth / 40).floor())) - 4);
        return Wrap(spacing: 4, runSpacing: 4, alignment: WrapAlignment.center, children: [
          for (final k in g.hand[ich])
            GestureDetector(
              onTap: () => _tipp(k),
              child: Opacity(opacity: amZug && !g.passt(k) ? 0.5 : 1, child: CustomPaint(size: Size(w, w * 1.3), painter: ArtPaint((c, s) => _karte(c, Offset.zero & s, k.farbe, k.zahl, rand: amZug && g.passt(k))))),
            ),
        ]);
      }),
      controls: [
        if (g.sieger >= 0) ...[
          ...rundenKnoepfe('Nochmal', allein, extra: [ActionButton(label: 'Gegner ändern', onPressed: _frage)]),
        ] else ...[
          ActionButton(label: 'Ziehen', onPressed: amZug && g.darfZiehen ? () => ziehe(['z']) : null),
          ActionButton(primary: true, label: 'Weitergeben', onPressed: amZug && g.darfWeiter ? () => ziehe(['w']) : null),
        ],
      ],
    );
  }

  static void _karte(Canvas c, Rect r, int f, int z, {bool rand = false, bool leer = false}) {
    final rr = RRect.fromRectAndRadius(r, Radius.circular(r.shortestSide * 0.16));
    c.drawRRect(rr, Paint()..color = leer ? const Color(0x22FFFFFF) : const Color(0xFFFFF8E7));
    if (!leer) c.drawRRect(rr.deflate(r.shortestSide * 0.07), Paint()..color = elfFarben[f]);
    if (rand) {
      c.drawRRect(rr, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFFFFEB3B));
    }
    malText(c, r.center, '$z', r.shortestSide * 0.56, leer ? Colors.white30 : Colors.white, breite: r.width * 0.8);
    // Zeichen je Farbe, damit sie sich auch ohne Farbsehen unterscheiden
    if (!leer && r.height > r.width * 1.1) malText(c, Offset(r.center.dx, r.bottom - r.height * 0.15), const ['R', 'B', 'G', 'N'][f], r.shortestSide * 0.24, Colors.white70);
  }

  void _male(Canvas c, Size z) {
    // Je Farbe zwei Reihen: oben 11 bis 20, unten 10 bis 1
    final u = z.width / 10, h = math.min(u * 1.25, (z.height - 24) / 8);
    final oben = (z.height - h * 8 - 24) / 2;
    for (var f = 0; f < 4; f++) {
      final y = oben + f * (h * 2 + 8);
      for (var i = 0; i < 10; i++) {
        for (final (r, n) in [(0, 11 + i), (1, 10 - i)]) {
          final da = _g.hoch[f] > 0 && n >= _g.tief[f] && n <= _g.hoch[f];
          _karte(c, Rect.fromLTWH(i * u, y + r * h, u, h).deflate(1.5), f, n, leer: !da);
        }
      }
      if (_g.hoch[f] == 0) {
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, y, u, h).deflate(1.5), const Radius.circular(5)), Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = elfFarben[f]);
      }
    }
  }
}
