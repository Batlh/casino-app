import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/debug_log.dart';
import '../../core/scope.dart';
import '../../ui/extras_screens.dart' show vitrineLege;
import '../../core/sfx.dart';
import '../../ui/guide.dart';
import '../../ui/widgets.dart';
import 'claw_art.dart';
import 'claw_engine.dart';
import 'claw_fall.dart';

final clawGuide = GameGuide('Greifautomat', [
  const GuideSection(
    'So geht es',
    'Einsatz zahlen, dann die Taste „Fahren“ gedrückt halten: Der Greifer fährt nach rechts. Lässt du los, fährt er '
        'hinunter und greift. Schafft er den Preis bis in den Schacht links, bekommst du den Preis in Münzen. Nach zehn '
        'Sekunden greift er von selbst.',
  ),
  GuideSection(
    'Preise (mal Einsatz)',
    [for (final k in prizeKinds) '${k.name} ${k.value}'].join(', '),
  ),
  const GuideSection(
    'Zielen und Glück',
    'Sitzt der Greifer genau über der Mitte eines Preises, packt er am besten zu, am Rand rutscht er eher ab. Oben '
        'aufliegende Preise greift er zuerst. Ob er wirklich festhält, ist auch Glück: Teure Preise rutschen öfter heraus. '
        'Auf lange Sicht bringt selbst perfektes Zielen 95 % der Einsätze zurück, egal welchen Preis du anpeilst.',
  ),
  const GuideSection(
    'Zielhilfe',
    'Mit dem Schalter „Zielhilfe“ (auch in den Einstellungen) zeigt der Automat unter dem Greifer eine Fall-Linie und färbt den '
        'Preis ein, den er gerade erwischen würde: grün genau drüber, gelb etwas daneben, rot nur am Rand. Die Gewinnchancen '
        'ändern sich dadurch nicht.',
  ),
]);

enum _Phase { idle, ready, moving, down, close, up, back, release }

class ClawScreen extends StatefulWidget {
  const ClawScreen({super.key, this.seed});
  final int? seed;

  @override
  State<ClawScreen> createState() => _ClawScreenState();
}

class _ClawScreenState extends State<ClawScreen> with SingleTickerProviderStateMixin {
  late final ClawMachine _m = ClawMachine(rng: widget.seed == null ? null : math.Random(widget.seed));
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  static const double _restX = chuteWidth / 2;
  static const double _restY = 1.0;
  double _x = _restX;
  double _y = _restY;
  double _open = 1; // 1 offen, 0 zu
  double _timer = 10;
  _Phase _phase = _Phase.idle;
  ClawResult? _result;
  Prize? _carried;
  double _grabX = 0;
  bool _holding = false;
  int _bet = 10;
  int _paidBet = 10;
  String _message = 'Einsatz zahlen und den Greifer fahren';
  bool _big = false;

  /// Preise im Fall (herausgerutscht oder in den Schacht); der zugehörige Haufen-Preis ist so lange ausgeblendet.
  final List<(Prize?, FallingPrize)> _falls = [];
  final math.Random _fx = math.Random();

  AppScope get _app => AppScope.of(context);

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _pay() {
    if (_phase != _Phase.idle || !_app.wallet.spend(_bet)) return;
    _paidBet = _bet;
    _app.sfx.play(Sound.coin);
    setState(() {
      _phase = _Phase.ready;
      _timer = 10;
      _big = false;
      _message = '„Fahren“ halten, loslassen zum Greifen';
    });
    _start();
  }

  void _start() {
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _press(bool down) {
    if (down && _phase == _Phase.ready) {
      _holding = true;
      _phase = _Phase.moving;
    } else if (!down && _phase == _Phase.moving) {
      _holding = false;
      _phase = _Phase.down;
    }
    _start();
  }

  double _prizeY(Prize p) => p.layer == 0 ? 7.1 : 6.2;

  void _tick(Duration now) {
    final dt = math.min(0.05, (now - _last).inMicroseconds / 1e6);
    _last = now;
    switch (_phase) {
      case _Phase.idle:
        break;
      case _Phase.ready:
        _timer -= dt;
        if (_timer <= 0) _phase = _Phase.down;
      case _Phase.moving:
        _timer -= dt;
        _x = math.min(clawBoxWidth - 0.6, _x + dt * 1.6);
        if (!_holding || _timer <= 0 || _x >= clawBoxWidth - 0.6) _phase = _Phase.down;
      case _Phase.down:
        final target = _m.prizeAt(_x);
        final bottom = target == null ? 7.2 : _prizeY(target) - 0.55;
        _y = math.min(bottom, _y + dt * 3);
        if (_y >= bottom) {
          _phase = _Phase.close;
          _grabX = _x;
          _result = _m.grab(_x);
          debugLog.info('greifer', 'x ${_x.toStringAsFixed(2)}: ${_result!.prize?.info.name ?? 'leer'}, '
              'Ziel ${(_result!.quality * 100).round()} %, ${_result!.won ? 'gewonnen' : (_result!.grabbed ? 'rutscht' : 'verfehlt')}');
          _carried = _result!.grabbed ? _result!.prize : null;
        }
      case _Phase.close:
        _open = math.max(0, _open - dt * 2.5);
        if (_open <= 0) _phase = _Phase.up;
      case _Phase.up:
        _y = math.max(_restY, _y - dt * 2.2);
        if (_y <= _restY) _phase = _Phase.back;
      case _Phase.back:
        final startX = _grabX;
        _x = math.max(_restX, _x - dt * 1.8);
        final r = _result;
        final c = _carried;
        if (c != null && r != null && !r.won) {
          final done = (startX - _x) / math.max(0.01, startX - _restX);
          // Spätestens vor der Schachtwand rutscht er heraus
          if (done >= r.dropAt || _x <= chuteWidth + c.info.width / 2 + 0.1) _drop(c);
        }
        if (_x <= _restX) {
          _phase = _Phase.release;
          if (c != null && r != null && r.won) {
            // Gewinn: fällt sichtbar in den Schacht
            _carried = null;
            _falls.add((null, FallingPrize(kind: c.kind, x: _x, y: _y + 0.55, floor: 9.5, minX: 0.2 + c.info.width / 2, maxX: chuteWidth - 0.1 - c.info.width / 2, spin: (_fx.nextDouble() - 0.5) * 3, vanish: true)));
          }
        }
      case _Phase.release:
        _open = math.min(1, _open + dt * 2.5);
        if (_open >= 1) _finish();
    }
    _stepFalls(dt);
    if (_phase == _Phase.idle && _falls.isEmpty) _ticker.stop();
    setState(() {});
  }

  /// Der Preis rutscht aus dem Greifer: fällt mit Schwung in Fahrtrichtung, dreht sich etwas, landet im Haufen.
  void _drop(Prize p) {
    _carried = null;
    _app.sfx.play(Sound.lose);
    final w = p.info.width / 2;
    _falls.add((
      p,
      FallingPrize(
        kind: p.kind,
        x: _x,
        y: _y + 0.55,
        floor: _prizeY(p),
        minX: chuteWidth + w + 0.05,
        maxX: clawBoxWidth - w - 0.05,
        vx: -1.8 * 0.6,
        spin: (_fx.nextDouble() - 0.5) * 4,
      ),
    ));
  }

  void _stepFalls(double dt) {
    for (final (p, f) in _falls) {
      f.step(dt);
      if (f.landed && p != null) _m.settle(p, f.x);
    }
    _falls.removeWhere((e) => e.$2.landed);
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
    _x = _restX;
    _y = _restY;
    _app.wallet.refillIfBroke();
  }

  @override
  Widget build(BuildContext context) {
    final idle = _phase == _Phase.idle;
    final help = _app.settings.clawAimHelp;
    final aiming = help && (_phase == _Phase.ready || _phase == _Phase.moving);
    final target = aiming ? _m.prizeAt(_x) : null;
    final aimQuality = target == null ? 0.0 : 1 - math.pow((target.x - _x).abs() / clawReach, 2).toDouble();
    return GameFrame(
      title: 'Greifautomat',
      guide: clawGuide,
      background: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3B0A45), Color(0xFF14031A)])),
      child: LayoutBuilder(builder: (context, box) {
        final w = math.min(box.maxWidth - 24, (box.maxHeight - 230) * clawBoxWidth / 8);
        return SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              SizedBox(
                width: w,
                height: w * 0.8,
                child: CustomPaint(
                  painter: _BoxPainter(
                    prizes: [for (final p in _m.prizes) if (p != _carried && !_falls.any((f) => f.$1 == p)) p],
                    clawX: _x,
                    clawY: _y,
                    open: _open,
                    carried: _carried,
                    falls: [for (final f in _falls) f.$2],
                    aim: aiming ? _m.prizeAt(_x) : null,
                    aimQuality: aimQuality,
                    showAim: aiming,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              ResultBanner(text: _message, highlight: _big, maxLines: 2),
              if (_phase == _Phase.ready || _phase == _Phase.moving)
                Text('Noch ${_timer.ceil()} s${aiming ? ' · ${aimLabel(target == null ? null : aimQuality)}' : ''}',
                    style: const TextStyle(color: Color(0xFFFFC95C))),
              const SizedBox(height: 10),
              if (idle) ...[
                ClawAimSwitch(value: help, onChanged: (v) => setState(() => _app.settings.clawAimHelp = v)),
                BetPicker(value: _bet, onChanged: (v) => setState(() => _bet = v)),
                const SizedBox(height: 8),
                ActionButton(primary: true, label: 'Einsatz: ${formatCoins(_bet)}', onPressed: _app.wallet.canAfford(_bet) ? _pay : null),
              ] else
                Listener(
                  onPointerDown: (_) => _press(true),
                  onPointerUp: (_) => _press(false),
                  onPointerCancel: (_) => _press(false),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 100),
                    width: 180,
                    height: 64,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(32),
                      gradient: LinearGradient(
                        colors: _phase == _Phase.ready || _phase == _Phase.moving
                            ? const [Color(0xFF69F0AE), Color(0xFF00897B)]
                            : const [Color(0xFF616161), Color(0xFF303030)],
                      ),
                      border: Border.all(color: Colors.black54, width: 2),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(_phase == _Phase.moving ? 'Loslassen = greifen' : 'Fahren',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17)),
                        if (_phase != _Phase.moving) const Icon(Icons.arrow_right, color: Colors.white, size: 30),
                      ]),
                    ),
                  ),
                ),
            ],
          ),
        );
      }),
    );
  }
}

/// Schalter „Zielhilfe“ für beide Greifautomaten.
class ClawAimSwitch extends StatelessWidget {
  const ClawAimSwitch({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.child_care, color: Color(0xFFFFC95C), size: 20),
          const SizedBox(width: 6),
          const Flexible(child: Text('Zielhilfe', style: TextStyle(color: Colors.white, fontSize: 15))),
          Switch(value: value, onChanged: onChanged, activeTrackColor: const Color(0xFF00897B)),
        ],
      );
}

class _BoxPainter extends CustomPainter {
  _BoxPainter({
    required this.prizes,
    required this.clawX,
    required this.clawY,
    required this.open,
    required this.carried,
    required this.falls,
    required this.aim,
    required this.aimQuality,
    required this.showAim,
  });
  final List<Prize> prizes;
  final double clawX;
  final double clawY;
  final double open;
  final Prize? carried;
  final List<FallingPrize> falls;
  final Prize? aim;
  final double aimQuality;
  final bool showAim;

  static double _prizeY(Prize p) => p.layer == 0 ? 7.1 : 6.2;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / clawBoxWidth;
    Offset at(double x, double y) => Offset(x * s, y * s);
    final box = Offset.zero & size;
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(box, const Radius.circular(12)));
    canvas.drawRect(
      box,
      Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1E0F2E), Color(0xFF4A1A5E)]).createShader(box),
    );
    // Schacht links
    final chute = Rect.fromLTRB(0, 5.2 * s, chuteWidth * s, size.height);
    canvas.drawRect(chute, Paint()..color = const Color(0xFF0A0410));
    // Boden
    canvas.drawRect(Rect.fromLTRB(chuteWidth * s, 7.7 * s, size.width, size.height), Paint()..color = const Color(0xFF2B1238));
    // Zielhilfe unter allem anderen
    final a = aim;
    if (showAim) {
      paintAimHelp(canvas, at(clawX, clawY + 0.95), 7.7 * s, a == null ? null : at(a.x, _prizeY(a)), a == null ? 0 : a.info.width * s * 0.62, aimQuality);
    }
    // Preise
    for (final layer in [0, 1]) {
      for (final p in prizes.where((p) => p.layer == layer)) {
        paintClawPrize(canvas, at(p.x, _prizeY(p)), s, p.kind);
      }
    }
    // Fallende Preise (in den Schacht fallende verschwinden hinter der Schachtwand)
    for (final f in falls) {
      paintClawPrize(canvas, at(f.x, f.y), s, f.kind, rotation: f.rotation);
    }
    canvas.drawRect(Rect.fromLTWH(chuteWidth * s - 4, 5.2 * s, 6, size.height - 5.2 * s), Paint()..color = const Color(0xFFB0BEC5));
    // Schiene und Greifer
    canvas.drawRect(Rect.fromLTWH(0, 0.25 * s, size.width, 0.18 * s), Paint()..color = const Color(0xFF90A4AE));
    final top = at(clawX, 0.4);
    final head = at(clawX, clawY);
    final c = carried;
    if (c != null) paintClawPrize(canvas, head.translate(0, 0.55 * s), s, c.kind);
    paintClawHead(canvas, top, head, open, s);
    canvas.drawLine(at(1, 0.8), at(3.5, 3.2), Paint()
      ..color = const Color(0x22FFFFFF)
      ..strokeWidth = 10);
    canvas.restore();
    // Glas
    canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(12)), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0xFFFFC107));
  }

  @override
  bool shouldRepaint(_BoxPainter old) => true;
}
