import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/scope.dart';
import '../core/sfx.dart';
import '../core/theme.dart';
import '../games/slots/art_kit.dart';
import 'widgets.dart';

/// Kopf oder Zahl, um sich zu einigen, wer anfängt. Kostet nichts, bringt nichts und zählt nicht als Spiel.
class MuenzwurfScreen extends StatefulWidget {
  const MuenzwurfScreen({super.key, this.seed});
  final int? seed;

  @override
  State<MuenzwurfScreen> createState() => _MuenzwurfState();
}

class _MuenzwurfState extends State<MuenzwurfScreen> with SingleTickerProviderStateMixin {
  late final math.Random _rng = widget.seed == null ? math.Random.secure() : math.Random(widget.seed);
  late final AnimationController _wurf = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500), value: 1)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _gelandet();
    });

  bool _kopf = true, _vorher = true, _fliegt = false;

  /// Bisherige Ergebnisse, neuestes zuerst.
  final List<bool> _wuerfe = [];

  @override
  void initState() {
    super.initState();
    _wurf; // vor dispose anlegen
  }

  @override
  void dispose() {
    _wurf.dispose();
    super.dispose();
  }

  void _werfen() {
    if (_fliegt) return;
    _vorher = _kopf;
    _kopf = _rng.nextBool();
    AppScope.of(context).sfx.play(Sound.chip);
    if (MediaQuery.disableAnimationsOf(context)) return _gelandet();
    setState(() => _fliegt = true);
    _wurf.forward(from: 0);
  }

  void _gelandet() {
    AppScope.of(context).sfx.play(Sound.coin);
    setState(() {
      _fliegt = false;
      _wuerfe.insert(0, _kopf);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final kopf = _wuerfe.where((x) => x).length;
    final text = _fliegt ? '…' : _wuerfe.isEmpty ? 'Kopf oder Zahl?' : _wuerfe.first ? 'Kopf' : 'Zahl';
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(backgroundColor: p.bg, foregroundColor: p.ink, title: const Text('Münzwurf')),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: Semantics(
              button: true,
              label: 'Münze werfen',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _werfen,
                child: AnimatedBuilder(
                  animation: _wurf,
                  // Acht halbe Drehungen, eine mehr, wenn die andere Seite oben landen soll
                  builder: (context, _) => CustomPaint(
                    size: Size.infinite,
                    painter: MuenzePainter(lauf: _wurf.value, start: _vorher, halbe: 8 + (_vorher == _kopf ? 0 : 1)),
                  ),
                ),
              ),
            ),
          ),
          Semantics(
            liveRegion: true,
            child: SizedBox(
              height: 52,
              child: FittedBox(child: Text(text, style: TextStyle(fontFamily: displayFont, fontSize: 40, color: p.ink))),
            ),
          ),
          SizedBox(
            height: 26,
            child: Text(_wuerfe.length < 2 ? '' : 'Kopf $kopf-mal, Zahl ${_wuerfe.length - kopf}-mal', style: TextStyle(color: p.inkSoft, fontSize: 16)),
          ),
          const SizedBox(height: 6),
          ActionButton(primary: true, label: _wuerfe.isEmpty ? 'Münze werfen' : 'Noch einmal', onPressed: _fliegt ? null : _werfen),
          const SizedBox(height: 16),
        ]),
      ),
    );
  }
}

/// Der Glückspfennig im Flug: [lauf] 0 bis 1, [start] Kopf oben, [halbe] halbe Drehungen bis zur Landung.
class MuenzePainter extends CustomPainter {
  MuenzePainter({required this.lauf, required this.start, required this.halbe});
  final double lauf;
  final bool start;
  final int halbe;

  @override
  void paint(Canvas canvas, Size size) {
    final rad = math.min(size.width, size.height) * 0.3;
    final hoch = math.sin(math.pi * lauf);
    final boden = Offset(size.width / 2, size.height * 0.56);
    final c = boden.translate(0, -hoch * size.height * 0.26);
    final winkel = Curves.easeOut.transform(lauf) * halbe * math.pi;
    final kopf = (((winkel + math.pi / 2) / math.pi).floor().isEven) == start;
    final flach = math.max(0.06, math.cos(winkel).abs());
    // Schatten bleibt am Boden und wird beim Steigen kleiner und blasser
    canvas.drawOval(Rect.fromCenter(center: boden.translate(0, rad * 1.18), width: rad * (1.7 - hoch * 0.7), height: rad * 0.22), fillOf(Colors.black.withValues(alpha: 0.28 - hoch * 0.16)));
    final r = rad * (1 + hoch * 0.12);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    // Rand der Münze, sichtbar beim Kippen
    canvas.drawOval(Rect.fromCenter(center: Offset(0, r * 0.09 * (1 - flach)), width: r * 2, height: r * 2 * flach + r * 0.1), fillOf(const Color(0xFF7A4A12)));
    canvas.scale(1, flach);
    final feld = Rect.fromCircle(center: Offset.zero, radius: r);
    canvas.drawCircle(Offset.zero, r, Paint()..shader = const RadialGradient(center: Alignment(-0.35, -0.45), colors: [Color(0xFFFFD9A0), Color(0xFFD98A3D), Color(0xFF9A5418)]).createShader(feld));
    canvas.drawCircle(Offset.zero, r, strokeOf(const Color(0xFF6B3A0C), r * 0.03));
    canvas.drawCircle(Offset.zero, r * 0.86, strokeOf(const Color(0xAA6B3A0C), r * 0.02));
    for (var i = 0; i < 40; i++) {
      canvas.drawCircle(Offset.fromDirection(i * math.pi / 20, r * 0.925), r * 0.018, fillOf(const Color(0x996B3A0C)));
    }
    kopf ? _schwein(canvas, r) : _zahl(canvas, r);
    canvas.restore();
  }

  /// Kopfseite: ein Glücksschwein.
  void _schwein(Canvas canvas, double r) {
    const linie = Color(0xFF6B3A0C);
    const hell = Color(0xFFFFE3B8), dunkel = Color(0xFFD08A45);
    for (final d in const [-1.0, 1.0]) {
      final ohr = Path()
        ..moveTo(d * r * 0.5, -r * 0.22)
        ..lineTo(d * r * 0.52, -r * 0.62)
        ..lineTo(d * r * 0.16, -r * 0.46)
        ..close();
      shaded(canvas, ohr, hell, dunkel, outline: linie, width: r * 0.03);
    }
    shaded(canvas, Path()..addOval(Rect.fromCenter(center: Offset(0, r * 0.06), width: r * 1.16, height: r * 1.04)), hell, dunkel, outline: linie, width: r * 0.03);
    for (final d in const [-1.0, 1.0]) {
      canvas.drawCircle(Offset(d * r * 0.24, -r * 0.1), r * 0.06, fillOf(linie));
      canvas.drawCircle(Offset(d * r * 0.24 - r * 0.02, -r * 0.12), r * 0.02, fillOf(Colors.white));
    }
    shaded(canvas, Path()..addOval(Rect.fromCenter(center: Offset(0, r * 0.18), width: r * 0.52, height: r * 0.36)), const Color(0xFFFFCF94), const Color(0xFFC0752F), outline: linie, width: r * 0.03);
    for (final d in const [-1.0, 1.0]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(d * r * 0.1, r * 0.18), width: r * 0.07, height: r * 0.12), fillOf(linie));
    }
    canvas.drawArc(Rect.fromCenter(center: Offset(0, r * 0.32), width: r * 0.46, height: r * 0.26), 0.35, math.pi - 0.7, false, strokeOf(linie, r * 0.035));
  }

  void _zahl(Canvas canvas, double r) {
    const farbe = Color(0xFF6B3A0C);
    caption(canvas, Rect.fromCenter(center: Offset(0, -r * 0.14), width: r * 1.4, height: r * 1.4), '1', farbe, size: 0.78, y: 0.5, shadow: const Color(0x88FFFFFF));
    caption(canvas, Rect.fromCenter(center: Offset(0, r * 0.52), width: r * 1.4, height: r * 0.4), 'PFENNIG', farbe, size: 0.55, y: 0.5, shadow: const Color(0x88FFFFFF));
  }

  @override
  bool shouldRepaint(MuenzePainter old) => old.lauf != lauf || old.start != start || old.halbe != halbe;
}
