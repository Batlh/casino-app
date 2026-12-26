import 'dart:ui' show Color;

/// Bauplan eines Flippertisches. Einheiten: Spielfeld 0 bis 9,25 breit, rechts die Abschussbahn bis 9,95,
/// 18 hoch, y zeigt nach unten. Die Abschussbahn mit Feder und Klappe ist bei allen Tischen gleich.

class Pt {
  const Pt(this.x, this.y);
  final double x;
  final double y;
}

/// Bande als Linienzug.
class WallSpec {
  const WallSpec(this.points, {this.bounce = 0.35, this.visible = true});
  final List<Pt> points;
  final double bounce;

  /// Unsichtbare Banden liegen zum Beispiel unter einer gezeichneten Rampe.
  final bool visible;
}

class BumperSpec {
  const BumperSpec(this.x, this.y, {this.radius = 0.5, this.points = 100});
  final double x;
  final double y;
  final double radius;
  final int points;
}

/// Schleuder: Dreieck a, b, c; a nach b ist die federnde Seite.
class SlingSpec {
  const SlingSpec(this.a, this.b, this.c);
  final Pt a;
  final Pt b;
  final Pt c;
}

/// Flipper: dir 1 zeigt nach rechts (linker Flipper), -1 nach links. rest und up sind die Winkel in Ruhe und oben.
class FlipperSpec {
  const FlipperSpec(this.pivot, this.dir, {this.length = 1.75, this.rest = 0.5, this.up = -0.45});
  final Pt pivot;
  final int dir;
  final double length;
  final double rest;
  final double up;
  bool get left => dir > 0;
}

/// Rollover-Gasse: Sensor an einer Stelle. Gassen derselben Gruppe ergeben zusammen einen Bonus.
class LaneSpec {
  const LaneSpec(this.x, this.y, {this.group = 'top', this.points = 50, this.halfWidth = 0.32});
  final double x;
  final double y;
  final String group;
  final int points;
  final double halfWidth;
}

/// Reihe von Fallzielen; jedes Ziel ist eine kurze Bande mit Mitte, Winkel (Richtung der Bande) und Länge.
class DropBankSpec {
  const DropBankSpec(this.id, this.targets, {this.angle = 0, this.length = 0.55, this.points = 200, this.bonus = 2000});
  final String id;
  final List<Pt> targets;
  final double angle;
  final double length;
  final int points;
  final int bonus;
}

/// Stehende Zielscheiben: zählen bei jedem Treffer, alle zusammen geben einen Bonus.
class TargetBankSpec {
  const TargetBankSpec(this.id, this.targets, {this.angle = 0, this.length = 0.5, this.points = 150, this.bonus = 1500});
  final String id;
  final List<Pt> targets;
  final double angle;
  final double length;
  final int points;
  final int bonus;
}

/// Drehklappe: dreht sich, wenn die Kugel die Linie a–b kreuzt, jede Umdrehung zählt.
class SpinnerSpec {
  const SpinnerSpec(this.id, this.a, this.b, {this.points = 25});
  final String id;
  final Pt a;
  final Pt b;
  final int points;
}

/// Kickout-Loch: fängt die Kugel, hält sie kurz und wirft sie in Richtung (ex, ey) wieder aus.
class SaucerSpec {
  const SaucerSpec(this.id, this.x, this.y, this.ex, this.ey, {this.points = 500, this.lock = false, this.wheel = false});
  final String id;
  final double x;
  final double y;
  final double ex;
  final double ey;
  final int points;

  /// Fängt Kugeln für den Multiball.
  final bool lock;

  /// Dreht beim Fangen ein kleines Glücksrad mit Zufallspreis.
  final bool wheel;
}

/// Rückschuss in einer Auslaufbahn: Liegt die Kugel bei (x, y) und ist er scharf, schießt er sie mit (vx, vy)
/// zurück. Danach muss die Zielbank [armBank] wieder ganz getroffen werden.
class KickbackSpec {
  const KickbackSpec(this.id, this.x, this.y, this.vx, this.vy, {required this.armBank, this.points = 500});
  final String id;
  final double x;
  final double y;
  final double vx;
  final double vy;
  final String armBank;
  final int points;
}

/// Tor (Weiche): eine Bande a–b, die aufgeht, wenn die Fallziele [opensWith] abgeräumt sind, und wieder
/// zugeht, wenn eine Kugel im Loch [closesOn] landet oder nach [openSeconds].
class GateSpec {
  const GateSpec(this.id, this.a, this.b, {required this.opensWith, this.closesOn, this.openSeconds = 25, this.points = 1000});
  final String id;
  final Pt a;
  final Pt b;
  final String opensWith;
  final String? closesOn;
  final double openSeconds;
  final int points;
}

/// Gefangene Kugel: liegt bei [home] in einer Gasse und lässt sich um [travel] in Richtung (dx, dy) schieben.
/// Jeder kräftige Stoß zählt, alle [hitsForBonus] Stöße gibt es [bonus].
class CaptiveSpec {
  const CaptiveSpec(this.id, this.home, this.dx, this.dy,
      {this.travel = 0.9, this.points = 750, this.hitsForBonus = 5, this.bonus = 15000, this.name = ''});
  final String id;
  final Pt home;
  final double dx;
  final double dy;
  final double travel;
  final int points;
  final int hitsForBonus;
  final int bonus;
  final String name;
}

/// Rampe: Eingang ist die Linie a–b, die Kugel muss in Richtung (dx, dy) schnell genug sein.
/// Dann fährt sie die Bahn [path] ab (gezeichnet über dem Tisch) und kommt am letzten Punkt mit (vx, vy) heraus.
class RampSpec {
  const RampSpec(
    this.id,
    this.a,
    this.b,
    this.dx,
    this.dy,
    this.path,
    this.vx,
    this.vy, {
    this.points = 1000,
    this.minSpeed = 6,
    this.name = '',
  });
  final String id;
  final Pt a;
  final Pt b;
  final double dx;
  final double dy;
  final List<Pt> path;
  final double vx;
  final double vy;
  final int points;
  final double minSpeed;
  final String name;
}

enum MissionKind { bumper, sling, lanes, drops, targets, spinner, saucer, ramp, anyRamp, lock, captive, gate, kickback }

/// Eine Aufgabe auf der Anzeige, zum Beispiel „Linke Rampe 3 mal“.
class MissionSpec {
  const MissionSpec(this.title, this.kind, this.count, {this.id, this.reward = 10000});
  final String title;
  final MissionKind kind;
  final int count;

  /// Bestimmtes Teil (Rampe, Bank, Loch), sonst zählt jedes dieser Art.
  final String? id;
  final int reward;
}

/// Farben und Bildmotiv eines Tisches.
class TableTheme {
  const TableTheme({
    required this.top,
    required this.mid,
    required this.bottom,
    required this.wall,
    required this.bumper,
    required this.sling,
    required this.flipper,
    required this.accent,
    required this.light,
    required this.ramp,
    required this.dmd,
    required this.art,
  });
  final Color top;
  final Color mid;
  final Color bottom;
  final Color wall;
  final Color bumper;
  final Color sling;
  final Color flipper;
  final Color accent;
  final Color light;
  final Color ramp;

  /// Farbe der Punktanzeige.
  final Color dmd;

  /// Welches Hintergrundbild gemalt wird (neon, space, pirate, haunted, racing, city, lake, jungle, circus).
  final String art;
}

class TableSpec {
  const TableSpec({
    required this.id,
    required this.name,
    required this.blurb,
    required this.theme,
    required this.walls,
    required this.flippers,
    this.bumpers = const [],
    this.slings = const [],
    this.lanes = const [],
    this.drops = const [],
    this.targets = const [],
    this.spinners = const [],
    this.saucers = const [],
    this.ramps = const [],
    this.kickbacks = const [],
    this.gates = const [],
    this.captives = const [],
    this.missions = const [],
    this.locksForMultiball = 3,
    this.jackpot = 25000,
    this.labels = const [],
  });
  final String id;
  final String name;
  final String blurb;
  final TableTheme theme;
  final List<WallSpec> walls;
  final List<FlipperSpec> flippers;
  final List<BumperSpec> bumpers;
  final List<SlingSpec> slings;
  final List<LaneSpec> lanes;
  final List<DropBankSpec> drops;
  final List<TargetBankSpec> targets;
  final List<SpinnerSpec> spinners;
  final List<SaucerSpec> saucers;
  final List<RampSpec> ramps;
  final List<KickbackSpec> kickbacks;
  final List<GateSpec> gates;
  final List<CaptiveSpec> captives;
  final List<MissionSpec> missions;
  final int locksForMultiball;
  final int jackpot;

  /// Beschriftungen auf dem Spielfeld (Text, Mitte, Größe).
  final List<(String, Pt, double)> labels;
}
