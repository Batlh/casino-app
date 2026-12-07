/// Ein Preis, der aus dem Greifer fällt: Schwerkraft, Schwung, Drehung, kleiner Aufprall-Hüpfer.
/// Einheiten wie in der Kiste (y nach unten). Wände bei [minX]/[maxX] (z. B. Schachtwand) halten ihn auf.
class FallingPrize {
  FallingPrize({
    required this.kind,
    required this.x,
    required this.y,
    required this.floor,
    required this.minX,
    required this.maxX,
    this.z = 0,
    this.vx = 0,
    this.vz = 0,
    this.spin = 0,
    this.minZ = double.negativeInfinity,
    this.maxZ = double.infinity,
    this.vanish = false,
  });

  final int kind;
  double x;
  double y;
  double z;
  double vx;
  double vz;
  double vy = 0;
  double spin;
  double rotation = 0;
  final double floor;
  final double minX;
  final double maxX;
  final double minZ;
  final double maxZ;

  /// Fällt in den Schacht und verschwindet unten (Gewinn).
  final bool vanish;
  int _bounces = 0;
  bool landed = false;

  static const gravity = 24.0;

  void step(double dt) {
    if (landed) return;
    vy += gravity * dt;
    y += vy * dt;
    x += vx * dt;
    z += vz * dt;
    rotation += spin * dt;
    if (x < minX) {
      x = minX;
      vx = -vx * 0.4;
    } else if (x > maxX) {
      x = maxX;
      vx = -vx * 0.4;
    }
    if (z < minZ) {
      z = minZ;
      vz = -vz * 0.4;
    } else if (z > maxZ) {
      z = maxZ;
      vz = -vz * 0.4;
    }
    if (y >= floor) {
      y = floor;
      if (vanish) {
        landed = true;
      } else if (vy > 2.5 && _bounces < 2) {
        // kleiner Hüpfer, Schwung und Drehung nehmen ab
        vy = -vy * 0.28;
        vx *= 0.5;
        vz *= 0.5;
        spin *= 0.4;
        _bounces++;
      } else {
        vy = 0;
        vx *= 0.8;
        vz *= 0.8;
        // aufrichten, dann liegt er wie die anderen
        rotation *= 0.6;
        if (rotation.abs() < 0.03 && vx.abs() < 0.05 && vz.abs() < 0.05) {
          rotation = 0;
          landed = true;
        }
      }
    }
  }
}
