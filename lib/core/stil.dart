import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Aussehen, das überall gilt und von gemalten Karten und Würfeln direkt gelesen wird. Gesetzt aus den Einstellungen.

/// Vierfarbenblatt: Karo blau, Kreuz grün, damit sich alle vier Farben unterscheiden.
final vierfarben = ValueNotifier<bool>(false);

/// Farbhilfe: jede Spielfarbe trägt zusätzlich ein Zeichen (Dreieck, Kreis, Quadrat, Raute, Stern, Kreuz).
final farbzeichen = ValueNotifier<bool>(false);

/// Malt das Zeichen der Farbe Nummer [i] um [o], weiß mit dunklem Rand. Ohne Farbhilfe passiert nichts.
void malFarbzeichen(Canvas c, Offset o, double r, int i) {
  if (!farbzeichen.value) return;
  Path eck(int n, double start, [double innen = 1]) {
    final p = Path();
    final k = innen == 1 ? n : n * 2;
    for (var j = 0; j < k; j++) {
      final a = start + j * 2 * math.pi / k, q = j.isOdd && innen != 1 ? r * innen : r;
      final x = o.dx + math.cos(a) * q, y = o.dy + math.sin(a) * q;
      j == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
    }
    return p..close();
  }

  final p = switch (i % 6) {
    0 => eck(3, -math.pi / 2),
    1 => Path()..addOval(Rect.fromCircle(center: o, radius: r * 0.82)),
    2 => Path()..addRect(Rect.fromCircle(center: o, radius: r * 0.76)),
    3 => (Path()
      ..moveTo(o.dx, o.dy - r)
      ..lineTo(o.dx + r * 0.68, o.dy)
      ..lineTo(o.dx, o.dy + r)
      ..lineTo(o.dx - r * 0.68, o.dy)
      ..close()),
    4 => eck(5, -math.pi / 2, 0.42),
    _ => (Path()
      ..addPolygon([
        for (final (x, y) in const [(-1, -3), (1, -3), (1, -1), (3, -1), (3, 1), (1, 1), (1, 3), (-1, 3), (-1, 1), (-3, 1), (-3, -1), (-1, -1)]) o + Offset(x * r * 0.3, y * r * 0.3),
      ], true)),
  };
  c.drawPath(p, Paint()..color = Colors.white);
  c.drawPath(p, Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = math.max(0.8, r * 0.2)
    ..color = const Color(0xFF1A0E08));
}

/// Zeichen als eigenes Element, z. B. auf farbigen Flächen. Ohne Farbhilfe leer.
class Farbzeichen extends StatelessWidget {
  const Farbzeichen(this.i, {super.key, required this.size});
  final int i;
  final double size;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: farbzeichen,
        builder: (_, an, __) => an ? SizedBox.square(dimension: size, child: CustomPaint(painter: _ZeichenPainter(i))) : const SizedBox.shrink(),
      );
}

class _ZeichenPainter extends CustomPainter {
  const _ZeichenPainter(this.i);
  final int i;
  @override
  void paint(Canvas canvas, Size size) => malFarbzeichen(canvas, size.center(Offset.zero), size.shortestSide * 0.44, i);
  @override
  bool shouldRepaint(_ZeichenPainter old) => old.i != i;
}

/// Gewählter Würfelstil, Index in [wuerfelStile].
final wuerfelStil = ValueNotifier<int>(0);

/// Name, Würfelfarbe, Augenfarbe.
const wuerfelStile = [
  ('Elfenbein', Color(0xFFFFFFFF), Color(0xFF241410)),
  ('Kirschrot', Color(0xFFC62828), Color(0xFFFFFFFF)),
  ('Nachtblau', Color(0xFF1A237E), Color(0xFFFFD54F)),
  ('Jade', Color(0xFF2E7D5B), Color(0xFFFFF8E7)),
  ('Gold', Color(0xFFFFC107), Color(0xFF3A2116)),
];

/// Tischfarben: Name, Filz, Rand. Der erste folgt dem hellen oder dunklen Design.
const tischFarben = [
  ('Wie die App', Color(0x00000000), Color(0x00000000)),
  ('Königsblau', Color(0xFF1F4E9A), Color(0xFF0B1F45)),
  ('Weinrot', Color(0xFF7A1F33), Color(0xFF330A14)),
  ('Violett', Color(0xFF5A2E8C), Color(0xFF22103A)),
  ('Anthrazit', Color(0xFF455A64), Color(0xFF1A2327)),
  ('Kupfer', Color(0xFF9A5A2E), Color(0xFF3F2210)),
];

/// Kartenrücken: die ersten drei sind von Anfang an da.
const kartenRuecken = ['70er', 'Klassisch', 'Neon', 'Katzenpfoten', 'Sternenhimmel', 'Wellen', 'Herzen', 'Konfetti'];
