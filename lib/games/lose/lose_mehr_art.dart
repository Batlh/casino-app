import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../ui/widgets.dart' show paintSuit;
import '../cards/playing_card.dart';
import '../slots/art_kit.dart';
import 'lose_art.dart';
import 'lose_engine.dart';

part 'lose_block1_art.dart';
part 'lose_block2_art.dart';
part 'lose_block3_art.dart';
part 'lose_block4_art.dart';
part 'lose_block5_art.dart';
part 'lose_block6_art.dart';
part 'lose_block7_art.dart';
part 'lose_block8_art.dart';

const _ink = Color(0xFF241410);
const _brown = Color(0xFF6D4C41);
const _gelb = Color(0xFFFFD54F);
const _blass = Color(0x14241410);
const _farben = [Color(0xFFC62828), Color(0xFF1565C0), Color(0xFF2E7D32), Color(0xFFEF6C00), Color(0xFF6A1B9A), Color(0xFF00838F), Color(0xFF4E342E)];

/// Seitenverhältnis, Rubbelfläche und Zeichnung je Sorte der Blöcke 1 bis 5.
typedef _Bild = ({double hoch, Rect? decke, void Function(_Stift) malen});

final Map<RubbelKind, _Bild> _bilder = {..._bilder1, ..._bilder2, ..._bilder3, ..._bilder4, ..._bilder5, ..._bilder6, ..._bilder7, ..._bilder8};

double? mehrAspect(RubbelKind k) => _bilder[k]?.hoch;
Rect? mehrCover(RubbelKind k) => _bilder[k]?.decke;

/// [phase] zählt bei Losen mit Ablauf (Kettenfall, Wachsendes Feld) die schon gezeigten Schritte.
void paintMehrLos(Canvas canvas, Size size, RubbelLos l, {required bool covered, required void Function(Rect) mark, int phase = 1 << 20}) =>
    _bilder[l.sorte.kind]!.malen(_Stift(canvas, size, l, covered, mark, phase));

/// Zeichenhilfen für ein Los.
class _Stift {
  _Stift(this.canvas, this.size, this.l, this.zu, this.mark, this.phase)
      : w = size.width,
        h = size.height,
        dark = Color(l.sorte.colors[0]),
        amounts = [for (final p in l.sorte.table) p.amount],
        treffer = zu ? const [] : weltTreffer(l),
        ruf = zu ? const {} : l.calls.toSet();
  final Canvas canvas;
  final Size size;
  final RubbelLos l;

  /// Noch nicht aufgedeckt: nichts hervorheben, was das Ergebnis verrät.
  final bool zu;
  final void Function(Rect) mark;
  final int phase;
  final double w, h;
  final Color dark;
  final List<int> amounts;
  final List<int> treffer;
  final Set<int> ruf;

  /// Rechteck in Anteilen der Fläche.
  Rect teil(double x, double y, double b, double t) => Rect.fromLTWH(x * w, y * h, b * w, t * h);
  Rect zelle(Rect r, int n, int m, int i, [double rand = 2]) =>
      Rect.fromLTWH(r.left + (i % n) * r.width / n, r.top + (i ~/ n) * r.height / m, r.width / n, r.height / m).deflate(rand);

  void kopf(Rect r, String t) => losText(canvas, r, t, dark, size: 0.72);
  void text(Rect r, String t, {Color farbe = _ink, double s = 0.5}) => losText(canvas, r, t, farbe, size: s);
  void betrag(Rect r, int v, {double s = 0.5}) => losText(canvas, r, losAmount(v), _brown, size: s);
  void symbol(Rect r, String n) => paintLosSymbol(canvas, r, n);
  void linie(double y) => canvas.drawLine(Offset(8, y), Offset(w - 8, y), strokeOf(const Color(0x33241410), 1));

  void kasten(Rect r, Color c, {Color rand = const Color(0x44241410), double rund = 5}) {
    final rr = RRect.fromRectAndRadius(r, Radius.circular(rund));
    canvas.drawRRect(rr, fillOf(c));
    canvas.drawRRect(rr, strokeOf(rand, 1));
  }

  void kugel(Rect r, String t, {Color farbe = _gelb, Color schrift = _ink}) {
    final o = Rect.fromCircle(center: r.center, radius: r.shortestSide / 2);
    canvas.drawCircle(o.center, o.width / 2, fillOf(farbe));
    canvas.drawCircle(o.center, o.width / 2, strokeOf(const Color(0x55241410), 1));
    losText(canvas, o.deflate(o.width * 0.1), t, schrift, size: 0.62);
  }

  void pfeil(Offset a, Offset b, Color c, double dicke) {
    canvas.drawLine(a, b, strokeOf(c, dicke));
    final r = (b - a).direction;
    for (final d in const [2.6, -2.6]) {
      canvas.drawLine(b, b + Offset.fromDirection(r + d, dicke * 3), strokeOf(c, dicke));
    }
  }

  /// Gewinnliste in einer Zeile, Stufe [hit] hervorgehoben.
  void stufen(Rect r, String Function(int) label, int hit) {
    for (var i = 0; i < amounts.length; i++) {
      final c = zelle(r, amounts.length, 1, i, 1.5);
      kasten(c, !zu && i == hit ? _gelb : _blass, rand: const Color(0x00000000));
      losText(canvas, Rect.fromLTWH(c.left + 3, c.top, c.width - 6, c.height * 0.5), label(i), dark, size: 0.68);
      betrag(Rect.fromLTWH(c.left + 2, c.top + c.height * 0.5, c.width - 4, c.height * 0.48), amounts[i], s: 0.68);
    }
  }

  /// Gewinnliste mit einem Symbol je Stufe.
  void symbolStufen(Rect r, List<String> namen, List<int> hits) {
    for (var i = 0; i < amounts.length; i++) {
      final c = zelle(r, amounts.length, 1, i, 1.5);
      kasten(c, _blass, rand: const Color(0x00000000));
      if (hits.contains(i)) mark(c);
      symbol(Rect.fromLTWH(c.left, c.top, c.width, c.height * 0.66), namen[i]);
      betrag(Rect.fromLTWH(c.left + 1, c.top + c.height * 0.67, c.width - 2, c.height * 0.3), amounts[i], s: 0.75);
    }
  }

  /// Losgewinn am unteren Rand ab Höhe [y] (Anteil).
  void losgewinn(double y, bool gewonnen) {
    final r = Rect.fromLTWH(0, y * h, w, h - y * h).deflate(4);
    if (!zu && gewonnen) mark(r);
    linie(y * h);
    text(Rect.fromLTWH(r.left, r.top, r.width * 0.45, r.height), 'LOSGEWINN', farbe: _brown, s: 0.34);
    text(Rect.fromLTWH(r.left + r.width * 0.45, r.top, r.width * 0.55, r.height), losAmount(l.value));
  }

  void karte(Rect r, PlayingCard k) {
    final c = Rect.fromCenter(center: r.center, width: math.min(r.width, r.height * 0.7), height: math.min(r.height, r.width / 0.7)).deflate(2);
    kasten(c, Colors.white, rand: const Color(0x88241410), rund: c.width * 0.12);
    final farbe = k.isRed ? const Color(0xFFC62828) : _ink;
    final t = switch (k.rank) { 14 => 'A', 13 => 'K', 12 => 'D', 11 => 'B', _ => '${k.rank}' };
    losText(canvas, Rect.fromLTWH(c.left, c.top + c.height * 0.04, c.width, c.height * 0.5), t, farbe, size: 0.7);
    paintSuit(canvas, Rect.fromCenter(center: Offset(c.center.dx, c.top + c.height * 0.74), width: c.width * 0.45, height: c.width * 0.45), k.suit, farbe);
  }
}
