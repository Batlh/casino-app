import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../cards/card_widgets.dart' show showChoiceSheet;
import '../extra/kit.dart';
import '../lose/lose_art.dart' show paintWuerfel;
import 'wuerfel_engine.dart';

/// Ein Würfel zum Antippen. Bei neuem [wurf] dreht er sich kurz.
class WuerfelBild extends StatelessWidget {
  const WuerfelBild(this.n, {super.key, this.size = 60, this.fest = false, this.wurf = 0, this.onTap});

  /// 0 zeigt einen leeren Würfel.
  final int n;
  final double size;
  final bool fest;
  final int wurf;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: TweenAnimationBuilder<double>(
          key: ValueKey(wurf),
          tween: Tween(begin: wurf == 0 ? 1 : 0, end: 1),
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic,
          builder: (_, t, __) => Transform.rotate(
            angle: (1 - t) * 5,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(size * 0.2),
                border: Border.all(color: fest ? const Color(0xFFFFC95C) : Colors.transparent, width: 3),
              ),
              child: CustomPaint(painter: ArtPaint((c, s) => paintWuerfel(c, Offset.zero & s, n == 0 ? 0 : (t < 0.75 ? (n + (t * 12).floor()) % 6 + 1 : n)))),
            ),
          ),
        ),
      );
}

const _namen = ['Rosi', 'Klaus', 'Bärbel', 'Horst'];
const _tresen = BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5A3420), Color(0xFF2A160E)]));

/// Schild mit Name und Stand.
Widget _schild(String name, String stand, bool dran, {bool raus = false}) => Opacity(
      opacity: raus ? 0.45 : 1,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: dran ? const Color(0xFFFFC95C) : const Color(0xCC2A160E), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFF8A5A2B), width: 1.5)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(name, style: TextStyle(color: dran ? const Color(0xFF2A160E) : const Color(0xFFFFE9A8), fontWeight: FontWeight.w800)),
          Text(stand, style: TextStyle(color: dran ? const Color(0xFF2A160E) : Colors.white, fontSize: 13)),
        ]),
      ),
    );

/// Gemeinsames: Gegnerzahl, Zugschleife, Abbruch beim Verlassen.
mixin _Runde<T extends StatefulWidget> on State<T>, PraemienSpiel<T> {
  int gegner = 2;
  int token = 0;
  late final math.Random rng = math.Random();

  int get n => gegner + 1;
  String name(int i) => i == 0 ? 'Du' : _namen[i - 1];

  Future<bool> warte(int ms) async {
    final t = token;
    await Future<void>.delayed(app.settings.botDelay(ms));
    return mounted && t == token;
  }

  @override
  void dispose() {
    token++;
    super.dispose();
  }

  Future<void> frageGegner(VoidCallback start) async {
    final i = await showChoiceSheet(context, title: 'Wie viele Gegner?', options: const ['Ein Gegner', 'Zwei Gegner', 'Drei Gegner']);
    if (i == null || !mounted) return;
    gegner = i + 1;
    start();
  }
}

// ================================================================ Zehntausend

class ZehntausendScreen extends StatefulWidget {
  const ZehntausendScreen({super.key});
  @override
  State<ZehntausendScreen> createState() => _ZehntausendState();
}

class _ZehntausendState extends State<ZehntausendScreen> with PraemienSpiel, _Runde {
  static const ziel = 10000, mindest = 350;
  List<int> _stand = [0, 0, 0];
  int _dran = 0, _offen = 0, _wurf = 0;
  List<int> _w = List.filled(6, 0);
  final Set<int> _weg = {}, _wahl = {};
  bool _geworfen = false, _aus = false, _busy = false;

  int get _wahlPunkte => zehntausendPunkte([for (final i in _wahl) _w[i]]);

  void _neu() => setState(() {
        token++;
        _stand = List.filled(n, 0);
        _aus = false;
        big = false;
        _dran = 0;
        _zugBeginn();
        msg = 'Du fängst an';
      });

  void _zugBeginn() {
    _offen = 0;
    _weg.clear();
    _wahl.clear();
    _geworfen = false;
    _busy = false;
  }

  void _wirf() {
    if (_geworfen) {
      _offen += _wahlPunkte;
      _weg.addAll(_wahl);
    }
    if (_weg.length == 6) _weg.clear();
    _wahl.clear();
    _wurf++;
    app.sfx.play(Sound.ball);
    for (var i = 0; i < 6; i++) {
      if (!_weg.contains(i)) _w[i] = 1 + rng.nextInt(6);
    }
    _geworfen = true;
    final frei = [for (var i = 0; i < 6; i++) if (!_weg.contains(i)) i];
    if (zehntausendBeste([for (final i in frei) _w[i]]).isEmpty) {
      _busy = true;
      setState(() => msg = '${name(_dran)}: Nichts dabei, ${formatCoins(_offen)} Punkte futsch');
      app.sfx.play(Sound.lose);
      _offen = 0;
      _naechsterSpaeter();
    } else {
      setState(() => msg = _dran == 0 ? 'Tippe an, was zählen soll' : msg);
    }
  }

  Future<void> _naechsterSpaeter() async {
    if (await warte(900)) _naechster();
  }

  void _naechster() {
    if (_stand[_dran] >= ziel) {
      _aus = true;
      if (_dran == 0) {
        praemie(100 * gegner + 50, 'Du hast die 10.000!');
      } else {
        praemie(0, '${name(_dran)} hat die 10.000 zuerst');
      }
      return;
    }
    setState(() {
      _dran = (_dran + 1) % n;
      _zugBeginn();
      if (_dran == 0) msg = 'Du bist dran';
    });
    if (_dran != 0) _computer();
  }

  void _sichere() {
    final p = _offen + _wahlPunkte;
    _busy = true;
    setState(() {
      _stand[_dran] += p;
      msg = '${name(_dran)} ${_dran == 0 ? 'sicherst' : 'sichert'} ${formatCoins(p)} Punkte';
      _offen = 0;
      _wahl.clear();
    });
    app.sfx.play(Sound.coin);
    _naechsterSpaeter();
  }

  Future<void> _computer() async {
    while (true) {
      if (!await warte(700)) return;
      _wirf();
      if (_busy) return;
      if (!await warte(800)) return;
      final frei = [for (var i = 0; i < 6; i++) if (!_weg.contains(i)) i];
      final b = zehntausendBeste([for (final i in frei) _w[i]]);
      setState(() {
        _wahl
          ..clear()
          ..addAll([for (final i in b) frei[i]]);
        msg = '${name(_dran)} legt ${_wahlPunkte} raus';
      });
      if (!await warte(800)) return;
      var rest = 6 - _weg.length - _wahl.length;
      if (rest == 0) rest = 6;
      if (!zehntausendWeiter(_offen + _wahlPunkte, rest, _stand[_dran], ziel, _stand.reduce(math.max))) {
        _sichere();
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ich = _dran == 0 && !_aus && !_busy;
    final p = _wahlPunkte;
    return TischSeite(
      title: 'Zehntausend',
      background: _tresen,
      guide: const GameGuide('Zehntausend', [
        GuideSection('Ziel', 'Wer zuerst 10.000 Punkte hat, gewinnt. Wirf mit sechs Würfeln und lege nach jedem Wurf mindestens einen heraus, der zählt. Dann sicherst du deine Punkte oder würfelst mit dem Rest weiter.'),
        GuideSection('Was zählt', 'Eine 1 zählt 100, eine 5 zählt 50. Drei Gleiche: Augenzahl mal 100, drei Einsen 1.000. Jeder weitere gleiche verdoppelt. Straße 1 bis 6: 1.500. Drei Paare: 1.000.'),
        GuideSection('Risiko', 'Zählt in einem Wurf gar nichts, sind alle Punkte dieses Zugs weg. Sichern darfst du ab 350. Hast du alle sechs herausgelegt, geht es mit sechs neuen Würfeln weiter.'),
        GuideSection('Münzen', 'Ein Sieg bringt 150, 250 oder 350 Münzen, je nach Zahl der Gegner.'),
      ]),
      message: msg.isEmpty ? 'Wirf die Würfel' : msg,
      big: big,
      table: (context, box) {
        final d = math.min(78.0, math.min((box.maxWidth - 60) / 3, box.maxHeight * 0.17));
        return Column(mainAxisSize: MainAxisSize.min, children: [
          Wrap(spacing: 8, runSpacing: 6, alignment: WrapAlignment.center, children: [for (var i = 0; i < _stand.length; i++) _schild(name(i), formatCoins(_stand[i]), i == _dran && !_aus)]),
          const SizedBox(height: 14),
          SizedBox(
            width: d * 3 + 40,
            child: Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
              for (var i = 0; i < 6; i++)
                Opacity(
                  opacity: _weg.contains(i) ? 0.35 : 1,
                  child: WuerfelBild(_w[i], size: d, fest: _wahl.contains(i), wurf: _weg.contains(i) ? 0 : _wurf, onTap: !ich || !_geworfen || _weg.contains(i) ? null : () => setState(() {
                        if (!_wahl.remove(i)) _wahl.add(i);
                        app.sfx.play(Sound.tick);
                      })),
                ),
            ]),
          ),
          const SizedBox(height: 10),
          Text('In diesem Zug: ${formatCoins(_offen)}${_wahl.isEmpty ? '' : p > 0 ? ' + ${formatCoins(p)}' : ' (Auswahl zählt nicht)'}', style: tischText(context, 18)),
        ]);
      },
      controls: [
        if (_aus)
          ActionButton(primary: true, label: 'Nochmal', onPressed: _neu)
        else ...[
          ActionButton(primary: true, label: _geworfen ? 'Rauslegen und weiter' : 'Würfeln', onPressed: ich && (!_geworfen || p > 0) ? _wirf : null),
          ActionButton(label: 'Sichern', onPressed: ich && _geworfen && p > 0 && (_offen + p >= mindest) ? _sichere : null),
        ],
        ActionButton(label: 'Gegner: $gegner', onPressed: () => frageGegner(_neu)),
      ],
    );
  }
}

// ================================================================ Mäxchen

class MaexchenScreen extends StatefulWidget {
  const MaexchenScreen({super.key});
  @override
  State<MaexchenScreen> createState() => _MaexchenState();
}

class _MaexchenState extends State<MaexchenScreen> with PraemienSpiel, _Runde {
  List<int> _leben = [3, 3, 3];
  int _dran = 0;
  int _angesagt = -1; // Rang der letzten Ansage
  int _ansager = -1;
  List<int> _w = [0, 0];
  int _wurf = 0;
  bool _geworfen = false, _zeig = false, _aus = false, _busy = false;
  int _meine = 0;

  int _naechst(int i) {
    do {
      i = (i + 1) % n;
    } while (_leben[i] <= 0);
    return i;
  }

  void _neu() {
    token++;
    setState(() {
      _leben = List.filled(n, 3);
      _aus = false;
      big = false;
      _runde(rng.nextInt(n));
    });
    if (_dran != 0) _computer();
  }

  void _runde(int start) {
    _dran = start;
    _angesagt = -1;
    _ansager = -1;
    _geworfen = false;
    _zeig = false;
    _busy = false;
    msg = start == 0 ? 'Du fängst an: würfeln' : '${name(start)} fängt an';
  }

  int get _wahr => maexchenWert(_w[0], _w[1]);

  void _wirf() {
    app.sfx.play(Sound.ball);
    setState(() {
      _w = [1 + rng.nextInt(6), 1 + rng.nextInt(6)];
      _wurf++;
      _geworfen = true;
      _zeig = _dran == 0;
      if (_dran == 0) {
        _meine = math.max(maexchenRang(_wahr), _angesagt + 1);
        msg = 'Du hast ${maexchenName(_wahr)}. Was sagst du an?';
      }
    });
  }

  void _sage(int rang) {
    app.sfx.play(Sound.chip);
    final wer = _dran;
    setState(() {
      _angesagt = rang;
      _ansager = wer;
      _zeig = false;
      _geworfen = false;
      _dran = _naechst(wer);
      msg = '${name(wer)} ${wer == 0 ? 'sagst' : 'sagt'} ${maexchenName(maexchenFolge[rang])}. ${_dran == 0 ? 'Glaubst du das?' : ''}';
    });
    if (_dran != 0) _computer();
  }

  /// Der Spieler am Zug zweifelt die letzte Ansage an.
  Future<void> _zweifel() async {
    _busy = true;
    final wahr = maexchenRang(_wahr) >= _angesagt;
    final verlierer = wahr ? _dran : _ansager;
    final kosten = _angesagt == maexchenFolge.length - 1 && wahr ? 2 : 1;
    app.sfx.play(verlierer == 0 ? Sound.lose : Sound.coin);
    setState(() {
      _zeig = true;
      _leben[verlierer] = math.max(0, _leben[verlierer] - kosten);
      msg = 'Unter dem Becher: ${maexchenName(_wahr)}. ${name(verlierer)} ${verlierer == 0 ? 'verlierst' : 'verliert'} ${kosten == 1 ? 'ein Leben' : 'zwei Leben'}';
    });
    if (!await warte(2200)) return;
    _weiterNach(verlierer);
  }

  void _weiterNach(int verlierer) {
    if (_leben[0] <= 0) {
      _aus = true;
      praemie(0, 'Du bist raus');
      return;
    }
    if (_leben.where((l) => l > 0).length == 1) {
      _aus = true;
      praemie(75 + 75 * gegner, 'Du bist als Letzter übrig!');
      return;
    }
    setState(() => _runde(_leben[verlierer] > 0 ? verlierer : _naechst(verlierer)));
    if (_dran != 0) _computer();
  }

  /// Mäxchen geglaubt: ein Leben weg, ohne nachzusehen.
  Future<void> _hinnehmen() async {
    _busy = true;
    final wer = _dran;
    setState(() {
      _leben[wer]--;
      msg = '${name(wer)} ${wer == 0 ? 'glaubst' : 'glaubt'} das Mäxchen und ${wer == 0 ? 'verlierst' : 'verliert'} ein Leben';
    });
    if (!await warte(1600)) return;
    _weiterNach(wer);
  }

  Future<void> _computer() async {
    if (!await warte(1100)) return;
    if (_angesagt >= 0) {
      final max = _angesagt == maexchenFolge.length - 1;
      if (maexchenZweifel(_angesagt, -5, rng) || (max && rng.nextBool())) {
        setState(() => msg = '${name(_dran)} glaubt das nicht!');
        if (!await warte(900)) return;
        return _zweifel();
      }
      if (max) return _hinnehmen();
      setState(() => msg = '${name(_dran)} glaubt es und würfelt');
      if (!await warte(700)) return;
    }
    _wirf();
    if (!await warte(900)) return;
    _sage(maexchenAnsage(_wahr, _angesagt + 1, rng));
  }

  @override
  Widget build(BuildContext context) {
    final ich = _dran == 0 && !_aus && !_busy;
    final d = 84.0;
    return TischSeite(
      title: 'Mäxchen',
      background: _tresen,
      guide: const GameGuide('Mäxchen', [
        GuideSection('So geht es', 'Zwei Würfel unter dem Becher. Wer dran ist, schaut allein nach und sagt einen Wert an, der höher ist als der vorige. Er darf lügen. Der Nächste glaubt es und würfelt selbst, oder er zweifelt und deckt auf.'),
        GuideSection('Rangfolge', 'Die höhere Zahl steht vorn: 3 und 1 ist 31, das ist der kleinste Wurf. Dann 32, 41 und so weiter bis 65, danach die Pasche von 1 bis 6. Am höchsten ist das Mäxchen: 2 und 1.'),
        GuideSection('Leben', 'Jeder hat drei Leben. Stimmte die Ansage (oder lag mehr darunter), verliert der Zweifler eins, sonst der Ansager. Beim Mäxchen: Wer es glaubt, verliert ein Leben. Wer zu Unrecht zweifelt, verliert zwei.'),
        GuideSection('Münzen', 'Bleibst du als Letzter übrig, gibt es 150, 225 oder 300 Münzen. Der Klassiker aus der Kneipe, hier ganz ohne Bier.'),
      ]),
      message: msg.isEmpty ? 'Los geht’s' : msg,
      big: big,
      table: (context, box) => Column(mainAxisSize: MainAxisSize.min, children: [
        Wrap(spacing: 8, runSpacing: 6, alignment: WrapAlignment.center, children: [
          for (var i = 0; i < _leben.length; i++) _schild(name(i), _leben[i] <= 0 ? 'raus' : 'Leben: ${_leben[i]}', i == _dran && !_aus, raus: _leben[i] <= 0),
        ]),
        const SizedBox(height: 12),
        if (_angesagt >= 0) Text('Angesagt: ${maexchenName(maexchenFolge[_angesagt])}', style: tischText(context, 22)),
        const SizedBox(height: 8),
        SizedBox(
          height: d + 30,
          child: _zeig
              ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (final x in ([..._w]..sort((a, b) => b.compareTo(a)))) Padding(padding: const EdgeInsets.all(6), child: WuerfelBild(x, size: d, wurf: _wurf)),
                ])
              : CustomPaint(size: Size(d * 1.6, d + 30), painter: ArtPaint(_becher)),
        ),
        if (ich && _geworfen)
          SizedBox(
            width: math.min(box.maxWidth - 16, 520),
            child: Row(children: [
              IconButton(tooltip: 'Niedriger', color: Colors.white, icon: const Icon(Icons.remove_circle_outline), onPressed: _meine > _angesagt + 1 ? () => setState(() => _meine--) : null),
              Expanded(
                child: Slider(
                  value: _meine.toDouble(),
                  min: _angesagt + 1 == 20 ? 19 : (_angesagt + 1).toDouble(),
                  max: 20,
                  onChanged: (v) => setState(() => _meine = math.max(v.round(), _angesagt + 1)),
                ),
              ),
              IconButton(tooltip: 'Höher', color: Colors.white, icon: const Icon(Icons.add_circle_outline), onPressed: _meine < 20 ? () => setState(() => _meine++) : null),
            ]),
          ),
      ]),
      controls: [
        if (_aus || (_wurf == 0 && _dran != 0))
          ActionButton(primary: true, label: 'Nochmal', onPressed: _neu)
        else if (ich && _geworfen)
          ActionButton(primary: true, label: 'Ansagen: ${maexchenName(maexchenFolge[_meine])}', onPressed: () => _sage(_meine))
        else if (ich && _angesagt >= 0) ...[
          if (_angesagt == 20) ActionButton(label: 'Glauben (ein Leben)', onPressed: _hinnehmen) else ActionButton(primary: true, label: 'Glauben und würfeln', onPressed: _wirf),
          ActionButton(label: 'Zweifeln', onPressed: _zweifel),
        ] else
          ActionButton(primary: true, label: 'Würfeln', onPressed: ich ? _wirf : null),
        ActionButton(label: 'Gegner: $gegner', onPressed: () => frageGegner(_neu)),
      ],
    );
  }

  static void _becher(Canvas c, Size s) {
    final r = Offset.zero & s;
    final p = Path()
      ..moveTo(r.left + s.width * 0.2, r.top + s.height * 0.08)
      ..lineTo(r.right - s.width * 0.2, r.top + s.height * 0.08)
      ..lineTo(r.right - s.width * 0.06, r.bottom - s.height * 0.08)
      ..lineTo(r.left + s.width * 0.06, r.bottom - s.height * 0.08)
      ..close();
    c.drawPath(p.shift(const Offset(3, 5)), Paint()..color = Colors.black38);
    c.drawPath(p, Paint()..shader = const LinearGradient(colors: [Color(0xFF6D3B1E), Color(0xFFB06B3A), Color(0xFF5A2E16)]).createShader(r));
    for (final y in [0.2, 0.8]) {
      c.drawLine(Offset(s.width * (0.2 - 0.12 * y), s.height * y), Offset(s.width * (0.8 + 0.12 * y), s.height * y), Paint()
        ..color = const Color(0xFFFFC95C)
        ..strokeWidth = 3);
    }
  }
}

// ================================================================ Schocken

class SchockenScreen extends StatefulWidget {
  const SchockenScreen({super.key});
  @override
  State<SchockenScreen> createState() => _SchockenState();
}

class _SchockenState extends State<SchockenScreen> with PraemienSpiel, _Runde {
  static const deckelGesamt = 13;
  List<int> _deckel = [0, 0, 0], _haelften = [0, 0, 0];
  int _stapel = deckelGesamt;
  int _start = 0, _dran = 0, _wuerfe = 0, _limit = 3, _wurf = 0;
  List<int> _w = [0, 0, 0];
  List<bool> _fest = [false, false, false];
  final Map<int, ({List<int> w, int wuerfe, int platz})> _erg = {};
  bool _aus = false, _busy = false, _finale = false;
  List<int> _dabei = [0, 1, 2];

  void _neu() {
    token++;
    setState(() {
      _haelften = List.filled(n, 0);
      _dabei = [for (var i = 0; i < n; i++) i];
      _finale = false;
      _aus = false;
      big = false;
      _haelfte(rng.nextInt(n));
    });
    _ablauf();
  }

  void _haelfte(int start) {
    _deckel = List.filled(n, 0);
    _stapel = deckelGesamt;
    _rundeStart(start);
  }

  void _rundeStart(int start) {
    _start = start;
    _dran = start;
    _erg.clear();
    _limit = 3;
    _zug();
    msg = start == 0 ? 'Du legst vor' : '${name(start)} legt vor';
  }

  void _zug() {
    _wuerfe = 0;
    _w = [0, 0, 0];
    _fest = [false, false, false];
    _busy = false;
  }

  void _wirf() {
    app.sfx.play(Sound.ball);
    setState(() {
      for (var i = 0; i < 3; i++) {
        if (!_fest[i]) _w[i] = 1 + rng.nextInt(6);
      }
      _wuerfe++;
      _wurf++;
      if (_dran == 0) msg = '${schockWert(_w).name}${_wuerfe < _limit ? '. Antippen, was liegen bleibt' : ''}';
    });
  }

  /// Zug beenden und weitergeben.
  Future<void> _stehen() async {
    _busy = true;
    final wer = _dran;
    _erg[wer] = (w: [..._w], wuerfe: _wuerfe, platz: _erg.length);
    if (_erg.length == 1) _limit = _wuerfe;
    setState(() => msg = '${name(wer)}: ${schockWert(_w).name} im ${_wuerfe == 1 ? 'ersten' : _wuerfe == 2 ? 'zweiten' : 'dritten'} Wurf');
    if (!await warte(1000)) return;
    if (_erg.length < _dabei.length) {
      setState(() {
        _dran = _dabei[(_dabei.indexOf(wer) + 1) % _dabei.length];
        _zug();
        if (_dran == 0) msg = 'Du bist dran, höchstens $_limit ${_limit == 1 ? 'Wurf' : 'Würfe'}';
      });
      _ablauf();
    } else {
      _auswerten();
    }
  }

  Future<void> _auswerten() async {
    final reihe = _dabei.toList()..sort((a, b) => schockBesser(_erg[a]!, _erg[b]!) ? -1 : 1);
    final hoch = reihe.first, tief = reihe.last;
    final v = schockWert(_erg[hoch]!.w);
    int zahl;
    if (v.deckel >= deckelGesamt) {
      zahl = deckelGesamt;
      _deckel = List.filled(n, 0)..[tief] = deckelGesamt;
      _stapel = 0;
    } else if (_stapel > 0) {
      zahl = math.min(v.deckel, _stapel);
      _stapel -= zahl;
      _deckel[tief] += zahl;
    } else {
      zahl = math.min(v.deckel, _deckel[hoch]);
      _deckel[hoch] -= zahl;
      _deckel[tief] += zahl;
    }
    app.sfx.play(tief == 0 ? Sound.lose : Sound.coin);
    setState(() => msg = '${name(hoch)} oben mit ${v.name}. ${name(tief)} ${tief == 0 ? 'bekommst' : 'bekommt'} $zahl Deckel');
    if (!await warte(2200)) return;
    if (_deckel[tief] < deckelGesamt) {
      // Wer keine Deckel mehr hat und der Stapel leer ist, ist für diese Hälfte raus
      setState(() {
        if (_stapel == 0) _dabei = [for (final i in _dabei) if (_deckel[i] > 0 || i == tief) i];
        _rundeStart(tief);
      });
      return _ablauf();
    }
    _haelften[tief]++;
    if (_finale || _haelften[tief] == 2) {
      _aus = true;
      if (tief == 0) {
        praemie(0, 'Du hast beide Hälften verloren');
      } else {
        praemie(60 + 40 * gegner, '${name(tief)} verliert die Partie!');
      }
      return;
    }
    setState(() {
      final verlierer = [for (var i = 0; i < n; i++) if (_haelften[i] > 0) i];
      if (_haelften.reduce((a, b) => a + b) == 2 && verlierer.length == 2) {
        _finale = true;
        _dabei = verlierer;
      } else {
        _dabei = [for (var i = 0; i < n; i++) i];
      }
      _haelfte(tief);
      msg = '${name(tief)} ${tief == 0 ? 'verlierst' : 'verliert'} die Hälfte.${_finale ? ' Finale: ${verlierer.map(name).join(' gegen ')}!' : ''}';
    });
    _ablauf();
  }

  Future<void> _ablauf() async {
    if (_dran == 0 || _aus) return;
    if (!await warte(800)) return;
    while (true) {
      _wirf();
      if (!await warte(850)) return;
      final h = schockHalten(_w);
      final ich = (w: _w, wuerfe: _wuerfe, platz: _erg.length);
      final wert = schockWert(_w).wert;
      // Vorlegen: ab dem zweiten Wurf mit einer ordentlichen Zahl stehen bleiben. Sonst: sobald jemand geschlagen ist
      final reicht = _erg.isEmpty ? _wuerfe > 1 && wert >= 640 : wert >= 600 && _erg.values.any((e) => schockBesser(ich, e));
      if (_wuerfe >= _limit || h.every((x) => x) || reicht) break;
      setState(() => _fest = h);
      if (!await warte(500)) return;
    }
    _stehen();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_wurf == 0 && msg.isEmpty) msg = 'Du legst vor';
  }

  @override
  Widget build(BuildContext context) {
    final ich = _dran == 0 && !_aus && !_busy;
    return TischSeite(
      title: 'Schocken',
      background: _tresen,
      guide: const GameGuide('Schocken', [
        GuideSection('Ziel', 'Drei Würfel, 13 Deckel, und die will keiner haben. Der schlechteste Wurf jeder Runde bekommt Deckel, wie viele, bestimmt der beste. Wer alle 13 hat, verliert die Hälfte. Wer zwei Hälften verliert, verliert die Partie; sonst spielen die zwei Verlierer ein Finale.'),
        GuideSection('Würfeln', 'Bis zu drei Würfe, dazwischen darfst du Würfel liegen lassen. Wer vorlegt, bestimmt die Zahl der Würfe für alle.'),
        GuideSection('Rangfolge', 'Schock aus (drei Einsen): alle Deckel. Schock 6 bis Schock 2 (zwei Einsen und eine Zahl): so viele Deckel wie die Zahl. General (drei Gleiche): 3. Straße: 2. Alles andere: 1 Deckel, die höchste Zahl zählt zuerst.'),
        GuideSection('Gleichstand', 'Bei gleichem Wurf ist der besser, der weniger Würfe gebraucht hat. Sonst gilt: Mit ist schlechter, der Spätere verliert.'),
        GuideSection('Deckel', 'Zuerst kommen sie vom Stapel. Ist er leer, gibt der Beste sie an den Schlechtesten ab. Wer dann keine mehr hat, ist für die Hälfte sicher raus.'),
        GuideSection('Münzen', 'Verliert ein anderer die Partie, bekommst du 100, 140 oder 180 Münzen. Regeln sind von Kneipe zu Kneipe verschieden, das hier ist eine verbreitete Grundform.'),
      ]),
      message: msg,
      big: big,
      table: (context, box) {
        final d = math.min(90.0, (box.maxWidth - 60) / 4);
        return Column(mainAxisSize: MainAxisSize.min, children: [
          Wrap(spacing: 8, runSpacing: 6, alignment: WrapAlignment.center, children: [
            for (var i = 0; i < _deckel.length; i++)
              _schild(name(i), '${_deckel[i]} Deckel${_haelften[i] > 0 ? ' · Hälfte' : ''}${_erg[i] == null ? '' : '\n${schockWert(_erg[i]!.w).name}'}', i == _dran && !_aus, raus: !_dabei.contains(i)),
          ]),
          const SizedBox(height: 6),
          Text(_finale ? 'Finale · Stapel $_stapel' : 'Stapel: $_stapel Deckel', style: tischText(context, 16)),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.all(6),
                child: WuerfelBild(_w[i], size: d, fest: _fest[i], wurf: _fest[i] ? 0 : _wurf, onTap: !ich || _wuerfe == 0 || _wuerfe >= _limit ? null : () => setState(() => _fest[i] = !_fest[i])),
              ),
          ]),
          const SizedBox(height: 6),
          Text('Wurf $_wuerfe von $_limit', style: tischText(context, 15)),
        ]);
      },
      controls: [
        if (_aus)
          ActionButton(primary: true, label: 'Nochmal', onPressed: _neu)
        else ...[
          ActionButton(primary: true, label: _wuerfe == 0 ? 'Würfeln' : 'Nochmal würfeln', onPressed: ich && _wuerfe < _limit && !(_wuerfe > 0 && _fest.every((x) => x)) ? _wirf : null),
          ActionButton(label: 'Stehen lassen', onPressed: ich && _wuerfe > 0 ? _stehen : null),
        ],
        ActionButton(label: 'Gegner: $gegner', onPressed: () => frageGegner(_neu)),
      ],
    );
  }
}
