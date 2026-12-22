import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../board/board_setup.dart';
import '../cards/card_widgets.dart' show showChoiceSheet;
import '../extra/kit.dart';
import 'brett_engine.dart';

const _holz = BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3E5C46), Color(0xFF1B2E22)]));
const _stufen = ['Leicht', 'Mittel', 'Schwer'];

// ================================================================ Kalaha

class KalahaScreen extends StatefulWidget {
  const KalahaScreen({super.key});
  @override
  State<KalahaScreen> createState() => _KalahaState();
}

class _KalahaState extends State<KalahaScreen> with PraemienSpiel {
  static const _lohn = [50, 100, 200];
  final _rng = math.Random();
  Kalaha _g = Kalaha();
  BoardSetup _setup = const BoardSetup(level: 0);
  List<int> _bild = Kalaha().feld;
  int _hand = 0, _token = 0;
  bool _busy = false, _aus = false;

  bool _mensch(int s) => !_setup.vsComputer || (s == 0) == _setup.humanFirst;
  String _name(int s) => !_setup.vsComputer ? 'Spieler ${s + 1}' : (_mensch(s) ? 'Du' : 'Computer');

  @override
  void dispose() {
    _token++;
    super.dispose();
  }

  Future<void> _neu() async {
    final s = await showBoardSetup(context, levels: _stufen, rewards: _lohn, firstSide: 'Spieler 1', secondSide: 'Spieler 2');
    if (s == null || !mounted) return;
    _token++;
    setState(() {
      _setup = s;
      _g = Kalaha();
      _bild = [..._g.feld];
      _busy = false;
      _aus = false;
      big = false;
      msg = '${_name(0)} ${_name(0) == 'Du' ? 'fängst' : 'fängt'} an';
    });
    _computer();
  }

  Future<void> _ziehe(int m) async {
    if (_busy || _aus || !_g.zuege().contains(m)) return;
    final t = _token;
    _busy = true;
    final wer = _g.dran;
    final anim = [..._g.feld];
    final weg = _g.ziehe(m);
    _hand = anim[m];
    anim[m] = 0;
    setState(() => _bild = anim);
    for (final i in weg) {
      await Future<void>.delayed(const Duration(milliseconds: 170));
      if (!mounted || t != _token) return;
      app.sfx.play(Sound.tick);
      setState(() {
        _bild[i]++;
        _hand--;
      });
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (!mounted || t != _token) return;
    _busy = false;
    setState(() {
      _bild = [..._g.feld];
      msg = _g.dran == wer && !_g.vorbei ? '${_name(wer)} ${_name(wer) == 'Du' ? 'darfst' : 'darf'} nochmal' : '${_name(_g.dran)} ${_name(_g.dran) == 'Du' ? 'bist' : 'ist'} dran';
    });
    if (_g.vorbei) {
      _aus = true;
      final a = _g.feld[6], b = _g.feld[13];
      if (a == b) return setState(() => msg = 'Unentschieden, $a zu $b');
      final s = a > b ? 0 : 1;
      praemie(_setup.vsComputer && _mensch(s) ? _lohn[_setup.level!] : 0, '${_name(s)} ${_name(s) == 'Du' ? 'gewinnst' : 'gewinnt'} ${math.max(a, b)} zu ${math.min(a, b)}.');
      return;
    }
    _computer();
  }

  Future<void> _computer() async {
    if (_mensch(_g.dran) || _aus) return;
    final t = _token;
    await Future<void>.delayed(app.settings.botDelay(600));
    if (!mounted || t != _token) return;
    _ziehe(Kalaha.bot(_g, _setup.level!, _rng));
  }

  @override
  Widget build(BuildContext context) => SpielSeite(
        title: 'Kalaha',
        background: _holz,
        guide: const GameGuide('Kalaha', [
          GuideSection('Ziel', 'Sammle mehr Steine in deinem Kalaha, der großen Mulde am Ende deiner Reihe. Dir gehören die sechs Mulden mit goldenem Rand.'),
          GuideSection('Ziehen', 'Nimm alle Steine aus einer eigenen Mulde und verteile sie einzeln gegen den Uhrzeigersinn, auch in dein Kalaha, aber nicht in das des Gegners. Landet der letzte Stein in deinem Kalaha, bist du nochmal dran.'),
          GuideSection('Schlagen', 'Landet der letzte Stein in einer leeren eigenen Mulde und liegen gegenüber Steine, kommen alle davon in dein Kalaha.'),
          GuideSection('Ende', 'Ist eine Seite leer, bekommt jeder die Steine, die noch bei ihm liegen. Ein Sieg gegen den Computer bringt 50, 100 oder 200 Münzen.'),
        ]),
        message: msg.isEmpty ? 'Tippe eine Mulde mit goldenem Rand an' : msg,
        big: big,
        info: _hand > 0 ? 'Noch $_hand in der Hand' : '',
        field: (context, platz) {
          final hoch = platz.height > platz.width;
          final s = hoch ? passend(platz.width, platz.height, 0.5) : passend(platz.width, platz.height, 2.3);
          return GestureDetector(
            onTapUp: (d) {
              if (!_mensch(_g.dran)) return;
              for (var i = 0; i < 14; i++) {
                if (i != 6 && i != 13 && (d.localPosition - _ort(i, s, hoch)).distance < _radius(s, hoch) * 1.15) _ziehe(i);
              }
            },
            child: CustomPaint(size: s, painter: ArtPaint((c, z) => _male(c, z, hoch))),
          );
        },
        controls: [ActionButton(primary: _aus, label: 'Neues Spiel', onPressed: _neu)],
      );

  static double _radius(Size s, bool hoch) => hoch ? math.min(s.height / 17.5, s.width / 5) : math.min(s.width / 17.5, s.height / 5);

  /// Mitte einer Mulde. Hochkant liegt das Brett längs, deine Seite rechts, dein Kalaha oben.
  static Offset _ort(int i, Size s, bool hoch) {
    double lang, quer;
    if (i == 6) {
      (lang, quer) = (7.0, 0.5);
    } else if (i == 13) {
      (lang, quer) = (0.0, 0.5);
    } else if (i < 6) {
      (lang, quer) = (i + 1.0, 0.77);
    } else {
      (lang, quer) = (13.0 - i, 0.23);
    }
    final l = (lang + 0.5) / 8;
    return hoch ? Offset(s.width * quer, s.height * (1 - l)) : Offset(s.width * l, s.height * quer);
  }

  void _male(Canvas c, Size z, bool hoch) {
    c.drawRRect(RRect.fromRectAndRadius(Offset.zero & z, const Radius.circular(26)), Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFB97B45), Color(0xFF7A4A24)]).createShader(Offset.zero & z));
    final r = _radius(z, hoch);
    final darf = _mensch(_g.dran) && !_busy && !_aus ? _g.zuege().toSet() : <int>{};
    const farben = [Color(0xFFE53935), Color(0xFF1E88E5), Color(0xFFFDD835), Color(0xFF43A047), Color(0xFFECEFF1), Color(0xFF8E24AA)];
    for (var i = 0; i < 14; i++) {
      final o = _ort(i, z, hoch);
      final haus = i == 6 || i == 13;
      final Rect q = haus ? Rect.fromCenter(center: o, width: hoch ? z.width * 0.72 : r * 1.9, height: hoch ? r * 1.9 : z.height * 0.72) : Rect.fromCircle(center: o, radius: r);
      c.drawRRect(RRect.fromRectAndRadius(q, Radius.circular(r)), Paint()..color = const Color(0xFF4A2A14));
      if (darf.contains(i)) {
        c.drawRRect(RRect.fromRectAndRadius(q, Radius.circular(r)), Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFFFFC95C));
      }
      final k = math.Random(i * 31);
      for (var j = 0; j < math.min(_bild[i], 30); j++) {
        final a = k.nextDouble() * 2 * math.pi, d = math.sqrt(k.nextDouble()) * 0.72;
        final p = q.center + Offset(math.cos(a) * d * (q.width / 2 - r * 0.2), math.sin(a) * d * (q.height / 2 - r * 0.2));
        c.drawCircle(p + const Offset(1, 2), r * 0.17, Paint()..color = Colors.black45);
        c.drawCircle(p, r * 0.17, Paint()..color = farben[(i + j) % 6]);
        c.drawCircle(p - Offset(r * 0.05, r * 0.05), r * 0.05, Paint()..color = Colors.white70);
      }
      c.drawCircle(q.center, r * 0.34, Paint()..color = const Color(0xBB2A160E));
      malText(c, q.center, '${_bild[i]}', r * 0.5, Colors.white);
    }
  }
}

// ================================================================ Domino

class DominoScreen extends StatefulWidget {
  const DominoScreen({super.key});
  @override
  State<DominoScreen> createState() => _DominoState();
}

class _DominoState extends State<DominoScreen> with PraemienSpiel {
  static const _namen = ['Du', 'Rosi', 'Klaus', 'Bärbel'];
  final _rng = math.Random();
  int _spieler = 2, _token = 0;
  late Domino _g = Domino(2, _rng);
  DominoStein? _wahl;
  bool _aus = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _token++;
    super.dispose();
  }

  void _start() {
    if (!mounted) return;
    _token++;
    setState(() {
      _g = Domino(_spieler, _rng);
      _wahl = null;
      _aus = false;
      big = false;
      msg = _g.dran == 0 ? 'Du fängst an' : '${_namen[_g.dran]} fängt an';
    });
    _computer();
  }

  Future<void> _neu() async {
    final i = await showChoiceSheet(context, title: 'Wie viele Gegner?', options: const ['Ein Gegner', 'Zwei Gegner', 'Drei Gegner']);
    if (i == null || !mounted) return;
    _spieler = i + 2;
    _start();
  }

  void _lege(DominoStein d, bool links) {
    if (!_g.lege(d, anLinks: links)) return;
    app.sfx.play(Sound.chip);
    setState(() {
      _wahl = null;
      msg = '';
    });
    _nach();
  }

  void _nach() {
    final s = _g.sieger;
    if (s >= 0) {
      _aus = true;
      final b = _g.blockiert ? 'Blockiert. Wenigste Augen: ' : '';
      praemie(s == 0 ? 40 * _spieler : 0, '$b${s == 0 ? 'Du gewinnst!' : '${_namen[s]} gewinnt.'}');
      return;
    }
    _computer();
  }

  void _tipp(DominoStein d) {
    if (_g.dran != 0 || _aus || !_g.kann(d)) return;
    if (_g.kette.isEmpty) return _lege(d, false);
    final l = d.passt(_g.links), r = d.passt(_g.rechts);
    if (l && r && _g.links != _g.rechts) {
      setState(() {
        _wahl = _wahl == d ? null : d;
        msg = 'Links oder rechts anlegen?';
      });
      return;
    }
    _lege(d, l && !r);
  }

  void _ziehen() {
    final ok = _g.zieheOderPasse();
    app.sfx.play(Sound.card);
    setState(() => msg = ok ? '' : 'Du passt');
    if (!ok) _nach();
  }

  Future<void> _computer() async {
    final t = _token;
    while (_g.dran != 0 && _g.sieger < 0) {
      await Future<void>.delayed(app.settings.botDelay(700));
      if (!mounted || t != _token) return;
      final wer = _g.dran, z = _g.bot();
      if (z != null) {
        _g.lege(z.$1, anLinks: z.$2);
        app.sfx.play(Sound.chip);
        setState(() => msg = '');
      } else {
        final ok = _g.zieheOderPasse();
        app.sfx.play(Sound.card);
        setState(() => msg = '${_namen[wer]} ${ok ? 'zieht' : 'passt'}');
      }
    }
    if (_g.sieger >= 0 && !_aus) _nach();
  }

  @override
  Widget build(BuildContext context) {
    final ich = _g.dran == 0 && !_aus;
    final kann = _g.kannZiehen(0);
    return SpielSeite(
      title: 'Domino',
      background: _holz,
      guide: const GameGuide('Domino', [
        GuideSection('Ziel', 'Werde als Erster alle Steine los. Angelegt wird an eines der beiden Enden, die Augen müssen gleich sein.'),
        GuideSection('Ablauf', 'Den Anfang macht, wer den höchsten Pasch hat. Kannst du nicht anlegen, ziehst du vom Stapel, bis etwas passt. Ist der Stapel leer, passt du. Können alle nicht mehr, gewinnt, wer die wenigsten Augen übrig hat.'),
        GuideSection('Bedienung', 'Passende Steine sind hell. Antippen legt an; passt ein Stein an beide Enden, wählst du die Seite.'),
        GuideSection('Münzen', 'Ein Sieg bringt 80, 120 oder 160 Münzen, je nach Zahl der Gegner.'),
      ]),
      info: '${[for (var i = 1; i < _g.haende.length; i++) '${_g.dran == i && !_aus ? '› ' : ''}${_namen[i]} ${_g.haende[i].length}'].join(' · ')} · Stapel ${_g.stapel.length}',
      message: msg.isEmpty && ich ? (kann ? 'Du bist dran' : 'Nichts passt') : msg,
      big: big,
      field: (context, platz) => CustomPaint(size: platz, painter: ArtPaint(_male)),
      panel: Wrap(alignment: WrapAlignment.center, spacing: 5, runSpacing: 5, children: [
        for (final d in _g.haende[0])
          GestureDetector(
            onTap: () => _tipp(d),
            child: Opacity(
              opacity: ich && !_g.kann(d) ? 0.45 : 1,
              child: Container(
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: _wahl == d ? const Color(0xFFFFC95C) : Colors.transparent, width: 3)),
                child: CustomPaint(size: const Size(32, 62), painter: ArtPaint((c, s) => _stein(c, Offset.zero & s, d.a, d.b, true))),
              ),
            ),
          ),
      ]),
      controls: [
        if (_wahl != null) ...[
          ActionButton(primary: true, label: 'Links (${_g.links})', onPressed: () => _lege(_wahl!, true)),
          ActionButton(primary: true, label: 'Rechts (${_g.rechts})', onPressed: () => _lege(_wahl!, false)),
        ],
        if (ich && !kann) ActionButton(primary: true, label: _g.stapel.isEmpty ? 'Passen' : 'Ziehen', onPressed: _ziehen),
        ActionButton(primary: _aus, label: 'Neues Spiel', onPressed: _aus ? _start : _neu),
        if (_aus) ActionButton(label: 'Gegner ändern', onPressed: _neu),
      ],
    );
  }

  /// Kette in Schlangenlinien: eine Zeile nach rechts, die nächste zurück.
  void _male(Canvas c, Size z) {
    final k = _g.kette;
    if (k.isEmpty) return;
    var u = math.min(30.0, z.shortestSide / 8);
    late int proZeile;
    while (true) {
      proZeile = math.max(1, (z.width / (2 * u + 2)).floor());
      final zeilen = (k.length / proZeile).ceil();
      if (zeilen * (u + 8) <= z.height || u < 8) break;
      u -= 1;
    }
    final zeilen = (k.length / proZeile).ceil();
    final oben = (z.height - zeilen * (u + 8)) / 2;
    for (final (i, d) in k.indexed) {
      final r = i ~/ proZeile, s = i % proZeile, zurueck = r.isOdd;
      final n = r == zeilen - 1 && r == 0 ? k.length : proZeile;
      final x0 = (z.width - n * (2 * u + 2)) / 2;
      final x = x0 + (zurueck ? n - 1 - s : s) * (2 * u + 2);
      final q = Rect.fromLTWH(x, oben + r * (u + 8), 2 * u, u);
      _stein(c, q, zurueck ? d.b : d.a, zurueck ? d.a : d.b, false);
      if (i == 0 || i == k.length - 1) {
        c.drawRRect(RRect.fromRectAndRadius(q.inflate(2), Radius.circular(u * 0.2)), Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xFFFFC95C));
      }
    }
  }

  static void _stein(Canvas c, Rect r, int a, int b, bool hoch) {
    final u = r.shortestSide;
    c.drawRRect(RRect.fromRectAndRadius(r.shift(const Offset(1, 2)), Radius.circular(u * 0.16)), Paint()..color = Colors.black54);
    c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(u * 0.16)), Paint()..color = const Color(0xFFFFF8E7));
    final m = r.center;
    c.drawLine(hoch ? Offset(r.left + u * 0.15, m.dy) : Offset(m.dx, r.top + u * 0.15), hoch ? Offset(r.right - u * 0.15, m.dy) : Offset(m.dx, r.bottom - u * 0.15), Paint()
      ..color = const Color(0xFF8A7A66)
      ..strokeWidth = 1.5);
    for (final (k, n) in [a, b].indexed) {
      final o = hoch ? Offset(m.dx, r.top + u * (0.5 + k * (r.height / u - 1))) : Offset(r.left + u * (0.5 + k * (r.width / u - 1)), m.dy);
      final e = u * 0.26;
      final p = <Offset>[
        if (n.isOdd) Offset.zero,
        if (n >= 2) ...[Offset(-e, -e), Offset(e, e)],
        if (n >= 4) ...[Offset(e, -e), Offset(-e, e)],
        if (n == 6) ...(hoch ? [Offset(-e, 0), Offset(e, 0)] : [Offset(0, -e), Offset(0, e)]),
      ];
      for (final x in p) {
        c.drawCircle(o + x, u * 0.09, Paint()..color = const Color(0xFF241410));
      }
    }
  }
}

// ================================================================ Schiffe versenken

class SchiffeScreen extends StatefulWidget {
  const SchiffeScreen({super.key});
  @override
  State<SchiffeScreen> createState() => _SchiffeState();
}

class _SchiffeState extends State<SchiffeScreen> with PraemienSpiel {
  static const _lohn = [60, 120, 220];
  final _rng = math.Random();
  late Flotte _ich = Flotte()..zufall(_rng);
  late Flotte _geg = Flotte()..zufall(_rng);
  int _stufe = 1, _phase = 0, _wahl = -1, _token = 0; // 0 aufstellen, 1 Kampf, 2 vorbei
  bool _dran = true;
  int _letzter = -1;

  @override
  void dispose() {
    _token++;
    super.dispose();
  }

  void _neu() => setState(() {
        _token++;
        _ich = Flotte()..zufall(_rng);
        _geg = Flotte()..zufall(_rng);
        _phase = 0;
        _wahl = -1;
        _dran = true;
        _letzter = -1;
        msg = '';
        big = false;
      });

  void _stelle(int f) {
    final i = _ich.schiffAuf(f);
    if (_wahl < 0) {
      if (i >= 0) setState(() => _wahl = i);
      return;
    }
    final alt = _ich.schiffe[_wahl];
    final quer = alt[1] - alt[0] == 1;
    // Noch einmal auf dasselbe Schiff: drehen. Sonst: dorthin setzen
    final dreh = i == _wahl;
    final l = alt.length, q = dreh ? !quer : quer;
    var x = f % 10, y = f ~/ 10;
    if (q) {
      x = math.min(x, 10 - l);
    } else {
      y = math.min(y, 10 - l);
    }
    final neu = Flotte.felder(y * 10 + x, l, q);
    if (neu != null && _ich.frei(neu, ohne: _wahl)) {
      app.sfx.play(Sound.chip);
      setState(() {
        _ich.schiffe[_wahl] = neu;
        msg = '';
        if (!dreh) _wahl = -1;
      });
    } else {
      setState(() => msg = i >= 0 && !dreh ? '' : 'Hier ist kein Platz, Schiffe dürfen sich nicht berühren');
      if (i >= 0 && !dreh) setState(() => _wahl = i);
    }
  }

  void _schuss(int f) {
    if (_phase != 1 || !_dran || _geg.schuesse.contains(f)) return;
    final e = _geg.schiesse(f);
    app.sfx.play(e == 0 ? Sound.ball : Sound.coin);
    setState(() => msg = ['Wasser', 'Treffer! Du darfst nochmal', 'Versenkt! Du darfst nochmal'][e]);
    if (_geg.alleWeg) {
      _phase = 2;
      praemie(_lohn[_stufe], 'Alle Schiffe versenkt!');
    } else if (e == 0) {
      _dran = false;
      _computer();
    }
  }

  Future<void> _computer() async {
    final t = _token;
    while (true) {
      await Future<void>.delayed(app.settings.botDelay(650));
      if (!mounted || t != _token) return;
      _letzter = _ich.zielen(_stufe, _rng);
      final e = _ich.schiesse(_letzter);
      app.sfx.play(e == 0 ? Sound.ball : Sound.lose);
      setState(() => msg = ['Der Computer trifft Wasser. Du bist dran', 'Der Computer trifft!', 'Der Computer versenkt ein Schiff!'][e]);
      if (_ich.alleWeg) {
        _phase = 2;
        praemie(0, 'Deine Flotte ist versenkt');
        return;
      }
      if (e == 0) {
        setState(() => _dran = true);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) => SpielSeite(
        title: 'Schiffe versenken',
        background: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0E4A6E), Color(0xFF072538)])),
        guide: const GameGuide('Schiffe versenken', [
          GuideSection('Aufstellen', 'Fünf Schiffe mit 5, 4, 3, 3 und 2 Feldern. Sie dürfen sich nicht berühren, auch nicht über Eck. Tipp ein Schiff an und dann ein Feld, um es zu versetzen; ein zweiter Tipp auf das Schiff dreht es. „Mischen“ würfelt eine neue Aufstellung.'),
          GuideSection('Schießen', 'Tipp auf das große Feld des Gegners. Bei einem Treffer darfst du gleich nochmal, bei Wasser ist der Computer dran. Ist ein Schiff versenkt, wird das Wasser ringsum aufgedeckt.'),
          GuideSection('Münzen', 'Sieg: leicht 60, mittel 120, schwer 220. Der Computer schummelt nicht, er sieht nur seine Schüsse.'),
        ]),
        info: _phase == 0 ? 'Stell deine Flotte auf' : 'Gegner: noch ${[for (var i = 0; i < 5; i++) if (!_geg.versenkt(i)) Flotte.laengen[i]].join(', ')} · Du: noch ${[for (var i = 0; i < 5; i++) if (!_ich.versenkt(i)) Flotte.laengen[i]].join(', ')}',
        message: msg.isEmpty ? (_phase == 0 ? (_wahl >= 0 ? 'Feld antippen zum Versetzen, Schiff zum Drehen' : 'Schiff antippen zum Versetzen') : 'Feuer frei!') : msg,
        big: big,
        field: (context, platz) {
          if (_phase == 0) {
            final s = Size.square(platz.shortestSide);
            return GestureDetector(
              onTapUp: (d) => _stelle((d.localPosition.dy / s.height * 10).floor().clamp(0, 9) * 10 + (d.localPosition.dx / s.width * 10).floor().clamp(0, 9)),
              child: CustomPaint(size: s, painter: ArtPaint((c, z) => _feld(c, z, _ich, true))),
            );
          }
          final breit = platz.width > platz.height;
          final a = breit ? math.min(platz.height, platz.width * 0.6) : math.min(platz.width, platz.height * 0.62);
          final b = breit ? math.min(platz.height * 0.8, platz.width - a - 12) : math.min(platz.width, platz.height - a - 12);
          final ziel = GestureDetector(
            onTapUp: (d) => _schuss((d.localPosition.dy / a * 10).floor().clamp(0, 9) * 10 + (d.localPosition.dx / a * 10).floor().clamp(0, 9)),
            child: CustomPaint(size: Size.square(a), painter: ArtPaint((c, z) => _feld(c, z, _geg, _phase == 2))),
          );
          final eigen = CustomPaint(size: Size.square(math.max(20, b)), painter: ArtPaint((c, z) => _feld(c, z, _ich, true)));
          return breit
              ? Row(mainAxisSize: MainAxisSize.min, children: [ziel, const SizedBox(width: 12), eigen])
              : Column(mainAxisSize: MainAxisSize.min, children: [ziel, const SizedBox(height: 12), eigen]);
        },
        controls: _phase == 0
            ? [
                ActionButton(primary: true, label: 'Los geht’s', onPressed: () => setState(() {
                      _phase = 1;
                      _wahl = -1;
                      msg = '';
                    })),
                ActionButton(label: 'Mischen', onPressed: () => setState(() {
                      _ich.zufall(_rng);
                      _wahl = -1;
                    })),
                for (final (i, s) in _stufen.indexed) ChoiceChip(label: Text(s), selected: _stufe == i, onSelected: (_) => setState(() => _stufe = i)),
              ]
            : [ActionButton(primary: _phase == 2, label: 'Neues Spiel', onPressed: _neu)],
      );

  void _feld(Canvas c, Size z, Flotte f, bool zeig) {
    final u = z.width / 10;
    c.drawRect(Offset.zero & z, Paint()..color = const Color(0xFF1E88C7));
    for (final (i, s) in f.schiffe.indexed) {
      final weg = f.versenkt(i);
      if (!zeig && !weg) continue;
      final a = s.first, b = s.last;
      final r = Rect.fromLTRB(a % 10 * u, a ~/ 10 * u, (b % 10 + 1) * u, (b ~/ 10 + 1) * u).deflate(u * 0.12);
      c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(u * 0.36)), Paint()..color = weg ? const Color(0xFF37474F) : (_phase == 0 && i == _wahl ? const Color(0xFFFFC95C) : const Color(0xFF90A4AE)));
      for (final x in s) {
        c.drawCircle(Offset((x % 10 + 0.5) * u, (x ~/ 10 + 0.5) * u), u * 0.14, Paint()..color = const Color(0xFF546E7A));
      }
    }
    final p = Paint()
      ..color = const Color(0x66FFFFFF)
      ..strokeWidth = 1;
    for (var i = 0; i <= 10; i++) {
      c.drawLine(Offset(i * u, 0), Offset(i * u, z.height), p);
      c.drawLine(Offset(0, i * u), Offset(z.width, i * u), p);
    }
    for (final s in f.schuesse) {
      final o = Offset((s % 10 + 0.5) * u, (s ~/ 10 + 0.5) * u);
      if (f.schiffAuf(s) >= 0) {
        final q = Paint()
          ..color = const Color(0xFFFF5252)
          ..strokeWidth = u * 0.13
          ..strokeCap = StrokeCap.round;
        c.drawLine(o - Offset(u * 0.24, u * 0.24), o + Offset(u * 0.24, u * 0.24), q);
        c.drawLine(o - Offset(-u * 0.24, u * 0.24), o + Offset(-u * 0.24, u * 0.24), q);
      } else {
        c.drawCircle(o, u * 0.13, Paint()..color = Colors.white);
      }
      if (identical(f, _ich) && s == _letzter) {
        c.drawRect(Rect.fromCenter(center: o, width: u, height: u), Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = const Color(0xFFFFC95C));
      }
    }
  }
}

// ================================================================ Xiangqi

class XiangqiScreen extends StatefulWidget {
  const XiangqiScreen({super.key});
  @override
  State<XiangqiScreen> createState() => _XiangqiState();
}

class _XiangqiState extends State<XiangqiScreen> with PraemienSpiel {
  static const _lohn = [80, 200, 400];
  static const _rot = ['', '帥', '仕', '相', '馬', '車', '炮', '兵'], _schwarz = ['', '將', '士', '象', '馬', '車', '砲', '卒'];
  static const _kurz = ['', 'F', 'L', 'E', 'P', 'W', 'K', 'S'];
  final _rng = math.Random();
  Xiangqi _g = Xiangqi();
  BoardSetup _setup = const BoardSetup(level: 0);
  int _wahl = -1, _token = 0;
  List<int> _ziele = const [];
  (int, int)? _letzter;
  bool _aus = false, _hilfe = true;

  bool _mensch(bool rot) => !_setup.vsComputer || rot == _setup.humanFirst;
  bool get _gedreht => _setup.vsComputer && !_setup.humanFirst;

  @override
  void dispose() {
    _token++;
    super.dispose();
  }

  Future<void> _neu() async {
    final s = await showBoardSetup(context, levels: _stufen, rewards: _lohn, firstSide: 'Rot', secondSide: 'Schwarz');
    if (s == null || !mounted) return;
    _token++;
    setState(() {
      _setup = s;
      _g = Xiangqi();
      _wahl = -1;
      _ziele = const [];
      _letzter = null;
      _aus = false;
      big = false;
      msg = 'Rot beginnt';
    });
    _computer();
  }

  void _tipp(int i) {
    if (_aus || !_mensch(_g.rot)) return;
    if (_ziele.contains(i)) return _ziehe(_wahl, i);
    setState(() {
      final eigen = _g.feld[i] != 0 && (_g.feld[i] > 0) == _g.rot;
      _wahl = eigen && _wahl != i ? i : -1;
      _ziele = _wahl < 0 ? const [] : _g.zuegeVon(i);
      if (_wahl >= 0) app.sfx.play(Sound.tick);
    });
  }

  void _ziehe(int von, int nach) {
    app.sfx.play(_g.feld[nach] == 0 ? Sound.chip : Sound.coin);
    _g.ziehe(von, nach);
    _letzter = (von, nach);
    _wahl = -1;
    _ziele = const [];
    final wer = _g.rot ? 'Rot' : 'Schwarz';
    if (_g.matt) {
      _aus = true;
      final sieger = !_g.rot;
      praemie(_setup.vsComputer && _mensch(sieger) ? _lohn[_setup.level!] : 0, '${sieger ? 'Rot' : 'Schwarz'} gewinnt, $wer ist matt.');
      return;
    }
    if (_g.remis) {
      _aus = true;
      setState(() => msg = 'Unentschieden');
      return;
    }
    setState(() => msg = _g.schach(_g.rot) ? 'Schach! $wer ist dran' : '$wer ist dran');
    _computer();
  }

  Future<void> _computer() async {
    if (_aus || _mensch(_g.rot)) return;
    final t = _token;
    await Future<void>.delayed(app.settings.botDelay(400));
    if (!mounted || t != _token) return;
    final z = _g.bot(_setup.level!, _rng);
    if (z != null) _ziehe(z.$1, z.$2);
  }

  @override
  Widget build(BuildContext context) => SpielSeite(
        title: 'Xiangqi',
        background: _holz,
        guide: const GameGuide('Xiangqi', [
          GuideSection('Ziel', 'Chinesisches Schach: Setze den gegnerischen Feldherrn matt. Gezogen wird auf den Schnittpunkten. Rot beginnt. Wer keinen Zug mehr hat, verliert ebenfalls.'),
          GuideSection('Feldherr (F) und Leibwächter (L)', 'Beide verlassen ihren Palast nicht, das Feld mit dem Kreuz. Der Feldherr geht einen Schritt gerade, der Leibwächter einen Schritt schräg. Die Feldherren dürfen sich nie auf freier Linie gegenüberstehen.'),
          GuideSection('Elefant (E) und Pferd (P)', 'Der Elefant geht genau zwei Schritte schräg, nicht über den Fluss, und darf nichts überspringen. Das Pferd geht erst einen Schritt gerade, dann einen schräg nach außen; steht direkt daneben ein Stein, ist der Weg versperrt.'),
          GuideSection('Wagen (W) und Kanone (K)', 'Der Wagen zieht gerade, so weit er will. Die Kanone zieht genauso, schlägt aber nur, wenn genau ein Stein dazwischen steht.'),
          GuideSection('Soldat (S)', 'Einen Schritt nach vorn, nach dem Fluss auch zur Seite, nie zurück.'),
          GuideSection('Münzen', 'Sieg gegen den Computer: leicht 80, mittel 200, schwer 400. Kommt eine Stellung viermal vor oder wird 60 Züge lang nichts geschlagen, ist es unentschieden.'),
        ]),
        message: msg.isEmpty ? 'Du spielst Rot und fängst an' : msg,
        big: big,
        field: (context, platz) {
          final s = passend(platz.width, platz.height, 9 / 10);
          return GestureDetector(
            onTapUp: (d) {
              var i = (d.localPosition.dy / s.height * 10).floor().clamp(0, 9) * 9 + (d.localPosition.dx / s.width * 9).floor().clamp(0, 8);
              if (_gedreht) i = 89 - i;
              _tipp(i);
            },
            child: CustomPaint(size: s, painter: ArtPaint(_male)),
          );
        },
        controls: [
          ActionButton(primary: _aus, label: 'Neues Spiel', onPressed: _neu),
          FilterChip(label: const Text('Buchstaben'), selected: _hilfe, onSelected: (v) => setState(() => _hilfe = v)),
        ],
      );

  void _male(Canvas c, Size z) {
    final u = z.width / 9;
    Offset o(int i) {
      if (_gedreht) i = 89 - i;
      return Offset((i % 9 + 0.5) * u, (i ~/ 9 + 0.5) * u);
    }

    c.drawRRect(RRect.fromRectAndRadius(Offset.zero & z, const Radius.circular(8)), Paint()..color = const Color(0xFFE9C58B));
    final p = Paint()
      ..color = const Color(0xFF5A3420)
      ..strokeWidth = 1.4;
    for (var r = 0; r < 10; r++) {
      c.drawLine(Offset(u / 2, (r + 0.5) * u), Offset(z.width - u / 2, (r + 0.5) * u), p);
    }
    for (var s = 0; s < 9; s++) {
      if (s == 0 || s == 8) {
        c.drawLine(Offset((s + 0.5) * u, u / 2), Offset((s + 0.5) * u, 9.5 * u), p);
      } else {
        c.drawLine(Offset((s + 0.5) * u, u / 2), Offset((s + 0.5) * u, 4.5 * u), p);
        c.drawLine(Offset((s + 0.5) * u, 5.5 * u), Offset((s + 0.5) * u, 9.5 * u), p);
      }
    }
    for (final y in [0.5, 7.5]) {
      c.drawLine(Offset(3.5 * u, y * u), Offset(5.5 * u, (y + 2) * u), p);
      c.drawLine(Offset(5.5 * u, y * u), Offset(3.5 * u, (y + 2) * u), p);
    }
    _kanji(c, Offset(2.5 * u, 5 * u), '楚河', u * 0.5, const Color(0xAA5A3420));
    _kanji(c, Offset(6.5 * u, 5 * u), '漢界', u * 0.5, const Color(0xAA5A3420));
    if (_letzter != null) {
      for (final i in [_letzter!.$1, _letzter!.$2]) {
        c.drawCircle(o(i), u * 0.49, Paint()..color = const Color(0x55FF9800));
      }
    }
    for (var i = 0; i < 90; i++) {
      final v = _g.feld[i];
      if (v == 0) continue;
      final q = o(i), f = v > 0 ? const Color(0xFFB71C1C) : const Color(0xFF1B1B1B);
      c.drawCircle(q + Offset(u * 0.03, u * 0.05), u * 0.43, Paint()..color = Colors.black45);
      c.drawCircle(q, u * 0.43, Paint()..color = i == _wahl ? const Color(0xFFFFE082) : const Color(0xFFFFF3DC));
      c.drawCircle(q, u * 0.37, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = f);
      _kanji(c, q, (v > 0 ? _rot : _schwarz)[v.abs()], u * 0.5, f);
      if (_hilfe) {
        c.drawCircle(q + Offset(u * 0.3, u * 0.3), u * 0.15, Paint()..color = f);
        malText(c, q + Offset(u * 0.3, u * 0.3), _kurz[v.abs()], u * 0.23, Colors.white);
      }
    }
    for (final i in _ziele) {
      if (_g.feld[i] == 0) {
        c.drawCircle(o(i), u * 0.14, Paint()..color = const Color(0xCC2E7D32));
      } else {
        c.drawCircle(o(i), u * 0.45, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..color = const Color(0xCC2E7D32));
      }
    }
  }

  static void _kanji(Canvas c, Offset m, String t, double size, Color f) {
    final tp = TextPainter(text: TextSpan(text: t, style: TextStyle(fontFamily: 'Kanji', fontSize: size, height: 1, color: f, fontWeight: FontWeight.w700)), textDirection: TextDirection.ltr)..layout();
    tp.paint(c, m - Offset(tp.width / 2, tp.height / 2));
  }
}
