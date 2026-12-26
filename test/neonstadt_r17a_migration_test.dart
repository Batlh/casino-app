// Cross-check the QA-only R17A compatibility flag on stable v0.10.0 against
// independent, byte-preserved historical and stable engine source libraries.
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart'
    show CircleShape, EdgeShape, PolygonShape, Vector2;
import 'package:gluckspfennig/games/pinball/neonstadt_r17a_art.dart';
import 'package:gluckspfennig/games/pinball/neonstadt_r17a_qa_table.dart';
import 'package:gluckspfennig/games/pinball/pinball_art.dart';
import 'package:gluckspfennig/games/pinball/pinball_table.dart';
import 'package:gluckspfennig/games/pinball/pinball_tables.dart';
import 'reference_stable_baseline/games/pinball/pinball_table.dart' as stable;
import 'reference_stable_baseline/games/pinball/pinball_tables.dart'
    as stable_tables;
import 'reference_stable_baseline/games/pinball/pinball_art.dart' as stable_art;
import 'reference_historical/games/pinball/pinball_table.dart' as history;
import 'reference_historical/games/pinball/neonstadt_r17a_qa_table.dart'
    as history_table;

List<double> vec(Vector2 v) => [v.x, v.y];
List<Object?> shape(dynamic s) {
  if (s is CircleShape) return ['circle', s.radius, vec(s.position)];
  if (s is EdgeShape) return ['edge', vec(s.vertex1), vec(s.vertex2)];
  if (s is PolygonShape) return ['polygon', for (final p in s.vertices) vec(p)];
  throw StateError('unexpected shape');
}

List<Object?> fixtures(dynamic t) => [
      for (final b in t.flippers.first.body.world.bodies) ...[
        b.bodyType.toString(),
        vec(b.position),
        b.angle,
        [
          for (final f in b.fixtures)
            [f.density, f.friction, f.restitution, f.isSensor, shape(f.shape)]
        ],
      ],
    ];
List<Object?> snap(dynamic t) => [
      t.score,
      t.gameOver,
      t.ballInLane,
      t.charge,
      t.ballNumber,
      t.locks,
      t.gateClosed,
      t.missionIndex,
      t.missionProgress,
      t.ballSaveActive,
      for (final f in t.flippers) f.angle,
      for (final b in t.balls) ...[
        b.pos.x,
        b.pos.y,
        b.raised,
        b.rampPos,
        b.body?.linearVelocity.x,
        b.body?.linearVelocity.y
      ],
      for (final e in t.events) ...[
        e.kind.toString(),
        e.x,
        e.y,
        e.points,
        e.text
      ],
    ];
void step(dynamic a, dynamic b, int i) {
  for (final t in [a, b]) {
    if (t.ballInLane) {
      t.charge = 0.75;
      t.launch();
    }
    t.leftPressed = i % 143 < 25;
    t.rightPressed = i % 159 < 26;
    t.step(1 / 120);
  }
  expect(snap(a), snap(b), reason: 'step $i');
  a.events.clear();
  b.events.clear();
}

Future<Uint8List> pixels(CustomPainter p) async {
  final r = ui.PictureRecorder();
  p.paint(Canvas(r), const Size(497.5, 900));
  final pic = r.endRecording(), img = await pic.toImage(498, 900);
  try {
    return (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();
  } finally {
    img.dispose();
    pic.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late NeonstadtRasterArt art;
  final frame = ValueNotifier<int>(0);
  setUpAll(() async {
    art = await NeonstadtRasterArt.load();
  });
  tearDownAll(() {
    art.dispose();
    frame.dispose();
  });
  test(
      'Stable opt-in R17A matches historical e3e30b3 exact fixture/material order and 2400 actual engine steps',
      () {
    final actual = PinballTable(
        rng: Random(1), spec: neonstadtR17aQaTable, r17aQaRoundedHeel: true);
    final old = history.PinballTable(
        rng: Random(1), spec: history_table.neonstadtR17aQaTable);
    expect(history.PinballTable.rubberMode, 0);
    expect(art.matches(actual), isTrue);
    expect(fixtures(actual), fixtures(old));
    final entries = actual.flippers.first.body.world.bodies
        .fold<int>(0, (n, b) => n + b.fixtures.length);
    expect(entries, 283);
    for (var i = 0; i < 2400; i++) step(actual, old, i);
  });
  for (var k = 0; k < pinballTables.length; k++) {
    test(
        'Default stable table ${pinballTables[k].id} fixture order, 600 engine steps and actual old painter pixels unchanged',
        () async {
      final actual = PinballTable(rng: Random(1), spec: pinballTables[k]);
      final old = stable.PinballTable(
          rng: Random(1), spec: stable_tables.pinballTables[k]);
      expect(actual.spec.id, old.spec.id);
      expect(art.matches(actual), isFalse);
      expect(actual.flippers.every((f) => f.body.fixtures.length == 1), isTrue);
      expect(fixtures(actual), fixtures(old));
      for (var i = 0; i < 600; i++) step(actual, old, i);
      final a = await pixels(TablePainter(
          () => actual, () => actual.spec, () => 0.1, () => [], frame,
          rasterArt: art));
      final b = await pixels(stable_art.TablePainter(
          () => old, () => old.spec, () => 0.1, () => [], frame));
      expect(listEquals(a, b), isTrue);
    });
  }
}
