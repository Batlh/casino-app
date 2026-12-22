import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../extra/kit.dart';

const _nacht = BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A1446), Color(0xFF0B0720)]));

// ================================================================ Schlange

class SchlangeScreen extends StatefulWidget {
  const SchlangeScreen({super.key, this.seed});
  final int? seed;
  @override
  State<SchlangeScreen> createState() => _SchlangeState();
}

class _SchlangeState extends State<SchlangeScreen> with PraemienSpiel, Spieltakt {
  static const n = 17;
  late final _rng = math.Random(widget.seed);
  List<(int, int)> _s = [(8, 8), (7, 8), (6, 8)];
  (int, int) _dir = (1, 0);
  final List<(int, int)> _puffer = [];
  (int, int) _futter = (12, 8);
  double _uhr = 0;
  bool _tot = false;
  bool _wand = true;
  Offset _zug = Offset.zero;

  int get _punkte => _s.length - 3;

  void _neu() {
    setState(() {
      _s = [(8, 8), (7, 8), (6, 8)];
      _dir = (1, 0);
      _puffer.clear();
      _uhr = 0;
      _tot = false;
      msg = '';
      big = false;
      _legeFutter();
    });
    takt(true);
  }

  void _legeFutter() {
    final frei = [for (var x = 0; x < n; x++) for (var y = 0; y < n; y++) if (!_s.contains((x, y))) (x, y)];
    _futter = frei[_rng.nextInt(frei.length)];
  }

  void _richtung((int, int) d) {
    if (_tot) return;
    final letzte = _puffer.isEmpty ? _dir : _puffer.last;
    if (d == letzte || (d.$1 == -letzte.$1 && d.$2 == -letzte.$2) || _puffer.length >= 2) return;
    _puffer.add(d);
    if (!laeuft) takt(true);
  }

  @override
  void schritt(double dt) {
    _uhr += dt;
    final tempo = math.max(0.075, 0.17 - _punkte * 0.002);
    if (_uhr < tempo) return;
    _uhr -= tempo;
    if (_puffer.isNotEmpty) _dir = _puffer.removeAt(0);
    var x = _s.first.$1 + _dir.$1, y = _s.first.$2 + _dir.$2;
    final drin = x >= 0 && y >= 0 && x < n && y < n;
    if (!_wand) {
      x = (x + n) % n;
      y = (y + n) % n;
    }
    final frisst = (x, y) == _futter;
    final koerper = frisst ? _s : _s.sublist(0, _s.length - 1);
    if ((_wand && !drin) || koerper.contains((x, y))) {
      _tot = true;
      takt(false);
      final neu = merkeBest('schlange', _punkte);
      final m = _punkte * 5;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) praemie(m, '$_punkte Äpfel${neu && _punkte > 0 ? ', neuer Bestwert' : ''}.');
      });
      return;
    }
    _s = [(x, y), ...koerper];
    if (frisst) {
      app.sfx.play(Sound.coin);
      _legeFutter();
    }
  }

  static final _tasten = {
    LogicalKeyboardKey.arrowLeft: (-1, 0), LogicalKeyboardKey.arrowRight: (1, 0), LogicalKeyboardKey.arrowUp: (0, -1), LogicalKeyboardKey.arrowDown: (0, 1), //
    LogicalKeyboardKey.keyA: (-1, 0), LogicalKeyboardKey.keyD: (1, 0), LogicalKeyboardKey.keyW: (0, -1), LogicalKeyboardKey.keyS: (0, 1),
  };

  @override
  Widget build(BuildContext context) => SpielSeite(
        title: 'Schlange',
        background: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1B4D2B), Color(0xFF0B2614)])),
        guide: const GameGuide('Schlange', [
          GuideSection('So geht es', 'Wische oder nimm die Pfeiltasten, um die Schlange zu lenken. Jeder Apfel macht sie länger und etwas schneller. Beißt sie sich selbst oder stößt an die Wand, ist die Runde vorbei.'),
          GuideSection('Ohne Wände', 'Schaltest du die Wände aus, kommt die Schlange auf der anderen Seite wieder heraus.'),
          GuideSection('Münzen', '5 Münzen je Apfel.'),
        ]),
        info: 'Äpfel $_punkte · Bestwert ${math.max(_punkte, bestwert('schlange'))}',
        message: msg.isEmpty && !laeuft ? 'Wischen oder Pfeiltasten' : msg,
        big: big,
        onKey: (e) {
          if (e is KeyUpEvent) return false;
          final d = _tasten[e.logicalKey];
          if (d == null) return false;
          _richtung(d);
          return true;
        },
        field: (context, platz) => GestureDetector(
          onPanStart: (_) => _zug = Offset.zero,
          onPanUpdate: (d) {
            _zug += d.delta;
            if (_zug.distance < 22) return;
            _richtung(_zug.dx.abs() > _zug.dy.abs() ? (_zug.dx.sign.toInt(), 0) : (0, _zug.dy.sign.toInt()));
            _zug = Offset.zero;
          },
          child: CustomPaint(size: Size.square(platz.shortestSide), painter: ArtPaint(_male)),
        ),
        controls: [
          ActionButton(primary: !laeuft, label: _tot ? 'Nochmal' : (laeuft ? 'Pause' : 'Start'), onPressed: () => _tot ? _neu() : setState(() => takt(!laeuft))),
          FilterChip(label: const Text('Wände'), selected: _wand, onSelected: laeuft ? null : (v) => setState(() => _wand = v)),
        ],
      );

  void _male(Canvas c, Size z) {
    final u = z.width / n;
    c.drawRect(Offset.zero & z, Paint()..color = const Color(0xFF9CCC65));
    for (var i = 0; i < n * n; i += 2) {
      c.drawRect(Rect.fromLTWH(i % n * u, i ~/ n * u, u, u), Paint()..color = const Color(0xFF8BC34A));
    }
    c.drawRect((Offset.zero & z).deflate(1.5), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = _wand ? const Color(0xFF4E342E) : const Color(0x664E342E));
    final f = Offset((_futter.$1 + 0.5) * u, (_futter.$2 + 0.5) * u);
    c.drawCircle(f, u * 0.38, Paint()..color = const Color(0xFFD32F2F));
    c.drawCircle(f - Offset(u * 0.12, u * 0.12), u * 0.09, Paint()..color = const Color(0xAAFFFFFF));
    c.drawOval(Rect.fromCenter(center: f + Offset(u * 0.1, -u * 0.42), width: u * 0.3, height: u * 0.14), Paint()..color = const Color(0xFF2E7D32));
    for (var i = _s.length - 1; i >= 0; i--) {
      final o = Offset((_s[i].$1 + 0.5) * u, (_s[i].$2 + 0.5) * u);
      c.drawCircle(o, u * (i == 0 ? 0.5 : 0.44), Paint()..color = i == 0 ? const Color(0xFF283593) : (i.isEven ? const Color(0xFF3949AB) : const Color(0xFF5C6BC0)));
      if (i == 0) {
        for (final s in [-1.0, 1.0]) {
          final e = o + Offset(_dir.$1 * u * 0.15 + _dir.$2 * s * u * 0.2, _dir.$2 * u * 0.15 + _dir.$1 * s * u * 0.2);
          c.drawCircle(e, u * 0.12, Paint()..color = Colors.white);
          c.drawCircle(e, u * 0.06, Paint()..color = _tot ? const Color(0xFFD32F2F) : Colors.black);
        }
      }
    }
  }
}

// ================================================================ Steinbrecher (Breakout)

class SteinbrecherScreen extends StatefulWidget {
  const SteinbrecherScreen({super.key, this.seed});
  final int? seed;
  @override
  State<SteinbrecherScreen> createState() => _SteinbrecherState();
}

class _SteinbrecherState extends State<SteinbrecherScreen> with PraemienSpiel, Spieltakt {
  // Feld: Breite 100, Höhe 130
  static const _sp = 9, _bw = 100 / _sp, _bh = 5.0;
  late final _rng = math.Random(widget.seed);
  double _x = 50, _breit = 18;
  final List<(Offset, Offset)> _baelle = [];
  List<int> _steine = [];
  final List<(Offset, int)> _gaben = []; // 0 breiter, 1 zweiter Ball, 2 Leben
  int _leben = 3, _punkte = 0, _level = 1, _tasteX = 0;
  bool _klebt = true, _aus = false;

  @override
  void initState() {
    super.initState();
    _baue();
  }

  void _baue() {
    _steine = [
      for (var r = 0; r < 7; r++)
        for (var s = 0; s < _sp; s++)
          switch ((_level - 1) % 4) {
            0 => r < 5 ? 1 : 0,
            1 => (r + s).isEven ? (r < 2 ? 2 : 1) : 0,
            2 => (s - 4).abs() <= r ? (r == 6 ? 2 : 1) : 0,
            _ => s % 2 == 0 ? (r % 3 == 0 ? 2 : 1) : (r == 3 ? 1 : 0),
          },
    ];
    _aufschlag();
  }

  void _aufschlag() {
    _baelle
      ..clear()
      ..add((Offset(_x, 118), Offset.zero));
    _gaben.clear();
    _breit = 18;
    _klebt = true;
  }

  void _los() {
    if (_aus) {
      setState(() {
        _aus = false;
        _leben = 3;
        _punkte = 0;
        _level = 1;
        msg = '';
        big = false;
        _baue();
      });
    }
    if (_klebt) {
      _klebt = false;
      final v = 62.0 + _level * 5;
      final a = -math.pi / 2 + (_rng.nextDouble() - 0.5) * 0.9;
      _baelle[0] = (_baelle[0].$1, Offset(math.cos(a), math.sin(a)) * v);
    }
    takt(true);
  }

  @override
  void schritt(double dt) {
    _x = (_x + _tasteX * 95 * dt).clamp(_breit / 2, 100 - _breit / 2);
    if (_klebt) {
      _baelle[0] = (Offset(_x, 118), Offset.zero);
      return;
    }
    for (var b = _baelle.length - 1; b >= 0; b--) {
      var (p, v) = _baelle[b];
      // In zwei Halbschritten, damit der Ball nicht durch Steine springt
      for (var k = 0; k < 2; k++) {
        p += v * (dt / 2);
        if (p.dx < 1.8 && v.dx < 0 || p.dx > 98.2 && v.dx > 0) v = Offset(-v.dx, v.dy);
        if (p.dy < 1.8 && v.dy < 0) v = Offset(v.dx, -v.dy);
        final s = p.dx ~/ _bw, r = ((p.dy - 14) / _bh).floor();
        if (r >= 0 && r < 7 && s >= 0 && s < _sp && _steine[r * _sp + s] > 0) {
          final i = r * _sp + s;
          _steine[i]--;
          _punkte += 10;
          app.sfx.play(Sound.tick);
          if (_steine[i] == 0 && _rng.nextInt(7) == 0) _gaben.add((p, _rng.nextInt(3)));
          final mx = (s + 0.5) * _bw, my = 14 + (r + 0.5) * _bh;
          if ((p.dx - mx).abs() / _bw > (p.dy - my).abs() / _bh) {
            v = Offset((p.dx > mx ? 1 : -1) * v.dx.abs(), v.dy);
          } else {
            v = Offset(v.dx, (p.dy > my ? 1 : -1) * v.dy.abs());
          }
        }
        if (v.dy > 0 && p.dy > 118.5 && p.dy < 123 && (p.dx - _x).abs() < _breit / 2 + 1.5) {
          final a = -math.pi / 2 + ((p.dx - _x) / (_breit / 2)).clamp(-1.0, 1.0) * 1.05;
          v = Offset(math.cos(a), math.sin(a)) * v.distance;
          app.sfx.play(Sound.chip);
        }
      }
      _baelle[b] = (p, v);
      if (p.dy > 133) _baelle.removeAt(b);
    }
    for (var g = _gaben.length - 1; g >= 0; g--) {
      final (p, art) = _gaben[g];
      final q = p + Offset(0, 32 * dt);
      _gaben[g] = (q, art);
      if (q.dy > 118 && q.dy < 124 && (q.dx - _x).abs() < _breit / 2 + 2) {
        _gaben.removeAt(g);
        app.sfx.play(Sound.coin);
        if (art == 0) _breit = 28;
        if (art == 1 && _baelle.isNotEmpty) _baelle.add((_baelle.first.$1, Offset(-_baelle.first.$2.dx, _baelle.first.$2.dy)));
        if (art == 2) _leben++;
      } else if (q.dy > 132) {
        _gaben.removeAt(g);
      }
    }
    if (_steine.every((s) => s == 0)) {
      takt(false);
      final l = _level;
      _level++;
      _baue();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) praemie(100 + 25 * l, 'Mauer $l geschafft!');
      });
    } else if (_baelle.isEmpty) {
      _leben--;
      app.sfx.play(Sound.lose);
      if (_leben <= 0) {
        _aus = true;
        takt(false);
        final neu = merkeBest('steinbrecher', _punkte);
        msg = 'Vorbei mit ${formatCoins(_punkte)} Punkten${neu ? ', neuer Bestwert!' : ''}';
        _baelle.add((Offset(_x, 118), Offset.zero));
      } else {
        _aufschlag();
      }
    }
  }

  @override
  Widget build(BuildContext context) => SpielSeite(
        title: 'Steinbrecher',
        background: _nacht,
        guide: const GameGuide('Steinbrecher', [
          GuideSection('So geht es', 'Zieh den Finger oder die Maus über das Feld, der Schläger folgt. Tippen schießt den Ball ab. Triff alle Steine; silberne brauchen zwei Treffer. Am PC gehen auch Pfeiltasten und Leertaste.'),
          GuideSection('Lenken', 'Wo der Ball auf den Schläger trifft, bestimmt die Richtung: am Rand fliegt er flach weg.'),
          GuideSection('Kapseln', 'Manchmal fällt etwas herunter: B macht den Schläger breiter, 2 gibt einen zweiten Ball, das Herz ein Leben.'),
          GuideSection('Münzen', 'Die erste Mauer bringt 125, jede weitere 25 mehr.'),
        ]),
        info: 'Mauer $_level · Leben $_leben · Punkte ${formatCoins(_punkte)} · Bestwert ${formatCoins(math.max(_punkte, bestwert('steinbrecher')))}',
        message: msg.isEmpty && _klebt ? 'Tippen zum Abschießen' : msg,
        big: big,
        onKey: (e) {
          final r = {LogicalKeyboardKey.arrowLeft: -1, LogicalKeyboardKey.arrowRight: 1}[e.logicalKey];
          if (r != null) {
            _tasteX = e is KeyUpEvent ? 0 : r;
            if (!laeuft && !_aus) takt(true);
            return true;
          }
          if (e.logicalKey == LogicalKeyboardKey.space && e is KeyDownEvent) {
            _los();
            return true;
          }
          return false;
        },
        field: (context, platz) {
          final s = passend(platz.width, platz.height, 100 / 130);
          void zieh(Offset p) => setState(() {
                _x = (p.dx / s.width * 100).clamp(_breit / 2, 100 - _breit / 2);
                if (_klebt && !laeuft) _baelle[0] = (Offset(_x, 118), Offset.zero);
              });
          return MouseRegion(
            onHover: (e) => zieh(e.localPosition),
            child: GestureDetector(
              onTapUp: (_) => _los(),
              onPanStart: (d) => zieh(d.localPosition),
              onPanUpdate: (d) => zieh(d.localPosition),
              child: ClipRect(child: CustomPaint(size: s, painter: ArtPaint(_male))),
            ),
          );
        },
        controls: [ActionButton(primary: _klebt || !laeuft, label: _aus ? 'Nochmal' : (laeuft && !_klebt ? 'Pause' : 'Start'), onPressed: () => laeuft && !_klebt ? setState(() => takt(false)) : _los())],
      );

  void _male(Canvas c, Size z) {
    c.save();
    c.scale(z.width / 100);
    c.drawRect(const Rect.fromLTWH(0, 0, 100, 130), Paint()..color = const Color(0xFF14102E));
    c.drawRect(const Rect.fromLTWH(0, 0, 100, 130).deflate(0.4), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = const Color(0xFF7E57C2));
    const f = [Color(0xFFE53935), Color(0xFFFB8C00), Color(0xFFFDD835), Color(0xFF43A047), Color(0xFF1E88E5), Color(0xFF8E24AA), Color(0xFFEC407A)];
    for (var i = 0; i < _steine.length; i++) {
      if (_steine[i] == 0) continue;
      final r = Rect.fromLTWH(i % _sp * _bw, 14 + i ~/ _sp * _bh, _bw, _bh).deflate(0.35);
      c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(0.8)), Paint()..color = _steine[i] > 1 ? const Color(0xFFCFD8DC) : f[i ~/ _sp]);
      c.drawRect(Rect.fromLTWH(r.left + 0.6, r.top + 0.4, r.width - 1.2, 0.8), Paint()..color = const Color(0x55FFFFFF));
    }
    for (final (p, art) in _gaben) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: p, width: 8, height: 4.4), const Radius.circular(2.2)), Paint()..color = const [Color(0xFF43A047), Color(0xFF1E88E5), Color(0xFFE53935)][art]);
      if (art == 2) {
        for (final s in [-0.7, 0.7]) {
          c.drawCircle(p + Offset(s, -0.4), 0.85, Paint()..color = Colors.white);
        }
        c.drawPath(
            Path()
              ..moveTo(p.dx - 1.45, p.dy)
              ..lineTo(p.dx, p.dy + 1.6)
              ..lineTo(p.dx + 1.45, p.dy)
              ..close(),
            Paint()..color = Colors.white);
      } else {
        malText(c, p, art == 0 ? 'B' : '2', 3.6, Colors.white);
      }
    }
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(_x, 121.5), width: _breit, height: 3), const Radius.circular(1.5)), Paint()..color = const Color(0xFFFFC95C));
    for (final (p, _) in _baelle) {
      c.drawCircle(p, 1.8, Paint()..color = Colors.white);
    }
    c.restore();
  }
}

// ================================================================ Schlägerduell (Pong)

class SchlaegerScreen extends StatefulWidget {
  const SchlaegerScreen({super.key, this.seed});
  final int? seed;
  @override
  State<SchlaegerScreen> createState() => _SchlaegerState();
}

class _SchlaegerState extends State<SchlaegerScreen> with PraemienSpiel, Spieltakt {
  // Feld 100 breit, 150 hoch; Seite 0 unten, Seite 1 oben
  late final _rng = math.Random(widget.seed);
  int _gegner = 1; // 0 leicht, 1 mittel, 2 schwer, 3 zu zweit
  final List<double> _x = [50, 50];
  final List<int> _p = [0, 0];
  Offset _b = const Offset(50, 75), _v = Offset.zero;
  double _pause = 0;
  int _auf = 0;
  bool _aus = false;
  final List<int> _tasten = [0, 0];
  static const _ziel = 7, _w = 20.0, _lohn = [40, 100, 250];

  void _neu() {
    _p[0] = _p[1] = 0;
    _aus = false;
    msg = '';
    big = false;
    _aufschlag(_rng.nextInt(2));
    takt(true);
    setState(() {});
  }

  void _aufschlag(int zu) {
    _b = const Offset(50, 75);
    _auf = zu;
    _v = Offset.zero;
    _pause = 0.9;
  }

  @override
  void schritt(double dt) {
    for (var s = 0; s < 2; s++) {
      if (_tasten[s] != 0) _x[s] = (_x[s] + _tasten[s] * 110 * dt).clamp(_w / 2, 100 - _w / 2);
    }
    if (_gegner < 3) {
      // Computer oben: folgt dem Ball, begrenzt schnell, zielt nicht perfekt
      final ziel = _v.dy < 0 ? _b.dx + math.sin(_b.dy * 0.2) * const [9, 5, 2][_gegner] : 50.0;
      final tempo = const [34.0, 52.0, 78.0][_gegner] * dt;
      _x[1] = (_x[1] + (ziel - _x[1]).clamp(-tempo, tempo)).clamp(_w / 2, 100 - _w / 2);
    }
    if (_pause > 0) {
      _pause -= dt;
      if (_pause <= 0) {
        final a = (_rng.nextDouble() - 0.5) * 1.1;
        _v = Offset(math.sin(a), _auf == 0 ? math.cos(a) : -math.cos(a)) * 72;
      }
      return;
    }
    _b += _v * dt;
    if (_b.dx < 2 && _v.dx < 0 || _b.dx > 98 && _v.dx > 0) {
      _v = Offset(-_v.dx, _v.dy);
      app.sfx.play(Sound.tick);
    }
    for (var s = 0; s < 2; s++) {
      final y = s == 0 ? 142.0 : 8.0;
      final kommt = s == 0 ? _v.dy > 0 : _v.dy < 0;
      if (kommt && (_b.dy - y).abs() < 3 && (_b.dx - _x[s]).abs() < _w / 2 + 1.5) {
        final a = ((_b.dx - _x[s]) / (_w / 2)).clamp(-1.0, 1.0) * 1.0;
        final v = math.min(150.0, _v.distance * 1.05);
        _v = Offset(math.sin(a), s == 0 ? -math.cos(a) : math.cos(a)) * v;
        app.sfx.play(Sound.chip);
      }
    }
    if (_b.dy > 153 || _b.dy < -3) {
      final punkt = _b.dy < 0 ? 0 : 1;
      _p[punkt]++;
      app.sfx.play(Sound.coin);
      if (_p[punkt] >= _ziel) {
        _aus = true;
        takt(false);
        final m = _gegner < 3 && punkt == 0 ? _lohn[_gegner] : 0;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) praemie(m, _gegner == 3 ? (punkt == 0 ? 'Unten gewinnt!' : 'Oben gewinnt!') : (punkt == 0 ? 'Gewonnen!' : 'Der Computer gewinnt.'));
        });
        _b = const Offset(50, 75);
      } else {
        _aufschlag(1 - punkt);
      }
    }
  }

  @override
  Widget build(BuildContext context) => SpielSeite(
        title: 'Schlägerduell',
        background: _nacht,
        guide: GameGuide('Schlägerduell', [
          const GuideSection('So geht es', 'Zieh deinen Schläger unten hin und her und spiel den Ball zurück. Wer zuerst sieben Punkte hat, gewinnt. Der Ball wird mit jedem Schlag schneller; am Rand des Schlägers fliegt er schräger weg.'),
          const GuideSection('Zu zweit', 'Legt das Gerät zwischen euch: Einer spielt unten, einer oben, beide gleichzeitig mit dem Finger. Am PC spielt unten mit den Pfeiltasten und oben mit A und D.'),
          GuideSection('Münzen', 'Sieg gegen den Computer: leicht ${_lohn[0]}, mittel ${_lohn[1]}, schwer ${_lohn[2]}. Zu zweit geht es um die Ehre.'),
        ]),
        info: '${_gegner == 3 ? 'Oben' : 'Computer'} ${_p[1]} : ${_p[0]} ${_gegner == 3 ? 'Unten' : 'Du'}',
        message: msg,
        big: big,
        onKey: (e) {
          final k = {LogicalKeyboardKey.arrowLeft: (0, -1), LogicalKeyboardKey.arrowRight: (0, 1), LogicalKeyboardKey.keyA: (1, -1), LogicalKeyboardKey.keyD: (1, 1)}[e.logicalKey];
          if (k == null || (k.$1 == 1 && _gegner < 3)) return false;
          _tasten[k.$1] = e is KeyUpEvent ? 0 : k.$2;
          return true;
        },
        field: (context, platz) {
          final s = passend(platz.width, platz.height, 100 / 150);
          // Zeiger direkt auswerten, damit zwei Finger gleichzeitig gehen
          void zeig(Offset p) {
            final seite = _gegner == 3 && p.dy < s.height / 2 ? 1 : 0;
            setState(() => _x[seite] = (p.dx / s.width * 100).clamp(_w / 2, 100 - _w / 2));
          }

          return Listener(
            onPointerDown: (e) => zeig(e.localPosition),
            onPointerMove: (e) => zeig(e.localPosition),
            onPointerHover: (e) => zeig(e.localPosition),
            child: ClipRect(child: CustomPaint(size: s, painter: ArtPaint(_male))),
          );
        },
        controls: [
          ActionButton(primary: !laeuft, label: laeuft ? 'Pause' : (_aus || _p[0] + _p[1] == 0 ? 'Start' : 'Weiter'), onPressed: () => laeuft ? setState(() => takt(false)) : (_aus || (_v == Offset.zero && _pause <= 0) ? _neu() : setState(() => takt(true)))),
          if (!laeuft)
            for (final (i, n) in ['Leicht', 'Mittel', 'Schwer', 'Zu zweit'].indexed)
              ChoiceChip(
                  label: Text(n),
                  selected: _gegner == i,
                  onSelected: (_) => setState(() {
                        _gegner = i;
                        _p[0] = _p[1] = 0;
                        _v = Offset.zero;
                        _pause = 0;
                        _b = const Offset(50, 75);
                      })),
        ],
      );

  void _male(Canvas c, Size z) {
    c.save();
    c.scale(z.width / 100);
    c.drawRect(const Rect.fromLTWH(0, 0, 100, 150), Paint()..color = const Color(0xFF0E2A3C));
    for (var i = 0; i < 13; i++) {
      c.drawRect(Rect.fromLTWH(i * 8.0 + 0.5, 74.5, 4, 1), Paint()..color = Colors.white38);
    }
    malText(c, const Offset(50, 45), '${_p[1]}', 26, Colors.white12);
    malText(c, const Offset(50, 105), '${_p[0]}', 26, Colors.white12);
    for (var s = 0; s < 2; s++) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(_x[s], s == 0 ? 144 : 6), width: _w, height: 3.4), const Radius.circular(1.7)),
          Paint()..color = s == 0 ? const Color(0xFFFFC95C) : const Color(0xFFFF7043));
    }
    c.drawCircle(_b, 2.2, Paint()..color = Colors.white);
    c.restore();
  }
}
