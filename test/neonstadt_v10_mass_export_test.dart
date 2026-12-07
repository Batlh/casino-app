import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart';
import 'package:gluckspfennig/games/pinball/pinball_layout.dart';
import 'package:gluckspfennig/games/pinball/pinball_table.dart';

import 'neonstadt_v10_r07_test.dart' as r07;

/// Maß-Export der Arbeitsbasis R17A+O4 so, wie die Engine sie tatsächlich anlegt.
void main() {
  test('Maß-Export Arbeitsbasis R17A+O4', () {
    const arm = 'R17A+DachO4';
    final spec = r07.variant(arm);
    final t = PinballTable(rng: Random(1), spec: spec);
    List<double> p(Pt q) => [q.x, q.y];
    List<double> v(Vector2 q) => [q.x, q.y];

    // Alle Fixtures in Erzeugungsreihenfolge (= Lösungsreihenfolge der Engine)
    final fixtures = <Map<String, Object?>>[];
    var id = 0;
    for (var bi = 0; bi < t.debugWorld.bodies.length; bi++) {
      final b = t.debugWorld.bodies[bi];
      for (final f in b.fixtures) {
        final sh = f.shape;
        final m = <String, Object?>{
          'fixture_id': id++,
          'body': bi,
          'body_type': b.bodyType.name,
          'restitution': f.restitution,
          'friction': f.friction,
          'sensor': f.isSensor,
        };
        if (sh is EdgeShape) {
          m['shape'] = 'edge';
          m['points'] = [v(b.worldPoint(sh.vertex1)), v(b.worldPoint(sh.vertex2))];
        } else if (sh is CircleShape) {
          m['shape'] = 'circle';
          m['center'] = v(b.worldPoint(sh.position));
          m['radius'] = sh.radius;
        } else if (sh is PolygonShape) {
          m['shape'] = 'polygon';
          m['points'] = [for (final q in sh.vertices) v(b.worldPoint(q))];
        }
        fixtures.add(m);
      }
    }

    // Wände (Listenreihenfolge wie in der Engine; W0/W1 = Abschussbahn)
    final walls = <Map<String, Object?>>[];
    var fx = 0;
    for (var wi = 0; wi < t.walls.length; wi++) {
      final w = t.walls[wi];
      final n = w.points.length - 1;
      walls.add({
        'wall_id': 'W$wi',
        'points': [for (final q in w.points) p(q)],
        'bounce': w.bounce,
        'friction': 0.1,
        'visible': w.visible,
        'fixture_ids': [for (var i = 0; i < n; i++) fx + i],
      });
      fx += n;
    }

    // Flipper: Kontur in Ruhe und oben, berechnet wie _flipperBody und am Engine-Körper nach Druck gemessen
    final flippers = <Map<String, Object?>>[];
    for (var i = 0; i < spec.flippers.length; i++) {
      final f = spec.flippers[i];
      List<List<double>> contour(double ang) {
        final l = f.length * f.dir;
        final loc = [Vector2(0, -0.2), Vector2(l, -0.07), Vector2(l, 0.07), Vector2(0, 0.2)];
        return [
          for (final q in loc) [f.pivot.x + q.x * cos(ang) - q.y * sin(ang), f.pivot.y + q.x * sin(ang) + q.y * cos(ang)]
        ];
      }
      final rest = f.dir > 0 ? f.rest : -f.rest, up = f.dir > 0 ? f.up : -f.up;
      flippers.add({
        'flipper_id': f.left ? 'FL' : 'FR',
        'pivot': p(f.pivot),
        'dir': f.dir,
        'length': f.length,
        'angle_rest_rad': rest,
        'angle_up_rad': up,
        'heel_radius': 0.2,
        'restitution': 0.1,
        'friction': 0.3,
        'contour_rest': contour(rest),
        'contour_up': contour(up),
      });
    }
    // Gemessene Engine-Winkel: Ruhe jetzt, oben nach 0,5 s Drücken
    final restAngles = [for (final f in t.flippers) f.angle];
    t.leftPressed = true;
    t.rightPressed = true;
    for (var i = 0; i < 60; i++) {
      t.step(1 / 120);
    }
    final upAngles = [for (final f in t.flippers) f.angle];
    for (var i = 0; i < flippers.length; i++) {
      flippers[i]['engine_angle_rest_rad'] = restAngles[i];
      flippers[i]['engine_angle_up_rad'] = upAngles[i];
    }

    final out = {
      'revision': 'Arbeitsbasis R17A+O4 (Außenführung R17A, Innenwände R13A, Rampen R11A, Dach O4)',
      'arm': arm,
      'units': 'WE (1 WE = 100 px in der Maßvorlage)',
      'coordinate_system': 'Ursprung oben links, x nach rechts, y nach unten (Schwerkraft +y)',
      'table': {'width': PinballTable.width, 'height': PinballTable.height, 'field_right': PinballTable.fieldRight, 'ball_radius': PinballTable.ballRadius},
      'fixture_order_note': 'fixture_id = Erzeugungsreihenfolge = Lösungsreihenfolge; Wände W0/W1 = Abschussbahn, dann spec.walls',
      'walls': walls,
      'flippers': flippers,
      'bumpers': [for (var i = 0; i < spec.bumpers.length; i++) {'id': 'B$i', 'center': [spec.bumpers[i].x, spec.bumpers[i].y], 'radius': spec.bumpers[i].radius, 'restitution': 0.6}],
      'slings': [for (var i = 0; i < spec.slings.length; i++) {'id': 'S$i', 'a': p(spec.slings[i].a), 'b': p(spec.slings[i].b), 'c': p(spec.slings[i].c), 'kick_side': 'a-b', 'restitution': 0.8}],
      'lanes_sensors': [for (var i = 0; i < spec.lanes.length; i++) {'id': 'L$i', 'center': [spec.lanes[i].x, spec.lanes[i].y], 'half_width': spec.lanes[i].halfWidth, 'group': spec.lanes[i].group}],
      'drop_banks': [for (final d in spec.drops) {'id': d.id, 'targets': [for (final q in d.targets) p(q)], 'angle': d.angle, 'length': d.length}],
      'target_banks': [for (final d in spec.targets) {'id': d.id, 'targets': [for (final q in d.targets) p(q)], 'angle': d.angle, 'length': d.length, 'restitution': 0.45}],
      'spinners': [for (final s in spec.spinners) {'id': s.id, 'a': p(s.a), 'b': p(s.b)}],
      'saucers': [for (final s in spec.saucers) {'id': s.id, 'center': [s.x, s.y], 'eject': [s.ex, s.ey], 'lock': s.lock}],
      'gates': [for (final g in spec.gates) {'id': g.id, 'a': p(g.a), 'b': p(g.b), 'opens_with': g.opensWith}],
      'kickbacks': [for (final k in spec.kickbacks) {'id': k.id, 'at': [k.x, k.y], 'v': [k.vx, k.vy]}],
      'captives': [for (final c in spec.captives) {'id': c.id, 'home': p(c.home), 'dir': [c.dx, c.dy], 'travel': c.travel}],
      'ramps': [
        for (final r in spec.ramps)
          {
            'id': r.id,
            'name': r.name,
            'capture_line': [p(r.a), p(r.b)],
            'capture_dir': [r.dx, r.dy],
            'min_speed': r.minSpeed,
            'ride_speed': 11,
            'path': [for (final q in r.path) p(q)],
            'path_start': p(r.path.first),
            'path_end': p(r.path.last),
            'exit_velocity': [r.vx, r.vy],
          }
      ],
      'plunger_gate': [p(PinballTable.gate[0]), p(PinballTable.gate[1])],
      'fixtures': fixtures,
    };
    final s = jsonEncode(out);
    for (var i = 0; i < s.length; i += 4000) {
      print('MASS|${(i ~/ 4000).toString().padLeft(4, '0')}|${s.substring(i, min(i + 4000, s.length))}');
    }
  });
}
