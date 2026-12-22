import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../ui/net_replay_mixin.dart';
import '../cards/card_widgets.dart';
import '../cards/playing_card.dart';
import '../extra/kit.dart';
import '../extra/netz.dart';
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

class StichScreen extends StatefulWidget {
  const StichScreen(this.regeln, {super.key, this.seed});
  final StichRegeln regeln;
  final int? seed;
  @override
  State<StichScreen> createState() => _StichState();
}

class _StichState extends State<StichScreen> with PraemienSpiel, NetReplayScreen, NetzTisch {
  late final _rng = math.Random(widget.seed);
  late int _geber = _rng.nextInt(4);
  late StichSpiel _g = widget.regeln.neu(_rng, _geber);
  List<int> _stand = List.filled(4, 0);
  bool _zeigStich = false, _partieAus = false;
  int _gesehen = 0;
  String _ruf = '';

  String get _id => 'stich.${widget.regeln.titel}';

  @override
  StichSpiel get spiel => _g;
  @override
  String get replayGame => widget.regeln.titel.toLowerCase();
  @override
  String get replayTitle => widget.regeln.titel;
  @override
  int get replaySeats => 4;
  @override
  List<String> get replayBotNames => const ['Rosi', 'Klaus', 'Bärbel'];
  @override
  Map<String, Object?> get replayOptions => {'stand': replayPlaying && !_partieAus ? _stand : const [0, 0, 0, 0], 'geber': (_geber + 1) % 4};

  @override
  void baue(math.Random rng, int spieler, Map<String, Object?> optionen) {
    final s = zahlen(optionen['stand'] ?? const [0, 0, 0, 0]);
    _stand = s.length == 4 ? s : List.filled(4, 0);
    _geber = ((optionen['geber'] as num?)?.toInt() ?? 0) % 4;
    _g = widget.regeln.neu(rng, _geber);
    _partieAus = false;
    _zeigStich = false;
    _gesehen = 0;
    _ruf = '';
  }

  void _lade() {
    final s = app.settings.loadGame(_id)?['stand'];
    if (s is List && s.length == 4) _stand = zahlen(s);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(_lade);
      lauf();
    });
  }

  @override
  void allein() {
    setState(() {
      baue(_rng, 4, {'geber': _geber + 1});
      _lade();
      big = false;
      msg = '';
    });
    lauf();
  }

  void _neu() {
    setState(() {
      baue(_rng, 4, {'stand': _partieAus ? const [0, 0, 0, 0] : _stand, 'geber': _geber + 1});
      fertig = false;
      msg = '';
      big = false;
    });
    app.sfx.play(Sound.card);
    lauf();
  }

  String _text(String t) => t.replaceAllMapped(RegExp('(von )?Platz ([0-3])( ruft)?'), (m) {
        final p = int.parse(m[2]!);
        if (m[3] != null) return satz(p, 'rufst', 'ruft');
        return '${m[1] ?? ''}${p == ich && m[1] != null ? 'dir' : name(p)}';
      });

  Future<bool> _warte(int ms, int t) async {
    await Future<void>.delayed(app.settings.botDelay(ms));
    return mounted && t == token;
  }

  /// Neue Einträge im Protokoll ansagen: Zurufe und fertige Stiche.
  bool _schau() {
    var stich = false;
    final log = _g.actionLog;
    for (; _gesehen < log.length; _gesehen++) {
      final a = log[_gesehen];
      if (a[0] == 'k') {
        _ruf = '';
        stich = _g.stich.isEmpty;
      }
    }
    return stich;
  }

  /// Text eines Zurufs muss vor dem Ausführen gelesen werden, danach gibt es ihn nicht mehr.
  void _hoere(List<dynamic> a) {
    if (a[0] == 'k') return;
    final p = (a[1] as num).toInt(), i = (a[2] as num).toInt();
    final l = a[0] == 's' ? _g.ansagen(p) : _g.zurufe(p);
    if (i >= 0 && i < l.length) _ruf = '${name(p)}: ${l[i].text}';
  }

  @override
  void replayApply(List<dynamic> a) {
    _hoere(a);
    super.replayApply(a);
  }

  @override
  void replayAfterRemote(List<List<dynamic>> acts) {
    if (acts.isNotEmpty) app.sfx.play(Sound.card);
    setState(() => msg = '');
    lauf();
  }

  bool _tue(List<Object?> a) {
    if (replaySend(a)) return true;
    _hoere(a);
    if (!_g.tue(a)) return false;
    replayBroadcast();
    app.sfx.play(Sound.card);
    setState(() => msg = '');
    return true;
  }

  /// Zuruf eines Computers. Bei einer Erhöhung antwortet ein Mensch im Team selbst.
  List<Object?>? _botZuruf() {
    final g = _g;
    for (var p = 0; p < 4; p++) {
      if (!istBot(p)) continue;
      if (g is Watten && g.frage >= 0 && !istBot((p + 2) % 4)) continue;
      final z = g.botZuruf(p);
      if (z != null) return ['r', p, g.zurufe(p).indexWhere((a) => a.wert == z)];
    }
    return null;
  }

  @override
  Future<void> lauf() async {
    final t = ++token;
    while (mounted && t == token) {
      if (_schau()) {
        setState(() => _zeigStich = true);
        if (!await _warte(950, t)) return;
        setState(() => _zeigStich = false);
      }
      if (_g.vorbei) {
        if (fertig) return;
        fertig = true;
        return ende();
      }
      if (replayIsGuest) return setState(() {});
      if (_g.phase == StichPhase.spiel) {
        final r = _botZuruf();
        if (r != null) {
          _tue(r);
          if (!await _warte(1100, t)) return;
          continue;
        }
      }
      if (_g.gesperrt || !istBot(_g.dran)) return setState(() {});
      if (!await _warte(_g.phase == StichPhase.ansage ? 550 : 650, t)) return;
      final p = _g.dran;
      if (_g.phase == StichPhase.ansage) {
        final a = _g.botAnsage(p);
        _tue(['s', p, _g.ansagen(p).indexWhere((x) => x.wert == a)]);
      } else {
        final c = _g.botKarte(p);
        _tue(['k', p, c.rank, c.suit.index]);
      }
    }
  }

  void _mensch(List<Object?> a) {
    if (_tue(a) && !replayIsGuest) lauf();
  }

  void _tipp(PlayingCard c) {
    if (_zeigStich || !dran || _g.phase != StichPhase.spiel || !_g.erlaubt(ich).contains(c)) return;
    _mensch(['k', ich, c.rank, c.suit.index]);
  }

  @override
  void ende() {
    final d = _g.delta;
    for (var p = 0; p < 4; p++) {
      _stand[p] += d[p];
    }
    final ziel = widget.regeln.ziel;
    final wir = _stand[ich], die = _stand[(ich + 1) % 4];
    if (ziel != null && (wir >= ziel || die >= ziel)) {
      _partieAus = true;
      final sieg = wir >= ziel;
      praemie(sieg ? 250 : 0, sieg ? 'Partie gewonnen, $wir zu $die!' : 'Partie verloren, $wir zu $die.');
    } else if (!d.any((x) => x != 0)) {
      setState(() => msg = _g.ergebnis);
    } else {
      final text = ziel == null ? _g.ergebnis : '${d[ich] > 0 ? 'Ihr gewinnt' : 'Die Gegner gewinnen'} die Runde. ${_g.ergebnis}';
      final m = ziel != null ? 0 : (d[ich] > 0 ? math.min(250, 20 + 12 * d[ich]) : 0);
      if (m > 0) {
        praemie(m, '$text.');
      } else {
        app.sfx.play(d[ich] > 0 ? Sound.win : Sound.lose);
        setState(() {
          big = d[ich] > 0;
          msg = text;
        });
      }
    }
    if (!replayActive) app.settings.saveGame(_id, {'stand': _partieAus ? List.filled(4, 0) : _stand});
  }

  @override
  Widget build(BuildContext context) {
    final g = _g;
    final ende = g.phase == StichPhase.ende;
    final amZug = dran && !_zeigStich && !ende && !g.gesperrt;
    final ansage = amZug && g.phase == StichPhase.ansage;
    final offen = g is Watten && g.frage >= 0 && g.frage != ich % 2;
    final zurufe = !ende && !_zeigStich ? g.zurufe(ich) : const <Ansage>[];
    final erlaubt = amZug && g.phase == StichPhase.spiel ? g.erlaubt(ich).toSet() : <PlayingCard>{};
    final status = ende
        ? msg
        : offen
            ? 'Die Gegner wollen auf ${g.wert + 1} erhöhen'
            : ansage
                ? (g is Watten ? (g.schlag == null ? 'Sag den Schlag an' : 'Sag die Farbe an') : 'Was spielst du?')
                : amZug
                    ? 'Du bist dran'
                    : g.gesperrt
                        ? 'Warten auf die Antwort'
                        : '${name(g.dran)} ist dran';
    return GameFrame(
      title: widget.regeln.titel,
      guide: widget.regeln.guide,
      network: replayActive ? null : replayOpenPanel,
      actions: replayActions(context),
      background: BoxDecoration(gradient: RadialGradient(radius: 1.2, colors: widget.regeln.hintergrund)),
      child: replayScreen() ?? ListenableBuilder(
        listenable: app.settings,
        builder: (context, _) => LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth, h = box.maxHeight;
          final flach = h < 420;
          final kw = ((w > h * 1.3 ? math.min(h * 0.26 * cardAspect, 104.0) : math.min(w / 5.6, h * 0.16 * cardAspect)) * app.settings.cardScale).clamp(30.0, 170.0);
          final knoepfe = [
            if (ansage)
              for (final (i, a) in g.ansagen(ich).indexed) ActionButton(label: a.text, onPressed: () => _mensch(['s', ich, i])),
            for (final (i, a) in zurufe.indexed) ActionButton(label: a.text, onPressed: () => _mensch(['r', ich, i])),
            if (ende && fertig) ...rundenKnoepfe(_partieAus ? 'Neue Partie' : 'Nächste Runde', _neu),
          ];
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
              child: FittedBox(fit: BoxFit.scaleDown, child: Text('${_text(g.titel)}${g is Watten && g.trumpfFarbe != null ? ' · Stiche ${g.stichTeam(ich % 2)} : ${g.stichTeam(1 - ich % 2)}' : ''}', style: tischText(context, 16))),
            ),
            Expanded(child: _tisch(ende, flach)),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: ResultBanner(text: _ruf.isNotEmpty && !ende ? '$_ruf. ${amZug || offen ? status : ''}' : status, highlight: ende && big, maxLines: 2)),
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
                cards: g.sortiert(ich),
                maxCardWidth: kw,
                isEnabled: (c) => erlaubt.isEmpty || erlaubt.contains(c),
                isRaised: (c) => erlaubt.contains(c) && erlaubt.length < g.hand[ich].length,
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
      final t = g is Watten ? ((p - ich) % 2 == 0 ? 'Partner' : 'Gegner') : g.schild(p);
      final punkte = widget.regeln.ziel == null ? '${_stand[p]} P' : '';
      return [if (t.isNotEmpty) t, if (punkte.isNotEmpty) punkte].join(' · ');
    }

    return LayoutBuilder(builder: (context, box) {
      final bw = math.min(118.0, box.maxWidth * 0.3);
      final cw = math.min(box.maxWidth * 0.17, math.max(24.0, (box.maxHeight - (flach ? 40 : 90)) * 0.4 * cardAspect)).clamp(26.0, 110.0);
      final ch = cw / cardAspect;
      final mitte = Offset(box.maxWidth / 2, box.maxHeight * (flach ? 0.5 : 0.56));
      Widget badge(int p) => OpponentBadge(name: name(p), cardCount: g.hand[p].length, active: g.dran == p && !ende && !_zeigStich, detail: detail(p), width: bw);
      const richtung = [Offset(0, 0.62), Offset(-1.02, 0), Offset(0, -0.62), Offset(1.02, 0)];
      return Stack(clipBehavior: Clip.none, children: [
        Positioned(left: 4, top: flach ? 4 : box.maxHeight * 0.2, child: badge((ich + 1) % 4)),
        if (flach) Positioned(left: bw + 10, top: 4, child: badge((ich + 2) % 4)) else Positioned(left: (box.maxWidth - bw) / 2, top: 4, child: badge((ich + 2) % 4)),
        Positioned(right: 4, top: flach ? 4 : box.maxHeight * 0.2, child: badge((ich + 3) % 4)),
        for (final (p, c) in s)
          Positioned(
            left: mitte.dx + richtung[(p - ich) % 4].dx * cw - cw / 2,
            top: mitte.dy + richtung[(p - ich) % 4].dy * ch * 0.8 - ch / 2,
            child: PlayingCardView(width: cw, card: c, highlighted: p == sieger && _zeigStich),
          ),
        Positioned(
          left: 6,
          bottom: 2,
          child: Text(
              widget.regeln.ziel != null
                  ? 'Ihr ${_stand[ich]} · Gegner ${_stand[(ich + 1) % 4]} (bis ${widget.regeln.ziel})'
                  : 'Dein Stand ${_stand[ich]}${g.schild(ich).isEmpty ? (g is Doppelkopf && g.phase == StichPhase.spiel ? ' · du bist ${g.re.contains(ich) ? 'Re' : 'Kontra'}' : '') : ' · ${g.schild(ich)}'}',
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
    GuideSection('Im WLAN', 'Bis zu vier Leute, jeder am eigenen Gerät: Auf „Im Netzwerk“ einen Tisch eröffnen oder beitreten. Leere Plätze übernehmen Computer. Der zweite Mitspieler sitzt dem Gastgeber gegenüber.'),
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
    GuideSection('Im WLAN', 'Bis zu vier Leute, jeder am eigenen Gerät: Auf „Im Netzwerk“ einen Tisch eröffnen oder beitreten. Leere Plätze übernehmen Computer. Der zweite Mitspieler sitzt dem Gastgeber gegenüber.'),
  ]),
);

final watten = StichRegeln(
  titel: 'Watten',
  neu: Watten.new,
  ziel: 15,
  hintergrund: const [Color(0xFF3E5C2A), Color(0xFF16240D)],
  guide: const GameGuide('Watten', [
    GuideSection('Worum es geht', 'Zwei gegen zwei, dein Partner sitzt dir gegenüber. Jeder hat fünf Karten, drei Stiche gewinnen die Runde. Eine Runde bringt 2 Punkte oder mehr, wenn erhöht wurde. Wer zuerst 15 Punkte hat, gewinnt die Partie und 250 Münzen.'),
    GuideSection('Ansagen', 'Der Spieler links vom Geber sagt den Schlag an (einen Kartenwert), der Geber die Farbe.'),
    GuideSection('Was sticht', 'Am höchsten sind die drei Kritischen: Herz König (Max), Karo 7 (Belli) und Kreuz 7 (Spitz). Dann kommt der Hauptschlag: der Schlag in der angesagten Farbe. Dann die drei anderen Schläge; hier gewinnt der zuerst gespielte. Dann die angesagte Farbe von Ass bis Sieben, zuletzt die angespielte Farbe.'),
    GuideSection('Frei spielen', 'Farbe bedienen muss man hier nicht, jede Karte ist immer erlaubt.'),
    GuideSection('Erhöhen', 'Wer dran ist, darf um einen Punkt erhöhen. Die Gegner halten oder gehen; wer geht, gibt die Runde zum bisherigen Wert ab. Danach darf nur die andere Seite wieder erhöhen, höchstens auf 5.'),
    GuideSection('Im WLAN', 'Bis zu vier Leute, jeder am eigenen Gerät: Auf „Im Netzwerk“ einen Tisch eröffnen oder beitreten. Leere Plätze übernehmen Computer. Der zweite Mitspieler sitzt dem Gastgeber gegenüber.'),
  ]),
);
