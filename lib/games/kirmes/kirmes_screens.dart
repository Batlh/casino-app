import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../extra/kit.dart';

const _abend = BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3A1A5E), Color(0xFF8E2B4E)]));

/// Lichterkette mit wandernden Lampen.
void lichterkette(Canvas c, Size s, double t, {int n = 14, double y = 0}) {
  for (var i = 0; i < n; i++) {
    final x = (i + 0.5) / n;
    final o = Offset(x * s.width, y + math.sin(x * math.pi * 4).abs() * s.shortestSide * 0.03 + 5);
    final an = (i + (t * 4).floor()) % 3 == 0;
    c.drawCircle(o, an ? 6 : 4, Paint()..color = [const Color(0xFFFFEB3B), const Color(0xFFFF5252), const Color(0xFF40C4FF)][i % 3].withValues(alpha: an ? 1 : 0.55));
  }
}

bool _leertaste(KeyEvent e, VoidCallback f) {
  if (e is! KeyDownEvent || e.logicalKey != LogicalKeyboardKey.space) return false;
  f();
  return true;
}

// ================================================================ Hau den Lukas

class LukasScreen extends StatefulWidget {
  const LukasScreen({super.key});
  @override
  State<LukasScreen> createState() => _LukasState();
}

class _LukasState extends State<LukasScreen> with PraemienSpiel, Spieltakt {
  double _t = 0, _hoehe = 0, _ziel = 0, _hammer = 0;
  int _phase = 0; // 0 zielen, 1 Schlag, 2 steigt, 3 fällt, 4 fertig
  int _schlag = 0;
  final List<int> _werte = [];
  static const _stufen = [(95, 'Glocke! Du bist ein Bär!'), (80, 'Kraftprotz'), (60, 'Kräftig'), (35, 'Geht so'), (0, 'Schlappi')];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? setState(() => takt(true)) : null);
  }

  /// Kraftanzeige 0 bis 1, wird mit jedem Schlag schneller.
  double get _kraft => 0.5 - 0.5 * math.cos(_t * (3.4 + _schlag * 1.1));

  void _hau() {
    if (_phase == 4) {
      setState(() {
        _werte.clear();
        _schlag = 0;
        _phase = 0;
        _hoehe = 0;
        msg = '';
        big = false;
      });
      takt(true);
      return;
    }
    if (_phase != 0) return;
    _ziel = math.pow(_kraft, 1.6).toDouble();
    _hammer = 0;
    _phase = 1;
  }

  @override
  void schritt(double dt) {
    _t += dt;
    switch (_phase) {
      case 1:
        _hammer += dt * 5;
        if (_hammer >= 1) {
          _phase = 2;
          app.sfx.play(Sound.chip);
        }
      case 2:
        _hoehe = math.min(_ziel, _hoehe + dt * 1.6);
        if (_hoehe >= _ziel) {
          final w = (_ziel * 100).round();
          _werte.add(w);
          msg = '$w: ${_stufen.firstWhere((s) => w >= s.$1).$2}';
          big = w >= 95;
          app.sfx.play(w >= 95 ? Sound.bigWin : Sound.coin);
          _phase = 3;
        }
      case 3:
        _hoehe -= dt * 0.7;
        if (_hoehe <= 0) {
          _hoehe = 0;
          _hammer = 0;
          _schlag++;
          _phase = 0;
          if (_schlag == 3) {
            _phase = 4;
            takt(false);
            final b = _werte.reduce(math.max), n = _werte.where((w) => w >= 95).length;
            final neu = merkeBest('lukas', b);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) praemie(b ~/ 2 + 50 * n, 'Bester Schlag $b${neu ? ', neuer Bestwert' : ''}.');
            });
          }
        }
    }
  }

  @override
  Widget build(BuildContext context) => SpielSeite(
        title: 'Hau den Lukas',
        background: _abend,
        guide: const GameGuide('Hau den Lukas', [
          GuideSection('So geht es', 'Die Kraftanzeige links schwingt auf und ab. Tippe genau dann, wenn sie ganz oben ist. Du hast drei Schläge, die Anzeige wird jedes Mal schneller. Am PC geht auch die Leertaste.'),
          GuideSection('Münzen', 'Der halbe Wert deines besten Schlags, dazu 50 für jede Glocke (ab 95). Mitspielen kostet nichts.'),
        ]),
        info: 'Schlag ${math.min(3, _schlag + 1)} von 3${_werte.isEmpty ? '' : ' · ${_werte.join(', ')}'} · Bestwert ${bestwert('lukas')}',
        message: msg.isEmpty ? 'Tippen, wenn die Kraft oben ist' : msg,
        big: big,
        onKey: (e) => _leertaste(e, _hau),
        field: (context, platz) => GestureDetector(onTapDown: (_) => _hau(), child: CustomPaint(size: platz, painter: ArtPaint(_male))),
        controls: [ActionButton(primary: true, label: _phase == 4 ? 'Nochmal' : 'Zuschlagen', onPressed: _hau)],
      );

  void _male(Canvas c, Size z) {
    lichterkette(c, z, _t);
    final h = z.height, mx = z.width * 0.52, bw = math.min(z.width * 0.2, h * 0.16);
    final oben = h * 0.13, unten = h * 0.84;
    // Turm mit Skala
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(mx - bw / 2, oben, mx + bw / 2, unten), const Radius.circular(8)), Paint()..color = const Color(0xFFFFF3D6));
    for (final (i, s) in _stufen.indexed) {
      final von = s.$1 / 100, bis = i == 0 ? 1.0 : _stufen[i - 1].$1 / 100;
      final r = Rect.fromLTRB(mx - bw / 2, unten - (unten - oben) * bis, mx + bw / 2, unten - (unten - oben) * von);
      c.drawRect(r.deflate(1), Paint()..color = const [Color(0xFFD32F2F), Color(0xFFF57C00), Color(0xFFFBC02D), Color(0xFF7CB342), Color(0xFF4FC3F7)][i]);
      if (r.height > 16) malText(c, r.center, const ['Glocke', 'Kraftprotz', 'Kräftig', 'Geht so', 'Schlappi'][i], bw * 0.18, const Color(0xFF241410), breite: bw * 0.9);
    }
    c.drawRect(Rect.fromLTRB(mx - 3, oben, mx + 3, unten), Paint()..color = const Color(0x66241410));
    final gl = Offset(mx, oben - h * 0.035);
    c.drawCircle(gl, bw * 0.3, Paint()..color = _hoehe >= 0.95 ? const Color(0xFFFFFF8D) : const Color(0xFFFFB300));
    c.drawCircle(gl + Offset(0, bw * 0.26), bw * 0.07, Paint()..color = const Color(0xFF6D4C41));
    final p = Offset(mx, unten - (unten - oben) * _hoehe - 6);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: p, width: bw * 0.5, height: 12), const Radius.circular(5)), Paint()..color = const Color(0xFF241410));
    // Amboss und Hammer
    final a = Offset(mx + bw * 1.3, unten + h * 0.02);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: a + Offset(0, h * 0.04), width: bw * 0.9, height: h * 0.06), const Radius.circular(8)), Paint()..color = const Color(0xFF455A64));
    c.drawRect(Rect.fromLTRB(mx, unten + h * 0.05, a.dx, unten + h * 0.07), Paint()..color = const Color(0xFF455A64));
    c.save();
    c.translate(a.dx + bw * 0.9, a.dy);
    c.rotate(_phase == 1 ? 1.2 - _hammer.clamp(0, 1) * 1.2 : (_phase >= 2 && _phase < 4 ? 0 : 1.2));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(-bw * 0.95, -h * 0.012, bw * 1.0, h * 0.02), const Radius.circular(4)), Paint()..color = const Color(0xFF8D6E63));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(-bw * 0.9, 0), width: bw * 0.34, height: h * 0.09), const Radius.circular(6)), Paint()..color = const Color(0xFFD84315));
    c.restore();
    // Kraftanzeige
    final kr = Rect.fromLTRB(z.width * 0.08, oben, z.width * 0.08 + bw * 0.45, unten);
    c.drawRRect(RRect.fromRectAndRadius(kr, const Radius.circular(8)), Paint()..shader = const LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [Color(0xFF4FC3F7), Color(0xFFFBC02D), Color(0xFFD32F2F)]).createShader(kr));
    final k = _phase == 0 ? _kraft : math.pow(_ziel, 1 / 1.6).toDouble();
    c.drawRect(Rect.fromLTRB(kr.left - 6, kr.bottom - kr.height * k - 4, kr.right + 6, kr.bottom - kr.height * k + 4), Paint()..color = Colors.white);
  }
}

// ================================================================ Dosenwerfen

class DosenScreen extends StatefulWidget {
  const DosenScreen({super.key});
  @override
  State<DosenScreen> createState() => _DosenState();
}

class _Dose {
  _Dose(this.reihe, this.platz);

  /// Reihe 0 unten.
  final int reihe, platz;
  bool weg = false;
  Offset p = Offset.zero, v = Offset.zero;
  double dreh = 0, w = 0;
}

class _DosenState extends State<DosenScreen> with PraemienSpiel, Spieltakt {
  // Feld 100 breit, 130 hoch
  static const _b = 13.0, _h = 16.0, _tisch = 72.0;
  final _rng = math.Random();
  List<_Dose> _d = [];
  int _baelle = 3, _runde = 1, _punkte = 0;
  Offset? _zug;
  Offset _ball = const Offset(50, 118), _von = const Offset(50, 118), _nach = Offset.zero;
  double _flug = -1, _t = 0, _warte = 0;
  bool _aus = false;

  @override
  void initState() {
    super.initState();
    _baue();
  }

  void _baue() {
    final n = math.min(5, 2 + _runde);
    _d = [
      for (var r = 0; r < n; r++)
        for (var i = 0; i < n - r; i++) _Dose(r, i)..p = Offset(50 + (i - (n - r - 1) / 2) * (_b + 0.6), _tisch - (r + 0.5) * _h),
    ];
    _baelle = 3;
    _ball = const Offset(50, 118);
  }

  void _wirf(Offset zug) {
    if (_flug >= 0 || _aus || _baelle <= 0 || _warte > 0 || zug.dy > -6) return;
    _baelle--;
    _von = const Offset(50, 118);
    // Weiter Zug = höher; etwas Streuung wie beim echten Werfen
    _nach = Offset(50 + zug.dx * 1.25 + (_rng.nextDouble() - 0.5) * 3, 118 + zug.dy * 1.55 + (_rng.nextDouble() - 0.5) * 3);
    _flug = 0;
    msg = '';
    app.sfx.play(Sound.card);
    takt(true);
  }

  void _treffer() {
    final hit = [for (final d in _d) if (!d.weg && (d.p.dx - _nach.dx).abs() < _b / 2 + 2.6 && (d.p.dy - _nach.dy).abs() < _h / 2 + 2.6) d];
    void stoss(_Dose d, double k) {
      d.weg = true;
      d.v = Offset((d.p.dx - _nach.dx) * 5 + (_rng.nextDouble() - 0.5) * 30, -40 - _rng.nextDouble() * 40) * k;
      d.w = (_rng.nextDouble() - 0.5) * 14;
    }

    for (final d in hit) {
      stoss(d, 1);
    }
    // Was keine zwei Dosen (oder den Tisch) mehr unter sich hat, fällt mit; Nachbarn wackeln manchmal um
    var weiter = hit.isNotEmpty;
    while (weiter) {
      weiter = false;
      for (final d in _d) {
        if (d.weg || d.reihe == 0) continue;
        final unter = _d.where((u) => !u.weg && u.reihe == d.reihe - 1 && (u.platz == d.platz || u.platz == d.platz + 1)).length;
        if (unter < 2) {
          stoss(d, 0.5);
          weiter = true;
        }
      }
      for (final d in _d) {
        if (d.weg) continue;
        if (_d.any((u) => u.weg && u.reihe == d.reihe && (u.platz - d.platz).abs() == 1 && hit.contains(u)) && _rng.nextInt(3) == 0) {
          stoss(d, 0.4);
          weiter = true;
        }
      }
    }
    app.sfx.play(hit.isEmpty ? Sound.lose : Sound.coin);
    if (hit.isEmpty) msg = 'Daneben!';
    _warte = 0.9;
  }

  @override
  void schritt(double dt) {
    _t += dt;
    if (_flug >= 0) {
      _flug += dt * 2.2;
      final u = _flug.clamp(0.0, 1.0);
      _ball = Offset.lerp(_von, _nach, u)! + Offset(0, -18 * math.sin(u * math.pi));
      if (_flug >= 1) {
        _flug = -1;
        _treffer();
      }
    }
    for (final d in _d) {
      if (!d.weg || d.p.dy > 160) continue;
      d.v += Offset(0, 190 * dt);
      d.p += d.v * dt;
      d.dreh += d.w * dt;
    }
    if (_warte > 0) {
      _warte -= dt;
      if (_warte <= 0) _pruefe();
    }
  }

  void _pruefe() {
    _ball = const Offset(50, 118);
    final rest = _d.where((d) => !d.weg).length;
    if (rest == 0) {
      final m = 20 * _runde + 20 * _baelle;
      _punkte += _d.length + _baelle * 3;
      final r = _runde;
      _runde++;
      _baue();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) praemie(m, 'Runde $r abgeräumt!');
      });
      takt(false);
    } else if (_baelle == 0) {
      _punkte += _d.length - rest;
      _aus = true;
      takt(false);
      final neu = merkeBest('dosen', _punkte);
      msg = 'Noch $rest Dosen übrig. $_punkte Punkte${neu ? ', neuer Bestwert!' : ''}';
      big = false;
    }
  }

  @override
  Widget build(BuildContext context) => SpielSeite(
        title: 'Dosenwerfen',
        background: _abend,
        guide: const GameGuide('Dosenwerfen', [
          GuideSection('So geht es', 'Zieh vom Ball aus nach oben und lass los. Je weiter du ziehst, desto höher fliegt er; die gepunktete Linie zeigt, wohin er etwa geht. Räum alle Dosen mit drei Bällen ab.'),
          GuideSection('Tipp', 'Unten treffen: Was keinen Halt mehr hat, fällt mit.'),
          GuideSection('Münzen', '20 mal Rundennummer, dazu 20 für jeden übrigen Ball. Jede Runde wird die Pyramide höher, bis fünf Reihen.'),
        ]),
        info: 'Runde $_runde · Bälle $_baelle · Punkte $_punkte · Bestwert ${bestwert('dosen')}',
        message: msg.isEmpty ? 'Vom Ball nach oben ziehen und loslassen' : msg,
        big: big,
        field: (context, platz) {
          final s = passend(platz.width, platz.height, 100 / 130);
          return GestureDetector(
            onPanStart: (_) => setState(() => _zug = Offset.zero),
            onPanUpdate: (d) => setState(() => _zug = (_zug ?? Offset.zero) + d.delta * (100 / s.width)),
            onPanEnd: (_) {
              final z = _zug;
              setState(() => _zug = null);
              if (z != null) _wirf(z);
            },
            child: ClipRect(child: CustomPaint(size: s, painter: ArtPaint(_male))),
          );
        },
        controls: [
          if (_aus)
            ActionButton(
                primary: true,
                label: 'Nochmal',
                onPressed: () => setState(() {
                      _runde = 1;
                      _punkte = 0;
                      _aus = false;
                      msg = '';
                      _baue();
                    })),
        ],
      );

  void _male(Canvas c, Size z) {
    c.save();
    c.scale(z.width / 100);
    // Bude mit Streifendach
    c.drawRect(const Rect.fromLTWH(0, 0, 100, 130), Paint()..color = const Color(0xFF2B1640));
    for (var i = 0; i < 10; i++) {
      c.drawPath(
          Path()
            ..addRect(Rect.fromLTWH(i * 10.0, 0, 10, 8))
            ..addOval(Rect.fromLTWH(i * 10.0, 4, 10, 8)),
          Paint()..color = i.isEven ? const Color(0xFFD32F2F) : const Color(0xFFFFF3D6));
    }
    lichterkette(c, const Size(100, 0), _t, n: 0);
    c.drawRect(const Rect.fromLTWH(6, _tisch, 88, 5), Paint()..color = const Color(0xFF8D5A2B));
    c.drawRect(const Rect.fromLTWH(10, _tisch + 5, 80, 22), Paint()..color = const Color(0xFF5A3420));
    for (final d in _d) {
      if (d.p.dy > 145) continue;
      c.save();
      c.translate(d.p.dx, d.p.dy);
      c.rotate(d.dreh);
      const r = Rect.fromLTWH(-_b / 2, -_h / 2, _b, _h);
      c.drawRRect(RRect.fromRectAndRadius(r.deflate(0.3), const Radius.circular(1.6)), Paint()..shader = const LinearGradient(colors: [Color(0xFF90A4AE), Color(0xFFECEFF1), Color(0xFF78909C)]).createShader(r));
      c.drawRect(const Rect.fromLTWH(-_b / 2 + 0.3, -_h * 0.25, _b - 0.6, _h * 0.5), Paint()..color = [const Color(0xFFE53935), const Color(0xFF1E88E5), const Color(0xFFFDD835), const Color(0xFF43A047)][(d.reihe + d.platz) % 4]);
      c.restore();
    }
    final g = _zug;
    if (g != null && g.dy < -6 && _flug < 0) {
      final ziel = Offset(50 + g.dx * 1.25, 118 + g.dy * 1.55);
      for (var i = 1; i < 9; i++) {
        final u = i / 9;
        c.drawCircle(Offset.lerp(const Offset(50, 118), ziel, u)! + Offset(0, -18 * math.sin(u * math.pi)), 0.8, Paint()..color = Colors.white60);
      }
    }
    if (_baelle > 0 || _flug >= 0) {
      final gr = _flug >= 0 ? 4.5 - 1.8 * _flug.clamp(0.0, 1.0) : 4.5;
      c.drawCircle(_ball, gr, Paint()..shader = const RadialGradient(center: Alignment(-0.4, -0.4), colors: [Color(0xFFFFCC80), Color(0xFFD84315)]).createShader(Rect.fromCircle(center: _ball, radius: gr)));
    }
    for (var i = 0; i < _baelle - (_flug < 0 ? 1 : 0); i++) {
      c.drawCircle(Offset(8 + i * 8, 124), 3, Paint()..color = const Color(0xFFD84315));
    }
    c.restore();
  }
}

// ================================================================ Schießbude

class SchiessbudeScreen extends StatefulWidget {
  const SchiessbudeScreen({super.key});
  @override
  State<SchiessbudeScreen> createState() => _SchiessbudeState();
}

class _Ziel {
  _Ziel(this.reihe, this.x, this.art);
  final int reihe;
  double x;

  /// 0 Ente (10), 1 Stern (25), 2 goldene Ente (50), 3 Gans mit Schleife (−20)
  final int art;
  double um = 0;
}

class _SchiessbudeState extends State<SchiessbudeScreen> with PraemienSpiel, Spieltakt {
  static const _dauer = 40.0, _wert = [10, 25, 50, -20];
  final _rng = math.Random();
  final List<_Ziel> _z = [];
  final List<(Offset, double, String)> _treffer = [];
  double _rest = _dauer, _t = 0, _laden = 0;
  int _punkte = 0, _korken = 6;
  final List<double> _naechst = [0, 0.6, 1.2];
  bool _aus = false;

  void _start() {
    setState(() {
      _z.clear();
      _treffer.clear();
      _rest = _dauer;
      _punkte = 0;
      _korken = 6;
      _laden = 0;
      _aus = false;
      msg = '';
      big = false;
    });
    takt(true);
  }

  static double _y(int r) => 28.0 + r * 24;
  double _tempo(int r) => (r.isEven ? 1 : -1) * (16.0 + r * 5 + (_dauer - _rest) * 0.35);

  @override
  void schritt(double dt) {
    _t += dt;
    _rest -= dt;
    if (_laden > 0) {
      _laden -= dt;
      if (_laden <= 0) _korken = 6;
    }
    for (var r = 0; r < 3; r++) {
      _naechst[r] -= dt;
      if (_naechst[r] <= 0) {
        final w = _rng.nextInt(20);
        _z.add(_Ziel(r, r.isEven ? -8 : 108, w < 11 ? 0 : (w < 15 ? 1 : (w < 17 ? 2 : 3))));
        _naechst[r] = (16 + _rng.nextDouble() * 14) / _tempo(r).abs();
      }
    }
    for (final z in _z) {
      z.x += _tempo(z.reihe) * dt;
      if (z.um > 0) z.um += dt * 5;
    }
    _z.removeWhere((z) => z.x < -12 || z.x > 112 || z.um > 1.6);
    for (var i = _treffer.length - 1; i >= 0; i--) {
      final (p, a, s) = _treffer[i];
      a > 0.8 ? _treffer.removeAt(i) : _treffer[i] = (p - Offset(0, 12 * dt), a + dt, s);
    }
    if (_rest <= 0) {
      _aus = true;
      takt(false);
      final neu = merkeBest('schiessbude', _punkte);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) praemie(math.max(0, _punkte ~/ 3), '$_punkte Punkte${neu ? ', neuer Bestwert' : ''}!');
      });
    }
  }

  void _schuss(Offset p) {
    if (!laeuft || _laden > 0 || _korken == 0) return;
    _korken--;
    app.sfx.play(Sound.tick);
    if (_korken == 0) _laden = 1.1;
    for (final z in _z.reversed) {
      if (z.um == 0 && (Offset(z.x, _y(z.reihe)) - p).distance < 7.5) {
        z.um = 0.01;
        _punkte += _wert[z.art];
        _treffer.add((p, 0, '${_wert[z.art] > 0 ? '+' : '−'}${_wert[z.art].abs()}'));
        app.sfx.play(z.art == 3 ? Sound.lose : Sound.coin);
        return;
      }
    }
    _treffer.add((p, 0.4, '•'));
  }

  @override
  Widget build(BuildContext context) => SpielSeite(
        title: 'Schießbude',
        background: _abend,
        guide: const GameGuide('Schießbude', [
          GuideSection('So geht es', 'Tippe auf die Figuren, die vorbeiziehen, und schieß sie mit Korken um. Du hast 40 Sekunden und sechs Korken im Gewehr; danach wird kurz nachgeladen. „Laden“ geht auch früher.'),
          GuideSection('Punkte', 'Ente 10, Stern 25, goldene Ente 50. Finger weg von der weißen Gans mit der roten Schleife: 20 Punkte Abzug.'),
          GuideSection('Münzen', 'Eine Münze je drei Punkte.'),
        ]),
        info: 'Zeit ${math.max(0, _rest.ceil())} · Punkte $_punkte · Bestwert ${bestwert('schiessbude')}',
        message: msg.isEmpty ? (_laden > 0 ? 'Nachladen …' : (laeuft ? '' : 'Bereit?')) : msg,
        big: big,
        field: (context, platz) {
          final s = passend(platz.width, platz.height, 1);
          return GestureDetector(
            onTapDown: (d) => setState(() => _schuss(d.localPosition * (100 / s.width))),
            child: ClipRect(child: CustomPaint(size: s, painter: ArtPaint(_male))),
          );
        },
        controls: [
          if (!laeuft) ActionButton(primary: true, label: _aus ? 'Nochmal' : 'Start', onPressed: _start) else ActionButton(label: 'Laden', onPressed: _korken == 6 || _laden > 0 ? null : () => _laden = 1.1),
        ],
      );

  void _male(Canvas c, Size z) {
    c.save();
    c.scale(z.width / 100);
    c.drawRect(const Rect.fromLTWH(0, 0, 100, 100), Paint()..color = const Color(0xFF1B3A5C));
    for (final r in [0, 1, 2]) {
      c.save();
      c.clipRect(Rect.fromLTRB(0, 0, 100, _y(r) + 9));
      for (final f in _z.where((f) => f.reihe == r)) {
        _figur(c, f);
      }
      c.restore();
      final y = _y(r) + 6;
      final welle = Path()..moveTo(0, y + 12);
      welle.lineTo(0, y);
      for (var x = 0; x <= 100; x += 5) {
        welle.lineTo(x.toDouble(), y + math.sin(x * 0.4 + _t * (r.isEven ? 2 : -2)) * 1.2);
      }
      welle
        ..lineTo(100, y + 12)
        ..close();
      c.drawPath(welle, Paint()..color = [const Color(0xFF4FC3F7), const Color(0xFF29B6F6), const Color(0xFF0288D1)][r]);
    }
    for (var i = 0; i < 10; i++) {
      c.drawOval(Rect.fromLTWH(i * 10.0, 2, 10, 10), Paint()..color = i.isEven ? const Color(0xFFD32F2F) : const Color(0xFFFFF3D6));
      c.drawRect(Rect.fromLTWH(i * 10.0, 0, 10, 7), Paint()..color = i.isEven ? const Color(0xFFD32F2F) : const Color(0xFFFFF3D6));
    }
    c.drawRect(const Rect.fromLTWH(0, 90, 100, 10), Paint()..color = const Color(0xFF6D3B1E));
    for (var i = 0; i < _korken; i++) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(4 + i * 5.0, 92, 3, 6), const Radius.circular(1)), Paint()..color = const Color(0xFFD7A86E));
    }
    for (final (p, a, s) in _treffer) {
      malText(c, p, s, 6, Colors.white.withValues(alpha: (1.2 - a).clamp(0.0, 1.0)));
    }
    c.restore();
  }

  void _figur(Canvas c, _Ziel f) {
    c.save();
    c.translate(f.x, _y(f.reihe) + 6);
    c.scale(f.reihe.isEven ? 1 : -1, math.max(0.02, math.cos(math.min(f.um, 1.5))));
    c.translate(0, -6);
    if (f.art == 1) {
      final p = Path();
      for (var i = 0; i < 10; i++) {
        final o = Offset.fromDirection(-math.pi / 2 + i * math.pi / 5, i.isEven ? 7 : 3);
        i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
      }
      c.drawPath(p..close(), Paint()..color = const Color(0xFFFF7043));
    } else {
      final farbe = [const Color(0xFF8BC34A), Colors.black, const Color(0xFFFFC107), Colors.white][f.art];
      c.drawOval(const Rect.fromLTWH(-7, -2, 12, 8), Paint()..color = farbe);
      if (f.art == 3) c.drawRect(const Rect.fromLTWH(2, -8, 2.4, 9), Paint()..color = farbe);
      c.drawCircle(Offset(3.6, f.art == 3 ? -7.5 : -4), 3.2, Paint()..color = f.art == 0 ? const Color(0xFF2E7D32) : farbe);
      c.drawRect(Rect.fromLTWH(6.2, f.art == 3 ? -8 : -4.6, 3, 1.6), Paint()..color = const Color(0xFFF57C00));
      c.drawCircle(Offset(4.6, f.art == 3 ? -8.2 : -4.8), 0.6, Paint()..color = f.art == 0 ? Colors.white : Colors.black);
      if (f.art == 3) c.drawOval(const Rect.fromLTWH(1.4, -2.6, 3.8, 2.2), Paint()..color = const Color(0xFFD32F2F));
      c.drawPath(
          Path()
            ..moveTo(-4, 1)
            ..quadraticBezierTo(-1, 5, 3, 1)
            ..close(),
          Paint()..color = const Color(0x33000000));
    }
    c.restore();
  }
}

// ================================================================ Kugelrollen

class KugelrollenScreen extends StatefulWidget {
  const KugelrollenScreen({super.key});
  @override
  State<KugelrollenScreen> createState() => _KugelrollenState();
}

/// Löcher der Bahn: Mitte, Radius, Punkte. Feld 100 breit, 170 hoch, oben die Scheibe.
const kugelLoecher = [
  (Offset(14, 14), 6.0, 100), (Offset(86, 14), 6.0, 100), //
  (Offset(50, 20), 6.5, 50), (Offset(50, 36), 7.0, 40), (Offset(50, 53), 8.0, 30), (Offset(50, 72), 9.0, 20),
];

class _KugelrollenState extends State<KugelrollenScreen> with PraemienSpiel, Spieltakt {
  static const _anzahl = 9;
  Offset? _p;
  Offset _v = Offset.zero, _zug = Offset.zero;
  double _zeit = 0;
  int _geworfen = 0, _punkte = 0;
  final List<int> _werte = [];
  bool _aus = false;

  void _wirf(Offset v) {
    if (_p != null || _aus || v.dy > -60) return;
    _p = const Offset(50, 158);
    // Nur Kraft und Winkel zählen; die Rampe schluckt den größten Teil
    _v = Offset((v.dx / v.dy.abs()).clamp(-0.45, 0.45) * 60, -(62 + (v.dy.abs() * 0.085).clamp(0.0, 75.0)));
    _zeit = 0;
    _geworfen++;
    msg = '';
    app.sfx.play(Sound.ball);
    takt(true);
  }

  @override
  void schritt(double dt) {
    var p = _p;
    if (p == null) return;
    _zeit += dt;
    // Unten rollt sie fast frei, auf der schrägen Scheibe oben zieht es sie zurück
    _v += Offset(0, (p.dy < 98 ? 62 : 8) * dt);
    p += _v * dt;
    if (p.dx < 4 && _v.dx < 0 || p.dx > 96 && _v.dx > 0) _v = Offset(-_v.dx * 0.8, _v.dy);
    if (p.dy < 4 && _v.dy < 0) _v = Offset(_v.dx, -_v.dy * 0.5);
    _p = p;
    if (p.dy < 92 && _v.distance < 58) {
      for (final (o, r, w) in kugelLoecher) {
        if ((p - o).distance < r - 1) return _zaehle(w);
      }
    }
    if (p.dy > 92 && _v.dy > 0) _zaehle(10);
    if (_zeit > 9) _zaehle(0);
  }

  void _zaehle(int w) {
    _p = null;
    _punkte += w;
    _werte.add(w);
    app.sfx.play(w >= 50 ? Sound.win : Sound.coin);
    msg = w >= 100 ? 'Hundert!' : '$w Punkte';
    big = w >= 50;
    if (_geworfen == _anzahl) {
      _aus = true;
      takt(false);
      final neu = merkeBest('kugelrollen', _punkte);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) praemie(_punkte ~/ 3, '$_punkte Punkte${neu ? ', neuer Bestwert' : ''}!');
      });
    }
  }

  @override
  Widget build(BuildContext context) => SpielSeite(
        title: 'Kugelrollen',
        background: _abend,
        guide: const GameGuide('Kugelrollen', [
          GuideSection('So geht es', 'Wische die Kugel die Bahn hinauf. Wie schnell du wischst, bestimmt, wie weit sie rollt; die Richtung bestimmt den Winkel. Sie fällt in das Loch, in dem sie langsam genug ankommt. Rollt sie zurück, zählt sie noch 10.'),
          GuideSection('Punkte', 'Von unten nach oben 20, 30, 40, 50 und in den Ecken 100. Neun Kugeln je Runde.'),
          GuideSection('Münzen', 'Eine Münze je drei Punkte.'),
        ]),
        info: 'Kugel ${math.min(_anzahl, _geworfen + 1)} von $_anzahl · Punkte $_punkte · Bestwert ${bestwert('kugelrollen')}',
        message: msg.isEmpty ? 'Nach oben wischen' : msg,
        big: big,
        field: (context, platz) {
          final s = passend(platz.width, platz.height, 100 / 170);
          return GestureDetector(
            onPanStart: (_) => _zug = Offset.zero,
            onPanUpdate: (d) => setState(() => _zug += d.delta),
            onPanEnd: (d) {
              final v = d.velocity.pixelsPerSecond;
              setState(() => _wirf(v.distance > 80 ? v * (100 / s.width) * 2.2 : _zug * 6));
            },
            child: ClipRect(child: CustomPaint(size: s, painter: ArtPaint(_male))),
          );
        },
        controls: [
          if (_aus)
            ActionButton(
                primary: true,
                label: 'Nochmal',
                onPressed: () => setState(() {
                      _geworfen = 0;
                      _punkte = 0;
                      _werte.clear();
                      _aus = false;
                      msg = '';
                      big = false;
                    })),
        ],
      );

  void _male(Canvas c, Size z) {
    c.save();
    c.scale(z.width / 100);
    c.drawRect(const Rect.fromLTWH(0, 0, 100, 170), Paint()..color = const Color(0xFFC98A4B));
    for (var i = 1; i < 8; i++) {
      c.drawLine(Offset(i * 12.5, 98), Offset(i * 12.5, 170), Paint()
        ..color = const Color(0x33000000)
        ..strokeWidth = 0.5);
    }
    c.drawRect(const Rect.fromLTWH(0, 0, 100, 96), Paint()..color = const Color(0xFF1F4E8C));
    c.drawRect(const Rect.fromLTWH(0, 96, 100, 4), Paint()..color = const Color(0xFF6D3B1E));
    for (final (o, r, f) in const [(Offset(50, 48), 44.0, Color(0xFF2F6BB5)), (Offset(50, 40), 32.0, Color(0xFF3E82D0)), (Offset(50, 30), 21.0, Color(0xFF5B9BE4))]) {
      c.drawOval(Rect.fromCenter(center: o, width: r * 2, height: r * 1.9), Paint()..color = f);
    }
    for (final (o, r, w) in kugelLoecher) {
      c.drawCircle(o, r + 1.2, Paint()..color = const Color(0xFFFFC95C));
      c.drawCircle(o, r, Paint()..color = const Color(0xFF14102E));
      malText(c, o, '$w', r * 0.9, const Color(0xFFFFE9A8));
    }
    malText(c, const Offset(50, 90), '10', 7, const Color(0xAAFFE9A8));
    final p = _p ?? (_aus ? null : const Offset(50, 158));
    if (p != null) {
      final r = 3.0 + p.dy / 170 * 2.4;
      c.drawCircle(p + const Offset(1, 1.4), r, Paint()..color = Colors.black38);
      c.drawCircle(p, r, Paint()..shader = const RadialGradient(center: Alignment(-0.4, -0.4), colors: [Color(0xFFFFE0B2), Color(0xFF8D4A1E)]).createShader(Rect.fromCircle(center: p, radius: r)));
    }
    c.restore();
  }
}

// ================================================================ Kamelrennen

class KamelScreen extends StatefulWidget {
  const KamelScreen({super.key});
  @override
  State<KamelScreen> createState() => _KamelState();
}

class _KamelState extends State<KamelScreen> with PraemienSpiel, Spieltakt {
  static const _n = 5, _ziel = 24, _lohn = [150, 60, 25];

  /// Löcher von links nach rechts: Schritte.
  static const _loecher = [1, 2, 1, 3, 1, 2, 1];
  final _rng = math.Random();
  final List<double> _pos = List.filled(_n, 0), _soll = List.filled(_n, 0);
  final List<double> _uhr = List.filled(_n, 1), _koennen = List.filled(_n, 1);
  double _t = 0, _pause = 0;
  int _loch = -1;
  final List<int> _einlauf = [];
  bool _aus = false;
  static const _farben = [Color(0xFFFFC95C), Color(0xFFE53935), Color(0xFF1E88E5), Color(0xFF43A047), Color(0xFF8E24AA)];

  double get _zeiger => 0.5 - 0.5 * math.cos(_t * 2.6);

  void _start() {
    setState(() {
      for (var i = 0; i < _n; i++) {
        _pos[i] = _soll[i] = 0;
        _uhr[i] = 1 + _rng.nextDouble();
        _koennen[i] = 0.95 + _rng.nextDouble() * 0.45;
      }
      _einlauf.clear();
      _aus = false;
      _loch = -1;
      _pause = 0;
      msg = '';
      big = false;
    });
    takt(true);
  }

  void _roll() {
    if (!laeuft) return _start();
    if (_pause > 0 || _einlauf.contains(0)) return;
    final x = _zeiger * _loecher.length;
    _loch = x.floor().clamp(0, _loecher.length - 1);
    // Zwischen zwei Löchern bleibt die Kugel liegen
    final mitte = (x - _loch - 0.5).abs() < 0.36;
    _pause = 0.75;
    if (mitte) {
      _soll[0] += _loecher[_loch];
      app.sfx.play(_loecher[_loch] == 3 ? Sound.win : Sound.coin);
    } else {
      _loch = -1;
      app.sfx.play(Sound.tick);
    }
  }

  @override
  void schritt(double dt) {
    _pause -= dt;
    if (_pause <= 0) _t += dt;
    for (var i = 1; i < _n; i++) {
      _uhr[i] -= dt;
      if (_uhr[i] <= 0) {
        _uhr[i] = (0.9 + _rng.nextDouble() * 0.8) * _koennen[i];
        _soll[i] += const [0, 1, 1, 1, 2, 2, 3][_rng.nextInt(7)];
      }
    }
    for (var i = 0; i < _n; i++) {
      _pos[i] = math.min(_soll[i], _pos[i] + dt * 3.2);
      if (_pos[i] >= _ziel && !_einlauf.contains(i)) _einlauf.add(i);
    }
    if (!_aus && (_einlauf.contains(0) || _einlauf.length >= 3)) {
      _aus = true;
      takt(false);
      final p = _einlauf.indexOf(0);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) praemie(p < 0 ? 0 : _lohn[p], p < 0 ? 'Drei waren schneller' : 'Platz ${p + 1}!');
      });
    }
  }

  @override
  Widget build(BuildContext context) => SpielSeite(
        title: 'Kamelrennen',
        background: _abend,
        guide: const GameGuide('Kamelrennen', [
          GuideSection('So geht es', 'Wie an der Bude: Du rollst Kugeln in Löcher, und dein goldenes Kamel oben läuft so viele Schritte, wie das Loch zeigt. Tippe, wenn der Zeiger über einem guten Loch steht. Genau zwischen zwei Löchern bleibt die Kugel liegen.'),
          GuideSection('Rennen', 'Vier Computerkamele laufen mit. Wer zuerst die Fahne erreicht, gewinnt. Der erste Platz bringt 150 Münzen, der zweite 60, der dritte 25.'),
        ]),
        info: laeuft ? 'Noch ${math.max(0, _ziel - _soll[0]).round()} Schritte' : '',
        message: msg.isEmpty ? (laeuft ? 'Tippen zum Rollen' : 'Bereit?') : msg,
        big: big,
        onKey: (e) => _leertaste(e, _roll),
        field: (context, platz) => GestureDetector(onTapDown: (_) => setState(_roll), child: CustomPaint(size: platz, painter: ArtPaint(_male))),
        controls: [ActionButton(primary: true, label: laeuft ? 'Kugel rollen' : (_aus ? 'Nochmal' : 'Start'), onPressed: () => setState(_roll))],
      );

  void _male(Canvas c, Size z) {
    final bahn = z.height * 0.66, bh = bahn / _n;
    for (var i = 0; i < _n; i++) {
      c.drawRect(Rect.fromLTWH(0, i * bh, z.width, bh).deflate(1), Paint()..color = i.isEven ? const Color(0xFFE3B778) : const Color(0xFFD6A565));
      final u = math.min(bh * 0.7, z.width * 0.13);
      final x0 = u * 0.8, x1 = z.width - u * 0.7;
      c.drawRect(Rect.fromLTWH(x1, i * bh, 3, bh), Paint()..color = Colors.white);
      final x = x0 + (x1 - x0) * math.min(1, _pos[i] / _ziel);
      final hopp = _pos[i] < _soll[i] ? math.sin(_pos[i] * math.pi * 2).abs() * u * 0.12 : 0.0;
      KamelBild.kamel(c, Offset(x, (i + 0.92) * bh - hopp), u, _farben[i]);
    }
    // Kugelbahn
    final y = bahn + (z.height - bahn) * 0.5, w = math.min(z.width - 16, 560.0), l = (z.width - w) / 2, lw = w / _loecher.length;
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(l, bahn + 8, l + w, z.height - 4), const Radius.circular(12)), Paint()..color = const Color(0xFF5A3420));
    final r = math.min(lw * 0.36, (z.height - bahn) * 0.24);
    for (final (i, s) in _loecher.indexed) {
      final o = Offset(l + (i + 0.5) * lw, y - r * 0.2);
      c.drawCircle(o, r + 3, Paint()..color = const [Colors.white, Color(0xFF90CAF9), Color(0xFFFFC95C), Color(0xFFFF5252)][s]);
      c.drawCircle(o, r, Paint()..color = _pause > 0 && _loch == i ? const Color(0xFFD84315) : const Color(0xFF14102E));
      malText(c, o, '$s', r, Colors.white);
    }
    final zx = l + _zeiger * w;
    c.drawPath(
        Path()
          ..moveTo(zx, y + r * 1.05)
          ..lineTo(zx - r * 0.4, y + r * 1.8)
          ..lineTo(zx + r * 0.4, y + r * 1.8)
          ..close(),
        Paint()..color = const Color(0xFFFFEB3B));
  }
}

/// Gemaltes Kamel, auch fürs Lobbybild.
abstract final class KamelBild {
  static void kamel(Canvas c, Offset fuss, double u, Color f) {
    final p = Paint()..color = const Color(0xFF9C6B3A);
    final b = fuss - Offset(0, u * 0.45);
    for (final x in [-0.28, -0.14, 0.14, 0.28]) {
      c.drawRect(Rect.fromLTWH(b.dx + x * u - u * 0.03, b.dy, u * 0.07, u * 0.45), p);
    }
    c.drawOval(Rect.fromCenter(center: b, width: u * 0.8, height: u * 0.36), p);
    c.drawCircle(b + Offset(-u * 0.16, -u * 0.18), u * 0.14, p);
    c.drawCircle(b + Offset(u * 0.12, -u * 0.18), u * 0.14, p);
    c.drawLine(b + Offset(u * 0.34, 0), b + Offset(u * 0.5, -u * 0.36), Paint()
      ..color = const Color(0xFF9C6B3A)
      ..strokeWidth = u * 0.1
      ..strokeCap = StrokeCap.round);
    c.drawOval(Rect.fromCenter(center: b + Offset(u * 0.58, -u * 0.4), width: u * 0.24, height: u * 0.13), p);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: b + Offset(-u * 0.02, -u * 0.05), width: u * 0.34, height: u * 0.3), Radius.circular(u * 0.06)), Paint()..color = f);
  }
}

// ================================================================ Turmstapel

class TurmScreen extends StatefulWidget {
  const TurmScreen({super.key});
  @override
  State<TurmScreen> createState() => _TurmState();
}

class _TurmState extends State<TurmScreen> with PraemienSpiel, Spieltakt {
  static const _sp = 7, _ze = 15, _klein = 10;

  /// Gelegte Reihen von unten: linke Spalte und Breite.
  final List<(int, int)> _r = [];
  int _x = 0, _b = 3, _dir = 1;
  double _uhr = 0, _t = 0;
  bool _aus = false, _wahl = false;
  final List<(int, int, double)> _faellt = [];

  double get _takt => math.max(0.055, 0.2 - _r.length * 0.0105);

  void _start() {
    setState(() {
      _r.clear();
      _faellt.clear();
      _x = 0;
      _b = 3;
      _dir = 1;
      _aus = false;
      _wahl = false;
      msg = '';
      big = false;
    });
    takt(true);
  }

  @override
  void schritt(double dt) {
    _t += dt;
    for (var i = _faellt.length - 1; i >= 0; i--) {
      final (s, z, a) = _faellt[i];
      a > 1 ? _faellt.removeAt(i) : _faellt[i] = (s, z, a + dt * 2);
    }
    if (_wahl) return;
    _uhr += dt;
    if (_uhr < _takt) return;
    _uhr = 0;
    if (_x + _dir < 0 || _x + _dir + _b > _sp) _dir = -_dir;
    _x += _dir;
  }

  void _stopp() {
    if (_wahl) return;
    if (!laeuft) return _start();
    var l = _x, r = _x + _b;
    if (_r.isNotEmpty) {
      final (ul, ub) = _r.last;
      final nl = math.max(l, ul), nr = math.min(r, ul + ub);
      for (var s = l; s < r; s++) {
        if (s < nl || s >= nr) _faellt.add((s, _r.length, 0));
      }
      l = nl;
      r = nr;
    }
    if (r <= l) {
      _aus = true;
      takt(false);
      final h = _r.length;
      final neu = merkeBest('turm', h);
      praemie(h * 2, 'Umgekippt bei Reihe ${h + 1}${neu && h > 0 ? ', neuer Bestwert' : ''}.');
      return;
    }
    _r.add((l, r - l));
    app.sfx.play(Sound.chip);
    // Wie am Automaten: oben werden die Steine schmaler
    _b = math.min(r - l, _r.length >= 9 ? 1 : (_r.length >= 4 ? 2 : 3));
    _x = _dir > 0 ? 0 : _sp - _b;
    _uhr = 0;
    if (_r.length == _ze) {
      _aus = true;
      takt(false);
      merkeBest('turm', _ze);
      praemie(1000, 'Hauptpreis! Ganz oben!');
    } else if (_r.length == _klein) {
      app.sfx.play(Sound.win);
      _wahl = true;
      msg = 'Kleiner Preis erreicht: 150 nehmen oder um 1.000 weiterspielen?';
    }
  }

  void _nimm() {
    _wahl = false;
    _aus = true;
    takt(false);
    merkeBest('turm', _klein);
    praemie(150, 'Kleiner Preis!');
  }

  @override
  Widget build(BuildContext context) => SpielSeite(
        title: 'Turmstapel',
        background: _abend,
        guide: const GameGuide('Turmstapel', [
          GuideSection('So geht es', 'Eine Reihe Steine läuft hin und her. Tippe, um sie abzulegen. Was übersteht, fällt herunter, und die nächste Reihe läuft schneller. Am PC geht auch die Leertaste.'),
          GuideSection('Preise', 'Reihe 10 ist der kleine Preis: Nimm 150 Münzen oder spiel um den Hauptpreis von 1.000 in Reihe 15 weiter. Kippt der Turm, gibt es 2 Münzen je Reihe.'),
          GuideSection('Ehrlich', 'Hier entscheidet nur dein Timing. Am echten Automaten ist der Hauptpreis oft gesteuert, dieser hier ist es nicht.'),
        ]),
        info: 'Reihe ${math.min(_ze, _r.length + 1)} von $_ze · Bestwert ${bestwert('turm')}',
        message: msg.isEmpty ? (laeuft ? 'Tippen zum Ablegen' : 'Bereit?') : msg,
        big: big,
        onKey: (e) => _leertaste(e, () => setState(_stopp)),
        field: (context, platz) => GestureDetector(onTapDown: (_) => setState(_stopp), child: CustomPaint(size: passend(platz.width, platz.height, 0.56), painter: ArtPaint(_male))),
        controls: _wahl
            ? [
                ActionButton(primary: true, label: '150 nehmen', onPressed: () => setState(_nimm)),
                ActionButton(
                    label: 'Weiterspielen',
                    onPressed: () => setState(() {
                          _wahl = false;
                          msg = '';
                        })),
              ]
            : [ActionButton(primary: true, label: laeuft ? 'Ablegen' : (_aus ? 'Nochmal' : 'Start'), onPressed: () => setState(_stopp))],
      );

  void _male(Canvas c, Size z) {
    final u = z.width / _sp, h = z.height / _ze;
    c.drawRRect(RRect.fromRectAndRadius(Offset.zero & z, const Radius.circular(10)), Paint()..color = const Color(0xFF0B0720));
    for (final (r, f, t) in [(_klein, const Color(0xFF1E88E5), 'KLEINER PREIS'), (_ze, const Color(0xFFFFB300), 'HAUPTPREIS')]) {
      final q = Rect.fromLTWH(0, z.height - r * h, z.width, h);
      c.drawRect(q, Paint()..color = f.withValues(alpha: 0.3 + 0.1 * math.sin(_t * 4)));
      malText(c, q.center, t, h * 0.5, Colors.white70, breite: z.width * 0.9);
    }
    void stein(int s, int r, Color f, {double fall = 0}) {
      final q = Rect.fromLTWH(s * u, z.height - (r + 1) * h + fall * z.height * 0.5, u, h).deflate(1.5);
      c.drawRRect(RRect.fromRectAndRadius(q, const Radius.circular(4)), Paint()..color = f);
      c.drawRect(Rect.fromLTWH(q.left + 3, q.top + 2, q.width - 6, q.height * 0.2), Paint()..color = const Color(0x55FFFFFF));
    }

    for (final (i, (s, b)) in _r.indexed) {
      for (var k = 0; k < b; k++) {
        stein(s + k, i, HSVColor.fromAHSV(1, (i * 24) % 360, 0.75, 0.95).toColor());
      }
    }
    for (final (s, r, a) in _faellt) {
      stein(s, r, const Color(0xFF90A4AE).withValues(alpha: (1 - a).clamp(0.0, 1.0)), fall: a * a);
    }
    if (!_aus && _r.length < _ze && !_wahl) {
      for (var k = 0; k < _b; k++) {
        stein(_x + k, _r.length, const Color(0xFFFF5252));
      }
    }
  }
}
