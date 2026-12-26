// Standalone visual QA entry point for the real R17A+O4 table.
// Run explicitly with flutter run -t lib/neonstadt_r17a_qa_main.dart.
// No account, wallet, save migration, audio or multiplayer; production main is unchanged.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'games/pinball/neonstadt_r17a_art.dart';
import 'games/pinball/neonstadt_r17a_qa_table.dart';
import 'games/pinball/pinball_art.dart';
import 'games/pinball/pinball_table.dart';

void main() => runApp(const MaterialApp(home: NeonstadtRasterQa()));

class NeonstadtRasterQa extends StatefulWidget {
  const NeonstadtRasterQa({super.key, this.loadedArt});
  // A test may inject the very same loaded bundle, without fake image assets.
  final NeonstadtRasterArt? loadedArt;
  @override
  State<NeonstadtRasterQa> createState() => NeonstadtRasterQaState();
}

class NeonstadtRasterQaState extends State<NeonstadtRasterQa>
    with SingleTickerProviderStateMixin {
  late PinballTable table;
  final _focus = FocusNode();
  final _frame = ValueNotifier<int>(0);
  NeonstadtRasterArt? _art;
  Object? _error;
  late final Ticker _ticker;
  Duration? _last;
  double _carry = 0, _time = 0;
  bool get rasterReady => _art != null && _art!.matches(table);

  @override
  void initState() {
    super.initState();
    table = _make();
    _art = widget.loadedArt;
    if (_art == null) _load();
    _ticker = createTicker(_tick)..start();
  }

  PinballTable _make() => PinballTable(
      rng: math.Random(1), spec: neonstadtR17aQaTable, r17aQaRoundedHeel: true);
  Future<void> _load() async {
    try {
      final art = await NeonstadtRasterArt.load();
      if (!mounted) {
        art.dispose();
        return;
      }
      if (!art.matches(table)) {
        art.dispose();
        throw StateError('Maßvertrag stimmt nicht mit der Engine überein');
      }
      setState(() => _art = art);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  void _tick(Duration elapsed) {
    final last = _last;
    _last = elapsed;
    if (last == null || !rasterReady) return;
    final d = math.min((elapsed - last).inMicroseconds / 1e6, 0.05);
    _time += d;
    _carry += d;
    while (_carry >= 1 / 120) {
      table.step(1 / 120);
      _carry -= 1 / 120;
    }
    table.events.clear();
    _frame.value++;
  }

  void _left(bool down) {
    if (rasterReady) table.press(left: true, down: down);
  }

  void _right(bool down) {
    if (rasterReady) table.press(left: false, down: down);
  }

  void _launch(bool down) {
    if (!rasterReady) return;
    if (down) {
      table.plungerHeld = true;
    } else if (table.plungerHeld) {
      table.plungerHeld = false;
      table.launch();
    }
  }

  void _releaseKeys() {
    table.press(left: true, down: false);
    table.press(left: false, down: false);
    table.plungerHeld = false;
  }

  void _reset() {
    setState(() {
      _releaseKeys();
      table = _make();
      _carry = 0;
      _time = 0;
    });
    _focus.requestFocus();
  }

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    final down = e is KeyDownEvent, up = e is KeyUpEvent;
    if (e is KeyRepeatEvent) return KeyEventResult.handled;
    if (!down && !up) return KeyEventResult.ignored;
    switch (e.logicalKey) {
      case LogicalKeyboardKey.keyA:
        _left(down);
      case LogicalKeyboardKey.keyL:
        _right(down);
      case LogicalKeyboardKey.space:
        _launch(down);
      case LogicalKeyboardKey.keyR:
        if (down) _reset();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  Widget control(String label, String id, void Function(bool) action) =>
      Listener(
        key: ValueKey(id),
        onPointerDown: (_) => action(true),
        onPointerUp: (_) => action(false),
        onPointerCancel: (_) {
          if (id == 'qa_launch') {
            table.plungerHeld = false;
          } else {
            action(false);
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.blueGrey.shade800,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(label, style: const TextStyle(color: Colors.white)),
        ),
      );
  @override
  Widget build(BuildContext context) {
    final art = _art;
    final panel = art == null
        ? Center(
            child: Text(
              _error == null
                  ? 'Lade R17A+O4-Grafiken …'
                  : 'Grafikabnahme blockiert: $_error',
            ),
          )
        : !rasterReady
            ? const Center(
                child: Text('Falscher Maßvertrag – keine QA-Freigabe'))
            : Column(
                children: [
                  SizedBox(
                    height: 110,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _Backglass(
                          art,
                          () => DmdState(
                            '${table.score}',
                            'Kugel ${table.ballNumber} • QA',
                            Colors.orange,
                          ),
                          _frame,
                        ),
                        size: Size.infinite,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: PinballTable.width / PinballTable.height,
                        child: RepaintBoundary(
                          child: CustomPaint(
                            key: const ValueKey('qa_real_table_painter'),
                            painter: TablePainter(
                              () => table,
                              () => table.spec,
                              () => _time,
                              () => [],
                              _frame,
                              rasterArt: art,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      control('A / links', 'qa_left', _left),
                      control('Leertaste / Abschuss', 'qa_launch', _launch),
                      control('L / rechts', 'qa_right', _right),
                      TextButton(
                        key: const ValueKey('qa_reset'),
                        onPressed: _reset,
                        child: const Text('Neu (R)'),
                      ),
                    ],
                  ),
                  const Text(
                    'R17A+O4 · technische Grafikprüfung · nicht freigegeben',
                  ),
                ],
              );
    return Scaffold(
      appBar: AppBar(title: const Text('Neonstadt R17A+O4 – ohne Münzkonto')),
      body: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _key,
        onFocusChange: (focused) {
          if (!focused) _releaseKeys();
        },
        child: SafeArea(
          child: Padding(padding: const EdgeInsets.all(8), child: panel),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _releaseKeys();
    _ticker.dispose();
    _focus.dispose();
    _frame.dispose();
    if (widget.loadedArt == null) _art?.dispose();
    super.dispose();
  }
}

class _Backglass extends CustomPainter {
  _Backglass(this.art, this.state, this.frame) : super(repaint: frame);
  final NeonstadtRasterArt art;
  final DmdState Function() state;
  final Listenable frame;
  @override
  void paint(Canvas canvas, Size size) =>
      art.paintBackglass(canvas, size, DmdPainter(state, frame).paint);
  @override
  bool shouldRepaint(covariant _Backglass oldDelegate) => true;
}
