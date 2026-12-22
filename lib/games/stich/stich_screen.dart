import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../cards/card_widgets.dart';
import '../cards/playing_card.dart';
import '../extra/kit.dart';
import 'stich_engine.dart';

/// Beschreibung eines Stichspiels für den gemeinsamen Bildschirm.
class StichRegeln {
  const StichRegeln({required this.titel, required this.guide, required this.neu, required this.hintergrund, this.ziel});
  final String titel;
  final GameGuide guide;
  final StichSpiel Function(math.Random rng, int geber) neu;
  final List<Color> hintergrund;

  /// Watten: so viele Punkte braucht ein Team. Sonst wird endlos weitergezählt.
  final int? ziel;

}

const _namen = ['Du', 'Rosi', 'Klaus', 'Bärbel'];

class StichScreen extends StatefulWidget {
  const StichScreen(this.regeln, {super.key, this.seed});
  final StichRegeln regeln;
  final int? seed;
  @override
  State<StichScreen> createState() => _StichState();
}

class _StichState extends State<StichScreen> with PraemienSpiel {
  late final _rng = math.Random(widget.seed);
  late int _geber = _rng.nextInt(4);
  late StichSpiel _g = widget.regeln.neu(_rng, _geber);
  List<int> _stand = List.filled(4, 0);
  int _token = 0;
  bool _zeigStich = false, _partieAus = false;
  String _ruf = '';

  String get _id => 'stich.${widget.regeln.titel}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final s = app.settings.loadGame(_id)?['stand'];
      if (s is List && s.length == 4) _stand = [for (final x in s) (x as num).toInt()];
      setState(() {});
      _lauf();
    });
  }

  @override
  void dispose() {
    _token++;
    super.dispose();
  }

  String _name(int p) => _namen[p];
  String _text(String t) => t.replaceAllMapped(RegExp('(von )?Platz ([0-3])( ruft)?'), (m) {
        final p = int.parse(m[2]!);
        if (m[3] != null) return p == 0 ? 'Du rufst' : '${_name(p)} ruft';
        return '${m[1] ?? ''}${p == 0 && m[1] != null ? 'dir' : _name(p)}';
      });

  Future<bool> _warte(int ms) async {
    final t = _token;
    await Future<void>.delayed(app.settings.botDelay(ms));
    return mounted && t == _token;
  }

  /// Computer spielen, bis der Mensch dran ist oder die Runde endet.
  Future<void> _lauf() async {
    final t = ++_token;
    while (mounted && t == _token) {
      if (_g.phase == StichPhase.ende) return _ende();
      // Zurufe der Computer, auch als Antwort auf eine Erhöhung
      for (var p = 1; p < 4; p++) {
        final g = _g;
        if (g is Watten && g.frage == 1) break;
        final z = g.botZuruf(p);
        if (z == null) continue;
        final text = g.zurufe(p).firstWhere((a) => a.wert == z).text;
        g.rufe(p, z);
        setState(() => _ruf = '${_name(p)}: $text');
        app.sfx.play(Sound.chip);
        if (!await _warte(1100)) return;
        break;
      }
      if (_g.phase == StichPhase.ende) continue;
      final g = _g;
      if (g is Watten && g.frage >= 0) {
        if (g.frage == 1) return setState(() {});
        continue;
      }
      if (g.dran == 0) return setState(() {});
      if (!await _warte(g.phase == StichPhase.ansage ? 550 : 650)) return;
      if (g.phase == StichPhase.ansage) {
        final a = g.botAnsage(g.dran);
        final wer = g.dran;
        final text = g.ansagen(wer).firstWhere((x) => x.wert == a).text;
        setState(() {
          g.sage(wer, a);
          _ruf = '${_name(wer)}: $text';
        });
      } else {
        await _spiele(g.botKarte(g.dran));
      }
    }
  }

  Future<void> _spiele(PlayingCard c) async {
    final fertig = _g.spiele(c);
    app.sfx.play(Sound.card);
    setState(() {
      _ruf = '';
      _zeigStich = fertig;
    });
    if (fertig) {
      if (!await _warte(950)) return;
      setState(() => _zeigStich = false);
    }
  }

  Future<void> _tipp(PlayingCard c) async {
    if (_zeigStich || _g.phase != StichPhase.spiel || _g.dran != 0 || !_g.erlaubt(0).contains(c)) return;
    final g = _g;
    if (g is Watten && g.frage >= 0) return;
    await _spiele(c);
    if (mounted) _lauf();
  }

  void _ende() {
    _token++;
    final d = _g.delta;
    for (var p = 0; p < 4; p++) {
      _stand[p] += d[p];
    }
    final ziel = widget.regeln.ziel;
    final spielt = d.any((x) => x != 0);
    if (ziel != null && (_stand[0] >= ziel || _stand[1] >= ziel)) {
      _partieAus = true;
      final sieg = _stand[0] >= ziel;
      praemie(sieg ? 250 : 0, sieg ? 'Partie gewonnen, ${_stand[0]} zu ${_stand[1]}!' : 'Partie verloren, ${_stand[0]} zu ${_stand[1]}.');
    } else if (!spielt) {
      setState(() => msg = _g.ergebnis);
    } else {
      final m = ziel != null ? 0 : (d[0] > 0 ? math.min(250, 20 + 12 * d[0]) : 0);
      if (m > 0) {
        praemie(m, '${_g.ergebnis}.');
      } else {
        app.sfx.play(d[0] > 0 ? Sound.win : Sound.lose);
        setState(() {
          big = d[0] > 0;
          msg = _g.ergebnis;
        });
      }
    }
    app.settings.saveGame(_id, {'stand': _partieAus ? List.filled(4, 0) : _stand});
  }

  void _neu() {
    setState(() {
      if (_partieAus) _stand = List.filled(4, 0);
      _partieAus = false;
      _geber = (_geber + 1) % 4;
      _g = widget.regeln.neu(_rng, _geber);
      msg = '';
      _ruf = '';
      big = false;
      _zeigStich = false;
    });
    app.sfx.play(Sound.card);
    _lauf();
  }

  void _sage(Object w) {
    if (_g.phase != StichPhase.ansage || _g.dran != 0) return;
    app.sfx.play(Sound.chip);
    setState(() {
      _g.sage(0, w);
      _ruf = '';
    });
    _lauf();
  }

  void _rufe(Object w) {
    app.sfx.play(Sound.chip);
    setState(() => _g.rufe(0, w));
    _lauf();
  }

  @override
  Widget build(BuildContext context) {
    final g = _g;
    final ende = g.phase == StichPhase.ende;
    final ich = g.dran == 0 && !_zeigStich && !ende;
    final ansage = ich && g.phase == StichPhase.ansage;
    final offen = g is Watten && g.frage == 1;
    final zurufe = !ende && !_zeigStich && (g.dran == 0 || offen || g is Doppelkopf) ? g.zurufe(0) : const <Ansage>[];
    final erlaubt = ich && g.phase == StichPhase.spiel && !offen ? g.erlaubt(0).toSet() : <PlayingCard>{};
    final status = ende
        ? msg
        : offen
            ? 'Die Gegner wollen auf ${g.wert + 1} erhöhen'
            : ansage
                ? (g is Watten ? (g.schlag == null ? 'Sag den Schlag an' : 'Sag die Farbe an') : 'Was spielst du?')
                : ich
                    ? 'Du bist dran'
                    : '${_name(g.dran)} ist dran';
    return GameFrame(
      title: widget.regeln.titel,
      guide: widget.regeln.guide,
      background: BoxDecoration(gradient: RadialGradient(radius: 1.2, colors: widget.regeln.hintergrund)),
      child: ListenableBuilder(
        listenable: app.settings,
        builder: (context, _) => LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth, h = box.maxHeight;
          final flach = h < 420;
          final kw = ((w > h * 1.3 ? math.min(h * 0.26 * cardAspect, 104.0) : math.min(w / 5.6, h * 0.16 * cardAspect)) * app.settings.cardScale).clamp(30.0, 170.0);
          final knoepfe = [
            if (ansage)
              for (final a in g.ansagen(0)) ActionButton(label: a.text, onPressed: () => _sage(a.wert)),
            for (final a in zurufe) ActionButton(label: a.text, onPressed: () => _rufe(a.wert)),
            if (ende) ActionButton(primary: true, label: _partieAus ? 'Neue Partie' : 'Nächste Runde', onPressed: _neu),
          ];
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
              child: FittedBox(fit: BoxFit.scaleDown, child: Text(_text(g.titel), style: tischText(context, 16))),
            ),
            Expanded(child: _tisch(ende, flach)),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: ResultBanner(text: _ruf.isNotEmpty && !ende ? '$_ruf. ${ich || offen ? status : ''}' : status, highlight: ende && big, maxLines: 2)),
            if (knoepfe.isNotEmpty)
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: h * 0.3),
                child: SingleChildScrollView(
                  child: Padding(padding: const EdgeInsets.fromLTRB(8, 2, 8, 6), child: Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: knoepfe)),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: HandFan(
                cards: g.sortiert(0),
                maxCardWidth: kw,
                isEnabled: (c) => erlaubt.isEmpty || erlaubt.contains(c),
                isRaised: (c) => erlaubt.contains(c) && erlaubt.length < g.hand[0].length,
                onTap: _tipp,
              ),
            ),
          ]);
        }),
      ),
    );
  }

  Widget _tisch(bool ende, bool flach) {
    final g = _g;
    final s = _zeigStich || (ende && g.stich.isEmpty) ? g.letzter : g.stich;
    final sieger = s.isEmpty ? -1 : s[g.fuehrt(s)].$1;
    String detail(int p) {
      final t = g.schild(p);
      final punkte = widget.regeln.ziel == null ? '${_stand[p]} P' : '';
      return [if (t.isNotEmpty) t, if (punkte.isNotEmpty) punkte].join(' · ');
    }

    return LayoutBuilder(builder: (context, box) {
      final bw = math.min(118.0, box.maxWidth * 0.3);
      final cw = math.min(box.maxWidth * 0.17, math.max(24.0, (box.maxHeight - (flach ? 40 : 90)) * 0.4 * cardAspect)).clamp(26.0, 110.0);
      final ch = cw / cardAspect;
      final mitte = Offset(box.maxWidth / 2, box.maxHeight * (flach ? 0.5 : 0.56));
      Widget badge(int p) => OpponentBadge(name: _name(p), cardCount: g.hand[p].length, active: g.dran == p && !ende && !_zeigStich, detail: detail(p), width: bw);
      const richtung = [Offset(0, 0.62), Offset(-1.02, 0), Offset(0, -0.62), Offset(1.02, 0)];
      return Stack(clipBehavior: Clip.none, children: [
        Positioned(left: 4, top: flach ? 4 : box.maxHeight * 0.2, child: badge(1)),
        if (flach) Positioned(left: bw + 10, top: 4, child: badge(2)) else Positioned(left: (box.maxWidth - bw) / 2, top: 4, child: badge(2)),
        Positioned(right: 4, top: flach ? 4 : box.maxHeight * 0.2, child: badge(3)),
        for (final (p, c) in s)
          Positioned(
            left: mitte.dx + richtung[p].dx * cw - cw / 2,
            top: mitte.dy + richtung[p].dy * ch * 0.8 - ch / 2,
            child: PlayingCardView(width: cw, card: c, highlighted: p == sieger && _zeigStich),
          ),
        Positioned(
          left: 6,
          bottom: 2,
          child: Text(
              widget.regeln.ziel != null
                  ? 'Ihr ${_stand[0]} · Gegner ${_stand[1]} (bis ${widget.regeln.ziel})'
                  : 'Dein Stand ${_stand[0]}${g.schild(0).isEmpty ? (g is Doppelkopf && g.phase == StichPhase.spiel ? ' · du bist ${g.re.contains(0) ? 'Re' : 'Kontra'}' : '') : ' · ${g.schild(0)}'}',
              style: tischText(context, 14)),
        ),
      ]);
    });
  }
}

// ================================================================ Regeln

final doppelkopf = StichRegeln(
  titel: 'Doppelkopf',
  neu: Doppelkopf.new,
  hintergrund: const [Color(0xFF6B2A2A), Color(0xFF2A0F0F)],
  guide: const GameGuide('Doppelkopf', [
    GuideSection('Worum es geht', 'Vier Spieler, 48 Karten (Neun bis Ass, jede doppelt). Wer eine Kreuz Dame hat, gehört zu Re, die anderen beiden sind Kontra. Am Anfang weiß man nicht, wer zu wem gehört. Re braucht 121 der 240 Augen, Kontra gewinnt mit 120.'),
    GuideSection('Trumpf', 'Von oben: Herz Zehn, dann die Damen (Kreuz, Pik, Herz, Karo), die Buben in derselben Reihenfolge, dann Karo Ass, Zehn, König, Neun. In den anderen Farben gilt Ass, Zehn, König, Neun. Bei zwei gleichen Karten gewinnt die zuerst gespielte.'),
    GuideSection('Bedienen', 'Die angespielte Farbe muss bedient werden, Trumpf ist eine eigene Farbe. Kannst du nicht, darfst du stechen oder abwerfen.'),
    GuideSection('Hochzeit und Solo', 'Hast du beide Kreuz Damen, kannst du eine Hochzeit ansagen: Wer den ersten Stich macht, der nicht dir gehört, wird dein Partner. Gelingt das in drei Stichen niemandem, spielst du allein. Beim Solo spielst du immer allein: Damensolo und Bubensolo (nur diese Karten sind Trumpf), Fleischlos (kein Trumpf) oder Karo-Solo.'),
    GuideSection('Ansagen und Punkte', 'Gewonnen 1, gegen die Alten 1, unter 90, 60 und 30 je 1, schwarz 1. Re und Kontra verdoppeln jeweils; ansagen geht bis zu deiner zweiten Karte. Dazu im Normalspiel: Fuchs (Karo Ass) gefangen, Doppelkopf (Stich ab 40 Augen) und Karlchen (Kreuz Bube macht den letzten Stich).'),
    GuideSection('Hausregeln', 'Gespielt wird mit Neunen, ohne Schweinchen, und die zweite Herz Zehn sticht die erste nicht. Ein Rundensieg bringt Münzen, je mehr Punkte, desto mehr.'),
  ]),
);

final schafkopf = StichRegeln(
  titel: 'Schafkopf',
  neu: Schafkopf.new,
  hintergrund: const [Color(0xFF1F4E7A), Color(0xFF0B1F33)],
  guide: const GameGuide('Schafkopf', [
    GuideSection('Worum es geht', 'Das bayerische Kartenspiel für vier, 32 Karten, acht für jeden. Wer spielt, braucht 61 von 120 Augen. Gespielt wird hier mit französischem Bild: Kreuz ist Eichel, Pik ist Gras, Herz bleibt Herz, Karo ist Schellen. Die Dame ist der Ober, der Bube der Unter, das Ass die Sau.'),
    GuideSection('Trumpf', 'Von oben: die vier Ober (Damen) Eichel, Gras, Herz, Schellen, dann die vier Unter (Buben) genauso, dann Herz Ass, Zehn, König, Neun, Acht, Sieben. In den anderen Farben gilt Ass, Zehn, König, Neun, Acht, Sieben.'),
    GuideSection('Rufspiel', 'Du rufst eine Sau (Ass) in Eichel, Gras oder Schellen, die du nicht hast. Du brauchst mindestens eine Karte dieser Farbe. Wer das Ass hat, spielt mit dir, sagt es aber nicht. Wird die Farbe angespielt, muss das Ass fallen; vorher darf es nicht abgeworfen werden.'),
    GuideSection('Wenz und Solo', 'Beim Wenz sind nur die vier Unter Trumpf. Beim Solo ersetzt deine Farbe Herz als Trumpffarbe, Ober und Unter bleiben. Beides spielst du allein gegen drei. Solo geht vor Wenz, Wenz vor Rufspiel. Bei gleichem Rang gilt, wer zuerst gesagt hat.'),
    GuideSection('Abrechnung', 'Rufspiel 2 Punkte, Wenz und Solo 5, dazu je 1 für Schneider (ab 91 Augen) und schwarz und je 1 für jeden Laufenden ab drei (beim Wenz ab zwei). Beim Alleinspiel zahlen oder bekommen alle drei. Ein Rundensieg bringt Münzen.'),
  ]),
);

final watten = StichRegeln(
  titel: 'Watten',
  neu: Watten.new,
  ziel: 15,
  hintergrund: const [Color(0xFF3E5C2A), Color(0xFF16240D)],
  guide: const GameGuide('Watten', [
    GuideSection('Worum es geht', 'Zwei gegen zwei, du spielst mit Klaus dir gegenüber. Jeder hat fünf Karten, drei Stiche gewinnen die Runde. Eine Runde bringt 2 Punkte oder mehr, wenn erhöht wurde. Wer zuerst 15 Punkte hat, gewinnt die Partie und 250 Münzen.'),
    GuideSection('Ansagen', 'Der Spieler links vom Geber sagt den Schlag an (einen Kartenwert), der Geber die Farbe.'),
    GuideSection('Was sticht', 'Am höchsten sind die drei Kritischen: Herz König (Max), Karo 7 (Belli) und Kreuz 7 (Spitz). Dann kommt der Hauptschlag: der Schlag in der angesagten Farbe. Dann die drei anderen Schläge; hier gewinnt der zuerst gespielte. Dann die angesagte Farbe von Ass bis Sieben, zuletzt die angespielte Farbe.'),
    GuideSection('Frei spielen', 'Farbe bedienen muss man hier nicht, jede Karte ist immer erlaubt.'),
    GuideSection('Erhöhen', 'Wer dran ist, darf um einen Punkt erhöhen. Die Gegner halten oder gehen; wer geht, gibt die Runde zum bisherigen Wert ab. Danach darf nur die andere Seite wieder erhöhen, höchstens auf 5.'),
  ]),
);
