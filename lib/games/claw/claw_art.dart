import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../slots/art_kit.dart';
import 'claw_engine.dart';

/// Preis [kind] mit Mitte [c]; [s] Pixel je Einheit. [scale] verkleinert (Tiefe), [dim] dunkelt ab (0 … 1),
/// [rotation] dreht um die Mitte (fallende Preise).
void paintClawPrize(Canvas canvas, Offset c, double s, int kind, {double scale = 1, double dim = 0, double rotation = 0}) {
  canvas.save();
  canvas.translate(c.dx, c.dy);
  if (rotation != 0) canvas.rotate(rotation);
  if (scale != 1) canvas.scale(scale);
  final r = prizeKinds[kind].width * s / 2;
  if (dim > 0) {
    canvas.saveLayer(Rect.fromCircle(center: Offset.zero, radius: r * 2.2), Paint());
  }
  _prize(canvas, Offset.zero, r, kind);
  if (dim > 0) {
    canvas.drawRect(Rect.fromCircle(center: Offset.zero, radius: r * 2.2), Paint()
      ..color = Color.fromRGBO(10, 4, 20, dim.clamp(0, 0.8))
      ..blendMode = BlendMode.srcATop);
    canvas.restore();
  }
  canvas.restore();
}

void _prize(Canvas canvas, Offset c, double r, int kind) {
  switch (kind) {
    case 0: // Entchen
      shaded(canvas, Path()..addOval(Rect.fromCenter(center: c.translate(0, r * 0.15), width: r * 1.9, height: r * 1.3)), const Color(0xFFFFF59D), const Color(0xFFF9A825));
      shaded(canvas, Path()..addOval(Rect.fromCircle(center: c.translate(r * 0.45, -r * 0.55), radius: r * 0.5)), const Color(0xFFFFF59D), const Color(0xFFF9A825));
      canvas.drawPath(
          Path()
            ..moveTo(c.dx + r * 0.85, c.dy - r * 0.6)
            ..lineTo(c.dx + r * 1.25, c.dy - r * 0.45)
            ..lineTo(c.dx + r * 0.85, c.dy - r * 0.35)
            ..close(),
          fillOf(const Color(0xFFFF7043)));
      canvas.drawCircle(c.translate(r * 0.55, -r * 0.65), r * 0.08, fillOf(Colors.black));
    case 1: // Bärchen
      for (final dx in [-0.55, 0.55]) {
        canvas.drawCircle(c.translate(dx * r, -r * 0.75), r * 0.28, fillOf(const Color(0xFF8D6E63)));
      }
      shaded(canvas, Path()..addOval(Rect.fromCircle(center: c.translate(0, -r * 0.3), radius: r * 0.6)), const Color(0xFFBCAAA4), const Color(0xFF6D4C41));
      shaded(canvas, Path()..addOval(Rect.fromCenter(center: c.translate(0, r * 0.5), width: r * 1.5, height: r * 1.0)), const Color(0xFFBCAAA4), const Color(0xFF6D4C41));
      for (final dx in [-0.2, 0.2]) {
        canvas.drawCircle(c.translate(dx * r, -r * 0.4), r * 0.07, fillOf(Colors.black));
      }
      canvas.drawCircle(c.translate(0, -r * 0.18), r * 0.1, fillOf(const Color(0xFF3E2723)));
    case 2: // Häschen
      for (final dx in [-0.25, 0.25]) {
        shaded(canvas, Path()..addOval(Rect.fromCenter(center: c.translate(dx * r, -r * 1.05), width: r * 0.35, height: r * 0.9)), const Color(0xFFFCE4EC), const Color(0xFFF48FB1), width: 1);
      }
      shaded(canvas, Path()..addOval(Rect.fromCircle(center: c.translate(0, -r * 0.35), radius: r * 0.5)), const Color(0xFFFCE4EC), const Color(0xFFF48FB1));
      shaded(canvas, Path()..addOval(Rect.fromCenter(center: c.translate(0, r * 0.45), width: r * 1.4, height: r * 1.0)), const Color(0xFFFCE4EC), const Color(0xFFF48FB1));
      for (final dx in [-0.18, 0.18]) {
        canvas.drawCircle(c.translate(dx * r, -r * 0.42), r * 0.07, fillOf(Colors.black));
      }
    case 3: // Stern
      shaded(canvas, starPath(c, r * 1.05), const Color(0xFFFFF176), const Color(0xFFF9A825));
      for (final dx in [-0.2, 0.2]) {
        canvas.drawCircle(c.translate(dx * r, -r * 0.05), r * 0.08, fillOf(Colors.black));
      }
    default: // Krone
      final crown = Path()
        ..moveTo(c.dx - r, c.dy + r * 0.5)
        ..lineTo(c.dx - r, c.dy - r * 0.5)
        ..lineTo(c.dx - r * 0.5, c.dy)
        ..lineTo(c.dx, c.dy - r * 0.75)
        ..lineTo(c.dx + r * 0.5, c.dy)
        ..lineTo(c.dx + r, c.dy - r * 0.5)
        ..lineTo(c.dx + r, c.dy + r * 0.5)
        ..close();
      glow(canvas, c, r * 1.4, const Color(0x66FFD54F));
      shaded(canvas, crown, const Color(0xFFFFF59D), const Color(0xFFB8860B));
      canvas.drawCircle(c.translate(0, r * 0.15), r * 0.15, fillOf(const Color(0xFFE53935)));
  }
}

/// Greifer: Laufkatze oben bei [top], Kopf bei [head], [open] 1 offen … 0 zu; [scale] für Tiefe.
void paintClawHead(Canvas canvas, Offset top, Offset head, double open, double s, {double scale = 1}) {
  canvas.drawLine(top, head, Paint()
    ..color = const Color(0xFFCFD8DC)
    ..strokeWidth = 2);
  canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: top, width: 0.8 * s * scale, height: 0.35 * s), const Radius.circular(4)), Paint()..color = const Color(0xFFFFC107));
  canvas.drawCircle(head, 0.22 * s * scale, Paint()..color = const Color(0xFFB0BEC5));
  final arm = Paint()
    ..color = const Color(0xFFECEFF1)
    ..strokeWidth = 0.1 * s * scale
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;
  for (final side in [-1.0, 0.0, 1.0]) {
    final spread = (0.15 + 0.4 * open) * side;
    final elbow = head + Offset(spread * s * 1.2 * scale, 0.45 * s * scale);
    final tip = head + Offset(spread * s * 0.6 * scale, 0.9 * s * scale);
    canvas.drawPath(Path()
      ..moveTo(head.dx, head.dy)
      ..lineTo(elbow.dx, elbow.dy)
      ..lineTo(tip.dx, tip.dy), arm);
  }
}

/// Zielhilfe: gestrichelte Fall-Linie unter dem Greifer und Ring um den Preis, den er gerade erwischen würde.
/// Farbe nach Treffgenauigkeit [quality]: grün sehr gut, gelb mittel, rot knapp.
void paintAimHelp(Canvas canvas, Offset from, double floorY, Offset? target, double targetRadius, double quality) {
  final line = Paint()
    ..color = const Color(0xAAFFFFFF)
    ..strokeWidth = 2;
  for (var y = from.dy; y < floorY; y += 12) {
    canvas.drawLine(Offset(from.dx, y), Offset(from.dx, math.min(floorY, y + 6)), line);
  }
  if (target == null) return;
  final color = aimColor(quality);
  canvas.drawCircle(target, targetRadius, Paint()
    ..color = color.withValues(alpha: 0.22));
  canvas.drawCircle(target, targetRadius, Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..color = color);
}

Color aimColor(double quality) => quality >= 0.8
    ? const Color(0xFF69F0AE)
    : quality >= 0.4
        ? const Color(0xFFFFEB3B)
        : const Color(0xFFFF5252);

/// Kurzer Text zur Zielhilfe.
String aimLabel(double? quality) => quality == null
    ? 'Zielhilfe: kein Preis unter dem Greifer'
    : quality >= 0.8
        ? 'Zielhilfe: genau drüber'
        : quality >= 0.4
            ? 'Zielhilfe: etwas daneben'
            : 'Zielhilfe: nur am Rand';
