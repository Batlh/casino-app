import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/stil.dart';
import '../../core/theme.dart';
import '../slots/art_kit.dart';

/// Symbole für Rubbellose und Pull-Tabs, alles im Code gezeichnet.
void paintLosSymbol(Canvas canvas, Rect rect, String name) {
  final r = squareIn(rect).deflate(rect.shortestSide * 0.08);
  final c = r.center;
  final w = r.width;
  const ink = Color(0xFF241410);
  switch (name) {
    case 'Kirsche':
      canvas.drawPath(
        Path()
          ..moveTo(c.dx - w * 0.16, c.dy + w * 0.1)
          ..quadraticBezierTo(c.dx - w * 0.05, c.dy - w * 0.3, c.dx + w * 0.12, c.dy - w * 0.38)
          ..moveTo(c.dx + w * 0.18, c.dy + w * 0.12)
          ..quadraticBezierTo(c.dx + w * 0.16, c.dy - w * 0.2, c.dx + w * 0.12, c.dy - w * 0.38),
        strokeOf(const Color(0xFF2E7D32), w * 0.05),
      );
      for (final dx in [-0.18, 0.18]) {
        final o = c.translate(w * dx, w * 0.2);
        canvas.drawCircle(o, w * 0.18, Paint()..shader = const RadialGradient(center: Alignment(-0.4, -0.4), colors: [Color(0xFFFF8A80), Color(0xFFB71C1C)]).createShader(Rect.fromCircle(center: o, radius: w * 0.18)));
        canvas.drawCircle(o, w * 0.18, strokeOf(ink, 1.5));
      }
    case 'Zitrone':
      final o = Rect.fromCenter(center: c, width: w * 0.8, height: w * 0.56);
      shaded(canvas, Path()..addOval(o), const Color(0xFFFFF59D), const Color(0xFFF9A825));
    case 'Glocke':
      final bell = Path()
        ..moveTo(c.dx - w * 0.34, c.dy + w * 0.22)
        ..quadraticBezierTo(c.dx - w * 0.26, c.dy + w * 0.1, c.dx - w * 0.24, c.dy - w * 0.1)
        ..quadraticBezierTo(c.dx - w * 0.22, c.dy - w * 0.38, c.dx, c.dy - w * 0.38)
        ..quadraticBezierTo(c.dx + w * 0.22, c.dy - w * 0.38, c.dx + w * 0.24, c.dy - w * 0.1)
        ..quadraticBezierTo(c.dx + w * 0.26, c.dy + w * 0.1, c.dx + w * 0.34, c.dy + w * 0.22)
        ..close();
      shaded(canvas, bell, const Color(0xFFFFE082), const Color(0xFFB8860B));
      canvas.drawCircle(c.translate(0, w * 0.3), w * 0.07, fillOf(const Color(0xFFB8860B)));
    case 'Hufeisen':
      canvas.drawArc(Rect.fromCenter(center: c.translate(0, -w * 0.04), width: w * 0.62, height: w * 0.7), math.pi * 0.7, math.pi * 1.6, false,
          strokeOf(const Color(0xFF90A4AE), w * 0.14));
      for (var i = 0; i < 6; i++) {
        final a = math.pi * 0.78 + i * math.pi * 1.44 / 5;
        canvas.drawCircle(c.translate(math.cos(a) * w * 0.31, -w * 0.04 + math.sin(a) * w * 0.35), w * 0.02, fillOf(ink));
      }
    case 'Sieben':
      caption(canvas, r, '7', const Color(0xFFD32F2F), size: 0.9, y: 0.5, shadow: const Color(0xFFFFEB3B));
    case 'Krone':
      final crown = Path()
        ..moveTo(c.dx - w * 0.36, c.dy + w * 0.22)
        ..lineTo(c.dx - w * 0.4, c.dy - w * 0.2)
        ..lineTo(c.dx - w * 0.16, c.dy)
        ..lineTo(c.dx, c.dy - w * 0.32)
        ..lineTo(c.dx + w * 0.16, c.dy)
        ..lineTo(c.dx + w * 0.4, c.dy - w * 0.2)
        ..lineTo(c.dx + w * 0.36, c.dy + w * 0.22)
        ..close();
      shaded(canvas, crown, const Color(0xFFFFE082), const Color(0xFFB8860B));
      canvas.drawRect(Rect.fromLTRB(c.dx - w * 0.36, c.dy + w * 0.14, c.dx + w * 0.36, c.dy + w * 0.26), fillOf(const Color(0xFFC62828)));
    case 'Diamant':
      gem(canvas, r, const Color(0xFFE1F5FE), const Color(0xFF0288D1), sides: 8);
    case 'Goldbarren':
      final bar = Path()
        ..moveTo(c.dx - w * 0.28, c.dy - w * 0.14)
        ..lineTo(c.dx + w * 0.28, c.dy - w * 0.14)
        ..lineTo(c.dx + w * 0.42, c.dy + w * 0.18)
        ..lineTo(c.dx - w * 0.42, c.dy + w * 0.18)
        ..close();
      shaded(canvas, bar, const Color(0xFFFFF176), const Color(0xFFB8860B));
      sparkle(canvas, c.translate(-w * 0.12, -w * 0.04), w * 0.08);
    case 'Kohle':
      shaded(canvas, polygon(c, w * 0.32, 7, squash: 0.8), const Color(0xFF616161), const Color(0xFF111111));
    case 'Stein':
      shaded(canvas, polygon(c, w * 0.34, 9, squash: 0.7, rotation: 0.3), const Color(0xFFBDBDBD), const Color(0xFF616161));
    case 'Spitzhacke':
      canvas.drawLine(c.translate(-w * 0.26, w * 0.34), c.translate(w * 0.14, -w * 0.18), strokeOf(const Color(0xFF8D6E63), w * 0.07));
      canvas.drawArc(Rect.fromCenter(center: c.translate(w * 0.16, -w * 0.2), width: w * 0.7, height: w * 0.36), math.pi * 1.05, math.pi * 0.9, false,
          strokeOf(const Color(0xFF90A4AE), w * 0.08));
    case 'Laterne':
      final body = RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: w * 0.42, height: w * 0.56), Radius.circular(w * 0.06));
      canvas.drawRRect(body, fillOf(const Color(0xFF5D4037)));
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: w * 0.3, height: w * 0.4), Radius.circular(w * 0.04)), fillOf(const Color(0xFFFFE082)));
      canvas.drawArc(Rect.fromCenter(center: c.translate(0, -w * 0.3), width: w * 0.3, height: w * 0.22), math.pi, math.pi, false, strokeOf(ink, 2));
    case 'Stern':
      final star = Path();
      for (var i = 0; i < 10; i++) {
        final a = -math.pi / 2 + i * math.pi / 5;
        final rr = i.isEven ? w * 0.42 : w * 0.18;
        final pt = c.translate(math.cos(a) * rr, math.sin(a) * rr + w * 0.03);
        i == 0 ? star.moveTo(pt.dx, pt.dy) : star.lineTo(pt.dx, pt.dy);
      }
      shaded(canvas, star..close(), const Color(0xFFFFF176), const Color(0xFFF9A825));
    case 'Mond':
      final moon = Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: c, radius: w * 0.34)),
        Path()..addOval(Rect.fromCircle(center: c.translate(w * 0.16, -w * 0.1), radius: w * 0.3)),
      );
      shaded(canvas, moon, const Color(0xFFE3F2FD), const Color(0xFF90A4AE));
    case 'Wolke':
      final cloud = Path()
        ..addOval(Rect.fromCircle(center: c.translate(-w * 0.18, w * 0.06), radius: w * 0.17))
        ..addOval(Rect.fromCircle(center: c.translate(w * 0.02, -w * 0.06), radius: w * 0.22))
        ..addOval(Rect.fromCircle(center: c.translate(w * 0.22, w * 0.07), radius: w * 0.16))
        ..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(c.dx - w * 0.3, c.dy + w * 0.02, c.dx + w * 0.34, c.dy + w * 0.23), Radius.circular(w * 0.1)));
      canvas.drawPath(cloud, fillOf(const Color(0xFFB0BEC5)));
      canvas.drawPath(cloud.shift(Offset(-w * 0.02, -w * 0.02)), fillOf(const Color(0xFFF5F5F5)));
    case 'Ring':
      canvas.drawCircle(c.translate(0, w * 0.06), w * 0.26, strokeOf(const Color(0xFFFFB300), w * 0.09));
      canvas.drawCircle(c.translate(0, w * 0.06), w * 0.26, strokeOf(const Color(0x66241410), 1));
      gem(canvas, Rect.fromCenter(center: c.translate(0, -w * 0.24), width: w * 0.26, height: w * 0.26), const Color(0xFFFCE4EC), const Color(0xFFD81B60), sides: 6);
    case 'Kristall':
      gem(canvas, r, const Color(0xFFFFF3E0), const Color(0xFFFF8F00), sides: 6, squash: 1.25);
      sparkle(canvas, c.translate(-w * 0.12, -w * 0.12), w * 0.08);
    case 'Fels':
      shaded(canvas, polygon(c.translate(0, w * 0.05), w * 0.36, 8, squash: 0.72, rotation: 0.2), const Color(0xFF9E9E9E), const Color(0xFF424242));
    case 'Herz':
      final herz = Path()
        ..moveTo(c.dx, c.dy + w * 0.36)
        ..cubicTo(c.dx - w * 0.62, c.dy - w * 0.06, c.dx - w * 0.28, c.dy - w * 0.48, c.dx, c.dy - w * 0.16)
        ..cubicTo(c.dx + w * 0.28, c.dy - w * 0.48, c.dx + w * 0.62, c.dy - w * 0.06, c.dx, c.dy + w * 0.36)
        ..close();
      shaded(canvas, herz, const Color(0xFFFF8A80), const Color(0xFFC2185B));
    case 'Klee':
      canvas.drawLine(c, c.translate(w * 0.12, w * 0.4), strokeOf(const Color(0xFF2E7D32), w * 0.06));
      for (final o in const [Offset(-0.17, -0.17), Offset(0.17, -0.17), Offset(-0.17, 0.13), Offset(0.17, 0.13)]) {
        final b = Path()..addOval(Rect.fromCircle(center: c + o * w, radius: w * 0.18));
        shaded(canvas, b, const Color(0xFF81C784), const Color(0xFF1B5E20), width: 1.2);
      }
    case 'Sonne':
      for (var i = 0; i < 8; i++) {
        final d = Offset(math.cos(i * math.pi / 4), math.sin(i * math.pi / 4));
        canvas.drawLine(c + d * w * 0.3, c + d * w * 0.44, strokeOf(const Color(0xFFF57C00), w * 0.07));
      }
      shaded(canvas, Path()..addOval(Rect.fromCircle(center: c, radius: w * 0.25)), const Color(0xFFFFF176), const Color(0xFFFB8C00));
    case 'Fisch':
      final fisch = Path()
        ..moveTo(c.dx + w * 0.4, c.dy)
        ..quadraticBezierTo(c.dx + w * 0.1, c.dy - w * 0.36, c.dx - w * 0.2, c.dy)
        ..lineTo(c.dx - w * 0.42, c.dy - w * 0.22)
        ..lineTo(c.dx - w * 0.42, c.dy + w * 0.22)
        ..lineTo(c.dx - w * 0.2, c.dy)
        ..quadraticBezierTo(c.dx + w * 0.1, c.dy + w * 0.36, c.dx + w * 0.4, c.dy)
        ..close();
      shaded(canvas, fisch, const Color(0xFF80DEEA), const Color(0xFF00838F));
      canvas.drawCircle(c.translate(w * 0.24, -w * 0.05), w * 0.035, fillOf(ink));
    case 'Pilz':
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c.translate(0, w * 0.18), width: w * 0.24, height: w * 0.4), Radius.circular(w * 0.08)), fillOf(const Color(0xFFEFEBE9)));
      final hut = Path()
        ..addArc(Rect.fromCenter(center: c.translate(0, w * 0.06), width: w * 0.8, height: w * 0.8), math.pi, math.pi)
        ..close();
      shaded(canvas, hut, const Color(0xFFEF5350), const Color(0xFFB71C1C));
      for (final o in const [Offset(-0.2, -0.08), Offset(0.02, -0.2), Offset(0.22, -0.06)]) {
        canvas.drawCircle(c + o * w, w * 0.06, fillOf(Colors.white));
      }
    case 'Anker':
      final p = strokeOf(const Color(0xFF37474F), w * 0.08);
      canvas.drawCircle(c.translate(0, -w * 0.31), w * 0.08, p);
      canvas.drawLine(c.translate(0, -w * 0.22), c.translate(0, w * 0.36), p);
      canvas.drawLine(c.translate(-w * 0.18, -w * 0.1), c.translate(w * 0.18, -w * 0.1), p);
      canvas.drawArc(Rect.fromCenter(center: c.translate(0, w * 0.04), width: w * 0.68, height: w * 0.64), math.pi * 0.08, math.pi * 0.84, false, p);
    case 'Pokal':
      for (final d in [-1.0, 1.0]) {
        canvas.drawArc(Rect.fromCenter(center: c.translate(d * w * 0.24, -w * 0.16), width: w * 0.26, height: w * 0.3), d < 0 ? math.pi * 0.5 : -math.pi * 0.5, math.pi, false,
            strokeOf(const Color(0xFFB8860B), w * 0.05));
      }
      final kelch = Path()
        ..moveTo(c.dx - w * 0.26, c.dy - w * 0.38)
        ..lineTo(c.dx + w * 0.26, c.dy - w * 0.38)
        ..quadraticBezierTo(c.dx + w * 0.24, c.dy + w * 0.08, c.dx + w * 0.05, c.dy + w * 0.12)
        ..lineTo(c.dx + w * 0.05, c.dy + w * 0.24)
        ..lineTo(c.dx + w * 0.22, c.dy + w * 0.38)
        ..lineTo(c.dx - w * 0.22, c.dy + w * 0.38)
        ..lineTo(c.dx - w * 0.05, c.dy + w * 0.24)
        ..lineTo(c.dx - w * 0.05, c.dy + w * 0.12)
        ..quadraticBezierTo(c.dx - w * 0.24, c.dy + w * 0.08, c.dx - w * 0.26, c.dy - w * 0.38)
        ..close();
      shaded(canvas, kelch, const Color(0xFFFFF176), const Color(0xFFB8860B));
    case 'Ballon':
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy + w * 0.24)
          ..quadraticBezierTo(c.dx + w * 0.1, c.dy + w * 0.34, c.dx - w * 0.02, c.dy + w * 0.46),
        strokeOf(ink, 1.5),
      );
      shaded(canvas, Path()..addOval(Rect.fromCenter(center: c.translate(0, -w * 0.12), width: w * 0.62, height: w * 0.72)), const Color(0xFFF06292), const Color(0xFFAD1457));
    case 'Schlüssel':
      final m = strokeOf(const Color(0xFFB8860B), w * 0.09);
      canvas.drawCircle(c.translate(-w * 0.24, 0), w * 0.15, m);
      canvas.drawLine(c.translate(-w * 0.09, 0), c.translate(w * 0.4, 0), m);
      canvas.drawLine(c.translate(w * 0.24, 0), c.translate(w * 0.24, w * 0.16), m);
      canvas.drawLine(c.translate(w * 0.37, 0), c.translate(w * 0.37, w * 0.2), m);
    case 'Geist':
      // Schlichtes Bettlaken-Gespenst
      final laken = Path()
        ..moveTo(c.dx - w * 0.3, c.dy + w * 0.36)
        ..quadraticBezierTo(c.dx - w * 0.34, c.dy - w * 0.4, c.dx, c.dy - w * 0.4)
        ..quadraticBezierTo(c.dx + w * 0.34, c.dy - w * 0.4, c.dx + w * 0.3, c.dy + w * 0.36)
        ..quadraticBezierTo(c.dx + w * 0.15, c.dy + w * 0.2, c.dx, c.dy + w * 0.36)
        ..quadraticBezierTo(c.dx - w * 0.15, c.dy + w * 0.2, c.dx - w * 0.3, c.dy + w * 0.36)
        ..close();
      shaded(canvas, laken, Colors.white, const Color(0xFFB0BEC5));
      canvas.drawOval(Rect.fromCenter(center: c.translate(-w * 0.1, -w * 0.1), width: w * 0.08, height: w * 0.13), fillOf(ink));
      canvas.drawOval(Rect.fromCenter(center: c.translate(w * 0.1, -w * 0.1), width: w * 0.08, height: w * 0.13), fillOf(ink));
      canvas.drawOval(Rect.fromCenter(center: c.translate(0, w * 0.08), width: w * 0.1, height: w * 0.12), fillOf(ink));
    case 'Rad':
      for (var i = 0; i < 6; i++) {
        final t = Path()
          ..moveTo(c.dx, c.dy)
          ..arcTo(Rect.fromCircle(center: c, radius: w * 0.4), i * math.pi / 3, math.pi / 3, false)
          ..close();
        canvas.drawPath(t, fillOf(const [Color(0xFFE53935), Color(0xFFFDD835), Color(0xFF1E88E5)][i % 3]));
      }
      canvas.drawCircle(c, w * 0.4, strokeOf(ink, 2));
      canvas.drawCircle(c, w * 0.09, fillOf(Colors.white));
    case 'Stiefel':
      final stiefel = Path()
        ..moveTo(c.dx - w * 0.22, c.dy - w * 0.38)
        ..lineTo(c.dx + w * 0.08, c.dy - w * 0.38)
        ..lineTo(c.dx + w * 0.08, c.dy + w * 0.08)
        ..quadraticBezierTo(c.dx + w * 0.38, c.dy + w * 0.1, c.dx + w * 0.36, c.dy + w * 0.32)
        ..lineTo(c.dx - w * 0.22, c.dy + w * 0.32)
        ..close();
      shaded(canvas, stiefel, const Color(0xFF8D6E63), const Color(0xFF3E2723));
      canvas.drawLine(c.translate(-w * 0.24, w * 0.35), c.translate(w * 0.37, w * 0.35), strokeOf(ink, w * 0.06));
      canvas.drawLine(c.translate(-w * 0.22, -w * 0.28), c.translate(w * 0.08, -w * 0.28), strokeOf(const Color(0xFFBCAAA4), w * 0.05));
    case 'Papier':
      final blatt = Path()
        ..moveTo(c.dx - w * 0.26, c.dy - w * 0.36)
        ..lineTo(c.dx + w * 0.12, c.dy - w * 0.36)
        ..lineTo(c.dx + w * 0.28, c.dy - w * 0.2)
        ..lineTo(c.dx + w * 0.28, c.dy + w * 0.36)
        ..lineTo(c.dx - w * 0.26, c.dy + w * 0.36)
        ..close();
      shaded(canvas, blatt, Colors.white, const Color(0xFFCFD8DC));
      for (var i = 0; i < 4; i++) {
        canvas.drawLine(c.translate(-w * 0.17, -w * 0.12 + i * w * 0.12), c.translate(w * 0.18, -w * 0.12 + i * w * 0.12), strokeOf(const Color(0xFF90A4AE), w * 0.03));
      }
    case 'Schere':
      final klinge = strokeOf(const Color(0xFF90A4AE), w * 0.09);
      canvas.drawLine(c.translate(-w * 0.1, w * 0.12), c.translate(w * 0.2, -w * 0.38), klinge);
      canvas.drawLine(c.translate(w * 0.1, w * 0.12), c.translate(-w * 0.2, -w * 0.38), klinge);
      canvas.drawCircle(c.translate(-w * 0.17, w * 0.25), w * 0.12, strokeOf(const Color(0xFFC62828), w * 0.07));
      canvas.drawCircle(c.translate(w * 0.17, w * 0.25), w * 0.12, strokeOf(const Color(0xFFC62828), w * 0.07));
      canvas.drawCircle(c.translate(0, -w * 0.04), w * 0.035, fillOf(ink));
    case 'Pferd':
      // Pferdekopf von der Seite, wie eine Springerfigur
      final kopf = Path()
        ..moveTo(c.dx - w * 0.26, c.dy + w * 0.4)
        ..quadraticBezierTo(c.dx - w * 0.32, c.dy - w * 0.12, c.dx - w * 0.02, c.dy - w * 0.28)
        ..lineTo(c.dx + w * 0.02, c.dy - w * 0.42)
        ..lineTo(c.dx + w * 0.1, c.dy - w * 0.28)
        ..quadraticBezierTo(c.dx + w * 0.2, c.dy - w * 0.22, c.dx + w * 0.4, c.dy + w * 0.06)
        ..quadraticBezierTo(c.dx + w * 0.36, c.dy + w * 0.2, c.dx + w * 0.24, c.dy + w * 0.16)
        ..quadraticBezierTo(c.dx + w * 0.12, c.dy + w * 0.06, c.dx + w * 0.06, c.dy + w * 0.08)
        ..quadraticBezierTo(c.dx + w * 0.06, c.dy + w * 0.24, c.dx + w * 0.18, c.dy + w * 0.4)
        ..close();
      shaded(canvas, kopf, const Color(0xFFBCAAA4), const Color(0xFF4E342E), width: 1.2);
      canvas.drawCircle(c.translate(w * 0.11, -w * 0.12), w * 0.035, fillOf(ink));
    case 'N':
    case 'O':
    case 'S':
    case 'W':
      final rot = {'N': -math.pi / 2, 'O': 0.0, 'S': math.pi / 2, 'W': math.pi}[name]!;
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(rot);
      final arrow = Path()
        ..moveTo(-w * 0.34, -w * 0.09)
        ..lineTo(w * 0.06, -w * 0.09)
        ..lineTo(w * 0.06, -w * 0.24)
        ..lineTo(w * 0.38, 0)
        ..lineTo(w * 0.06, w * 0.24)
        ..lineTo(w * 0.06, w * 0.09)
        ..lineTo(-w * 0.34, w * 0.09)
        ..close();
      shaded(canvas, arrow, const Color(0xFFFFE0B2), const Color(0xFFE65100));
      canvas.restore();
  }
}

/// Würfel mit [n] Augen.
void paintWuerfel(Canvas canvas, Rect rect, int n, {int? stil}) {
  final (_, farbe, auge) = wuerfelStile[stil ?? wuerfelStil.value];
  final r = squareIn(rect).deflate(rect.shortestSide * 0.1);
  canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(r.width * 0.18)), fillOf(farbe));
  canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(r.width * 0.18)), strokeOf(const Color(0xFF241410), 1.5));
  final s = r.width * 0.26;
  final pips = <Offset>[
    if (n.isOdd) Offset.zero,
    if (n >= 2) ...[Offset(-s, -s), Offset(s, s)],
    if (n >= 4) ...[Offset(s, -s), Offset(-s, s)],
    if (n == 6) ...[Offset(-s, 0), Offset(s, 0)],
  ];
  for (final o in pips) {
    canvas.drawCircle(r.center + o, r.width * 0.09, fillOf(auge));
  }
}

/// Betrag als kurzer Text: 25.000 → „25.000“, 1.000.000 → „1 Mio.“, 1.200.000 bleibt ausgeschrieben
String losAmount(int v) => v >= 1000000 && v % 1000000 == 0 ? '${v ~/ 1000000} Mio.' : _dots(v);

String _dots(int v) {
  final s = '$v';
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}

/// Text mittig in ein Rechteck, in der App-Schrift.
void losText(Canvas canvas, Rect rect, String text, Color color, {double size = 0.3, FontWeight weight = FontWeight.w800}) {
  TextPainter make(double fs) => TextPainter(
        text: TextSpan(text: text, style: TextStyle(fontFamily: bodyFont, color: color, fontSize: fs, fontWeight: weight)),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
  var tp = make(rect.height * size);
  // Zu breit: kleiner schreiben statt abschneiden
  if (tp.width > rect.width && tp.width > 0) tp = make(rect.height * size * rect.width / tp.width * 0.97);
  tp.paint(canvas, Offset(rect.center.dx - tp.width / 2, rect.center.dy - tp.height / 2));
}
