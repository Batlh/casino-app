// Art-only, opt-in adapter for the exact exported Neonstadt R17A+O4 table.
// The Forge2D model, fixture ordering and rules are deliberately untouched.
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:forge2d/forge2d.dart' show CircleShape, PolygonShape;

import 'pinball_table.dart';

const rasterAssetRoot = 'assets/pinball/neonstadt_r17a/';
const _px = 200.0;

class RasterDraw {
  const RasterDraw(this.id, this.rect, this.z, {this.pivot, this.rotation = 0});
  final String id;
  final Rect rect;
  final int z;
  final Offset? pivot;
  final double rotation;
}

class _Layer {
  const _Layer(this.meta, this.image);
  final Map<String, dynamic> meta;
  final ui.Image image;
  Offset get origin => _offset(meta['origin_px_2x']);
  Offset get localPivot => _offset(meta['pivot_local_px_2x']);
  double get referenceAngle => (meta['reference_angle_rad'] as num).toDouble();
  Rect get rect => Rect.fromLTWH(
        origin.dx / _px,
        origin.dy / _px,
        image.width / _px,
        image.height / _px,
      );
}

Offset _offset(dynamic v) =>
    Offset((v[0] as num).toDouble(), (v[1] as num).toDouble());
List<dynamic> _rows(Map<String, dynamic> m, String key) =>
    m[key] as List<dynamic>;
bool _near(double a, num b) => (a - b).abs() < 1e-6;
bool _point(Pt p, dynamic v) =>
    _near(p.x * _px, v[0] as num) && _near(p.y * _px, v[1] as num);
bool _path(List<Pt> pts, dynamic raw) {
  final list = raw as List<dynamic>;
  return list.length == pts.length &&
      List.generate(
        list.length,
        (i) => _point(pts[i], list[i]),
      ).every((v) => v);
}

/// Own this bundle for one visible table; dispose after leaving the table.
/// A malformed/stale table cannot use this artwork. TablePainter falls back
/// to the unchanged vector renderer instead of silently shifting geometry.
class NeonstadtRasterArt {
  NeonstadtRasterArt._(this._contract, this._layers);
  final Map<String, dynamic> _contract;
  final Map<String, _Layer> _layers;
  bool _disposed = false;
  final Expando<bool> _matches = Expando<bool>();

  static Future<NeonstadtRasterArt> load({
    AssetBundle? bundle,
    String prefix = rasterAssetRoot,
  }) async {
    final b = bundle ?? rootBundle;
    final m = jsonDecode(
      await b.loadString('${prefix}manifest.json', cache: false),
    ) as Map<String, dynamic>;
    final c = jsonDecode(
      await b.loadString('${prefix}rendercontract.json', cache: false),
    ) as Map<String, dynamic>;
    final artSource = m['source_sha256'] as Map<String, dynamic>;
    if (m['revision'] != 'Cortana R02 - R17A+O4' ||
        c['revision'] != 'Arbeitsbasis R17A+O4' ||
        c['source_sha256'] != artSource['Arbeitsbasis_R17A_O4_Mass.json'] ||
        c['anchor_source_sha256'] !=
            artSource['Massvorlage_Anker_und_Ebenen.json'] ||
        m['canvas_px_2x'][0] != 1990 ||
        m['canvas_px_2x'][1] != 3600 ||
        c['px_per_we'] != 200 ||
        c['canvas_px'][0] != 1990 ||
        c['canvas_px'][1] != 3600 ||
        c['status'] != 'render_contract_only_no_engine_change') {
      throw const FormatException('Unrecognized R17A+O4 render contract');
    }
    final layers = <String, _Layer>{};
    try {
      final rows = _rows(m, 'layers');
      for (final raw in rows) {
        final row = raw as Map<String, dynamic>;
        final id = row['id'] as String;
        final name = row['file'] as String;
        if (layers.containsKey(id) ||
            !RegExp(r'^assets/[A-Za-z0-9_]+[.]png$').hasMatch(name)) {
          throw FormatException('Duplicate ID or invalid path: $id');
        }
        final data = await b.load('$prefix$name');
        final codec = await ui.instantiateImageCodec(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
        late ui.Image img;
        try {
          img = (await codec.getNextFrame()).image;
        } finally {
          codec.dispose();
        }
        if (img.width != row['size_px_2x'][0] ||
            img.height != row['size_px_2x'][1]) {
          img.dispose();
          throw FormatException('Unexpected PNG dimensions: $id');
        }
        layers[id] = _Layer(row, img);
      }
      final required = <String>{
        'playfield_under_ball_2x',
        'ball',
        'O4_roof',
        'backglass_dmd_cutout_2x',
        'flipper_FL',
        'flipper_FR',
        'plunger_rest',
        'plunger_pulled',
        for (final g in [
          'pfeil_links',
          'pfeil_links_innen',
          'pfeil_rechts',
          'pfeil_rechts_innen',
          'kern',
          'umlauf_links',
          'umlauf_rechts',
        ]) ...['insert_${g}_off', 'insert_${g}_on'],
        for (final i in [1, 2, 3]) ...['G${i}_off', 'G${i}_on'],
        for (final i in [0, 1, 2]) ...['B${i}_off', 'B${i}_on'],
        for (final i in [0, 1]) ...['S${i}_rest', 'S${i}_kick'],
        for (final s in ['links', 'rechts'])
          for (final i in [0, 1, 2]) ...[
            'umlauf_${s}_${i}_up',
            'umlauf_${s}_${i}_down',
          ],
        for (final r in ['links', 'links_innen', 'rechts_innen', 'rechts'])
          'rampe_${r}_overlay',
      };
      if (layers.length != required.length ||
          !required.every(layers.containsKey)) {
        throw const FormatException('Missing/unknown raster layer');
      }
      return NeonstadtRasterArt._(c, layers);
    } catch (e) {
      for (final v in layers.values) {
        v.image.dispose();
      }
      rethrow;
    }
  }

  int get decodedBytes =>
      _layers.values.fold(0, (n, l) => n + l.image.width * l.image.height * 4);
  int get layerCount => _layers.length;
  bool matches(PinballTable t) {
    if (_disposed) return false;
    return _matches[t] ??= _geometryMatches(t);
  }

  bool _geometryMatches(PinballTable t) {
    final c = _contract;
    final sp = t.spec;
    if (sp.id != 'neonstadt_v10' ||
        PinballTable.width != 9.95 ||
        PinballTable.height != 18 ||
        !_near(
          PinballTable.ballRadius * 400,
          c['ball']['diameter_px'] as num,
        ) ||
        t.dropBanks.isNotEmpty ||
        t.spinners.isNotEmpty ||
        t.kickbacks.isNotEmpty ||
        t.gates.isNotEmpty ||
        t.captives.isNotEmpty) return false;
    final walls = _rows(c, 'walls');
    if (t.walls.length != walls.length) return false;
    for (var i = 0; i < walls.length; i++) {
      final w = t.walls[i], row = walls[i];
      if (row['id'] != 'W$i' ||
          row['visible'] != w.visible ||
          !_path(w.points, row['path_px'])) return false;
    }
    final flips = _rows(c, 'flippers');
    if (t.flippers.length != flips.length) return false;
    for (var i = 0; i < flips.length; i++) {
      final f = t.flippers[i].spec, row = flips[i];
      if (row['id'] != (f.left ? 'FL' : 'FR') ||
          row['direction'] != f.dir ||
          !_point(f.pivot, row['pivot_px']) ||
          !_near(f.length * _px, row['length_px'] as num) ||
          !_near(f.rest * f.dir, row['rest_rad'] as num)) return false;
      // Stable v0.10.0 omits the physical heel circle. The R17A sprite
      // must not masquerade as measured geometry without that fixture.
      final fixtures = t.flippers[i].body.fixtures;
      if (fixtures.length != 2 ||
          fixtures[0].shape is! PolygonShape ||
          fixtures[1].shape is! CircleShape) return false;
      final heel = fixtures[1].shape as CircleShape;
      if (!_near(heel.radius * _px, row['heel_radius_px'] as num) ||
          heel.position.length > 1e-8 ||
          !_near(fixtures[1].friction, 0.3) ||
          !_near(fixtures[1].restitution, 0.1) ||
          !_near(fixtures[1].density, 3.0)) return false;
    }
    final bumps = _rows(c, 'bumpers');
    if (t.bumpers.length != bumps.length) return false;
    for (var i = 0; i < bumps.length; i++) {
      final x = t.bumpers[i], row = bumps[i];
      if (!_point(Pt(x.x, x.y), row['center_px']) ||
          !_near(x.spec.radius * 400, row['diameter_px'] as num)) return false;
    }
    final slings = _rows(c, 'slings');
    if (t.slings.length != slings.length) return false;
    for (var i = 0; i < slings.length; i++) {
      final x = t.slings[i], row = slings[i];
      if (!_path([x.a, x.b, x.c], row['vertices_px'])) return false;
    }
    final lanes = _rows(c, 'lane_sensors');
    if (t.lanes.length != lanes.length) return false;
    for (var i = 0; i < lanes.length; i++) {
      final x = t.lanes[i].spec, row = lanes[i];
      if (!_point(Pt(x.x, x.y), row['center_px']) ||
          !_near(x.halfWidth * _px, row['half_width_px'] as num)) return false;
    }
    final banks = _rows(c, 'target_banks');
    if (t.targetBanks.length != banks.length) return false;
    for (var i = 0; i < banks.length; i++) {
      final x = t.targetBanks[i].spec, row = banks[i];
      if (x.id != row['id'] ||
          !_path(x.targets, row['centers_px']) ||
          !_near(x.angle, row['angle_rad'] as num) ||
          !_near(x.length * _px, row['length_px'] as num)) return false;
    }
    final ramps = _rows(c, 'ramps');
    if (t.ramps.length != ramps.length) return false;
    for (var i = 0; i < ramps.length; i++) {
      final x = t.ramps[i].spec, row = ramps[i];
      if (x.id != row['id'] ||
          !_path(x.path, row['path_px']) ||
          !_path([x.a, x.b], row['capture_line_px'])) return false;
    }
    final saucers = _rows(c, 'saucers');
    if (t.saucers.length != saucers.length) return false;
    for (var i = 0; i < saucers.length; i++) {
      final x = t.saucers[i].spec, row = saucers[i];
      if (x.id != row['id'] ||
          !_point(Pt(x.x, x.y), row['center_px']) ||
          x.wheel) return false;
    }
    return true;
  }

  /// Layer positions in world units. The baked off lamps are not drawn again.
  /// Target "up/down" file labels here mean bright/dim; standing targets stay put.
  /// Ground ball before ramps, raised balls after them, using the existing
  /// Engine's raised flag. The legacy Engine does not supply continuous Z.
  List<RasterDraw> plan(PinballTable t, double time, bool idle) {
    if (!matches(t)) throw StateError('Art not bound to this table');
    final out = <RasterDraw>[];
    void add(String id, int z) => out.add(RasterDraw(id, _layers[id]!.rect, z));
    add('playfield_under_ball_2x', 0);
    final m = t.mission;
    final blink = (time * 3).floor().isEven;
    for (final r in t.ramps) {
      final wanted = (m != null &&
              ((m.kind == MissionKind.ramp && m.id == r.spec.id) ||
                  m.kind == MissionKind.anyRamp)) ||
          t.multiball;
      if ((wanted || idle) && blink) add('insert_pfeil_${r.spec.id}_on', 12);
    }
    if (m != null &&
        (m.kind == MissionKind.saucer || m.kind == MissionKind.lock) &&
        blink) add('insert_kern_on', 12);
    for (final bank in t.targetBanks) {
      if (m != null &&
          m.kind == MissionKind.targets &&
          (m.id == null || m.id == bank.spec.id) &&
          blink) add('insert_${bank.spec.id}_on', 12);
    }
    for (var i = 0; i < t.lanes.length; i++) {
      final l = t.lanes[i];
      if (l.lit ||
          l.flash > 0.5 ||
          (idle && (time * 4).floor() % t.lanes.length == i))
        add('G${i + 1}_on', 12);
    }
    for (final bank in t.targetBanks) {
      for (var i = 0; i < bank.targets.length; i++) {
        final target = bank.targets[i];
        add(
          '${bank.spec.id}_${i}_${target.lit || target.flash > 0.5 ? 'up' : 'down'}',
          30,
        );
      }
    }
    for (var i = 0; i < t.slings.length; i++)
      add('S${i}_${t.slings[i].glow > 0.35 ? 'kick' : 'rest'}', 31);
    for (var i = 0; i < t.bumpers.length; i++) {
      final b = t.bumpers[i];
      final pulse = idle ? 0.5 + 0.5 * math.sin(time * 2 + b.x) : b.glow;
      add('B${i}_${pulse > 0.35 ? 'on' : 'off'}', 32);
    }
    add(t.charge >= 0.5 ? 'plunger_pulled' : 'plunger_rest', 34);
    for (final f in t.flippers) {
      final id = f.spec.left ? 'flipper_FL' : 'flipper_FR';
      final l = _layers[id]!, p = l.localPivot / _px;
      out.add(
        RasterDraw(
          id,
          Rect.fromLTWH(
            -p.dx,
            -p.dy,
            l.image.width / _px,
            l.image.height / _px,
          ),
          35,
          pivot: Offset(f.spec.pivot.x, f.spec.pivot.y),
          rotation: f.angle - l.referenceAngle,
        ),
      );
    }
    void balls(bool raised) {
      for (final b in t.balls) {
        if (b.raised != raised) continue;
        final p = b.pos;
        out.add(
          RasterDraw(
            'ball',
            Rect.fromCenter(
              center: Offset(p.x, p.y),
              width: 0.44,
              height: 0.44,
            ),
            raised ? 51 : 40,
          ),
        );
      }
    }

    balls(false);
    for (var i = 0; i < t.ramps.length; i++)
      add('rampe_${t.ramps[i].spec.id}_overlay', 45 + i);
    add('O4_roof', 50);
    balls(true);
    return List.unmodifiable(out);
  }

  void _draw(Canvas canvas, RasterDraw op) {
    final img = _layers[op.id]!.image;
    canvas.save();
    if (op.pivot != null) {
      canvas.translate(op.pivot!.dx, op.pivot!.dy);
      canvas.rotate(op.rotation);
    }
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      op.rect,
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.restore();
  }

  void paintWorld(Canvas canvas, PinballTable table, double time, bool idle) {
    final ops = plan(table, time, idle);
    _draw(canvas, ops.first);
    // Dynamically closed launcher gate is not part of baked wall art.
    if (table.gateClosed) {
      final a = PinballTable.gate[0], b = PinballTable.gate[1];
      canvas.drawLine(
        Offset(a.x, a.y),
        Offset(b.x, b.y),
        Paint()
          ..color = table.spec.theme.wall
          ..strokeWidth = 0.09
          ..strokeCap = StrokeCap.round,
      );
    }
    // Read-only state accent for the one lock/kickout. Hardware shape is baked.
    for (final sc in table.saucers) {
      final c = Offset(sc.spec.x, sc.spec.y);
      for (var k = 0; k < 8; k++) {
        final angle = k * math.pi / 4 + time * (sc.held != null ? 6 : 1.2);
        final on = sc.held != null || (k + (time * 6).floor()) % 4 == 0;
        canvas.drawCircle(
          c + Offset(math.cos(angle), math.sin(angle)) * 0.48,
          0.06,
          Paint()
            ..color = table.spec.theme.accent.withValues(alpha: on ? 1 : 0.25),
        );
      }
    }
    for (final op in ops.skip(1)) {
      _draw(canvas, op);
    }
  }

  /// Standalone backglass compositor. The caller supplies the real DmdPainter.
  /// Fit the board without stretching; draw DMD inside the proposed cutout.
  /// This cutout is a visual proposal, not a new game rule.
  void paintBackglass(
    Canvas canvas,
    Size available,
    void Function(Canvas, Size) dmd,
  ) {
    if (_disposed) throw StateError('Disposed artwork');
    if (available.isEmpty) return;
    const w = 1990.0, h = 800.0;
    final zoom = math.min(available.width / w, available.height / h);
    final p = (Offset(available.width, available.height) -
            Offset(w * zoom, h * zoom)) /
        2;
    final win = _contract['proposed_backglass']['dmd_window_px'];
    final rect = Rect.fromLTWH(
      (win[0] as num).toDouble(),
      (win[1] as num).toDouble(),
      (win[2] as num).toDouble(),
      (win[3] as num).toDouble(),
    );
    canvas.save();
    canvas.translate(p.dx, p.dy);
    canvas.scale(zoom);
    canvas.save();
    canvas.clipRect(rect);
    canvas.translate(rect.left, rect.top);
    dmd(canvas, rect.size);
    canvas.restore();
    final img = _layers['backglass_dmd_cutout_2x']!.image;
    canvas.drawImageRect(
      img,
      const Rect.fromLTWH(0, 0, w, h),
      const Rect.fromLTWH(0, 0, w, h),
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.restore();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final l in _layers.values) {
      l.image.dispose();
    }
  }
}
