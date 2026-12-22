import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/debug_log.dart';
import '../../core/scope.dart';
import '../../ui/extras_screens.dart' show vitrineLege;
import '../../core/sfx.dart';
import '../../ui/guide.dart';
import '../../ui/widgets.dart';
import 'claw3d_engine.dart';
import 'claw_art.dart';
import 'claw_engine.dart';
import 'claw_fall.dart';
import 'claw_screen.dart' show ClawAimSwitch;

final claw3dGuide = GameGuide('Greifautomat 3D', [
  const GuideSection(
    'So geht es',
    'Einsatz zahlen. Mit den Pfeiltasten (gedrückt halten) fährt der Greifer entlang der Richtung, die du gerade siehst: '
        'von vorn nach links und rechts, von der Seite nach vorn und hinten. Mit „Ansicht“ wechselst du zwischen vorn und '
        'Seite und kannst so lange korrigieren, wie du willst. Erst „Absenken“ lässt den Greifer hinunterfahren und greifen. '
        'Nach 20 Sekunden senkt er sich von selbst. Schafft er den Preis bis in den Schacht vorne links, bekommst du den '
        'Preis in Münzen.',
  ),
  GuideSection(
    'Preise (mal Einsatz)',
    [for (final k in prizeKinds) '${k.name} ${k.value}'].join(', '),
  ),
  const GuideSection(
    'Zielen und Glück',
    'Von vorn siehst du nur die Breite, von der Seite nur die Tiefe; weiter hinten liegende Preise wirken kleiner und '
        'dunkler. Sitzt der Greifer in beiden Richtungen genau über der Mitte, packt er am besten zu. Oben aufliegende '
        'Preise greift er zuerst. Ob er festhält, ist auch Glück: Auf lange Sicht bringt selbst perfektes Zielen 95 % der '
        'Einsätze zurück, egal welchen Preis du anpeilst – wie beim Greifautomaten.',
  ),
  const GuideSection(
    'Zielhilfe',
    'Mit dem Schalter „Zielhilfe“ (auch in den Einstellungen) zeigt der Automat in jeder Ansicht eine Fall-Linie und färbt '
        'den Preis ein, den der Greifer gerade erwischen würde: grün genau drüber, gelb etwas daneben, rot nur am Rand. '
        'Die Gewinnchancen ändern sich dadurch nicht.',
  ),
]);

enum _Phase { idle, aiming, down, close, up, back, release }

enum Claw3dView { front, side }

class Claw3dScreen extends StatefulWidget {
  const Claw3dScreen({super.key, this.seed});
  final int? seed;

  @override
  State<Claw3dScreen> createState() => _Claw3dScreenState();
}

class _Claw3dScreenState extends State<Claw3dScreen> with SingleTickerProviderStateMixin {
  late final Claw3dMachine _m = Claw3dMachine(rng: widget.seed == null ? null : math.Random(widget.seed));
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  static const double _restY = 1.0;
  static const double _speed = 1.8;
  double _x = claw3dRestX;
  double _z = claw3dRestZ;
  double _y = _restY;
  double _open = 1;
  double _timer = 20;
  int _dir = 0;
  Claw3dView _view = Claw3dView.front;
  _Phase _phase = _Phase.idle;
  Claw3dResult? _result;
  Prize3d? _carried;
  double _grabX = 0, _grabZ = 0;
  int _bet = 10;
  int _paidBet = 10;
  String _message = 'Einsatz zahlen, dann von vorn und von der Seite zielen';
  bool _big = false;
  final List<(Prize3d?, FallingPrize)> _falls = [];
  final math.Random _fx = math.Random();

  AppScope get _app => AppScope.of(context);

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _start() {
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _pay() {
    if (_phase != _Phase.idle || !_app.wallet.spend(_bet)) return;
    _paidBet = _bet;
    _app.sfx.play(Sound.coin);
    setState(() {
      _phase = _Phase.aiming;
      _timer = 20;
      _big = false;
      _message = 'Zielen: Pfeiltasten halten, Ansicht wechseln, dann „Absenken“';
    });
    _start();
  }

  void _lower() {
    if (_phase != _Phase.aiming) return;
    setState(() {
      _dir = 0;
      _phase = _Phase.down;
      _message = 'Der Greifer senkt sich …';
    });
    _start();
  }

  void _toggleView() => setState(() => _view = _view == Claw3dView.front ? Claw3dView.side : Claw3dView.front);

  static double _prizeY(Prize3d p) => p.layer == 0 ? 7.1 : 6.2;

  void _tick(Duration now) {
    final dt = math.min(0.05, (now - _last).inMicroseconds / 1e6);
    _last = now;
    switch (_phase) {
      case _Phase.idle:
        break;
      case _Phase.aiming:
        _timer -= dt;
        if (_dir != 0) {
          if (_view == Claw3dView.front) {
            _x = (_x + _dir * _speed * dt).clamp(0.6, claw3dWidth - 0.6);
          } else {
            _z = (_z + _dir * _speed * dt).clamp(0.6, claw3dDepth - 0.6);
          }
        }
        if (_timer <= 0) {
          _dir = 0;
          _phase = _Phase.down;
          _message = 'Zeit um – der Greifer senkt sich …';
        }
      case _Phase.down:
        final target = _m.prizeAt(_x, _z);
        final bottom = target == null ? 7.2 : _prizeY(target) - 0.55;
        _y = math.min(bottom, _y + dt * 3);
        if (_y >= bottom) {
          _phase = _Phase.close;
          _grabX = _x;
          _grabZ = _z;
          final r = _result = _m.grab(_x, _z);
          debugLog.info('greifer3d', 'x ${_x.toStringAsFixed(2)} z ${_z.toStringAsFixed(2)}: ${r.prize?.info.name ?? 'leer'}, '
              'Ziel ${(r.quality * 100).round()} %, ${r.won ? 'gewonnen' : (r.grabbed ? 'rutscht' : 'verfehlt')}');
          _carried = r.grabbed ? r.prize : null;
        }
      case _Phase.close:
        _open = math.max(0, _open - dt * 2.5);
        if (_open <= 0) _phase = _Phase.up;
      case _Phase.up:
        _y = math.max(_restY, _y - dt * 2.2);
        if (_y <= _restY) _phase = _Phase.back;
      case _Phase.back:
        final total = math.sqrt(math.pow(_grabX - claw3dRestX, 2) + math.pow(_grabZ - claw3dRestZ, 2));
        final dx = claw3dRestX - _x, dz = claw3dRestZ - _z;
        final left = math.sqrt(dx * dx + dz * dz);
        final step = math.min(left, _speed * dt);
        final vx = left > 0 ? dx / left : 0.0, vz = left > 0 ? dz / left : 0.0;
        _x += vx * step;
        _z += vz * step;
        final r = _result;
        final c = _carried;
        if (c != null && r != null && !r.won) {
          final done = total <= 0 ? 1.0 : 1 - (left - step) / total;
          if (done >= r.dropAt || inClaw3dChute(_x, _z, c.info.width / 2 + 0.1)) _drop(c, vx, vz);
        }
        if (left - step <= 1e-6) {
          _phase = _Phase.release;
          if (c != null && r != null && r.won) {
            _carried = null;
            final w = c.info.width / 2;
            _falls.add((
              null,
              FallingPrize(
                kind: c.kind,
                x: _x,
                z: _z,
                y: _y + 0.55,
                floor: 9.5,
                minX: 0.15 + w,
                maxX: claw3dChute - 0.1 - w,
                minZ: 0.15 + w,
                maxZ: claw3dChute - 0.1 - w,
                spin: (_fx.nextDouble() - 0.5) * 3,
                vanish: true,
              ),
            ));
          }
        }
      case _Phase.release:
        _open = math.min(1, _open + dt * 2.5);
        if (_open >= 1) _finish();
    }
    for (final (p, f) in _falls) {
      f.step(dt);
      if (f.landed && p != null) _m.settle(p, f.x, f.z);
    }
    _falls.removeWhere((e) => e.$2.landed);
    if (_phase == _Phase.idle && _falls.isEmpty) _ticker.stop();
    setState(() {});
  }

  void _drop(Prize3d p, double vx, double vz) {
    _carried = null;
    _app.sfx.play(Sound.lose);
    final w = p.info.width / 2;
    _falls.add((
      p,
      FallingPrize(
        kind: p.kind,
        x: _x,
        z: _z,
        y: _y + 0.55,
        floor: _prizeY(p),
        minX: w,
        maxX: claw3dWidth - w,
        minZ: w,
        maxZ: claw3dDepth - w,
        vx: vx * _speed * 0.4,
        vz: vz * _speed * 0.4,
        spin: (_fx.nextDouble() - 0.5) * 4,
      ),
    ));
  }

  void _finish() {
    final r = _result;
    _phase = _Phase.idle;
    _carried = null;
    if (r != null && r.won) {
      final win = r.prize!.info.value * _paidBet;
      _app.wallet.credit(win);
      vitrineLege(_app.settings, r.prize!.kind);
      _app.sfx.play(r.prize!.info.value >= 10 ? Sound.bigWin : Sound.win);
      _message = '${r.prize!.info.name}! +${formatCoins(win)}';
      _big = r.prize!.info.value >= 10;
    } else if (r?.prize == null) {
      _message = 'Daneben gegriffen';
    } else {
      _message = r!.grabbed ? '${r.prize!.info.name} ist herausgerutscht' : 'Der Greifer ist abgerutscht';
    }
    _result = null;
    _x = claw3dRestX;
    _z = claw3dRestZ;
    _y = _restY;
    _app.wallet.refillIfBroke();
  }

  Widget _holdButton(int dir, String label) {
    final active = _phase == _Phase.aiming;
    final pressed = active && _dir == dir;
    return Listener(
      onPointerDown: (_) {
        if (!active) return;
        setState(() => _dir = dir);
        _start();
      },
      onPointerUp: (_) => setState(() => _dir = 0),
      onPointerCancel: (_) => setState(() => _dir = 0),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        width: 112,
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: LinearGradient(
            colors: !active
                ? const [Color(0xFF616161), Color(0xFF303030)]
                : pressed
                    ? const [Color(0xFFB9F6CA), Color(0xFF26A69A)]
                    : const [Color(0xFF69F0AE), Color(0xFF00897B)],
          ),
          border: Border.all(color: Colors.black54, width: 2),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (dir < 0) const Icon(Icons.arrow_left, color: Colors.white, size: 28),
            Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15)),
            if (dir > 0) const Icon(Icons.arrow_right, color: Colors.white, size: 28),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final idle = _phase == _Phase.idle;
    final help = _app.settings.clawAimHelp;
    final aiming = _phase == _Phase.aiming;
    final showAim = help && aiming;
    final target = showAim ? _m.prizeAt(_x, _z) : null;
    final quality = target == null ? 0.0 : Claw3dMachine.qualityFor(target, _x, _z);
    final front = _view == Claw3dView.front;
    return GameFrame(
      title: 'Greifautomat 3D',
      guide: claw3dGuide,
      background: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0A2A45), Color(0xFF031220)])),
      child: LayoutBuilder(builder: (context, box) {
        final w = math.min(box.maxWidth - 24, (box.maxHeight - 290) * claw3dWidth / 8);
        return SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(front ? Icons.crop_portrait : Icons.view_sidebar, color: const Color(0xFF80DEEA), size: 18),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(front ? 'Ansicht von vorn: links und rechts' : 'Ansicht von rechts: vorn und hinten',
                        textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF80DEEA), fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              GestureDetector(
                onDoubleTap: _toggleView,
                child: SizedBox(
                  width: w,
                  height: w * 0.8,
                  child: CustomPaint(
                    painter: Claw3dPainter(
                      view: _view,
                      prizes: [for (final p in _m.prizes) if (p != _carried && !_falls.any((f) => f.$1 == p)) p],
                      falls: [for (final f in _falls) f.$2],
                      clawX: _x,
                      clawZ: _z,
                      clawY: _y,
                      open: _open,
                      carried: _carried,
                      aim: target,
                      aimQuality: quality,
                      showAim: showAim,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              ResultBanner(text: _message, highlight: _big, maxLines: 2),
              if (aiming)
                Text('Noch ${_timer.ceil()} s${showAim ? ' · ${aimLabel(target == null ? null : quality)}' : ''}',
                    style: const TextStyle(color: Color(0xFFFFC95C))),
              const SizedBox(height: 10),
              if (idle) ...[
                ClawAimSwitch(value: help, onChanged: (v) => setState(() => _app.settings.clawAimHelp = v)),
                BetPicker(value: _bet, onChanged: (v) => setState(() => _bet = v)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    ActionButton(label: front ? 'Ansicht: Seite' : 'Ansicht: vorn', onPressed: _toggleView),
                    ActionButton(primary: true, label: 'Einsatz: ${formatCoins(_bet)}', onPressed: _app.wallet.canAfford(_bet) ? _pay : null),
                  ],
                ),
              ] else ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _holdButton(-1, front ? 'links' : 'vorn'),
                    const SizedBox(width: 16),
                    _holdButton(1, front ? 'rechts' : 'hinten'),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    ActionButton(label: front ? 'Ansicht: Seite' : 'Ansicht: vorn', onPressed: _toggleView),
                    ActionButton(primary: true, label: 'Absenken', onPressed: aiming ? _lower : null),
                  ],
                ),
              ],
            ],
          ),
        );
      }),
    );
  }
}

/// Zeichnet die Kiste von vorn (Breite) oder von rechts (Tiefe). Weiter entfernte Dinge erscheinen kleiner, etwas höher
/// und dunkler; gezeichnet wird von hinten nach vorn.
class Claw3dPainter extends CustomPainter {
  Claw3dPainter({
    required this.view,
    required this.prizes,
    required this.falls,
    required this.clawX,
    required this.clawZ,
    required this.clawY,
    required this.open,
    required this.carried,
    required this.aim,
    required this.aimQuality,
    required this.showAim,
  });
  final Claw3dView view;
  final List<Prize3d> prizes;
  final List<FallingPrize> falls;
  final double clawX, clawZ, clawY, open;
  final Prize3d? carried;
  final Prize3d? aim;
  final double aimQuality;
  final bool showAim;

  static const _sideLeft = (claw3dWidth - claw3dDepth) / 2;
  static const _lift = 0.9;

  bool get _front => view == Claw3dView.front;

  /// 0 vorn (nah am Betrachter) … 1 hinten.
  double _far(double x, double z) => _front ? z / claw3dDepth : 1 - x / claw3dWidth;
  double _h(double x, double z) => _front ? x : _sideLeft + z;
  double _scale(double far) => 1 - 0.3 * far;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / claw3dWidth;
    Offset at(double x, double y, double z) {
      final far = _far(x, z);
      return Offset(_h(x, z) * s, (y - _lift * far) * s);
    }

    final box = Offset.zero & size;
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(box, const Radius.circular(12)));
    // Gehäuse; von der Seite ist die Kiste schmaler
    canvas.drawRect(box, Paint()..color = const Color(0xFF06131F));
    final inner = _front ? box : Rect.fromLTRB(_sideLeft * s, 0, (_sideLeft + claw3dDepth) * s, size.height);
    canvas.drawRect(
      inner,
      Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0F2A44), Color(0xFF1C4A6E)]).createShader(inner),
    );
    // Boden mit Tiefe (hinten höher)
    final floorBack = (7.7 - _lift) * s;
    canvas.drawRect(Rect.fromLTRB(inner.left, floorBack, inner.right, size.height), Paint()
      ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF143049), Color(0xFF22506F)]).createShader(Rect.fromLTRB(inner.left, floorBack, inner.right, size.height)));
    // Schacht vorne links (in beiden Ansichten links)
    final chuteRect = _front
        ? Rect.fromLTRB(0, 5.2 * s, claw3dChute * s, size.height)
        : Rect.fromLTRB(_sideLeft * s, 5.2 * s, (_sideLeft + claw3dChute) * s, size.height);
    canvas.drawRect(chuteRect, Paint()..color = const Color(0xFF02070C));

    // Von hinten nach vorn zeichnen: Preise, Fallende, Greifer
    final items = <(double, void Function())>[];
    for (final p in prizes) {
      final far = _far(p.x, p.z);
      items.add((far * 10 - p.layer * 0.01, () => paintClawPrize(canvas, at(p.x, _prizeY(p), p.z), s, p.kind, scale: _scale(far), dim: 0.5 * far)));
    }
    for (final f in falls) {
      final far = _far(f.x, f.z);
      items.add((far * 10 - 0.5, () => paintClawPrize(canvas, at(f.x, f.y, f.z), s, f.kind, scale: _scale(far), dim: 0.5 * far, rotation: f.rotation)));
    }
    final clawFar = _far(clawX, clawZ);
    items.add((clawFar * 10 - 0.6, () => _claw(canvas, s, at, clawFar)));
    items.sort((a, b) => b.$1.compareTo(a.$1));
    for (final it in items) {
      it.$2();
    }
    // Schachtwand vor dem Schacht
    canvas.drawRect(Rect.fromLTWH(chuteRect.right - 4, 5.2 * s, 6, size.height - 5.2 * s), Paint()..color = const Color(0xFFB0BEC5));
    canvas.drawLine(Offset(inner.left + 1 * s, 0.8 * s), Offset(inner.left + 3.5 * s, 3.2 * s), Paint()
      ..color = const Color(0x22FFFFFF)
      ..strokeWidth = 10);
    canvas.restore();
    canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(12)), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0xFF4DD0E1));
  }

  static double _prizeY(Prize3d p) => p.layer == 0 ? 7.1 : 6.2;

  void _claw(Canvas canvas, double s, Offset Function(double, double, double) at, double far) {
    final scale = _scale(far);
    // Schiene in Blickrichtung oben
    final railY = (0.25 - _lift * far) * s;
    final left = _front ? 0.0 : _sideLeft * s, right = _front ? claw3dWidth * s : (_sideLeft + claw3dDepth) * s;
    canvas.drawRect(Rect.fromLTRB(left, railY, right, railY + 0.18 * s * scale), Paint()..color = Color.lerp(const Color(0xFF90A4AE), const Color(0xFF37474F), far)!);
    final top = at(clawX, 0.4, clawZ);
    final head = at(clawX, clawY, clawZ);
    final a = aim;
    if (showAim) {
      paintAimHelp(
        canvas,
        head.translate(0, 0.95 * s * scale),
        (7.7 - _lift * far) * s,
        a == null ? null : at(a.x, _prizeY(a), a.z),
        a == null ? 0 : a.info.width * s * 0.62 * _scale(_far(a.x, a.z)),
        aimQuality,
      );
    }
    final c = carried;
    if (c != null) paintClawPrize(canvas, head.translate(0, 0.55 * s * scale), s, c.kind, scale: scale, dim: 0.5 * far);
    paintClawHead(canvas, top, head, open, s, scale: scale);
  }

  @override
  bool shouldRepaint(Claw3dPainter old) => true;
}
