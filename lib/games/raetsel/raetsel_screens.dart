import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../cards/card_widgets.dart' show showChoiceSheet;
import '../extra/kit.dart';
import 'raetsel_engine.dart';

const _ink = Color(0xFF241410);
const _papier = Color(0xFFFFF8E7);
const _blau = BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1F4E6E), Color(0xFF0C2436)]));

/// Quadratisches oder rechteckiges Feld mit Antippen: meldet Spalte und Zeile.
Widget _tippfeld(Size size, int spalten, int zeilen, void Function(int x, int y) onTap, void Function(Canvas, Size) draw, {void Function(int x, int y)? onLong}) {
  void hin(Offset p, void Function(int, int) f) {
    final x = (p.dx / size.width * spalten).floor(), y = (p.dy / size.height * zeilen).floor();
    if (x >= 0 && x < spalten && y >= 0 && y < zeilen) f(x, y);
  }

  return GestureDetector(
    onTapUp: (d) => hin(d.localPosition, onTap),
    onLongPressStart: onLong == null ? null : (d) => hin(d.localPosition, onLong),
    onSecondaryTapUp: onLong == null ? null : (d) => hin(d.localPosition, onLong),
    child: CustomPaint(size: size, painter: ArtPaint(draw)),
  );
}

String _zeit(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

// ================================================================ Sudoku

class SudokuScreen extends StatefulWidget {
  const SudokuScreen({super.key, this.seed});
  final int? seed;
  @override
  State<SudokuScreen> createState() => _SudokuState();
}

class _SudokuState extends State<SudokuScreen> with PraemienSpiel {
  static const _stufen = ['Leicht', 'Mittel', 'Schwer'], _vorgaben = [42, 33, 27], _lohn = [100, 200, 400];
  late final _rng = math.Random(widget.seed);
  Sudoku? _s;
  int _stufe = 0, _wahl = -1, _sek = 0;
  bool _notiz = false, _fertig = false;
  Timer? _uhr;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_s != null) return;
    final d = app.settings.loadGame('sudoku');
    if (d != null) {
      try {
        _s = Sudoku.fromJson(d['feld'] as Map<String, dynamic>);
        _stufe = (d['stufe'] as num).toInt().clamp(0, 2);
        _sek = (d['sek'] as num).toInt();
        msg = 'Weiter, wo du aufgehört hast';
      } catch (_) {
        app.settings.clearGame('sudoku');
        _s = null;
      }
    }
    _s ??= Sudoku.neu(_rng, _vorgaben[_stufe]);
    _uhr = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => _fertig ? null : _sek++));
  }

  @override
  void dispose() {
    _uhr?.cancel();
    super.dispose();
  }

  void _merke() => _fertig ? app.settings.clearGame('sudoku') : app.settings.saveGame('sudoku', {'feld': _s!.toJson(), 'stufe': _stufe, 'sek': _sek});

  Future<void> _neu() async {
    final i = await showChoiceSheet(context, title: 'Neues Sudoku', options: [for (var i = 0; i < 3; i++) '${_stufen[i]}: ${_lohn[i]} Münzen']);
    if (i == null || !mounted) return;
    setState(() {
      _stufe = i;
      _s = Sudoku.neu(_rng, _vorgaben[i]);
      _wahl = -1;
      _sek = 0;
      _fertig = false;
      big = false;
      msg = '';
    });
    _merke();
  }

  void _setze(int v) {
    final s = _s!;
    if (_fertig || _wahl < 0 || s.start[_wahl] != 0) return;
    app.sfx.play(Sound.tick);
    setState(() {
      msg = '';
      if (v == 0) {
        s.werte[_wahl] = 0;
        s.notizen[_wahl].clear();
      } else if (_notiz && s.werte[_wahl] == 0) {
        if (!s.notizen[_wahl].remove(v)) s.notizen[_wahl].add(v);
      } else if (s.werte[_wahl] == v) {
        s.werte[_wahl] = 0;
      } else {
        s.werte[_wahl] = v;
        s.notizen[_wahl].clear();
        if (v != s.loesung[_wahl]) {
          s.fehler++;
          msg = 'Das passt hier nicht (Fehler ${s.fehler})';
        } else {
          // Notizen in Zeile, Spalte und Block aufräumen
          for (var i = 0; i < 81; i++) {
            if (_sieht(i, _wahl)) s.notizen[i].remove(v);
          }
        }
      }
    });
    if (s.fertig) {
      _fertig = true;
      final abzug = math.min(0.75, s.fehler * 0.1);
      final neu = merkeBest('sudoku$_stufe', _sek, kleinerIstBesser: true);
      praemie((_lohn[_stufe] * (1 - abzug)).round(), 'Gelöst in ${_zeit(_sek)}${neu ? ', neue Bestzeit' : ''}!');
    }
    _merke();
  }

  static bool _sieht(int a, int b) => a ~/ 9 == b ~/ 9 || a % 9 == b % 9 || (a ~/ 27 == b ~/ 27 && a % 9 ~/ 3 == b % 9 ~/ 3);

  bool _taste(KeyEvent e) {
    if (e is KeyUpEvent) return false;
    final v = int.tryParse(e.character ?? '');
    if (v != null) {
      _setze(v);
      return true;
    }
    final d = {LogicalKeyboardKey.arrowLeft: -1, LogicalKeyboardKey.arrowRight: 1, LogicalKeyboardKey.arrowUp: -9, LogicalKeyboardKey.arrowDown: 9}[e.logicalKey];
    if (d != null) {
      setState(() => _wahl = _wahl < 0 ? 40 : (_wahl + d + 81) % 81);
      return true;
    }
    if (e.logicalKey == LogicalKeyboardKey.backspace || e.logicalKey == LogicalKeyboardKey.delete) {
      _setze(0);
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final s = _s!;
    return SpielSeite(
      title: 'Sudoku',
      background: _blau,
      guide: GameGuide('Sudoku', [
        const GuideSection('Ziel', 'Fülle das Feld so, dass in jeder Zeile, jeder Spalte und jedem 3-mal-3-Block jede Zahl von 1 bis 9 genau einmal steht. Jedes Rätsel hat genau eine Lösung.'),
        const GuideSection('Bedienung', 'Feld antippen, dann unten die Zahl. Mit dem Stift schreibst du kleine Notizen. Falsche Zahlen werden rot. Am PC gehen Pfeiltasten und Zifferntasten.'),
        GuideSection('Münzen', '${[for (var i = 0; i < 3; i++) '${_stufen[i]} ${_lohn[i]}'].join(', ')}. Jeder Fehler kostet ein Zehntel der Prämie. Der Spielstand bleibt gespeichert.'),
      ]),
      info: '${_stufen[_stufe]} · ${_zeit(_sek)} · Fehler ${s.fehler}${bestwert('sudoku$_stufe') > 0 ? ' · Bestzeit ${_zeit(bestwert('sudoku$_stufe'))}' : ''}',
      message: msg,
      big: big,
      onKey: _taste,
      field: (context, platz) => _tippfeld(Size.square(platz.shortestSide), 9, 9, (x, y) => setState(() => _wahl = y * 9 + x), _male),
      panel: Row(children: [
        for (var v = 1; v <= 9; v++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1.5),
              child: Material(
                color: s.werte.where((x) => x == v).length >= 9 ? const Color(0x33FFFFFF) : _papier,
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  onTap: () => _setze(v),
                  child: SizedBox(height: 46, child: Center(child: FittedBox(child: Text('$v', style: const TextStyle(color: _ink, fontSize: 24, fontWeight: FontWeight.w700))))),
                ),
              ),
            ),
          ),
      ]),
      controls: [
        ChoiceChip(avatar: const Icon(Icons.edit, size: 18), label: const Text('Notizen'), selected: _notiz, onSelected: (v) => setState(() => _notiz = v)),
        ActionButton(label: 'Löschen', onPressed: () => _setze(0)),
        ActionButton(primary: _fertig, label: 'Neu', onPressed: _neu),
      ],
    );
  }

  void _male(Canvas c, Size z) {
    final s = _s!, u = z.width / 9;
    c.drawRect(Offset.zero & z, Paint()..color = _papier);
    final v = _wahl < 0 ? 0 : s.werte[_wahl];
    for (var i = 0; i < 81; i++) {
      final r = Rect.fromLTWH(i % 9 * u, i ~/ 9 * u, u, u);
      if (i == _wahl) {
        c.drawRect(r, Paint()..color = const Color(0xFFFFD54F));
      } else if (v != 0 && s.werte[i] == v) {
        c.drawRect(r, Paint()..color = const Color(0xFFFFE9A8));
      } else if (_wahl >= 0 && _sieht(i, _wahl)) {
        c.drawRect(r, Paint()..color = const Color(0xFFE7F0F5));
      }
      if (s.werte[i] != 0) {
        malText(c, r.center, '${s.werte[i]}', u * 0.66, s.start[i] != 0 ? _ink : (s.werte[i] == s.loesung[i] ? const Color(0xFF1565C0) : const Color(0xFFD32F2F)));
      } else {
        for (final n in s.notizen[i]) {
          malText(c, r.topLeft + Offset(((n - 1) % 3 + 0.5) * u / 3, ((n - 1) ~/ 3 + 0.5) * u / 3), '$n', u * 0.26, const Color(0xFF607D8B));
        }
      }
    }
    for (var k = 0; k <= 9; k++) {
      final p = Paint()
        ..color = k % 3 == 0 ? _ink : const Color(0x55241410)
        ..strokeWidth = k % 3 == 0 ? 2.5 : 1;
      c.drawLine(Offset(k * u, 0), Offset(k * u, z.height), p);
      c.drawLine(Offset(0, k * u), Offset(z.width, k * u), p);
    }
  }
}

// ================================================================ Minensucher

class MinenScreen extends StatefulWidget {
  const MinenScreen({super.key, this.seed});
  final int? seed;
  @override
  State<MinenScreen> createState() => _MinenState();
}

class _MinenState extends State<MinenScreen> with PraemienSpiel {
  static const _stufen = [('Leicht', 9, 9, 10, 50), ('Mittel', 12, 16, 32, 150), ('Schwer', 16, 22, 70, 400)];
  late final _rng = math.Random(widget.seed);
  int _stufe = 0, _sek = 0;
  late Minen _m = Minen(9, 9, 10);
  bool _fahnen = false;
  Timer? _uhr;

  @override
  void initState() {
    super.initState();
    _uhr = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_m.gelegt && !_m.vorbei) setState(() => _sek++);
    });
  }

  @override
  void dispose() {
    _uhr?.cancel();
    super.dispose();
  }

  void _neu(int s) => setState(() {
        _stufe = s;
        _m = Minen(_stufen[s].$2, _stufen[s].$3, _stufen[s].$4);
        _sek = 0;
        msg = '';
        big = false;
      });

  void _fahne(int x, int y) {
    final i = y * _m.breite + x;
    if (_m.vorbei || _m.offen[i]) return;
    app.sfx.play(Sound.chip);
    setState(() => _m.fahne[i] = !_m.fahne[i]);
  }

  void _tipp(int x, int y) {
    if (_m.vorbei) return;
    final i = y * _m.breite + x;
    if (_fahnen && !_m.offen[i]) return _fahne(x, y);
    app.sfx.play(Sound.tick);
    setState(() => _m.oeffne(i, _rng));
    if (_m.gewonnen) {
      final neu = merkeBest('minen$_stufe', _sek, kleinerIstBesser: true);
      praemie(_stufen[_stufe].$5, 'Feld geräumt in ${_zeit(_sek)}${neu ? ', neue Bestzeit' : ''}!');
    } else if (_m.vorbei) {
      praemie(0, 'Bumm! Das war eine Mine.');
    }
  }

  @override
  Widget build(BuildContext context) => SpielSeite(
        title: 'Minensucher',
        background: _blau,
        guide: GameGuide('Minensucher', [
          const GuideSection('Ziel', 'Decke alle Felder ohne Mine auf. Eine Zahl sagt, wie viele Minen in den acht Nachbarfeldern liegen. Der erste Tipp ist immer sicher.'),
          const GuideSection('Fahnen', 'Lang drücken, rechte Maustaste oder der Fahnen-Knopf markiert eine vermutete Mine. Stimmt die Zahl der Fahnen um ein offenes Feld, öffnet ein Tipp darauf die restlichen Nachbarn.'),
          GuideSection('Münzen', [for (final s in _stufen) '${s.$1} (${s.$2} mal ${s.$3}, ${s.$4} Minen) ${s.$5}'].join(', ')),
        ]),
        info: 'Minen ${_m.anzahl - _m.fahne.where((x) => x).length} · ${_zeit(_sek)}${bestwert('minen$_stufe') > 0 ? ' · Bestzeit ${_zeit(bestwert('minen$_stufe'))}' : ''}',
        message: msg,
        big: big,
        field: (context, platz) => _tippfeld(passend(platz.width, platz.height, _m.breite / _m.hoehe), _m.breite, _m.hoehe, _tipp, _male, onLong: _fahne),
        controls: [
          ChoiceChip(avatar: const Icon(Icons.flag, size: 18), label: const Text('Fahnen'), selected: _fahnen, onSelected: (v) => setState(() => _fahnen = v)),
          for (final (i, s) in _stufen.indexed) ActionButton(primary: i == _stufe && _m.vorbei, label: s.$1, onPressed: () => _neu(i)),
        ],
      );

  static const _farben = [Colors.black, Color(0xFF1565C0), Color(0xFF2E7D32), Color(0xFFC62828), Color(0xFF4A148C), Color(0xFF6D2A0E), Color(0xFF00838F), Colors.black, Color(0xFF616161)];

  void _male(Canvas c, Size z) {
    final u = z.width / _m.breite;
    for (var i = 0; i < _m.mine.length; i++) {
      final r = Rect.fromLTWH(i % _m.breite * u, i ~/ _m.breite * u, u, u).deflate(u * 0.03);
      final rr = RRect.fromRectAndRadius(r, Radius.circular(u * 0.12));
      final zeigMine = _m.vorbei && _m.mine[i];
      if (_m.offen[i] || zeigMine) {
        c.drawRRect(rr, Paint()..color = i == _m.explodiert ? const Color(0xFFE57373) : const Color(0xFFEFE3C6));
        if (zeigMine) {
          final p = Paint()
            ..color = _ink
            ..strokeWidth = u * 0.08;
          for (var k = 0; k < 4; k++) {
            final o = Offset.fromDirection(k * math.pi / 4, u * 0.34);
            c.drawLine(r.center - o, r.center + o, p);
          }
          c.drawCircle(r.center, u * 0.24, p);
          c.drawCircle(r.center - Offset(u * 0.08, u * 0.08), u * 0.06, Paint()..color = Colors.white);
        } else {
          final n = _m.zahl(i);
          if (n > 0) malText(c, r.center, '$n', u * 0.66, _farben[n]);
        }
      } else {
        c.drawRRect(rr, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF7FB2CC), Color(0xFF3F7894)]).createShader(r));
      }
      if (_m.fahne[i]) {
        final o = r.center;
        c.drawLine(o + Offset(-u * 0.1, u * 0.28), o + Offset(-u * 0.1, -u * 0.28), Paint()
          ..color = _ink
          ..strokeWidth = u * 0.07);
        c.drawPath(
            Path()
              ..moveTo(o.dx - u * 0.1, o.dy - u * 0.3)
              ..lineTo(o.dx + u * 0.26, o.dy - u * 0.14)
              ..lineTo(o.dx - u * 0.1, o.dy + u * 0.02)
              ..close(),
            Paint()..color = _m.vorbei && !_m.mine[i] ? Colors.grey : const Color(0xFFD32F2F));
      }
    }
  }
}

// ================================================================ 2048

class Schieber2048Screen extends StatefulWidget {
  const Schieber2048Screen({super.key, this.seed});
  final int? seed;
  @override
  State<Schieber2048Screen> createState() => _Schieber2048State();
}

class _Schieber2048State extends State<Schieber2048Screen> with PraemienSpiel {
  late final _rng = math.Random(widget.seed);
  Zahlenschieber? _g;
  int _gezahlt = 0;
  Offset _zug = Offset.zero;

  /// Prämie beim ersten Erreichen einer Zahl in dieser Runde.
  static const _lohn = {256: 25, 512: 75, 1024: 200, 2048: 600, 4096: 1500, 8192: 4000};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_g != null) return;
    final d = app.settings.loadGame('2048');
    final f = d?['feld'];
    if (f is List && f.length == 16) {
      _g = Zahlenschieber([for (final x in f) (x as num).toInt()])..punkte = (d!['punkte'] as num).toInt();
      _gezahlt = (d['gezahlt'] as num).toInt();
    } else {
      _start();
    }
  }

  void _start() {
    _g = Zahlenschieber()
      ..neueZahl(_rng)
      ..neueZahl(_rng);
    _gezahlt = 0;
    msg = '';
    big = false;
  }

  void _schieb(int r) {
    final g = _g!;
    if (g.fest || !g.schiebe(r)) return;
    app.sfx.play(Sound.tick);
    g.neueZahl(_rng);
    final top = g.feld.reduce(math.max);
    setState(() => msg = '');
    if (top > _gezahlt && _lohn.containsKey(top)) {
      _gezahlt = top;
      praemie(_lohn[top]!, '$top erreicht!');
    }
    if (g.fest) {
      final neu = merkeBest('2048', g.punkte);
      app.sfx.play(Sound.lose);
      setState(() => msg = 'Kein Zug mehr. ${formatCoins(g.punkte)} Punkte${neu ? ', neuer Bestwert!' : ''}');
      app.settings.clearGame('2048');
    } else {
      app.settings.saveGame('2048', {'feld': g.feld, 'punkte': g.punkte, 'gezahlt': _gezahlt});
    }
  }

  bool _taste(KeyEvent e) {
    if (e is KeyUpEvent) return false;
    final r = {LogicalKeyboardKey.arrowLeft: 0, LogicalKeyboardKey.arrowUp: 1, LogicalKeyboardKey.arrowRight: 2, LogicalKeyboardKey.arrowDown: 3}[e.logicalKey];
    if (r == null) return false;
    _schieb(r);
    return true;
  }

  @override
  Widget build(BuildContext context) => SpielSeite(
        title: '2048',
        background: _blau,
        guide: const GameGuide('2048', [
          GuideSection('So geht es', 'Wische in eine Richtung, alle Steine rutschen dorthin. Stoßen zwei gleiche zusammen, werden sie zu einem mit doppeltem Wert. Nach jedem Zug kommt eine neue 2 oder 4 dazu. Am PC gehen die Pfeiltasten.'),
          GuideSection('Münzen', 'In jeder Runde bringt das erste Erreichen: 256 gibt 25, 512 gibt 75, 1024 gibt 200, 2048 gibt 600, 4096 gibt 1.500.'),
          GuideSection('Tipp', 'Halte die größte Zahl in einer Ecke und schieb möglichst nur in zwei Richtungen.'),
        ]),
        info: 'Punkte ${formatCoins(_g!.punkte)} · Bestwert ${formatCoins(math.max(bestwert('2048'), _g!.punkte))}',
        message: msg,
        big: big,
        onKey: _taste,
        field: (context, platz) => GestureDetector(
          onPanStart: (_) => _zug = Offset.zero,
          onPanUpdate: (d) => _zug += d.delta,
          onPanEnd: (_) {
            if (_zug.distance < 18) return;
            _schieb(_zug.dx.abs() > _zug.dy.abs() ? (_zug.dx < 0 ? 0 : 2) : (_zug.dy < 0 ? 1 : 3));
          },
          child: CustomPaint(size: Size.square(math.min(platz.shortestSide, 620)), painter: ArtPaint(_male)),
        ),
        controls: [
          ActionButton(
              primary: _g!.fest,
              label: 'Neues Spiel',
              onPressed: () {
                merkeBest('2048', _g!.punkte);
                app.settings.clearGame('2048');
                setState(_start);
              }),
        ],
      );

  void _male(Canvas c, Size z) {
    final u = z.width / 4;
    c.drawRRect(RRect.fromRectAndRadius(Offset.zero & z, Radius.circular(u * 0.12)), Paint()..color = const Color(0xFF3A2116));
    const farben = [Color(0xFFEFE3C6), Color(0xFFF2D59B), Color(0xFFF2A33A), Color(0xFFEE8130), Color(0xFFE2582B), Color(0xFFC62828), Color(0xFFE0B020), Color(0xFFC79A12), Color(0xFF7CB342), Color(0xFF2E7D32), Color(0xFF1F7FA3), Color(0xFF4527A0), Color(0xFF880E4F)];
    for (var i = 0; i < 16; i++) {
      final v = _g!.feld[i];
      final r = Rect.fromLTWH(i % 4 * u, i ~/ 4 * u, u, u).deflate(u * 0.05);
      final k = v == 0 ? 0 : (math.log(v) / math.ln2).round();
      c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(u * 0.09)), Paint()..color = v == 0 ? const Color(0x22FFFFFF) : farben[math.min(k - 1, farben.length - 1)]);
      if (v > 0) malText(c, r.center, '$v', u * 0.46, k <= 2 ? _ink : Colors.white, breite: u * 0.78);
    }
  }
}

// ================================================================ Schiebepuzzle

class SchiebeScreen extends StatefulWidget {
  const SchiebeScreen({super.key, this.seed});
  final int? seed;
  @override
  State<SchiebeScreen> createState() => _SchiebeState();
}

class _SchiebeState extends State<SchiebeScreen> with PraemienSpiel {
  late final _rng = math.Random(widget.seed);
  int _n = 3;
  bool _bild = false, _fertig = false;
  late Schiebefeld _f = Schiebefeld(3)..mische(_rng);
  static const _lohn = {3: 50, 4: 150, 5: 350};

  void _neu(int n) => setState(() {
        _n = n;
        _f = Schiebefeld(n)..mische(_rng);
        _fertig = false;
        msg = '';
        big = false;
      });

  void _tipp(int x, int y) {
    if (_fertig || !_f.schiebe(y * _n + x)) return;
    app.sfx.play(Sound.tick);
    setState(() {});
    if (_f.fertig) {
      _fertig = true;
      final neu = merkeBest('schiebe$_n', _f.zuege, kleinerIstBesser: true);
      praemie(_lohn[_n]!, 'Geschafft in ${_f.zuege} Zügen${neu ? ', neuer Bestwert' : ''}!');
    }
  }

  @override
  Widget build(BuildContext context) => SpielSeite(
        title: 'Schiebepuzzle',
        background: _blau,
        guide: const GameGuide('Schiebepuzzle', [
          GuideSection('So geht es', 'Tippe einen Stein neben der Lücke an, er rutscht hinein. Du kannst auch gleich eine ganze Reihe schieben. Ziel: alle Zahlen der Reihe nach, die Lücke unten rechts. Mit „Bild“ setzt du statt Zahlen ein Bild zusammen.'),
          GuideSection('Münzen', '3 mal 3 bringt 50, 4 mal 4 bringt 150, 5 mal 5 bringt 350. Jedes Puzzle ist lösbar.'),
        ]),
        info: 'Züge ${_f.zuege}${bestwert('schiebe$_n') > 0 ? ' · Bestwert ${bestwert('schiebe$_n')}' : ''}',
        message: msg,
        big: big,
        field: (context, platz) => _tippfeld(Size.square(math.min(platz.shortestSide, 620)), _n, _n, _tipp, _male),
        controls: [
          ChoiceChip(label: const Text('Bild'), selected: _bild, onSelected: (v) => setState(() => _bild = v)),
          for (final n in [3, 4, 5]) ActionButton(primary: _fertig && n == _n, label: '$n × $n', onPressed: () => _neu(n)),
        ],
      );

  void _male(Canvas c, Size z) {
    final u = z.width / _n;
    c.drawRRect(RRect.fromRectAndRadius(Offset.zero & z, const Radius.circular(10)), Paint()..color = const Color(0xFF2A160E));
    for (var i = 0; i < _n * _n; i++) {
      final v = _f.feld[i];
      if (v == 0 && !_fertig) continue;
      final r = Rect.fromLTWH(i % _n * u, i ~/ _n * u, u, u).deflate(_fertig && _bild ? 0 : u * 0.02);
      final rr = RRect.fromRectAndRadius(r, Radius.circular(_fertig && _bild ? 0 : u * 0.08));
      if (_bild) {
        final q = v == 0 ? _n * _n - 1 : v - 1;
        c.save();
        c.clipRRect(rr);
        c.translate((i % _n - q % _n) * u, (i ~/ _n - q ~/ _n) * u);
        _landschaft(c, z);
        c.restore();
      } else if (v != 0) {
        c.drawRRect(rr, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF2C879), Color(0xFFC98A3A)]).createShader(r));
        malText(c, r.center, '$v', u * 0.46, _f.feld[i] == i + 1 ? const Color(0xFF1B5E20) : _ink, zier: true);
      }
    }
  }

  /// Abendlandschaft mit Leuchtturm.
  static void _landschaft(Canvas c, Size z) {
    final w = z.width;
    c.drawRect(Offset.zero & z, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF283593), Color(0xFFEF6C00), Color(0xFFFFD54F)], stops: [0, 0.55, 0.7]).createShader(Offset.zero & z));
    c.drawCircle(Offset(w * 0.3, w * 0.55), w * 0.12, Paint()..color = const Color(0xFFFFF59D));
    c.drawRect(Rect.fromLTWH(0, w * 0.62, w, w * 0.38), Paint()..color = const Color(0xFF01579B));
    for (var k = 0; k < 9; k++) {
      c.drawOval(Rect.fromLTWH(w * (0.05 + 0.31 * (k % 3)) + k * 6, w * (0.68 + 0.035 * k), w * 0.16, w * 0.012), Paint()..color = const Color(0x88FFE082));
    }
    c.drawPath(
        Path()
          ..moveTo(w * 0.5, w)
          ..quadraticBezierTo(w * 0.62, w * 0.6, w * 0.82, w * 0.62)
          ..lineTo(w, w * 0.6)
          ..lineTo(w, w)
          ..close(),
        Paint()..color = const Color(0xFF33691E));
    for (var k = 0; k < 5; k++) {
      c.drawRect(Rect.fromLTWH(w * (0.735 + k * 0.004), w * (0.62 - (k + 1) * 0.075), w * (0.09 - k * 0.008), w * 0.076), Paint()..color = k.isEven ? const Color(0xFFD32F2F) : Colors.white);
    }
    c.drawRect(Rect.fromLTWH(w * 0.75, w * 0.18, w * 0.06, w * 0.065), Paint()..color = const Color(0xFFFFF176));
    c.drawPath(
        Path()
          ..moveTo(w * 0.735, w * 0.18)
          ..lineTo(w * 0.78, w * 0.12)
          ..lineTo(w * 0.825, w * 0.18)
          ..close(),
        Paint()..color = const Color(0xFF241410));
    c.drawPath(
        Path()
          ..moveTo(w * 0.75, w * 0.21)
          ..lineTo(0, w * 0.08)
          ..lineTo(0, w * 0.3)
          ..close(),
        Paint()..color = const Color(0x44FFF59D));
  }
}

// ================================================================ Farbcode

class FarbcodeScreen extends StatefulWidget {
  const FarbcodeScreen({super.key, this.seed});
  final int? seed;
  @override
  State<FarbcodeScreen> createState() => _FarbcodeState();
}

class _FarbcodeState extends State<FarbcodeScreen> with PraemienSpiel {
  static const farben = [Color(0xFFE53935), Color(0xFF43A047), Color(0xFF1E88E5), Color(0xFFFDD835), Color(0xFFFB8C00), Color(0xFF8E24AA)];
  static const _versuche = 10;
  late final _rng = math.Random(widget.seed);
  late List<int> _geheim = _wuerfle();
  final List<List<int>> _tipps = [];
  List<int> _akt = [-1, -1, -1, -1];
  int _platz = 0;
  bool _vorbei = false;

  List<int> _wuerfle() => [for (var i = 0; i < 4; i++) _rng.nextInt(6)];

  void _neu() => setState(() {
        _geheim = _wuerfle();
        _tipps.clear();
        _akt = [-1, -1, -1, -1];
        _platz = 0;
        _vorbei = false;
        msg = '';
        big = false;
      });

  void _farbe(int f) {
    if (_vorbei) return;
    app.sfx.play(Sound.chip);
    setState(() {
      _akt[_platz] = f;
      final n = _akt.indexOf(-1);
      _platz = n >= 0 ? n : (_platz + 1) % 4;
    });
  }

  void _pruefe() {
    if (_akt.contains(-1)) return;
    final (g, _) = farbcodeBewerten(_geheim, _akt);
    setState(() {
      _tipps.add(_akt);
      _akt = [-1, -1, -1, -1];
      _platz = 0;
    });
    if (g == 4) {
      _vorbei = true;
      praemie(math.max(30, 220 - 20 * _tipps.length), 'Geknackt im ${_tipps.length}. Versuch!');
    } else if (_tipps.length == _versuche) {
      _vorbei = true;
      praemie(0, 'Nicht geknackt. Oben siehst du den Code.');
    } else {
      app.sfx.play(Sound.tick);
    }
  }

  @override
  Widget build(BuildContext context) => SpielSeite(
        title: 'Farbcode',
        background: _blau,
        guide: const GameGuide('Farbcode', [
          GuideSection('Ziel', 'Der Computer hat vier Farben in einer Reihe versteckt, Farben dürfen doppelt sein. Du hast zehn Versuche, den Code zu knacken.'),
          GuideSection('Hinweise', 'Nach jedem Versuch gibt es Stifte. Schwarz: richtige Farbe am richtigen Platz. Weiß: Farbe kommt vor, aber woanders. Welcher Stift zu welcher Farbe gehört, wird nicht verraten.'),
          GuideSection('Münzen', 'Je schneller, desto mehr: 200 beim ersten Versuch, für jeden weiteren 20 weniger, mindestens 30.'),
        ]),
        info: 'Versuch ${math.min(_versuche, _tipps.length + 1)} von $_versuche',
        message: msg,
        big: big,
        field: (context, platz) {
          final s = passend(math.min(platz.width, 460), platz.height, 0.68);
          return _tippfeld(s, 6, 11, (x, y) {
            if (!_vorbei && y == _tipps.length + 1 && x < 4) setState(() => _platz = x);
          }, _male);
        },
        panel: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final (i, f) in farben.indexed)
            Flexible(
              child: GestureDetector(
                onTap: () => _farbe(i),
                child: Container(
                  height: 46,
                  constraints: const BoxConstraints(maxWidth: 46),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(color: f, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                  child: Center(child: Text('${i + 1}', style: const TextStyle(color: _ink, fontWeight: FontWeight.w800))),
                ),
              ),
            ),
        ]),
        controls: [
          ActionButton(primary: !_vorbei, label: 'Prüfen', onPressed: _vorbei || _akt.contains(-1) ? null : _pruefe),
          ActionButton(primary: _vorbei, label: 'Neuer Code', onPressed: _neu),
        ],
      );

  void _male(Canvas c, Size z) {
    final u = z.height / 11, w = z.width / 6;
    c.drawRRect(RRect.fromRectAndRadius(Offset.zero & z, const Radius.circular(10)), Paint()..color = const Color(0xFF5A3420));
    void stift(Offset o, int f, {bool rand = false}) {
      c.drawCircle(o, u * 0.36, Paint()..color = f < 0 ? const Color(0xFF3A2116) : farben[f]);
      if (f >= 0) malText(c, o, '${f + 1}', u * 0.34, const Color(0xAA241410));
      if (rand) {
        c.drawCircle(o, u * 0.4, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFFFFC95C));
      }
    }

    c.drawRect(Rect.fromLTWH(0, 0, z.width, u), Paint()..color = const Color(0xFF2A160E));
    for (var i = 0; i < 4; i++) {
      final o = Offset((i + 0.5) * w, u / 2);
      if (_vorbei) {
        stift(o, _geheim[i]);
      } else {
        malText(c, o, '?', u * 0.6, const Color(0xFFFFC95C), zier: true);
      }
    }
    for (var r = 0; r < _versuche; r++) {
      final y = (r + 1.5) * u;
      final t = r < _tipps.length ? _tipps[r] : (r == _tipps.length ? _akt : const [-1, -1, -1, -1]);
      if (r == _tipps.length && !_vorbei) c.drawRect(Rect.fromLTWH(0, y - u / 2, z.width, u), Paint()..color = const Color(0x22FFFFFF));
      for (var i = 0; i < 4; i++) {
        stift(Offset((i + 0.5) * w, y), t[i], rand: r == _tipps.length && i == _platz && !_vorbei);
      }
      if (r < _tipps.length) {
        final (g, f) = farbcodeBewerten(_geheim, t);
        for (var k = 0; k < 4; k++) {
          final o = Offset(w * 5 + (k % 2 - 0.5) * u * 0.44, y + (k ~/ 2 - 0.5) * u * 0.44);
          c.drawCircle(o, u * 0.15, Paint()..color = k < g ? Colors.black : (k < g + f ? Colors.white : const Color(0xFF4A2A18)));
        }
      }
    }
  }
}

// ================================================================ Buchstaben-Tastatur

Widget _tastatur(void Function(String) onTap, Color Function(String) farbe, {List<String> reihen = const ['QWERTZUIOPÜ', 'ASDFGHJKLÖÄ', 'YXCVBNM'], List<Widget> extra = const []}) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (k, r) in reihen.indexed)
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (final b in r.split(''))
              Flexible(
                child: Container(
                  height: 42,
                  constraints: const BoxConstraints(maxWidth: 42),
                  margin: const EdgeInsets.all(1.5),
                  child: Material(
                    color: farbe(b),
                    borderRadius: BorderRadius.circular(6),
                    child: InkWell(onTap: () => onTap(b), child: Center(child: FittedBox(child: Text(b, style: const TextStyle(color: _ink, fontSize: 18, fontWeight: FontWeight.w700))))),
                  ),
                ),
              ),
            if (k == reihen.length - 1) ...extra,
          ]),
      ],
    );

// ================================================================ Wortfünfer

class WortfuenferScreen extends StatefulWidget {
  const WortfuenferScreen({super.key, this.seed});
  final int? seed;
  @override
  State<WortfuenferScreen> createState() => _WortfuenferState();
}

class _WortfuenferState extends State<WortfuenferScreen> with PraemienSpiel {
  late final _rng = math.Random(widget.seed);
  late String _geheim = fuenfer[_rng.nextInt(fuenfer.length)];
  final List<String> _tipps = [];
  String _akt = '';
  bool _vorbei = false;

  void _taste(String b) {
    if (_vorbei || _akt.length >= 5) return;
    app.sfx.play(Sound.tick);
    setState(() {
      _akt += b;
      msg = '';
    });
  }

  void _weg() {
    if (_akt.isNotEmpty) setState(() => _akt = _akt.substring(0, _akt.length - 1));
  }

  void _pruefe() {
    if (_vorbei) return;
    if (_akt.length < 5) {
      setState(() => msg = 'Fünf Buchstaben, bitte');
      return;
    }
    final t = _akt;
    setState(() {
      _tipps.add(t);
      _akt = '';
    });
    if (t == _geheim) {
      _vorbei = true;
      praemie(const [500, 250, 150, 100, 60, 40][_tipps.length - 1], 'Richtig im ${_tipps.length}. Versuch!');
    } else if (_tipps.length == 6) {
      _vorbei = true;
      praemie(0, 'Das Wort war $_geheim');
    } else {
      app.sfx.play(Sound.card);
    }
  }

  void _neu() => setState(() {
        _geheim = fuenfer[_rng.nextInt(fuenfer.length)];
        _tipps.clear();
        _akt = '';
        _vorbei = false;
        msg = '';
        big = false;
      });

  bool _key(KeyEvent e) {
    if (e is KeyUpEvent) return false;
    if (e.logicalKey == LogicalKeyboardKey.enter) {
      _vorbei ? _neu() : _pruefe();
      return true;
    }
    if (e.logicalKey == LogicalKeyboardKey.backspace) {
      _weg();
      return true;
    }
    final b = (e.character ?? '').toUpperCase();
    if (RegExp(r'^[A-Z]$').hasMatch(b)) {
      _taste(b);
      return true;
    }
    return false;
  }

  static const _stufe = [Color(0xFF78909C), Color(0xFFFFCA28), Color(0xFF66BB6A)];

  Color _farbe(String b) {
    var best = -1;
    for (final t in _tipps) {
      final w = wortBewerten(_geheim, t);
      for (var i = 0; i < 5; i++) {
        if (t[i] == b) best = math.max(best, w[i]);
      }
    }
    return best < 0 ? _papier : _stufe[best];
  }

  @override
  Widget build(BuildContext context) => SpielSeite(
        title: 'Wortfünfer',
        background: _blau,
        guide: const GameGuide('Wortfünfer', [
          GuideSection('Ziel', 'Errate ein Wort mit fünf Buchstaben in höchstens sechs Versuchen. Umlaute und ß kommen nicht vor.'),
          GuideSection('Farben', 'Grün: Buchstabe stimmt und steht richtig. Gelb: Buchstabe kommt vor, steht aber woanders. Grau: kommt nicht (noch einmal) vor. Zusätzlich markiert ein Punkt gelbe und ein Rahmen grüne Felder.'),
          GuideSection('Gut zu wissen', 'Es gibt keine Wörterbuch-Prüfung: Du darfst auch Buchstaben ausprobieren, die kein Wort ergeben.'),
          GuideSection('Münzen', '500, 250, 150, 100, 60 oder 40, je nachdem, im wievielten Versuch du es schaffst.'),
        ]),
        info: 'Versuch ${math.min(6, _tipps.length + 1)} von 6',
        message: msg,
        big: big,
        onKey: _key,
        field: (context, platz) => CustomPaint(size: passend(math.min(platz.width, 400), platz.height, 5 / 6), painter: ArtPaint(_male)),
        panel: _tastatur(_taste, _farbe, reihen: const ['QWERTZUIOP', 'ASDFGHJKL', 'YXCVBNM'], extra: [
          IconButton(tooltip: 'Löschen', visualDensity: VisualDensity.compact, color: Colors.white, icon: const Icon(Icons.backspace), onPressed: _weg),
        ]),
        controls: [
          ActionButton(primary: !_vorbei, label: 'Prüfen', onPressed: _vorbei || _akt.length < 5 ? null : _pruefe),
          if (_vorbei) ActionButton(primary: true, label: 'Neues Wort', onPressed: _neu),
        ],
      );

  void _male(Canvas c, Size z) {
    final u = z.width / 5;
    for (var r = 0; r < 6; r++) {
      final t = r < _tipps.length ? _tipps[r] : (r == _tipps.length ? _akt : '');
      final w = r < _tipps.length ? wortBewerten(_geheim, t) : null;
      for (var i = 0; i < 5; i++) {
        final q = Rect.fromLTWH(i * u, r * u, u, u).deflate(u * 0.05);
        final rr = RRect.fromRectAndRadius(q, Radius.circular(u * 0.08));
        c.drawRRect(rr, Paint()..color = w == null ? const Color(0x22FFFFFF) : _stufe[w[i]]);
        c.drawRRect(rr, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w != null && w[i] == 2 ? 3 : 1.5
          ..color = w != null && w[i] == 2 ? Colors.white : const Color(0x66FFFFFF));
        if (w != null && w[i] == 1) c.drawCircle(q.topRight + Offset(-u * 0.14, u * 0.14), u * 0.05, Paint()..color = _ink);
        if (i < t.length) malText(c, q.center, t[i], u * 0.6, w == null ? Colors.white : _ink);
      }
    }
  }
}

// ================================================================ Buchstabenraten

class BuchstabenScreen extends StatefulWidget {
  const BuchstabenScreen({super.key, this.seed});
  final int? seed;
  @override
  State<BuchstabenScreen> createState() => _BuchstabenState();
}

class _BuchstabenState extends State<BuchstabenScreen> with PraemienSpiel {
  static const _ballons = 8;
  late final _rng = math.Random(widget.seed);
  String _thema = '', _wort = '';
  final Set<String> _probiert = {};

  int get _fehler => _probiert.where((b) => !_wort.contains(b)).length;
  bool get _gewonnen => _wort.split('').every(_probiert.contains);
  bool get _vorbei => _gewonnen || _fehler >= _ballons;

  @override
  void initState() {
    super.initState();
    _ziehe();
  }

  void _ziehe() {
    _thema = rateWoerter.keys.elementAt(_rng.nextInt(rateWoerter.length));
    final w = rateWoerter[_thema]!;
    _wort = w[_rng.nextInt(w.length)];
    _probiert.clear();
    msg = '';
    big = false;
  }

  void _taste(String b) {
    if (_vorbei || !_probiert.add(b)) return;
    final da = _wort.contains(b);
    app.sfx.play(da ? Sound.coin : Sound.ball);
    setState(() => msg = da ? '' : 'Plopp! Kein $b dabei');
    if (_gewonnen) {
      praemie(40 + 20 * (_ballons - _fehler), 'Erraten: $_wort!');
    } else if (_vorbei) {
      praemie(0, 'Alle Ballons weg. Es war $_wort');
    }
  }

  @override
  Widget build(BuildContext context) => SpielSeite(
        title: 'Buchstabenraten',
        background: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1E88C7), Color(0xFF7FC4E8)])),
        guide: const GameGuide('Buchstabenraten', [
          GuideSection('Ziel', 'Errate das Wort Buchstabe für Buchstabe. Das Thema steht oben. Die Katze hängt an acht Ballons; bei jedem falschen Buchstaben platzt einer. Sind alle weg, landet sie weich auf dem Kissen und die Runde ist vorbei.'),
          GuideSection('Münzen', '40 für das Wort und 20 für jeden Ballon, der noch da ist. Umlaute sind eigene Buchstaben.'),
        ]),
        info: 'Thema: $_thema',
        message: msg,
        big: big,
        onKey: (e) {
          if (e is KeyUpEvent) return false;
          final b = (e.character ?? '').toUpperCase();
          if (!RegExp(r'^[A-ZÄÖÜ]$').hasMatch(b)) return false;
          _taste(b);
          return true;
        },
        field: (context, platz) => CustomPaint(size: platz, painter: ArtPaint(_male)),
        panel: _tastatur(_taste, (b) => !_probiert.contains(b) ? _papier : (_wort.contains(b) ? const Color(0xFF66BB6A) : const Color(0xFF78909C))),
        controls: [if (_vorbei) ActionButton(primary: true, label: 'Neues Wort', onPressed: () => setState(_ziehe))],
      );

  void _male(Canvas c, Size z) {
    final bz = math.min(z.width * 0.96 / _wort.length, z.height * 0.16).clamp(8.0, 46.0);
    final h = z.height - bz * 1.5, w = math.min(z.width, h * 1.3), mx = z.width / 2;
    final rest = _ballons - _fehler;
    final unten = rest <= 0;
    final katze = Offset(mx, unten ? h * 0.84 : h * 0.72);
    // Kissen
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(mx, h * 0.95), width: w * 0.5, height: h * 0.09), Radius.circular(h * 0.04)), Paint()..color = const Color(0xFFC2185B));
    const farben = [Color(0xFFE53935), Color(0xFFFDD835), Color(0xFF43A047), Color(0xFF8E24AA), Color(0xFFFB8C00), Color(0xFF3949AB), Color(0xFFEC407A), Color(0xFF00897B)];
    for (var i = 0; i < rest; i++) {
      final o = Offset(mx + ((i % 4) - 1.5) * w * 0.17 + (i > 3 ? w * 0.06 : 0), h * (i > 3 ? 0.17 : 0.33));
      c.drawLine(o, katze - Offset(0, h * 0.1), Paint()
        ..color = Colors.white70
        ..strokeWidth = 1.5);
      final r = Rect.fromCenter(center: o, width: h * 0.17, height: h * 0.21);
      c.drawOval(r, Paint()..color = farben[i]);
      c.drawOval(Rect.fromLTWH(r.left + r.width * 0.2, r.top + r.height * 0.15, r.width * 0.2, r.height * 0.25), Paint()..color = const Color(0x88FFFFFF));
    }
    // Katze
    final k = h * 0.1;
    final fell = Paint()..color = const Color(0xFFFFB74D);
    c.drawOval(Rect.fromCenter(center: katze + Offset(0, k * 0.7), width: k * 1.3, height: k * 1.5), fell);
    for (final s in [-1.0, 1.0]) {
      c.drawPath(
          Path()
            ..moveTo(katze.dx + s * k * 0.75, katze.dy - k * 0.2)
            ..lineTo(katze.dx + s * k * 0.65, katze.dy - k * 1.0)
            ..lineTo(katze.dx + s * k * 0.15, katze.dy - k * 0.6)
            ..close(),
          fell);
    }
    c.drawCircle(katze, k * 0.75, fell);
    final strich = Paint()
      ..color = _ink
      ..strokeWidth = math.max(1.2, k * 0.06)
      ..style = PaintingStyle.stroke;
    for (final s in [-1.0, 1.0]) {
      if (_vorbei && !_gewonnen) {
        c.drawArc(Rect.fromCenter(center: katze + Offset(s * k * 0.28, 0), width: k * 0.28, height: k * 0.2), 0, math.pi, false, strich);
      } else {
        c.drawCircle(katze + Offset(s * k * 0.28, -k * 0.05), k * 0.1, Paint()..color = _ink);
      }
      c.drawLine(katze + Offset(s * k * 0.3, k * 0.25), katze + Offset(s * k * 0.85, k * 0.2), strich);
    }
    c.drawArc(Rect.fromCenter(center: katze + Offset(0, k * 0.2), width: k * 0.4, height: k * 0.3), 0.2, math.pi - 0.4, false, strich);
    // Wort
    for (var i = 0; i < _wort.length; i++) {
      final x = mx + (i - (_wort.length - 1) / 2) * bz, y = z.height - bz * 0.7;
      final da = _probiert.contains(_wort[i]);
      c.drawLine(Offset(x - bz * 0.4, y + bz * 0.5), Offset(x + bz * 0.4, y + bz * 0.5), Paint()
        ..color = _ink
        ..strokeWidth = 2.5);
      if (da || _vorbei) malText(c, Offset(x, y), _wort[i], bz * 0.85, da ? _ink : const Color(0xFFC62828));
    }
  }
}
