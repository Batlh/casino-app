import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

/// Bedienung ohne Finger und Maus: Pfeiltasten oder Steuerkreuz bewegen einen Zeiger, Enter, Leertaste oder A tippt
/// (gedrückt halten und bewegen zieht), B geht zurück, die Schultertasten oder Bild auf und ab blättern.
///
/// Der Zeiger schickt echte Berührungen an die App, darum funktioniert er in jedem Spiel. Spiele mit eigener
/// Tastatursteuerung bekommen ihre Tasten zuerst.
class ZeigerSteuerung extends StatefulWidget {
  const ZeigerSteuerung({super.key, required this.aktiv, required this.zurueck, required this.child});
  final bool aktiv;

  /// Taste B.
  final VoidCallback zurueck;
  final Widget child;

  @override
  State<ZeigerSteuerung> createState() => ZeigerSteuerungState();
}

class ZeigerSteuerungState extends State<ZeigerSteuerung> with SingleTickerProviderStateMixin {
  static const _geraet = 7701;
  static final _richtung = {
    LogicalKeyboardKey.arrowLeft: const Offset(-1, 0),
    LogicalKeyboardKey.arrowRight: const Offset(1, 0),
    LogicalKeyboardKey.arrowUp: const Offset(0, -1),
    LogicalKeyboardKey.arrowDown: const Offset(0, 1),
  };
  static final _tippen = {LogicalKeyboardKey.enter, LogicalKeyboardKey.numpadEnter, LogicalKeyboardKey.space, LogicalKeyboardKey.select, LogicalKeyboardKey.gameButtonA};
  static final _blaettern = {
    LogicalKeyboardKey.gameButtonLeft1: -1,
    LogicalKeyboardKey.gameButtonRight1: 1,
    LogicalKeyboardKey.pageUp: -1,
    LogicalKeyboardKey.pageDown: 1,
  };

  late final Ticker _takt = createTicker(_schritt);
  final _ort = ValueNotifier<Offset?>(null);
  final Set<LogicalKeyboardKey> _an = {};
  LogicalKeyboardKey? _taste; // hält die Berührung
  int _nummer = 770000;
  Duration _vorher = Duration.zero;
  double _tempo = 0;

  /// Aktueller Ort, null solange der Zeiger nicht benutzt wird.
  ValueListenable<Offset?> get ort => _ort;

  Size get _flaeche => (context.findRenderObject()! as RenderBox).size;
  int get _sicht => View.of(context).viewId;

  void _wecke() => _ort.value ??= _flaeche.center(Offset.zero);

  bool get _schreibt {
    final c = FocusManager.instance.primaryFocus?.context;
    return c != null && (c.widget is EditableText || c.findAncestorWidgetOfExactType<EditableText>() != null);
  }

  // Liegt der Tastaturfokus gerade nirgends in der App, kommen die Tasten hier an
  KeyEventResult _rest(KeyEvent e) => _taster(null, e);

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addLateKeyEventHandler(_rest);
  }

  KeyEventResult _taster(FocusNode? _, KeyEvent e) {
    if (!widget.aktiv) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final spiel = k == LogicalKeyboardKey.gameButtonA || _blaettern.containsKey(k);
    if (_schreibt && !spiel && k != LogicalKeyboardKey.gameButtonB && !_an.contains(k) && _taste != k) return KeyEventResult.ignored;
    if (_richtung.containsKey(k)) {
      if (e is KeyUpEvent) {
        _an.remove(k);
      } else if (_an.add(k)) {
        _wecke();
        if (!_takt.isActive) {
          _vorher = Duration.zero;
          _tempo = 0;
          _takt.start();
        }
      }
      return KeyEventResult.handled;
    }
    if (_tippen.contains(k)) {
      if (e is KeyDownEvent && _taste == null) {
        if (_ort.value == null) {
          _wecke();
        } else {
          _taste = k;
          _nummer++;
          GestureBinding.instance.handlePointerEvent(PointerDownEvent(viewId: _sicht, pointer: _nummer, device: _geraet, position: _ort.value!));
          setState(() {});
        }
      } else if (e is KeyUpEvent && _taste == k) {
        _los();
      }
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.gameButtonB) {
      if (e is KeyDownEvent) widget.zurueck();
      return KeyEventResult.handled;
    }
    final b = _blaettern[k];
    if (b != null) {
      _wecke();
      if (e is! KeyUpEvent) _rolle(b * 160);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _los() {
    if (_taste == null) return;
    _taste = null;
    GestureBinding.instance.handlePointerEvent(PointerUpEvent(viewId: _sicht, pointer: _nummer, device: _geraet, position: _ort.value ?? Offset.zero));
    if (mounted) setState(() {});
  }

  void _rolle(double dy) => GestureBinding.instance.handlePointerEvent(PointerScrollEvent(viewId: _sicht, device: _geraet, position: _ort.value!, scrollDelta: Offset(0, dy)));

  void _schritt(Duration t) {
    final dt = math.min(0.05, (t - _vorher).inMicroseconds / 1e6);
    _vorher = t;
    // Losgelassen, während ein anderes Feld die Taste bekam
    _an.removeWhere((k) => !HardwareKeyboard.instance.logicalKeysPressed.contains(k));
    var r = Offset.zero;
    for (final k in _an) {
      r += _richtung[k]!;
    }
    final alt = _ort.value;
    if (_an.isEmpty || alt == null) {
      _takt.stop();
      return;
    }
    if (r == Offset.zero) return;
    // Kurz antippen für kleine Schritte, halten wird schneller
    _tempo = math.min(900, math.max(140, _tempo + 900 * dt));
    final f = _flaeche;
    final ziel = alt + r / r.distance * _tempo * dt;
    final neu = Offset(ziel.dx.clamp(2, f.width - 2), ziel.dy.clamp(2, f.height - 2));
    if (_taste != null) {
      if (neu != alt) GestureBinding.instance.handlePointerEvent(PointerMoveEvent(viewId: _sicht, pointer: _nummer, device: _geraet, position: neu, delta: neu - alt));
    } else if (r.dy != 0 && ziel.dy != neu.dy) {
      _rolle(ziel.dy - neu.dy); // am Rand weiterschieben
    }
    _ort.value = neu;
  }

  @override
  void didUpdateWidget(ZeigerSteuerung old) {
    super.didUpdateWidget(old);
    if (old.aktiv && !widget.aktiv) {
      _an.clear();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _los();
        _ort.value = null;
      });
    }
  }

  @override
  void dispose() {
    FocusManager.instance.removeLateKeyEventHandler(_rest);
    _takt.dispose();
    _ort.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: _taster,
        child: Listener(
          behavior: HitTestBehavior.translucent,
          // Wer wieder mit Finger oder Maus tippt, braucht den Zeiger nicht mehr
          onPointerDown: (e) {
            if (e.device != _geraet && _taste == null) _ort.value = null;
          },
          child: Stack(fit: StackFit.passthrough, textDirection: TextDirection.ltr, children: [
            widget.child,
            Positioned.fill(
              child: IgnorePointer(child: CustomPaint(painter: _ZeigerBild(_ort, _taste != null))),
            ),
          ]),
        ),
      );
}

class _ZeigerBild extends CustomPainter {
  _ZeigerBild(this.ort, this.unten) : super(repaint: ort);
  final ValueNotifier<Offset?> ort;
  final bool unten;

  @override
  void paint(Canvas canvas, Size size) {
    final o = ort.value;
    if (o == null) return;
    final r = unten ? 11.0 : 15.0;
    canvas.drawCircle(o, r, Paint()..color = const Color(0x55FFC95C));
    for (final (w, f) in const [(5.0, Color(0xFF1A0E08)), (2.5, Color(0xFFFFC95C))]) {
      canvas.drawCircle(o, r, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..color = f);
    }
    canvas.drawCircle(o, 3.2, Paint()..color = const Color(0xFF1A0E08));
    canvas.drawCircle(o, 1.8, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_ZeigerBild old) => old.unten != unten;
}
