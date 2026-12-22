import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/sfx.dart';
import '../../ui/guide.dart';
import '../../ui/widgets.dart';
import '../cards/hand_eval.dart';
import '../cards/playing_card.dart';
import '../extra/kit.dart';
import 'tisch_engine.dart';

const _pause = Duration(milliseconds: 450);

double _kw(BoxConstraints box, int n, {double max = 110}) => math.min(max, math.min((box.maxWidth - 40) / n - 6, box.maxHeight * 0.24)).clamp(34.0, max);

// ================================================================ Karten-Krieg

class KriegScreen extends StatefulWidget {
  const KriegScreen({super.key, this.seed});
  final int? seed;
  @override
  State<KriegScreen> createState() => _KriegState();
}

class _KriegState extends State<KriegScreen> with BankSpiel {
  @override
  int? get startwert => widget.seed;
  List<PlayingCard> _deck = [];
  final List<PlayingCard> _ich = [], _bank = [];
  bool _gleich = false;
  int _einsatz = 0;

  PlayingCard _zieh() {
    if (_deck.length < 60) _deck = shuffledDeck(rng, decks: 6);
    return _deck.removeLast();
  }

  void _start() {
    if (!setze(bet)) return;
    app.sfx.play(Sound.card);
    _einsatz = bet;
    _ich
      ..clear()
      ..add(_zieh());
    _bank
      ..clear()
      ..add(_zieh());
    final a = _ich.first.rank, b = _bank.first.rank;
    if (a == b) {
      setState(() {
        _gleich = true;
        big = false;
        msg = 'Gleichstand! Krieg oder Rückzug?';
      });
    } else {
      abrechnen(a > b ? 2 * _einsatz : 0, _einsatz, a > b ? 'Deine Karte sticht.' : 'Die Bank sticht.');
    }
  }

  void _rueckzug() {
    _gleich = false;
    abrechnen(_einsatz ~/ 2, _einsatz, 'Rückzug, die Hälfte ist weg.');
  }

  void _krieg() {
    if (!setze(_einsatz)) return;
    app.sfx.play(Sound.card);
    for (var i = 0; i < 3; i++) {
      _zieh();
    }
    _ich.add(_zieh());
    _bank.add(_zieh());
    _gleich = false;
    final win = _ich.last.rank >= _bank.last.rank;
    abrechnen(win ? 3 * _einsatz : 0, 2 * _einsatz, win ? 'Krieg gewonnen!' : 'Krieg verloren.');
  }

  @override
  Widget build(BuildContext context) => TischSeite(
        title: 'Karten-Krieg',
        guide: const GameGuide('Karten-Krieg', [
          GuideSection('So geht es', 'Du und die Bank bekommen je eine Karte. Die höhere gewinnt, Ass ist am höchsten, die Farbe ist egal. Ein Sieg zahlt 1 zu 1.'),
          GuideSection('Gleichstand', 'Bei gleichen Karten ziehst du dich zurück und verlierst die Hälfte, oder du ziehst in den Krieg: Du setzt noch einmal '
              'denselben Betrag, drei Karten werden weggelegt, dann bekommt jeder eine neue. Ist deine mindestens so hoch wie die der Bank, gewinnst du '
              'einen Einsatz und bekommst beide zurück. Sonst sind beide weg.'),
          GuideSection('Karten und Vorteil', 'Gespielt wird mit sechs Decks. Wer immer in den Krieg zieht, gibt der Bank etwa 2,9 % vom Einsatz.'),
        ]),
        message: msg.isEmpty ? 'Höchste Karte gewinnt' : msg,
        big: big,
        table: (context, box) {
          final w = _kw(box, 4);
          Widget seite(String n, List<PlayingCard> k) => kartenPlatz(context, n, [
                if (k.isEmpty) PlayingCardView(width: w),
                for (final (i, c) in k.indexed) DealIn(key: ValueKey('$n$i$c${_deck.length}'), child: PlayingCardView(width: w, card: c)),
              ]);
          return Wrap(alignment: WrapAlignment.center, spacing: 36, runSpacing: 10, children: [seite('Bank', _bank), seite('Du', _ich)]);
        },
        controls: _gleich
            ? [
                ActionButton(primary: true, label: 'Krieg: noch ${formatCoins(_einsatz)}', onPressed: wallet.canAfford(_einsatz) ? _krieg : null),
                ActionButton(label: 'Rückzug', onPressed: _rueckzug),
              ]
            : [einsatzWahl(), ActionButton(primary: true, label: 'Karten geben', onPressed: wallet.canAfford(bet) ? _start : null)],
      );
}

// ================================================================ Red Dog

class RedDogScreen extends StatefulWidget {
  const RedDogScreen({super.key, this.seed});
  final int? seed;
  @override
  State<RedDogScreen> createState() => _RedDogState();
}

class _RedDogState extends State<RedDogScreen> with BankSpiel {
  @override
  int? get startwert => widget.seed;
  List<PlayingCard> _deck = [];
  PlayingCard? _a, _b, _c;
  bool _frage = false;
  int _einsatz = 0;

  PlayingCard _zieh() {
    if (_deck.length < 60) _deck = shuffledDeck(rng, decks: 6);
    return _deck.removeLast();
  }

  void _start() {
    if (!setze(bet)) return;
    app.sfx.play(Sound.card);
    _einsatz = bet;
    _a = _zieh();
    _b = _zieh();
    _c = null;
    final d = redDogAbstand(_a!.rank, _b!.rank);
    if (d == 0) {
      abrechnen(_einsatz, _einsatz, 'Nachbarn, nichts passt dazwischen.');
    } else if (d < 0) {
      _c = _zieh();
      final drei = _c!.rank == _a!.rank;
      abrechnen(drei ? 12 * _einsatz : _einsatz, _einsatz, drei ? 'Drei Gleiche, 11 zu 1!' : 'Ein Paar, die dritte passt nicht.');
    } else {
      setState(() {
        _frage = true;
        big = false;
        msg = '$d ${d == 1 ? 'Rang' : 'Ränge'} dazwischen, zahlt ${redDogQuote(d)} zu 1. Verdoppeln?';
      });
    }
  }

  void _weiter(bool mehr) {
    if (mehr && !setze(_einsatz)) return;
    final s = mehr ? 2 * _einsatz : _einsatz;
    app.sfx.play(Sound.card);
    _c = _zieh();
    _frage = false;
    final win = redDogTrifft(_a!.rank, _b!.rank, _c!.rank);
    abrechnen(win ? s * (1 + redDogQuote(redDogAbstand(_a!.rank, _b!.rank))) : 0, s, win ? 'Passt dazwischen!' : 'Daneben.');
  }

  @override
  Widget build(BuildContext context) => TischSeite(
        title: 'Red Dog',
        guide: const GameGuide('Red Dog', [
          GuideSection('So geht es', 'Zwei Karten werden aufgedeckt. Du wettest, dass die dritte im Rang genau dazwischen liegt. Vorher darfst du deinen Einsatz verdoppeln.'),
          GuideSection('Quoten', 'Liegt ein Rang dazwischen, gibt es 5 zu 1, bei zwei 4 zu 1, bei drei 2 zu 1, ab vier 1 zu 1.'),
          GuideSection('Sonderfälle', 'Direkte Nachbarn: Einsatz zurück. Ein Paar: Die dritte Karte wird gleich gezogen; drei Gleiche zahlen 11 zu 1, sonst Einsatz zurück.'),
          GuideSection('Tipp', 'Verdoppeln lohnt sich ab sieben Rängen dazwischen. Dann gewinnst du öfter, als du verlierst.'),
        ]),
        message: msg.isEmpty ? 'Liegt die dritte dazwischen?' : msg,
        big: big,
        table: (context, box) {
          final w = _kw(box, 3, max: 130);
          return kartenPlatz(context, 'Die dritte Karte kommt in die Mitte', [
            for (final (i, c) in [_a, _c, _b].indexed) DealIn(key: ValueKey('$i$c${_deck.length}'), child: PlayingCardView(width: w, card: c, highlighted: i == 1 && c != null && big)),
          ]);
        },
        controls: _frage
            ? [
                ActionButton(primary: true, label: 'Weiter', onPressed: () => _weiter(false)),
                ActionButton(label: 'Verdoppeln: +${formatCoins(_einsatz)}', onPressed: wallet.canAfford(_einsatz) ? () => _weiter(true) : null),
              ]
            : [einsatzWahl(), ActionButton(primary: true, label: 'Karten geben', onPressed: wallet.canAfford(bet) ? _start : null)],
      );
}

// ================================================================ Drache und Tiger

class DracheTigerScreen extends StatefulWidget {
  const DracheTigerScreen({super.key, this.seed});
  final int? seed;
  @override
  State<DracheTigerScreen> createState() => _DracheTigerState();
}

class _DracheTigerState extends State<DracheTigerScreen> with BankSpiel {
  @override
  int? get startwert => widget.seed;
  List<PlayingCard> _deck = [];
  PlayingCard? _d, _t;
  int _wahl = 0;
  final List<int> _verlauf = [];

  void _start() {
    if (!setze(bet)) return;
    if (_deck.length < 60) _deck = shuffledDeck(rng, decks: 8);
    app.sfx.play(Sound.card);
    _d = _deck.removeLast();
    _t = _deck.removeLast();
    // Ass ist hier die niedrigste Karte
    int r(PlayingCard c) => c.rank == 14 ? 1 : c.rank;
    final sieger = r(_d!) > r(_t!) ? 0 : (r(_t!) > r(_d!) ? 1 : 2);
    _verlauf.add(sieger);
    if (_verlauf.length > 18) _verlauf.removeAt(0);
    final credit = sieger == _wahl ? (sieger == 2 ? 12 * bet : 2 * bet) : (sieger == 2 ? bet ~/ 2 : 0);
    abrechnen(credit, bet, ['Der Drache gewinnt.', 'Der Tiger gewinnt.', 'Unentschieden!'][sieger]);
  }

  static const _farben = [Color(0xFFC62828), Color(0xFFEF6C00), Color(0xFF2E7D32)];

  @override
  Widget build(BuildContext context) => TischSeite(
        title: 'Drache und Tiger',
        guide: const GameGuide('Drache und Tiger', [
          GuideSection('So geht es', 'Drache und Tiger bekommen je eine Karte, die höhere gewinnt. Hier ist das Ass die niedrigste Karte, der König die höchste. Du setzt auf Drache, Tiger oder Unentschieden.'),
          GuideSection('Quoten', 'Drache und Tiger zahlen 1 zu 1. Bei Unentschieden bekommst du die Hälfte zurück. Die Wette auf Unentschieden zahlt 11 zu 1.'),
          GuideSection('Vorteil der Bank', 'Rund 3,7 % bei Drache und Tiger, gut 10 % bei Unentschieden. Gespielt wird mit acht Decks. Die Punkte zeigen die letzten Runden, sie sagen nichts über die nächste.'),
        ]),
        message: msg.isEmpty ? 'Worauf setzt du?' : msg,
        big: big,
        table: (context, box) {
          final w = _kw(box, 3, max: 130);
          return Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              kartenPlatz(context, 'Drache', [DealIn(key: ValueKey('d${_deck.length}'), child: PlayingCardView(width: w, card: _d))]),
              const SizedBox(width: 30),
              kartenPlatz(context, 'Tiger', [DealIn(key: ValueKey('t${_deck.length}'), child: PlayingCardView(width: w, card: _t))]),
            ]),
            const SizedBox(height: 10),
            SizedBox(
              height: 14,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (final v in _verlauf)
                  Container(width: 12, height: 12, margin: const EdgeInsets.symmetric(horizontal: 2), decoration: BoxDecoration(color: _farben[v], shape: BoxShape.circle, border: Border.all(color: Colors.white70))),
              ]),
            ),
          ]);
        },
        controls: [
          Wrap(spacing: 8, runSpacing: 6, alignment: WrapAlignment.center, children: [
            for (final (i, n) in ['Drache 1:1', 'Tiger 1:1', 'Unentschieden 11:1'].indexed)
              ChoiceChip(label: Text(n), selected: _wahl == i, onSelected: (_) => setState(() => _wahl = i)),
          ]),
          einsatzWahl(),
          ActionButton(primary: true, label: 'Karten geben', onPressed: wallet.canAfford(bet) ? _start : null),
        ],
      );
}

// ================================================================ Lass es laufen

class LaufenScreen extends StatefulWidget {
  const LaufenScreen({super.key, this.seed});
  final int? seed;
  @override
  State<LaufenScreen> createState() => _LaufenState();
}

class _LaufenState extends State<LaufenScreen> with BankSpiel {
  @override
  int? get startwert => widget.seed;
  List<PlayingCard> _k = [];
  int _offen = 0; // aufgedeckte Gemeinschaftskarten
  int _phase = 0; // 0 Einsatz, 1 nach drei, 2 nach vier Karten
  int _einsaetze = 3;
  int _wert = 0;

  void _start() {
    if (!setze(3 * bet)) return;
    app.sfx.play(Sound.card);
    setState(() {
      _wert = bet;
      _k = shuffledDeck(rng).take(5).toList();
      _phase = 1;
      _offen = 0;
      _einsaetze = 3;
      big = false;
      msg = 'Ersten Einsatz zurücknehmen oder laufen lassen?';
    });
  }

  void _weiter(bool zurueck) {
    if (zurueck) {
      wallet.credit(_wert);
      _einsaetze--;
    }
    app.sfx.play(Sound.card);
    _offen++;
    if (_phase == 1) {
      setState(() {
        _phase = 2;
        msg = 'Zweiten Einsatz zurücknehmen oder laufen lassen?';
      });
      return;
    }
    _phase = 0;
    final v = evaluateFive(_k);
    final q = laufenQuote(v);
    final s = _einsaetze * _wert;
    abrechnen(q > 0 ? s * (1 + q) : 0, s, q > 0 ? '${handNamen[v.category]}, $q zu 1!' : '${handNamen[v.category]}, das reicht nicht.');
  }

  @override
  Widget build(BuildContext context) => TischSeite(
        title: 'Lass es laufen',
        minStake: 30,
        guide: const GameGuide('Lass es laufen', [
          GuideSection('So geht es', 'Du setzt dreimal denselben Betrag und bekommst drei Karten. Zwei weitere liegen verdeckt in der Mitte und gehören zu deiner Hand. Du spielst nicht gegen die Bank, nur deine Fünf-Karten-Hand zählt.'),
          GuideSection('Zurücknehmen', 'Nach deinen drei Karten darfst du einen Einsatz zurücknehmen, nach der ersten Gemeinschaftskarte noch einen. Der letzte bleibt immer liegen.'),
          GuideSection('Quoten je Einsatz', 'Paar ab Zehn 1, Zwei Paare 2, Drilling 3, Straße 5, Flush 8, Full House 11, Vierling 50, Straight Flush 200, Royal Flush 1.000, jeweils zu 1.'),
          GuideSection('Tipp', 'Laufen lassen, wenn du schon gewonnen hast (Paar ab Zehn oder besser) oder drei beziehungsweise vier Karten zu Flush mit Straße. Sonst zurücknehmen.'),
        ]),
        message: msg.isEmpty ? 'Drei Einsätze, zwei darfst du zurückholen' : msg,
        big: big,
        table: (context, box) {
          final w = _kw(box, 5);
          return Column(mainAxisSize: MainAxisSize.min, children: [
            kartenPlatz(context, 'Mitte', [
              for (var i = 0; i < 2; i++) DealIn(key: ValueKey('m$i${_offen > i}'), child: PlayingCardView(width: w, card: _k.isNotEmpty && _offen > i ? _k[3 + i] : null)),
            ]),
            const SizedBox(height: 8),
            kartenPlatz(context, 'Deine Karten', [
              for (var i = 0; i < 3; i++) DealIn(key: ValueKey('h$i${_k.hashCode}'), child: PlayingCardView(width: w, card: _k.isEmpty ? null : _k[i])),
            ]),
            const SizedBox(height: 8),
            Row(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < 3; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Opacity(opacity: _phase == 0 || i < _einsaetze ? 1 : 0.2, child: BetChip(value: _phase == 0 ? bet : _wert, size: 38)),
                ),
            ]),
          ]);
        },
        controls: _phase > 0
            ? [
                ActionButton(primary: true, label: 'Laufen lassen', onPressed: () => _weiter(false)),
                ActionButton(label: 'Zurücknehmen: +${formatCoins(_wert)}', onPressed: () => _weiter(true)),
              ]
            : [einsatzWahl(), ActionButton(primary: true, label: 'Setzen: 3 × ${formatCoins(bet)}', onPressed: wallet.canAfford(3 * bet) ? _start : null)],
      );
}

// ================================================================ Pai Gow Poker

class PaiGowScreen extends StatefulWidget {
  const PaiGowScreen({super.key, this.seed});
  final int? seed;
  @override
  State<PaiGowScreen> createState() => _PaiGowState();
}

class _PaiGowState extends State<PaiGowScreen> with BankSpiel {
  @override
  int? get startwert => widget.seed;
  List<PlayingCard> _ich = [], _bank = [];
  final Set<int> _wahl = {};
  bool _teilen = false;
  bool _offen = false;
  List<int> _bankWahl = const [0, 1];
  int _einsatz = 0;

  static int _ord(PlayingCard a, PlayingCard b) => (b.rank == 0 ? 15 : b.rank).compareTo(a.rank == 0 ? 15 : a.rank);

  void _start() {
    if (!setze(bet)) return;
    _einsatz = bet;
    final d = paiGowDeck(rng);
    app.sfx.play(Sound.card);
    setState(() {
      _ich = d.sublist(0, 7)..sort(_ord);
      _bank = d.sublist(7, 14)..sort(_ord);
      _wahl.clear();
      _teilen = true;
      _offen = false;
      big = false;
      msg = 'Tippe zwei Karten für die kleine Hand an';
    });
  }

  List<PlayingCard> _teil(List<PlayingCard> k, Iterable<int> w, bool klein) => [for (var i = 0; i < 7; i++) if (w.contains(i) == klein) k[i]];

  void _fertig() {
    final five = _teil(_ich, _wahl, false), two = _teil(_ich, _wahl, true);
    if (!paiGowGueltig(five, two)) {
      setState(() => msg = 'Die Fünferhand muss stärker sein als die Zweierhand');
      return;
    }
    _bankWahl = paiGowTeilen(_bank);
    _teilen = false;
    _offen = true;
    final e = paiGowErgebnis(five, two, _teil(_bank, _bankWahl, false), _teil(_bank, _bankWahl, true));
    final name = handNamen[paiGowHoch(five).category];
    abrechnen(e > 0 ? 2 * _einsatz - (_einsatz / 20).ceil() : (e == 0 ? _einsatz : 0), _einsatz,
        e > 0 ? '$name, beide Hände gewonnen!' : (e == 0 ? 'Eine Hand gewonnen, eine verloren.' : 'Beide Hände verloren.'));
  }

  Widget _karte(double w, PlayingCard? c, {bool hell = false}) => c == paiGowJoker
      ? Stack(alignment: Alignment.center, children: [
          PlayingCardView(width: w, card: const PlayingCard(14, Suit.spades), highlighted: hell),
          Positioned.fill(
            child: Container(
              margin: const EdgeInsets.all(2),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: const Color(0xFFFFF8E7), borderRadius: BorderRadius.circular(w * 0.09)),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.auto_awesome, size: w * 0.5, color: const Color(0xFF7B1FA2)),
                FittedBox(child: Text('Joker', style: TextStyle(color: const Color(0xFF7B1FA2), fontSize: w * 0.26, fontWeight: FontWeight.w800))),
              ]),
            ),
          ),
        ])
      : PlayingCardView(width: w, card: c, highlighted: hell);

  @override
  Widget build(BuildContext context) => TischSeite(
        title: 'Pai Gow Poker',
        guide: const GameGuide('Pai Gow Poker', [
          GuideSection('So geht es', 'Du bekommst sieben Karten und teilst sie in eine Fünferhand und eine kleine Zweierhand. Die Bank tut dasselbe. Du gewinnst nur, wenn beide Hände besser sind.'),
          GuideSection('Teilen', 'Tippe zwei Karten für die kleine Hand an, der Rest ist die Fünferhand. Sie muss mindestens so stark sein wie die kleine. In der kleinen Hand zählen nur Paar oder hohe Karten. „Vorschlag“ teilt so, wie es die Bank tun würde.'),
          GuideSection('Joker', 'Im Spiel ist ein Joker. Er zählt als Ass oder füllt eine Straße, einen Flush oder Straight Flush.'),
          GuideSection('Abrechnung', 'Beide gewonnen: 1 zu 1, davon gehen 5 % an die Bank. Eine gewonnen, eine verloren: Einsatz zurück. Bei exakt gleichen Händen zählt die Hand für die Bank. Viele Runden enden unentschieden, darum halten die Münzen hier lange.'),
        ]),
        message: msg.isEmpty ? 'Sieben Karten, zwei Hände' : msg,
        big: big,
        table: (context, box) {
          final w = math.min(_kw(box, 7, max: 92), box.maxHeight * 0.16).clamp(32.0, 92.0);
          final bw = _bankWahl;
          return Column(mainAxisSize: MainAxisSize.min, children: [
            kartenPlatz(context, _offen ? 'Bank: ${handNamen[paiGowHoch(_teil(_bank, bw, false)).category]}' : 'Bank', [
              for (var i = 0; i < 7; i++)
                Padding(padding: EdgeInsets.only(top: _offen && !bw.contains(i) ? 14 : 0, bottom: _offen && bw.contains(i) ? 14 : 0), child: _karte(w, _offen ? _bank[i] : null, hell: _offen && bw.contains(i))),
            ]),
            const SizedBox(height: 10),
            kartenPlatz(
                context,
                _ich.isEmpty
                    ? 'Du'
                    : _wahl.length == 2
                        ? 'Du: ${handNamen[paiGowHoch(_teil(_ich, _wahl, false)).category]}, oben die kleine Hand'
                        : 'Du: ${_wahl.length} von 2 gewählt',
                [
                  for (var i = 0; i < 7; i++)
                    GestureDetector(
                      onTap: !_teilen
                          ? null
                          : () => setState(() {
                                if (!_wahl.remove(i) && _wahl.length < 2) _wahl.add(i);
                                app.sfx.play(Sound.tick);
                              }),
                      child: Padding(
                        padding: EdgeInsets.only(top: _wahl.contains(i) ? 0 : 14, bottom: _wahl.contains(i) ? 14 : 0),
                        child: _karte(w, _ich.isEmpty ? null : _ich[i], hell: _wahl.contains(i)),
                      ),
                    ),
                ]),
          ]);
        },
        controls: _teilen
            ? [
                ActionButton(primary: true, label: 'Hände setzen', onPressed: _wahl.length == 2 ? _fertig : null),
                ActionButton(
                    label: 'Vorschlag',
                    onPressed: () => setState(() => _wahl
                      ..clear()
                      ..addAll(paiGowTeilen(_ich)))),
              ]
            : [einsatzWahl(), ActionButton(primary: true, label: 'Karten geben', onPressed: wallet.canAfford(bet) ? _start : null)],
      );
}

// ================================================================ Lotto 6 aus 49

class LottoScreen extends StatefulWidget {
  const LottoScreen({super.key, this.seed});
  final int? seed;
  @override
  State<LottoScreen> createState() => _LottoState();
}

class _LottoState extends State<LottoScreen> with BankSpiel, SingleTickerProviderStateMixin {
  @override
  int? get startwert => widget.seed;
  final Set<int> _tipp = {};
  int _superzahl = 0;
  List<int> _ziehung = [];
  int _sz = -1;
  int _sichtbar = 0;
  bool _laeuft = false;
  int _token = 0;
  late final AnimationController _dreh = AnimationController(vsync: this, duration: const Duration(seconds: 2));

  @override
  void dispose() {
    _token++;
    if (_laeuft) _auszahlen(still: true);
    _dreh.dispose();
    super.dispose();
  }

  void _zufall() => setState(() {
        _tipp
          ..clear()
          ..addAll(([for (var i = 1; i <= 49; i++) i]..shuffle(rng)).take(6));
        _superzahl = rng.nextInt(10);
        app.sfx.play(Sound.tick);
      });

  int _auszahlen({bool still = false}) {
    final k = lottoKlasse(_ziehung.where(_tipp.contains).length, _sz == _superzahl);
    final credit = (k?.faktor ?? 0) * bet;
    if (still && credit > 0) wallet.credit(credit);
    return credit;
  }

  Future<void> _ziehen() async {
    if (!setze(bet)) return;
    final token = ++_token;
    setState(() {
      _ziehung = ([for (var i = 1; i <= 49; i++) i]..shuffle(rng)).take(6).toList();
      _sz = rng.nextInt(10);
      _sichtbar = 0;
      _laeuft = true;
      big = false;
      msg = 'Die Kugeln rollen …';
    });
    _dreh.repeat();
    for (var i = 1; i <= 7; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 750));
      if (!mounted || token != _token) return;
      app.sfx.play(Sound.ball);
      setState(() => _sichtbar = i);
    }
    await Future<void>.delayed(_pause);
    if (!mounted || token != _token) return;
    _dreh.stop();
    _laeuft = false;
    final n = _ziehung.where(_tipp.contains).length;
    final k = lottoKlasse(n, _sz == _superzahl);
    abrechnen(_auszahlen(), bet, k == null ? '$n Richtige${_sz == _superzahl ? ' + Superzahl' : ''}.' : '${k.name}!');
  }

  @override
  Widget build(BuildContext context) => TischSeite(
        title: 'Lotto 6 aus 49',
        guide: GameGuide('Lotto 6 aus 49', [
          const GuideSection('So geht es', 'Kreuze sechs Zahlen von 1 bis 49 an und wähle eine Superzahl von 0 bis 9. Dann werden sechs Kugeln und die Superzahl gezogen. Alle Kugeln haben jedes Mal dieselbe Chance.'),
          GuideSection('Gewinnklassen', [for (final k in lottoKlassen) '${k.name}: ${formatCoins(k.faktor)}-fach (1 zu ${formatCoins((1 / lottoChance(k)).round())})'].join(', ')),
          const GuideSection('Quote', 'Die Chancen sind die echten von 6 aus 49. Weil hier feste Faktoren gelten, kommen im Schnitt rund 70 % der Einsätze zurück, der größte Teil davon in sehr seltenen Treffern.'),
        ]),
        message: msg.isEmpty ? 'Noch ${6 - _tipp.length} Zahlen ankreuzen' : msg,
        big: big,
        background: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF7A1F12), Color(0xFF3A0D08)])),
        table: (context, box) {
          final breit = box.maxWidth > 640;
          final feld = math.min(breit ? (box.maxWidth - 40) / 2 : box.maxWidth - 16, breit ? box.maxHeight * 0.72 : box.maxHeight * 0.44).clamp(180.0, 420.0);
          final schein = SizedBox(
            width: feld,
            child: Container(
              decoration: BoxDecoration(color: const Color(0xFFFFF8E7), borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.all(6),
              child: GridView.count(
                crossAxisCount: 7,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (var z = 1; z <= 49; z++)
                    GestureDetector(
                      onTap: _laeuft
                          ? null
                          : () => setState(() {
                                if (!_tipp.remove(z) && _tipp.length < 6) _tipp.add(z);
                                msg = '';
                                app.sfx.play(Sound.tick);
                              }),
                      child: Container(
                        margin: const EdgeInsets.all(1.5),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _ziehung.take(_sichtbar).contains(z) ? const Color(0xFFFFD54F) : Colors.white,
                          border: Border.all(color: const Color(0xFFC62828), width: _tipp.contains(z) ? 2.5 : 1),
                        ),
                        child: Stack(alignment: Alignment.center, children: [
                          Text('$z', style: const TextStyle(color: Color(0xFFC62828), fontWeight: FontWeight.w700, fontSize: 14)),
                          if (_tipp.contains(z)) const FittedBox(child: Icon(Icons.close, color: Color(0xFF1A237E), size: 40)),
                        ]),
                      ),
                    ),
                ],
              ),
            ),
          );
          final trommel = SizedBox(
            width: feld,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(
                height: breit ? feld * 0.62 : math.min(110, box.maxHeight * 0.17),
                child: AnimatedBuilder(animation: _dreh, builder: (_, __) => CustomPaint(size: Size.infinite, painter: ArtPaint((c, s) => _trommel(c, s, _dreh.value, _laeuft)))),
              ),
              const SizedBox(height: 6),
              FittedBox(
                child: Row(children: [
                  for (var i = 0; i < 7; i++)
                    Container(
                      width: 40,
                      height: 40,
                      margin: EdgeInsets.only(left: i == 6 ? 16 : 4),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i >= _sichtbar ? Colors.black26 : (i == 6 ? const Color(0xFFFFB300) : Colors.white),
                        border: Border.all(color: Colors.white70, width: 2),
                      ),
                      child: i >= _sichtbar ? null : Text('${i == 6 ? _sz : _ziehung[i]}', style: const TextStyle(color: Color(0xFF241410), fontWeight: FontWeight.w800, fontSize: 18)),
                    ),
                ]),
              ),
            ]),
          );
          return breit
              ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [schein, const SizedBox(width: 16), trommel])
              : Column(mainAxisSize: MainAxisSize.min, children: [trommel, const SizedBox(height: 8), schein]);
        },
        controls: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text('Superzahl', style: tischText(context, 16)),
            IconButton(tooltip: 'Superzahl kleiner', color: Colors.white, icon: const Icon(Icons.remove_circle_outline), onPressed: _laeuft ? null : () => setState(() => _superzahl = (_superzahl + 9) % 10)),
            Text('$_superzahl', style: tischText(context, 22)),
            IconButton(tooltip: 'Superzahl größer', color: Colors.white, icon: const Icon(Icons.add_circle_outline), onPressed: _laeuft ? null : () => setState(() => _superzahl = (_superzahl + 1) % 10)),
          ]),
          einsatzWahl(enabled: !_laeuft),
          ActionButton(label: 'Zufallstipp', onPressed: _laeuft ? null : _zufall),
          ActionButton(primary: true, label: 'Tipp abgeben: ${formatCoins(bet)}', onPressed: _laeuft || _tipp.length < 6 || !wallet.canAfford(bet) ? null : _ziehen),
        ],
      );

  void _trommel(Canvas canvas, Size s, double t, bool an) {
    final r = s.shortestSide * 0.47;
    final c = s.center(Offset.zero);
    canvas.drawCircle(c, r, Paint()..color = const Color(0x33FFFFFF));
    final k = math.Random(3);
    for (var i = 0; i < 28; i++) {
      final a = k.nextDouble() * 2 * math.pi, d = math.sqrt(k.nextDouble()) * r * 0.8, sp = 1 + k.nextInt(3);
      final p = an
          ? c + Offset(math.cos(a + sp * t * 2 * math.pi) * d, math.sin(a + sp * t * 2 * math.pi) * d)
          : c + Offset((k.nextDouble() - 0.5) * r * 1.2, r * (0.35 + 0.4 * k.nextDouble()));
      canvas.drawCircle(p, r * 0.13, Paint()..color = const Color(0xFFFFF8E7));
      canvas.drawCircle(p, r * 0.13, Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0x88241410));
    }
    canvas.drawCircle(c, r, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0xCCFFFFFF));
  }
}

// ================================================================ Kugelbrett (Plinko)

class PlinkoScreen extends StatefulWidget {
  const PlinkoScreen({super.key, this.seed});
  final int? seed;
  @override
  State<PlinkoScreen> createState() => _PlinkoState();
}

class _Kugel {
  _Kugel(this.weg, this.gewinn, this.einsatz);

  /// Je Reihe 0 (links) oder 1 (rechts).
  final List<int> weg;
  final int gewinn;
  final int einsatz;
  double t = 0;
  int get fach => weg.fold(0, (a, b) => a + b);
}

class _PlinkoState extends State<PlinkoScreen> with BankSpiel, SingleTickerProviderStateMixin {
  @override
  int? get startwert => widget.seed;
  String _stufe = 'Normal';
  final List<_Kugel> _kugeln = [];
  int _letztes = -1;
  late final AnimationController _uhr = AnimationController(vsync: this, duration: const Duration(days: 1))..addListener(_tick);
  Duration _last = Duration.zero;

  void _tick() {
    final now = _uhr.lastElapsedDuration ?? Duration.zero;
    final dt = math.min(0.05, (now - _last).inMicroseconds / 1e6);
    _last = now;
    final fertig = <_Kugel>[];
    for (final k in _kugeln) {
      final vor = k.t.floor();
      k.t += dt * 6;
      if (k.t.floor() != vor && k.t < plinkoReihen) app.sfx.play(Sound.tick);
      if (k.t >= plinkoReihen + 0.6) fertig.add(k);
    }
    for (final k in fertig) {
      _kugeln.remove(k);
      _letztes = k.fach;
      abrechnen(k.gewinn, k.einsatz, 'Fach ${(k.gewinn / k.einsatz).toStringAsFixed(1).replaceAll('.', ',')}×:');
    }
    if (_kugeln.isEmpty) _uhr.stop();
    if (mounted) setState(() {});
  }

  void _los() {
    if (_kugeln.length >= 12 || !setze(bet)) return;
    app.sfx.play(Sound.ball);
    final weg = [for (var i = 0; i < plinkoReihen; i++) rng.nextInt(2)];
    _kugeln.add(_Kugel(weg, plinkoAuszahlung(bet, _stufe, weg.fold(0, (a, b) => a + b)), bet));
    if (!_uhr.isAnimating) {
      _last = Duration.zero;
      _uhr.forward(from: 0);
    }
    setState(() {});
  }

  @override
  void dispose() {
    for (final k in _kugeln) {
      if (k.gewinn > 0) wallet.credit(k.gewinn);
    }
    _uhr.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TischSeite(
        title: 'Kugelbrett',
        guide: GameGuide('Kugelbrett', [
          const GuideSection('So geht es', 'Lass eine Kugel oben ins Nagelbrett fallen. An jedem der zwölf Nägel springt sie mit gleicher Chance nach links oder rechts. Unten landet sie in einem Fach, das deinen Einsatz vervielfacht. Du kannst bis zu zwölf Kugeln gleichzeitig fallen lassen.'),
          const GuideSection('Drei Stufen', 'Ruhig zahlt oft kleine Beträge, Wild selten sehr viel: außen bis zum 170-fachen. Die Stufe gilt für die Kugeln, die du danach fallen lässt.'),
          GuideSection('Quote', [for (final s in plinkoStufen.keys) '$s ${(plinkoQuote(s) * 100).toStringAsFixed(1).replaceAll('.', ',')} %'].join(', ')),
        ]),
        message: msg.isEmpty ? 'Lass die Kugeln fallen' : msg,
        big: big,
        background: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A1446), Color(0xFF0B0720)])),
        table: (context, box) {
          final s = passend(box.maxWidth - 16, math.max(220, box.maxHeight - 210), 0.95);
          return CustomPaint(size: s, painter: ArtPaint(_brett));
        },
        controls: [
          Wrap(spacing: 8, children: [
            for (final s in plinkoStufen.keys) ChoiceChip(label: Text(s), selected: _stufe == s, onSelected: (_) => setState(() => _stufe = s)),
          ]),
          einsatzWahl(),
          ActionButton(primary: true, label: 'Kugel fallen lassen', onPressed: wallet.canAfford(bet) ? _los : null),
        ],
      );

  void _brett(Canvas canvas, Size s) {
    const n = plinkoReihen;
    final dx = s.width / (n + 1), dy = s.height * 0.86 / (n + 1);
    Offset nagel(int reihe, int i) => Offset(s.width / 2 + (i - reihe / 2) * dx, dy * (reihe + 0.8));
    for (var r = 0; r < n; r++) {
      for (var i = 0; i <= r; i++) {
        canvas.drawCircle(nagel(r, i), dx * 0.09, Paint()..color = const Color(0xFFE1BEE7));
      }
    }
    for (var f = 0; f <= n; f++) {
      final m = plinkoStufen[_stufe]![(f - n ~/ 2).abs()] / 100;
      final r = Rect.fromLTWH(f * dx, s.height * 0.92, dx, s.height * 0.08).deflate(1.5);
      final heiss = (f - n / 2).abs() / (n / 2);
      canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(4)),
          Paint()..color = f == _letztes ? const Color(0xFFFFFFFF) : Color.lerp(const Color(0xFF7E57C2), const Color(0xFFFF7043), heiss)!);
      final tp = TextPainter(
        text: TextSpan(text: m == m.roundToDouble() ? '${m.round()}' : m.toStringAsFixed(1).replaceAll('.', ','), style: TextStyle(color: f == _letztes ? Colors.black : Colors.white, fontSize: math.min(dx * 0.44, 16), fontWeight: FontWeight.w800)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, r.center - Offset(tp.width / 2, tp.height / 2));
    }
    for (final k in _kugeln) {
      final i = math.min(k.t.floor(), n);
      final u = (k.t - i).clamp(0.0, 1.0);
      var rechts = 0;
      for (var j = 0; j < i; j++) {
        rechts += k.weg[j];
      }
      final Offset p;
      if (i >= n) {
        p = Offset((rechts + 0.5) * dx, nagel(n - 1, 0).dy + dy + (s.height * 0.95 - nagel(n - 1, 0).dy - dy) * u);
      } else {
        // Vom Nagel dieser Reihe im Bogen zum nächsten
        final a = nagel(i, rechts);
        final zx = s.width / 2 + (rechts + k.weg[i] - (i + 1) / 2) * dx;
        p = Offset(a.dx + (zx - a.dx) * u, a.dy - dx * 0.22 + dy * (u * u * 1.5 - 0.5 * u));
      }
      canvas.drawCircle(p + const Offset(1.5, 2), dx * 0.2, Paint()..color = Colors.black45);
      canvas.drawCircle(p, dx * 0.2, Paint()..shader = const RadialGradient(center: Alignment(-0.4, -0.4), colors: [Color(0xFFFFF59D), Color(0xFFF57F17)]).createShader(Rect.fromCircle(center: p, radius: dx * 0.2)));
    }
  }
}
