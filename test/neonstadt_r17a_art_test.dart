import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/pinball/neonstadt_r17a_art.dart';
import 'package:gluckspfennig/games/pinball/neonstadt_r17a_qa_table.dart';
import 'package:gluckspfennig/neonstadt_r17a_qa_main.dart';
import 'package:gluckspfennig/games/pinball/pinball_art.dart';
import 'package:gluckspfennig/games/pinball/pinball_table.dart';
import 'package:gluckspfennig/games/pinball/pinball_tables.dart';

import 'r17a_reference_spec.dart' as reference;

final output = Platform.environment['PINBALL_QA_OUTPUT'];
final notifier = ValueNotifier<int>(0);
PinballTable make() => PinballTable(
    rng: Random(1), spec: neonstadtR17aQaTable, r17aQaRoundedHeel: true);

ui.Picture picture(
  PinballTable t,
  NeonstadtRasterArt? art, {
  double time = 0.1,
}) {
  final rec = ui.PictureRecorder();
  TablePainter(
    () => t,
    () => t.spec,
    () => time,
    () => [],
    notifier,
    rasterArt: art,
  ).paint(Canvas(rec), const Size(995, 1800));
  return rec.endRecording();
}

Future<Uint8List> raster(
  PinballTable t,
  NeonstadtRasterArt? art, {
  String? name,
  double time = 0.1,
}) async {
  final pic = picture(t, art, time: time);
  final img = await pic.toImage(995, 1800);
  try {
    final raw = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();
    if (name != null && output != null) {
      final png = (await img.toByteData(format: ui.ImageByteFormat.png))!
          .buffer
          .asUint8List();
      await File('$output/$name.png').writeAsBytes(png);
    }
    return raw;
  } finally {
    img.dispose();
    pic.dispose();
  }
}

List<Object?> snapshot(PinballTable t) => [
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
        b.body?.linearVelocity.y,
      ],
      for (final e in t.events) ...[e.kind.name, e.x, e.y, e.points, e.text],
    ];
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late NeonstadtRasterArt art;
  setUpAll(() async {
    art = await NeonstadtRasterArt.load();
  });
  tearDownAll(() => art.dispose());
  test(
      '54 images decode; actual R17A+O4 exact-match; wrong same-ID and all nine legacy tables rejected',
      () {
    expect(art.layerCount, 54);
    expect(art.matches(make()), isTrue);
    // Same geometry spec but no physical heel is not the measured table.
    final noHeel = PinballTable(rng: Random(1), spec: neonstadtR17aQaTable);
    expect(art.matches(noHeel), isFalse);
    expect(noHeel.flippers.every((f) => f.body.fixtures.length == 1), isTrue);
    expect(
      art.matches(
        PinballTable(
            rng: Random(1),
            spec: reference.variant('R13A+DachO4'),
            r17aQaRoundedHeel: true),
      ),
      isFalse,
    );
    for (final sp in pinballTables) {
      expect(
        art.matches(PinballTable(rng: Random(1), spec: sp)),
        isFalse,
        reason: sp.name,
      );
      expect(
          () => PinballTable(rng: Random(1), spec: sp, r17aQaRoundedHeel: true),
          throwsArgumentError);
    }
    // ignore: avoid_print
    print('DECODED_RGBA_BYTES=${art.decodedBytes}');
  });
  test(
      'real shooter, lane, target and moving flippers select layer states without moving anchors',
      () async {
    final t = make();
    final initial = art.plan(t, 0.1, false);
    expect(
      initial.where((o) => o.id == 'ball').single.rect.center,
      Offset(t.ball!.x, t.ball!.y),
    );
    expect(initial.where((o) => o.id.startsWith('G')), isEmpty);
    expect(initial.any((o) => o.id == 'plunger_rest'), isTrue);
    await raster(t, art, name: '01_idle_shooter');
    t.plungerHeld = true;
    for (var i = 0; i < 70; i++) {
      t.step(1 / 120);
    }
    expect(t.charge, greaterThan(0.5));
    expect(
      art.plan(t, 0.1, false).any((o) => o.id == 'plunger_pulled'),
      isTrue,
    );
    await raster(t, art, name: '02_charge');
    t.plungerHeld = false;
    t.leftPressed = t.rightPressed = true;
    for (var i = 0; i < 60; i++) {
      t.step(1 / 120);
    }
    // Inject only render-state flags; this is not a score/mission reachability test.
    t.lanes[1].lit = true;
    t.targetBanks.first.targets.first.lit = true;
    t.bumpers.first.glow = 1;
    t.slings.first.glow = 1;
    final active = art.plan(t, 0.1, false);
    expect(active.any((o) => o.id == 'G2_on'), isTrue);
    expect(active.any((o) => o.id == 'umlauf_links_0_up'), isTrue);
    expect(active.any((o) => o.id == 'B0_on'), isTrue);
    expect(active.any((o) => o.id == 'S0_kick'), isTrue);
    expect(active.any((o) => o.id == 'G2_off'), isFalse);
    for (var i = 0; i < 2; i++) {
      final f = t.flippers[i], id = f.spec.left ? 'flipper_FL' : 'flipper_FR';
      final op = active.firstWhere((o) => o.id == id);
      expect(op.pivot, Offset(f.spec.pivot.x, f.spec.pivot.y));
      expect(op.rotation, f.angle - f.spec.rest * f.spec.dir);
      // Verify the transformed tip delta from actual measured body angle.
      final tip = Offset(
        f.spec.length * f.spec.dir * cos(f.angle),
        f.spec.length * f.spec.dir * sin(f.angle),
      );
      final ref = Offset(
        f.spec.length * f.spec.dir * cos(f.spec.rest * f.spec.dir),
        f.spec.length * f.spec.dir * sin(f.spec.rest * f.spec.dir),
      );
      final rotated = Offset(
        ref.dx * cos(op.rotation) - ref.dy * sin(op.rotation),
        ref.dx * sin(op.rotation) + ref.dy * cos(op.rotation),
      );
      expect((rotated - tip).distance, lessThan(1e-8));
    }
    await raster(t, art, name: '03_active_states_flippers');
  });
  test(
      'QA entry factory reproduces the exact test variant, original fixture order and ramp rules',
      () {
    final ref = reference.variant('R17A+DachO4');
    final now = neonstadtR17aQaTable;
    expect(now.walls, ref.walls);
    expect(now.ramps, ref.ramps);
    expect(now.flippers, ref.flippers);
    expect(now.bumpers, ref.bumpers);
    expect(now.slings, ref.slings);
    expect(now.lanes, ref.lanes);
    expect(now.targets, ref.targets);
    expect(now.saucers, ref.saucers);
    expect(now.missions, ref.missions);
    expect(now.locksForMultiball, 99);
    final a = make(),
        b = PinballTable(rng: Random(1), spec: ref, r17aQaRoundedHeel: true);
    expect(
      a.flippers.first.body.world.bodies.map((v) => v.fixtures.length).toList(),
      b.flippers.first.body.world.bodies.map((v) => v.fixtures.length).toList(),
    );
    expect(art.matches(b), isTrue);
    for (var i = 0; i < 600; i++) {
      for (final t in [a, b]) {
        if (t.ballInLane) {
          t.charge = 0.75;
          t.launch();
        }
        t.leftPressed = i % 143 < 25;
        t.rightPressed = i % 159 < 26;
        t.step(1 / 120);
      }
      expect(snapshot(a), snapshot(b), reason: 'step $i');
      a.events.clear();
      b.events.clear();
    }
  });
  test(
      'all four actual ramp entries capture and render above deck then return below overlay',
      () async {
    for (var k = 0; k < 4; k++) {
      final t = make(), r = t.ramps[k].spec;
      final d = sqrt(r.dx * r.dx + r.dy * r.dy),
          mx = (r.a.x + r.b.x) / 2,
          my = (r.a.y + r.b.y) / 2;
      t.debugPlaceBall(
        mx - r.dx / d * 0.3,
        my - r.dy / d * 0.3,
        r.dx / d * 12,
        r.dy / d * 12,
      );
      expect(art.plan(t, 0.1, false).lastWhere((o) => o.id == 'ball').z, 40);
      bool entered = false, exited = false;
      for (var i = 0; i < 2400; i++) {
        t.step(1 / 120);
        final b = t.balls.first;
        final ops = art.plan(t, 0.1, false);
        final o = ops.lastWhere((o) => o.id == 'ball');
        expect(
          (o.rect.center - Offset(b.pos.x, b.pos.y)).distance,
          lessThan(1e-10),
        );
        if (b.raised && !entered) {
          expect(b.ramp?.spec.id, r.id);
          expect(o.z, 51);
          expect(
            ops.indexOf(o),
            greaterThan(ops.indexWhere((o) => o.id == 'rampe_${r.id}_overlay')),
          );
          entered = true;
          await raster(t, art, name: '04_${r.id}_raised');
        } else if (!b.raised && entered) {
          expect(o.z, 40);
          expect(
            ops.indexOf(o),
            lessThan(ops.indexWhere((o) => o.id == 'rampe_${r.id}_overlay')),
          );
          exited = true;
          await raster(t, art, name: '05_${r.id}_return');
          break;
        }
      }
      expect(entered && exited, isTrue, reason: r.id);
    }
  });
  test(
    '2400 identical real engine steps with raster draw versus no raster draw',
    () {
      final a = make(), b = make();
      for (var i = 0; i < 2400; i++) {
        for (final t in [a, b]) {
          if (t.ballInLane) {
            t.charge = 0.75;
            t.launch();
          }
          t.leftPressed = i % 143 < 25;
          t.rightPressed = i % 159 < 26;
          t.step(1 / 120);
        }
        if (i % 20 == 0) {
          final pic = picture(a, art, time: i / 120);
          pic.dispose();
        }
        expect(snapshot(a), snapshot(b), reason: 'step $i');
        a.events.clear();
        b.events.clear();
      }
    },
  );
  test('nine legacy table raster-fallback frames pixel-identical', () async {
    for (final sp in pinballTables) {
      final t = PinballTable(rng: Random(1), spec: sp);
      final a = await raster(t, null), b = await raster(t, art);
      expect(listEquals(a, b), isTrue, reason: sp.id);
    }
  });
  test(
    'actual DmdPainter clipped into backglass proposal; DMD is not baked',
    () async {
      final rec = ui.PictureRecorder(),
          painter = DmdPainter(
            () => const DmdState('1000', 'QA', Colors.orange),
            notifier,
          );
      art.paintBackglass(Canvas(rec), const Size(995, 400), painter.paint);
      final pic = rec.endRecording(), img = await pic.toImage(995, 400);
      final png = (await img.toByteData(format: ui.ImageByteFormat.png))!
          .buffer
          .asUint8List();
      expect(png.length, greaterThan(1000));
      if (output != null)
        await File('$output/06_backglass_dmd.png').writeAsBytes(png);
      img.dispose();
      pic.dispose();
    },
  );
  testWidgets(
    'standalone real QA entry keyboard controls move launcher and flippers; reset cleanly',
    (tester) async {
      final key = GlobalKey<NeonstadtRasterQaState>();
      await tester.pumpWidget(
        MaterialApp(
          home: NeonstadtRasterQa(key: key, loadedArt: art),
        ),
      );
      await tester.pump(const Duration(milliseconds: 16));
      final state = key.currentState!;
      expect(state.rasterReady, isTrue);
      expect(
        find.byKey(const ValueKey('qa_real_table_painter')),
        findsOneWidget,
      );
      final t = state.table;
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      expect(t.leftAngle, lessThan(0));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      for (var i = 0; i < 24; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      expect(t.charge, greaterThan(0.5));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      final initial = t.ball!.y;
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      expect(t.ball!.y, lessThan(initial));
      await tester.tap(find.byKey(const ValueKey('qa_reset')));
      await tester.pump();
      expect(state.table, isNot(same(t)));
      expect(state.table.score, 0);
      expect(state.table.ballInLane, isTrue);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );
}
