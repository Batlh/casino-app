import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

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
    this.network,
    this.ersatz,
  });

  final String title;
  final GameGuide guide;
  final VoidCallback? network;

  /// Steht statt des Spiels da, z. B. der Warteraum im Netz.
  final Widget? ersatz;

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
        network: network,
        child: ersatz ?? LayoutBuilder(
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

/// Text mittig um [c] malen, in der App-Schrift. [breite]: wird bei Bedarf kleiner.
void malText(Canvas canvas, Offset c, String text, double size, Color color, {double? breite, bool zier = false, double winkel = 0}) {
  TextPainter make(double fs) => TextPainter(
        text: TextSpan(text: text, style: TextStyle(fontFamily: zier ? displayFont : bodyFont, fontSize: fs, color: color, fontWeight: zier ? FontWeight.w400 : FontWeight.w700)),
        textDirection: TextDirection.ltr,
      )..layout();
  var tp = make(size);
  if (breite != null && tp.width > breite) tp = make(size * breite / tp.width);
  canvas.save();
  canvas.translate(c.dx, c.dy);
  if (winkel != 0) canvas.rotate(winkel);
  tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
  canvas.restore();
}

/// Seite ohne Scrollen für Spiele mit Wischen, Ziehen oder Tasten: Das Feld bekommt allen freien Platz.
/// Auf breiten, niedrigen Bildschirmen steht die Bedienung rechts daneben.
class SpielSeite extends StatefulWidget {
  const SpielSeite({
    super.key,
    required this.title,
    required this.guide,
    required this.field,
    this.controls = const [],
    this.panel,
    this.info = '',
    this.message = '',
    this.big = false,
    this.background,
    this.actions = const [],
    this.onKey,
    this.network,
    this.ersatz,
  });

  final String title;
  final GameGuide guide;

  /// Steht statt des Spiels da, z. B. der Warteraum im Netz.
  final Widget? ersatz;

  /// Spielfeld für den größten verfügbaren Platz.
  final Widget Function(BuildContext context, Size platz) field;
  final List<Widget> controls;

  /// Zusätzliche Bedienung zwischen Feld und Knöpfen, z. B. ein Tastenfeld.
  final Widget? panel;
  final String info;
  final String message;
  final bool big;
  final Decoration? background;
  final List<Widget> actions;
  final VoidCallback? network;

  /// Tastendruck; true, wenn er verarbeitet wurde.
  final bool Function(KeyEvent e)? onKey;

  @override
  State<SpielSeite> createState() => _SpielSeiteState();
}

class _SpielSeiteState extends State<SpielSeite> {
  @override
  Widget build(BuildContext context) {
    final w = widget;
    Widget field() => LayoutBuilder(builder: (c, b) => Center(child: w.field(c, Size(math.max(40, b.maxWidth - 12), math.max(40, b.maxHeight - 8)))));
    final info = w.info.isEmpty
        ? const SizedBox(height: 4)
        : Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(w.info, textAlign: TextAlign.center, style: tischText(context, 16))),
          );
    final knoepfe = Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: w.controls);
    return Focus(
      // Im Warteraum gehört die Tastatur dem Namensfeld
      autofocus: w.ersatz == null,
      canRequestFocus: w.ersatz == null,
      onKeyEvent: (_, e) => (w.onKey?.call(e) ?? false) ? KeyEventResult.handled : KeyEventResult.ignored,
      child: GameFrame(
        title: w.title,
        guide: w.guide,
        background: w.background,
        actions: w.actions,
        network: w.network,
        child: w.ersatz ?? LayoutBuilder(builder: (context, box) {
          if (box.maxWidth > box.maxHeight * 1.25) {
            final seite = math.min(330.0, box.maxWidth * 0.42);
            return Row(children: [
              Expanded(child: field()),
              SizedBox(
                width: seite,
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(8),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      info,
                      ResultBanner(text: w.message, highlight: w.big, maxLines: 3),
                      const SizedBox(height: 6),
                      if (w.panel != null) ...[w.panel!, const SizedBox(height: 8)],
                      knoepfe,
                    ]),
                  ),
                ),
              ),
            ]);
          }
          return Column(children: [
            info,
            Expanded(child: field()),
            ResultBanner(text: w.message, highlight: w.big, maxLines: 2),
            if (w.panel != null) Padding(padding: const EdgeInsets.fromLTRB(6, 2, 6, 6), child: w.panel),
            Padding(padding: const EdgeInsets.fromLTRB(6, 2, 6, 10), child: knoepfe),
          ]);
        }),
      ),
    );
  }
}

/// Bestwerte und Prämien für Spiele ohne Einsatz.
mixin PraemienSpiel<T extends StatefulWidget> on State<T> {
  AppScope get app => AppScope.of(context);
  String msg = '';
  bool big = false;

  int bestwert(String id) => (app.settings.loadGame('best.$id')?['wert'] as num?)?.toInt() ?? 0;

  /// Merkt sich [wert], wenn er besser ist. true bei neuem Bestwert.
  bool merkeBest(String id, int wert, {bool kleinerIstBesser = false}) {
    final alt = bestwert(id);
    if (alt != 0 && (kleinerIstBesser ? wert >= alt : wert <= alt)) return false;
    app.settings.saveGame('best.$id', {'wert': wert});
    return true;
  }

  void praemie(int coins, String text) {
    if (coins > 0) app.wallet.credit(coins);
    app.sfx.play(coins > 0 ? Sound.win : Sound.lose);
    setState(() {
      big = coins > 0;
      msg = coins > 0 ? '$text +${formatCoins(coins)} Münzen' : text;
    });
  }
}

/// Bildtakt für Geschicklichkeitsspiele: läuft nur, solange [laeuft] wahr ist, und meldet die Zeit seit dem letzten Bild.
mixin Spieltakt<T extends StatefulWidget> on State<T> {
  Ticker? _takt;
  Duration _vorher = Duration.zero;
  bool _an = false;

  bool get laeuft => _an;

  /// Ein Schritt mit [dt] Sekunden (höchstens 1/30, damit nichts durch Wände springt).
  void schritt(double dt);

  void takt(bool an) {
    _takt ??= Ticker((t) {
      final dt = math.min(1 / 30, (t - _vorher).inMicroseconds / 1e6);
      _vorher = t;
      if (dt > 0 && _an && mounted) setState(() => schritt(dt));
      if (!_an) _takt?.stop();
    });
    _an = an;
    if (an && !_takt!.isActive) {
      _vorher = Duration.zero;
      _takt!.start();
    } else if (!an && _takt!.isActive) {
      _takt!.stop();
    }
  }

  @override
  void dispose() {
    _takt?.dispose();
    super.dispose();
  }
}
