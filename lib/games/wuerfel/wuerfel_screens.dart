import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../cards/card_widgets.dart' show showChoiceSheet;
import '../../ui/net_replay_mixin.dart';
import '../extra/kit.dart';
import '../extra/netz.dart';
import '../lose/lose_art.dart' show paintWuerfel;
import 'wuerfel_engine.dart';
import 'wuerfel_partien.dart';

/// Ein Würfel zum Antippen. Bei neuem [wurf] dreht er sich kurz.
class WuerfelBild extends StatelessWidget {
  const WuerfelBild(this.n, {super.key, this.size = 60, this.fest = false, this.wurf = 0, this.onTap});

  /// 0 zeigt einen leeren Würfel.
  final int n;
  final double size;
  final bool fest;
  final int wurf;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: TweenAnimationBuilder<double>(
          key: ValueKey(wurf),
          tween: Tween(begin: wurf == 0 ? 1 : 0, end: 1),
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic,
          builder: (_, t, __) => Transform.rotate(
            angle: (1 - t) * 5,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(size * 0.2),
                border: Border.all(color: fest ? const Color(0xFFFFC95C) : Colors.transparent, width: 3),
              ),
              child: CustomPaint(painter: ArtPaint((c, s) => paintWuerfel(c, Offset.zero & s, n == 0 ? 0 : (t < 0.75 ? (n + (t * 12).floor()) % 6 + 1 : n)))),
            ),
          ),
        ),
      );
}

const _tresen = BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5A3420), Color(0xFF2A160E)]));

/// Schild mit Name und Stand.
Widget _schild(String name, String stand, bool dran, {bool raus = false}) => Opacity(
      opacity: raus ? 0.45 : 1,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: dran ? const Color(0xFFFFC95C) : const Color(0xCC2A160E), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFF8A5A2B), width: 1.5)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(name, style: TextStyle(color: dran ? const Color(0xFF2A160E) : const Color(0xFFFFE9A8), fontWeight: FontWeight.w800)),
          Text(stand, style: TextStyle(color: dran ? const Color(0xFF2A160E) : Colors.white, fontSize: 13)),
        ]),
      ),
    );

/// Gemeinsames der Würfeltische: Gegnerzahl, Start, Meldungen, Knöpfe.
mixin _Runde<T extends StatefulWidget> on State<T>, PraemienSpiel<T>, NetReplayScreen<T>, NetzTisch<T> {
  int gegner = 2;
  final rng = math.Random();

  @override
  WuerfelPartie get spiel;
  @override
  int get replaySeats => 4;
  @override
  List<String> get replayBotNames => const ['Rosi', 'Klaus', 'Bärbel'];

  /// Neue Partie gegen Computer.
  void baueAllein();

  String get meldung => spiel.meldung.map((s) => satz(s.p, s.du, s.er)).join('. ');

  @override
  void initState() {
    super.initState();
    baueAllein();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) lauf();
    });
  }

  @override
  void allein() {
    setState(() {
      baueAllein();
      fertig = false;
      big = false;
      msg = '';
    });
    lauf();
  }

  Future<void> frageGegner() async {
    final i = await showChoiceSheet(context, title: 'Wie viele Gegner?', options: const ['Ein Gegner', 'Zwei Gegner', 'Drei Gegner']);
    if (i == null || !mounted) return;
    gegner = i + 1;
    allein();
  }

  List<Widget> knoepfe(List<Widget> imSpiel) => [
        if (spiel.vorbei) ...rundenKnoepfe('Nochmal', allein) else ...imSpiel,
        if (!replayActive) ActionButton(label: 'Gegner: $gegner', onPressed: frageGegner),
      ];
}

// ================================================================ Zehntausend

class ZehntausendScreen extends StatefulWidget {
  const ZehntausendScreen({super.key});
  @override
  State<ZehntausendScreen> createState() => _ZehntausendState();
}

class _ZehntausendState extends State<ZehntausendScreen> with PraemienSpiel, NetReplayScreen, NetzTisch, _Runde {
  late Zehntausend _g;
  final Set<int> _wahl = {};

  @override
  Zehntausend get spiel => _g;
  @override
  String get replayGame => 'zehntausend';
  @override
  String get replayTitle => 'Zehntausend';
  @override
  void baueAllein() => baue(math.Random(rng.nextInt(1 << 31)), gegner + 1, const {});
  @override
  void baue(math.Random rng, int spieler, Map<String, Object?> optionen) {
    _g = Zehntausend(spieler, rng);
    _wahl.clear();
  }

  @override
  void vorZug() => _wahl.clear();

  @override
  void ende() => praemie(_g.sieger == ich ? 100 * (_g.spieler - 1) + 50 : 0, _g.sieger == ich ? 'Du hast die 10.000!' : '${name(_g.sieger)} hat die 10.000 zuerst');

  @override
  Widget build(BuildContext context) {
    final g = _g;
    final zeig = dran ? _wahl : g.wahl;
    final p = zeig.isEmpty ? 0 : g.punkte(zeig);
    return TischSeite(
      ersatz: replayScreen(),
      network: replayActive ? null : replayOpenPanel,
      actions: replayActions(context),
      title: 'Zehntausend',
      background: _tresen,
      guide: const GameGuide('Zehntausend', [
        GuideSection('Ziel', 'Wer zuerst 10.000 Punkte hat, gewinnt. Wirf mit sechs Würfeln und lege nach jedem Wurf mindestens einen heraus, der zählt. Dann sicherst du deine Punkte oder würfelst mit dem Rest weiter.'),
        GuideSection('Was zählt', 'Eine 1 zählt 100, eine 5 zählt 50. Drei Gleiche: Augenzahl mal 100, drei Einsen 1.000. Jeder weitere gleiche verdoppelt. Straße 1 bis 6: 1.500. Drei Paare: 1.000.'),
        GuideSection('Risiko', 'Zählt in einem Wurf gar nichts, sind alle Punkte dieses Zugs weg. Sichern darfst du ab 350. Hast du alle sechs herausgelegt, geht es mit sechs neuen Würfeln weiter.'),
        GuideSection('Münzen', 'Ein Sieg bringt 150, 250 oder 350 Münzen, je nach Zahl der Gegner.'),
      ]),
      message: msg.isNotEmpty ? msg : [if (g.meldung.isNotEmpty) meldung, if (dran) g.geworfen ? 'Tippe an, was zählen soll' : 'Du bist dran: würfeln'].join('. '),
      big: big,
      table: (context, box) {
        final d = math.min(78.0, math.min((box.maxWidth - 60) / 3, box.maxHeight * 0.17));
        return Column(mainAxisSize: MainAxisSize.min, children: [
          Wrap(spacing: 8, runSpacing: 6, alignment: WrapAlignment.center, children: [for (var i = 0; i < g.spieler; i++) _schild(name(i), formatCoins(g.stand[i]), i == g.dran && !g.vorbei)]),
          const SizedBox(height: 14),
          SizedBox(
            width: d * 3 + 40,
            child: Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
              for (var i = 0; i < 6; i++)
                Opacity(
                  opacity: g.weg.contains(i) ? 0.35 : 1,
                  child: WuerfelBild(g.w[i], size: d, fest: zeig.contains(i), wurf: g.weg.contains(i) ? 0 : g.wurf, onTap: !dran || !g.geworfen || g.weg.contains(i) ? null : () => setState(() {
                        if (!_wahl.remove(i)) _wahl.add(i);
                        app.sfx.play(Sound.tick);
                      })),
                ),
            ]),
          ),
          const SizedBox(height: 10),
          Text('In diesem Zug: ${formatCoins(g.offen)}${zeig.isEmpty ? '' : p > 0 ? ' + ${formatCoins(p)}' : ' (Auswahl zählt nicht)'}', style: tischText(context, 18)),
        ]);
      },
      controls: knoepfe([
        ActionButton(primary: true, label: g.geworfen && dran ? 'Rauslegen und weiter' : 'Würfeln', onPressed: dran && (!g.geworfen || p > 0) ? () => ziehe(['w', _wahl.toList()]) : null),
        ActionButton(label: 'Sichern', onPressed: dran && g.geworfen && p > 0 && g.offen + p >= Zehntausend.mindest ? () => ziehe(['s', _wahl.toList()]) : null),
      ]),
    );
  }
}

// ================================================================ Mäxchen

class MaexchenScreen extends StatefulWidget {
  const MaexchenScreen({super.key});
  @override
  State<MaexchenScreen> createState() => _MaexchenState();
}

class _MaexchenState extends State<MaexchenScreen> with PraemienSpiel, NetReplayScreen, NetzTisch, _Runde {
  late Maexchen _g;
  int? _meine;

  @override
  Maexchen get spiel => _g;
  @override
  String get replayGame => 'maexchen';
  @override
  String get replayTitle => 'Mäxchen';
  @override
  int get pause => _g.aufgedeckt ? 2300 : 1100;
  @override
  void baueAllein() {
    _g = Maexchen(gegner + 1, math.Random(rng.nextInt(1 << 31)), solo: true);
    _meine = null;
  }

  @override
  void baue(math.Random rng, int spieler, Map<String, Object?> optionen) {
    _g = Maexchen(spieler, rng);
    _meine = null;
  }

  @override
  void vorZug() => _meine = null;

  @override
  void ende() {
    final s = _g.sieger;
    praemie(s == ich ? 75 * _g.spieler : 0, s == ich ? 'Du bist als Letzter übrig!' : s < 0 ? '$meldung. Du bist raus' : '${name(s)} ist als Letzter übrig');
  }

  @override
  Widget build(BuildContext context) {
    final g = _g, ab = g.angesagt + 1;
    final wahl = _meine ?? (g.geworfen ? math.max(maexchenRang(g.wahr), ab) : ab);
    final sicht = g.aufgedeckt || (g.geworfen && dran);
    final d = 84.0;
    return TischSeite(
      ersatz: replayScreen(),
      network: replayActive ? null : replayOpenPanel,
      actions: replayActions(context),
      title: 'Mäxchen',
      background: _tresen,
      guide: const GameGuide('Mäxchen', [
        GuideSection('So geht es', 'Zwei Würfel unter dem Becher. Wer dran ist, schaut allein nach und sagt einen Wert an, der höher ist als der vorige. Er darf lügen. Der Nächste glaubt es und würfelt selbst, oder er zweifelt und deckt auf.'),
        GuideSection('Rangfolge', 'Die höhere Zahl steht vorn: 3 und 1 ist 31, das ist der kleinste Wurf. Dann 32, 41 und so weiter bis 65, danach die Pasche von 1 bis 6. Am höchsten ist das Mäxchen: 2 und 1.'),
        GuideSection('Leben', 'Jeder hat drei Leben. Stimmte die Ansage (oder lag mehr darunter), verliert der Zweifler eins, sonst der Ansager. Beim Mäxchen: Wer es glaubt, verliert ein Leben. Wer zu Unrecht zweifelt, verliert zwei.'),
        GuideSection('Münzen', 'Bleibst du als Letzter übrig, gibt es 150, 225 oder 300 Münzen. Der Klassiker aus der Kneipe, hier ganz ohne Bier.'),
      ]),
      message: msg.isNotEmpty
          ? msg
          : dran && g.geworfen
              ? 'Du hast ${maexchenName(g.wahr)}. Was sagst du an?'
              : [meldung, if (dran) g.angesagt >= 0 ? 'Glaubst du das?' : 'Du bist dran: würfeln'].join('. '),
      big: big,
      table: (context, box) => Column(mainAxisSize: MainAxisSize.min, children: [
        Wrap(spacing: 8, runSpacing: 6, alignment: WrapAlignment.center, children: [
          for (var i = 0; i < g.spieler; i++) _schild(name(i), g.leben[i] <= 0 ? 'raus' : 'Leben: ${g.leben[i]}', i == g.dran && !g.vorbei, raus: g.leben[i] <= 0),
        ]),
        const SizedBox(height: 12),
        if (g.angesagt >= 0) Text('Angesagt: ${maexchenName(maexchenFolge[g.angesagt])}', style: tischText(context, 22)),
        const SizedBox(height: 8),
        SizedBox(
          height: d + 30,
          child: sicht
              ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (final x in ([...g.w]..sort((a, b) => b.compareTo(a)))) Padding(padding: const EdgeInsets.all(6), child: WuerfelBild(x, size: d, wurf: g.wurf)),
                ])
              : CustomPaint(size: Size(d * 1.6, d + 30), painter: ArtPaint(_becher)),
        ),
        if (dran && g.geworfen)
          SizedBox(
            width: math.min(box.maxWidth - 16, 520),
            child: Row(children: [
              IconButton(tooltip: 'Niedriger', color: Colors.white, icon: const Icon(Icons.remove_circle_outline), onPressed: wahl > ab ? () => setState(() => _meine = wahl - 1) : null),
              Expanded(
                child: Slider(
                  value: wahl.toDouble(),
                  min: ab == 20 ? 19 : ab.toDouble(),
                  max: 20,
                  onChanged: (v) => setState(() => _meine = math.max(v.round(), ab)),
                ),
              ),
              IconButton(tooltip: 'Höher', color: Colors.white, icon: const Icon(Icons.add_circle_outline), onPressed: wahl < 20 ? () => setState(() => _meine = wahl + 1) : null),
            ]),
          ),
      ]),
      controls: knoepfe([
        if (dran && g.geworfen)
          ActionButton(primary: true, label: 'Ansagen: ${maexchenName(maexchenFolge[wahl])}', onPressed: () => ziehe(['a', wahl]))
        else if (dran && g.angesagt >= 0) ...[
          if (g.angesagt == 20) ActionButton(label: 'Glauben (ein Leben)', onPressed: () => ziehe(['h'])) else ActionButton(primary: true, label: 'Glauben und würfeln', onPressed: () => ziehe(['w'])),
          ActionButton(label: 'Zweifeln', onPressed: () => ziehe(['z'])),
        ] else
          ActionButton(primary: true, label: 'Würfeln', onPressed: dran ? () => ziehe(['w']) : null),
      ]),
    );
  }

  static void _becher(Canvas c, Size s) {
    final r = Offset.zero & s;
    final p = Path()
      ..moveTo(r.left + s.width * 0.2, r.top + s.height * 0.08)
      ..lineTo(r.right - s.width * 0.2, r.top + s.height * 0.08)
      ..lineTo(r.right - s.width * 0.06, r.bottom - s.height * 0.08)
      ..lineTo(r.left + s.width * 0.06, r.bottom - s.height * 0.08)
      ..close();
    c.drawPath(p.shift(const Offset(3, 5)), Paint()..color = Colors.black38);
    c.drawPath(p, Paint()..shader = const LinearGradient(colors: [Color(0xFF6D3B1E), Color(0xFFB06B3A), Color(0xFF5A2E16)]).createShader(r));
    for (final y in [0.2, 0.8]) {
      c.drawLine(Offset(s.width * (0.2 - 0.12 * y), s.height * y), Offset(s.width * (0.8 + 0.12 * y), s.height * y), Paint()
        ..color = const Color(0xFFFFC95C)
        ..strokeWidth = 3);
    }
  }
}

// ================================================================ Schocken

class SchockenScreen extends StatefulWidget {
  const SchockenScreen({super.key});
  @override
  State<SchockenScreen> createState() => _SchockenState();
}

class _SchockenState extends State<SchockenScreen> with PraemienSpiel, NetReplayScreen, NetzTisch, _Runde {
  late Schocken _g;
  final Set<int> _fest = {};

  @override
  Schocken get spiel => _g;
  @override
  String get replayGame => 'schocken';
  @override
  String get replayTitle => 'Schocken';
  @override
  int get pause => _g.neueRunde && _g.letzte.isNotEmpty ? 2300 : 950;
  @override
  void baueAllein() => baue(math.Random(rng.nextInt(1 << 31)), gegner + 1, const {});
  @override
  void baue(math.Random rng, int spieler, Map<String, Object?> optionen) {
    _g = Schocken(spieler, rng);
    _fest.clear();
  }

  /// Nach dem eigenen Wurf bleibt liegen, was schon lag.
  @override
  void vorZug() {
    _fest.clear();
    if (_g.dran == ich) _fest.addAll(_g.fest);
  }

  @override
  void ende() {
    final v = _g.sieger;
    praemie(v == ich ? 0 : 20 + 40 * _g.spieler, v == ich ? 'Du hast die Partie verloren' : '${name(v)} verliert die Partie!');
  }

  @override
  Widget build(BuildContext context) {
    final g = _g, fest = dran ? _fest : g.fest, kann = dran && g.wuerfe > 0 && g.wuerfe < g.limit;
    return TischSeite(
      ersatz: replayScreen(),
      network: replayActive ? null : replayOpenPanel,
      actions: replayActions(context),
      title: 'Schocken',
      background: _tresen,
      guide: const GameGuide('Schocken', [
        GuideSection('Ziel', 'Drei Würfel, 13 Deckel, und die will keiner haben. Der schlechteste Wurf jeder Runde bekommt Deckel, wie viele, bestimmt der beste. Wer alle 13 hat, verliert die Hälfte. Wer zwei Hälften verliert, verliert die Partie; sonst spielen die zwei Verlierer ein Finale.'),
        GuideSection('Würfeln', 'Bis zu drei Würfe, dazwischen darfst du Würfel liegen lassen. Wer vorlegt, bestimmt die Zahl der Würfe für alle.'),
        GuideSection('Rangfolge', 'Schock aus (drei Einsen): alle Deckel. Schock 6 bis Schock 2 (zwei Einsen und eine Zahl): so viele Deckel wie die Zahl. General (drei Gleiche): 3. Straße: 2. Alles andere: 1 Deckel, die höchste Zahl zählt zuerst.'),
        GuideSection('Gleichstand', 'Bei gleichem Wurf ist der besser, der weniger Würfe gebraucht hat. Sonst gilt: Mit ist schlechter, der Spätere verliert.'),
        GuideSection('Deckel', 'Zuerst kommen sie vom Stapel. Ist er leer, gibt der Beste sie an den Schlechtesten ab. Wer dann keine mehr hat, ist für die Hälfte sicher raus.'),
        GuideSection('Münzen', 'Verliert ein anderer die Partie, bekommst du 100, 140 oder 180 Münzen. Regeln sind von Kneipe zu Kneipe verschieden, das hier ist eine verbreitete Grundform.'),
      ]),
      message: msg.isNotEmpty ? msg : [meldung, if (dran && g.wuerfe == 0) 'Du bist dran, höchstens ${g.limit} ${g.limit == 1 ? 'Wurf' : 'Würfe'}', if (kann) 'Antippen, was liegen bleibt'].join('. '),
      big: big,
      table: (context, box) {
        final d = math.min(90.0, (box.maxWidth - 60) / 4);
        return Column(mainAxisSize: MainAxisSize.min, children: [
          Wrap(spacing: 8, runSpacing: 6, alignment: WrapAlignment.center, children: [
            for (var i = 0; i < g.spieler; i++)
              _schild(name(i), '${g.deckel[i]} Deckel${g.haelften[i] > 0 ? ' · Hälfte' : ''}${g.zeigeErg[i] == null ? '' : '\n${schockWert(g.zeigeErg[i]!.w).name}'}', i == g.dran && !g.vorbei, raus: !g.dabei.contains(i)),
          ]),
          const SizedBox(height: 6),
          Text(g.finale ? 'Finale · Stapel ${g.stapel}' : 'Stapel: ${g.stapel} Deckel', style: tischText(context, 16)),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.all(6),
                child: WuerfelBild(g.w[i], size: d, fest: fest.contains(i), wurf: g.fest.contains(i) ? 0 : g.wurf, onTap: !kann ? null : () => setState(() => _fest.remove(i) || _fest.add(i))),
              ),
          ]),
          const SizedBox(height: 6),
          Text('Wurf ${g.wuerfe} von ${g.limit}', style: tischText(context, 15)),
        ]);
      },
      controls: knoepfe([
        ActionButton(primary: true, label: g.wuerfe == 0 || !dran ? 'Würfeln' : 'Nochmal würfeln', onPressed: dran && g.wuerfe < g.limit && _fest.length < 3 ? () => ziehe(['w', _fest.toList()]) : null),
        ActionButton(label: 'Stehen lassen', onPressed: dran && g.wuerfe > 0 ? () => ziehe(['s']) : null),
      ]),
    );
  }
}
