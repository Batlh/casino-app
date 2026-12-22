import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/scope.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../core/wallet.dart';
import '../../ui/guide.dart';
import '../../ui/widgets.dart';

export '../../core/scope.dart';
export '../../core/sfx.dart';
export '../../core/theme.dart';
export '../../ui/guide.dart';
export '../../ui/widgets.dart';

/// Seite für einfache Spieltische: Mitte mit dem Spiel, darunter Meldung und Bedienung. Passt es nicht, wird gescrollt.
class TischSeite extends StatelessWidget {
  const TischSeite({
    super.key,
    required this.title,
    required this.guide,
    required this.table,
    required this.controls,
    this.message = '',
    this.big = false,
    this.background,
    this.actions = const [],
    this.minStake = Wallet.minBet,
  });

  final String title;
  final GameGuide guide;

  /// Das Spielfeld, aufgebaut nach dem verfügbaren Platz.
  final Widget Function(BuildContext context, BoxConstraints box) table;
  final List<Widget> controls;
  final String message;
  final bool big;
  final Decoration? background;
  final List<Widget> actions;
  final int minStake;

  @override
  Widget build(BuildContext context) => GameFrame(
        title: title,
        guide: guide,
        background: background,
        actions: actions,
        minStake: minStake,
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 900), child: table(context, box))),
                    const SizedBox(height: 6),
                    ResultBanner(text: message, highlight: big, maxLines: 2),
                    const SizedBox(height: 6),
                    Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: controls),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

/// Einsatz, Meldung und Abrechnung für Spiele gegen die Bank.
mixin BankSpiel<T extends StatefulWidget> on State<T> {
  int? get startwert => null;
  late final math.Random rng = startwert == null ? math.Random.secure() : math.Random(startwert);
  int bet = 50;
  String msg = '';
  bool big = false;

  AppScope get app => AppScope.of(context);
  late final Wallet wallet = AppScope.of(context).wallet;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    wallet;
  }

  bool setze(int amount) {
    if (wallet.spend(amount)) return true;
    setState(() => msg = 'Nicht genug Münzen');
    return false;
  }

  /// Zahlt [credit] aus (Einsatz inbegriffen) und meldet das Ergebnis im Vergleich zum gesetzten Betrag [staked].
  void abrechnen(int credit, int staked, String text) {
    if (credit > 0) wallet.credit(credit);
    final d = credit - staked;
    app.sfx.play(d >= staked * 8 && d > 0 ? Sound.bigWin : d > 0 ? Sound.win : d == 0 ? Sound.chip : Sound.lose);
    setState(() {
      big = d > 0;
      msg = '$text${d > 0 ? ' +${formatCoins(d)}' : d == 0 ? ' Einsatz zurück' : ' −${formatCoins(-d)}'}';
    });
    wallet.refillIfBroke();
    if (!wallet.canAfford(bet)) bet = Wallet.minBet;
  }

  Widget einsatzWahl({bool enabled = true}) => BetPicker(value: bet, enabled: enabled, onChanged: (v) => setState(() => bet = v));
}

/// Beschrifteter Kartenplatz.
Widget kartenPlatz(BuildContext context, String label, List<Widget> cards) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, textAlign: TextAlign.center, style: tischText(context, 16)),
        const SizedBox(height: 4),
        Row(mainAxisSize: MainAxisSize.min, children: [
          for (final c in cards) Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: c),
        ]),
      ],
    );

TextStyle tischText(BuildContext context, double size, {FontWeight weight = FontWeight.w700}) =>
    TextStyle(color: const Color(0xFFFFF3D6), fontSize: size, fontWeight: weight);

/// Gemalte Fläche aus einer Funktion.
class ArtPaint extends CustomPainter {
  const ArtPaint(this.draw, {super.repaint});
  final void Function(Canvas canvas, Size size) draw;

  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size);

  @override
  bool shouldRepaint(ArtPaint old) => true;
}

/// Zielgröße, die ins Rechteck passt: Breite [w], höchstens [h] hoch bei Seitenverhältnis [aspect] (Breite/Höhe).
Size passend(double w, double h, double aspect) => w / aspect <= h ? Size(w, w / aspect) : Size(h * aspect, h);
