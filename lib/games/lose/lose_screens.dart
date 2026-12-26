import 'dart:math' as math;
import 'dart:math' show min;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/debug_log.dart';
import '../../core/scope.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../core/wallet.dart';
import '../../ui/guide.dart';
import '../../ui/widgets.dart';
import '../slots/art_kit.dart' show strokeOf;
import 'lose_art.dart';
import 'lose_engine.dart';
import 'lose_eu_art.dart';
import 'lose_mehr_art.dart';
import 'lose_welt_art.dart';
import 'nachziehung.dart';

String _odds(List<LosPrize> t) => winChance(t) > 0.999 ? 'jedes Los' : '1 zu ${(1 / winChance(t)).toStringAsFixed(1).replaceAll('.', ',')}';
String _oneIn(double c) => c <= 0 ? '–' : '1 zu ${1 / c >= 100 ? losAmount((1 / c).round()) : (1 / c).toStringAsFixed(1).replaceAll('.', ',')}';

/// Seitenverhältnis (Höhe/Breite) der Spielfläche je Sorte.
double rubbelAspect(RubbelKind k) => switch (k) {
      RubbelKind.gewinnzahlen => 0.95,
      RubbelKind.sternenreihe => 1.05,
      RubbelKind.zahlenduell => 0.95,
      RubbelKind.wuerfelwerk => 1.05,
      RubbelKind.wortschatz => 1.15,
      RubbelKind.rasterfund => 1.25,
      RubbelKind.kristallpfad => 1.12,
      _ => euAspect(k) ?? weltAspect(k) ?? mehrAspect(k) ?? 0.8,
    };

/// Teil der Spielfläche unter der Rubbelschicht (Anteile von Breite/Höhe). Wörter bzw. Karte bleiben sichtbar.
Rect rubbelCover(RubbelKind k) => switch (k) {
      RubbelKind.wortschatz => const Rect.fromLTRB(0, 0.43, 1, 1),
      RubbelKind.rasterfund => const Rect.fromLTRB(0, 0.6, 1, 1),
      _ => euCover(k) ?? weltCover(k) ?? mehrCover(k) ?? const Rect.fromLTRB(0, 0, 1, 1),
    };

GameGuide rubbelGuide() => GameGuide('Rubbellose', [
      const GuideSection(
        'So geht es',
        'Such dir eine Sorte aus und kauf ein Los. Dann rubbelst du die silberne Schicht mit dem Finger oder der Maus frei, '
            'oder tippst auf „Alles aufrubbeln“. Ist genug freigerubbelt, deckt sich der Rest von selbst auf und ein Gewinn wird '
            'gutgeschrieben.',
      ),
      const GuideSection(
        'Zufall',
        'Jedes Los wird erst beim Kauf ausgewürfelt. Es gibt keinen Stapel, der leer wird: Die Chancen sind bei jedem Los gleich, '
            'egal wie viele vorher gekauft wurden. Bei einer Niete sieht man manchmal zwei Gleiche, aber nie drei. '
            'Die neuen Sorten ziehen den Gewinn aus genau 100.000 gleich wahrscheinlichen Einheiten.',
      ),
      const GuideSection(
        'Gewinn oder Einsatz zurück',
        'Die Gewinnchance zählt jede Auszahlung. Ist die Auszahlung genau der Lospreis, bekommst du nur deinen Einsatz zurück; '
            'das steht dann auch so da. Wie oft du mehr als den Einsatz bekommst, steht bei jeder Sorte extra.',
      ),
      const GuideSection(
        'Selbst wählen',
        'Bei der Wunschzahl suchst du dir vor dem Kauf eine Zahl von 1 bis 9 aus. Welche du nimmst, ändert an den Chancen nichts.',
      ),
      GuideSection(
        'Glücksnummer',
        'Jedes Los dieser Sorte trägt eine vierstellige Nummer. Ab dem nächsten Tag wird für jeden Kauftag eine Zahl gezogen, sobald du die '
            'Rubbellose öffnest. Es zählen die richtigen Endziffern: ${[for (final e in nachziehungGewinne.entries) '${e.key} richtig ${losAmount(e.value)}'].join(', ')}. '
            'Die Ausschüttung unten enthält beides, das Rubbeln und die Ziehung.',
      ),
      const GuideSection(
        'Risikoleiter',
        'Nach einem Gewinn kannst du auszahlen oder bis zu viermal riskieren. Hinter zwei von drei Türen wird aus dem Betrag das Anderthalbfache, '
            'hinter einer ist alles weg. Im Durchschnitt gewinnt man dadurch weder mehr noch weniger.',
      ),
      const GuideSection(
        'Lose nach Land',
        'Das Land nennt, woher die Spielidee stammt: zum Beispiel Kreuzworträtsel aus Frankreich, Pferderennen aus der Schweiz, '
            'fallende Kugeln aus Spanien oder die Bildertafel aus den USA. Namen, Bilder, Preise und Chancen sind eigene, es sind '
            'keine echten Lose.',
      ),
      for (final s in rubbelSorten)
        GuideSection(
          '${s.name} (${losAmount(s.price)})',
          '${s.rule} Gewinnchance ${_odds(s.table)}, mehr als der Einsatz ${_oneIn(netWinChance(s.table, s.price))}, '
              'Hauptgewinn ${losAmount(s.topPrize)}, Ausschüttung ${(ausschuettung(s) * 100).toStringAsFixed(1).replaceAll('.', ',')} %. '
              'Gewinne: ${[for (final p in s.table) '${losAmount(p.amount)} (${_oneIn(p.chance)})'].join(', ')}.',
        ),
    ]);

GameGuide pullGuide() => GameGuide('Pull-Tabs', [
      const GuideSection(
        'So geht es',
        'Pull-Tabs sind Aufreißlose aus den USA. Auf der Rückseite sind fünf Fenster mit Laschen. Reiß sie einzeln auf '
            '(antippen) oder alle auf einmal. Zeigt ein Fenster drei gleiche Symbole, gewinnst du, was auf dem Los für dieses '
            'Symbol steht.',
      ),
      const GuideSection(
        'Zufall',
        'Jedes Los wird beim Kauf ausgewürfelt. Höchstens ein Fenster gewinnt; Nieten haben nie drei gleiche, manchmal aber zwei.',
      ),
      for (final s in pullSorten)
        GuideSection(
          '${s.name} (${losAmount(s.price)})',
          'Gewinnchance ${_odds(s.table)}. ${[for (final e in s.pays.entries) '3 × ${pullSymbole[e.key]}: ${losAmount(e.value.amount * s.price)} (1 zu ${losAmount(e.value.oneIn)})'].join(', ')}.',
        ),
    ]);

/// Gemeinsamer Rahmen: Sortenwahl, Los, Meldung, Knöpfe.
class _LosFrame extends StatelessWidget {
  const _LosFrame({required this.chooser, required this.ticket, required this.message, required this.big, required this.buttons});
  final Widget chooser;
  final Widget ticket;
  final String message;
  final bool big;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          Padding(padding: const EdgeInsets.fromLTRB(10, 10, 10, 4), child: chooser),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: FittedBox(fit: BoxFit.scaleDown, child: ticket),
              ),
            ),
          ),
          ResultBanner(text: message, highlight: big),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: buttons),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

/// Ein Eintrag der Sortenwahl.
typedef LosWahl<T> = ({T wert, String id, String name, int preis, String info, List<int> farben, String gruppe});

/// Aufklappliste zur Auswahl: ein breites Feld mit der gewählten Sorte, darunter klappen alle Sorten untereinander auf,
/// nach Gruppen sortiert. So sieht man auch auf kleinen Bildschirmen alles, ohne zur Seite zu wischen.
class _LosAuswahl<T> extends StatelessWidget {
  const _LosAuswahl({super.key, required this.sorten, required this.gewaehlt, required this.onWahl});
  final List<LosWahl<T>> sorten;
  final T gewaehlt;
  final void Function(T)? onWahl;

  @override
  Widget build(BuildContext context) {
    final jetzt = sorten.firstWhere((s) => s.wert == gewaehlt, orElse: () => sorten.first);
    return LayoutBuilder(
      builder: (context, box) => PopupMenuButton<T>(
        tooltip: 'Los wählen',
        enabled: onWahl != null,
        initialValue: gewaehlt,
        position: PopupMenuPosition.under,
        // Nicht höher als der Platz unter dem Feld, sonst rutscht die Liste über die Kopfzeile
        constraints: BoxConstraints(minWidth: math.min(box.maxWidth, 280), maxWidth: 420, maxHeight: MediaQuery.sizeOf(context).height * 0.68),
        onSelected: (v) => onWahl?.call(v),
        itemBuilder: (context) => [
          for (final (i, s) in sorten.indexed) ...[
            if (s.gruppe.isNotEmpty && (i == 0 || sorten[i - 1].gruppe != s.gruppe))
              PopupMenuItem<T>(
                enabled: false,
                height: 34,
                child: Text(s.gruppe, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w800, fontSize: 14)),
              ),
            PopupMenuItem<T>(
              key: ValueKey('los:${s.id}'),
              value: s.wert,
              child: Row(children: [
                _Farbfeld(s.farben),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(s.info, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
                  ]),
                ),
                const SizedBox(width: 8),
                Text(losAmount(s.preis), style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
            ),
          ],
        ],
        child: _Feld(
          links: _Farbfeld(jetzt.farben),
          text: '${jetzt.name} · ${losAmount(jetzt.preis)}',
          an: onWahl != null,
        ),
      ),
    );
  }
}

class _Farbfeld extends StatelessWidget {
  const _Farbfeld(this.farben);
  final List<int> farben;

  @override
  Widget build(BuildContext context) => Container(
        width: 22,
        height: 28,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: Colors.white70),
          gradient: LinearGradient(colors: [Color(farben[0]), Color(farben[1])], begin: Alignment.topLeft, end: Alignment.bottomRight),
        ),
      );
}

/// Geschlossenes Auswahlfeld mit Pfeil nach unten.
class _Feld extends StatelessWidget {
  const _Feld({required this.links, required this.text, required this.an});
  final Widget links;
  final String text;
  final bool an;

  @override
  Widget build(BuildContext context) {
    final farbe = Palette.of(context).onFelt;
    return Opacity(
      opacity: an ? 1 : 0.55,
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: farbe.withValues(alpha: 0.55)), color: farbe.withValues(alpha: 0.08)),
        child: Row(children: [
          links,
          const SizedBox(width: 8),
          Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: farbe, fontWeight: FontWeight.w700, fontSize: 16))),
          Icon(Icons.arrow_drop_down, color: farbe),
        ]),
      ),
    );
  }
}

// ================================================================ Rubbellose

class RubbelScreen extends StatefulWidget {
  const RubbelScreen({super.key, this.seed});
  final int? seed;

  @override
  State<RubbelScreen> createState() => _RubbelScreenState();
}

class _RubbelScreenState extends State<RubbelScreen> with SingleTickerProviderStateMixin {
  late final math.Random _rng = widget.seed == null ? math.Random.secure() : math.Random(widget.seed);
  RubbelSorte _sorte = rubbelSorten.first;
  String? _land;
  RubbelLos? _los;

  /// Freigerubbelte Stellen je Seite; außer beim Losheft gibt es nur eine Seite.
  List<List<Offset>> _scratch = [[]];
  List<Set<int>> _cells = [{}];
  List<bool> _seiteOffen = [false];
  int _seite = 0;
  bool _revealed = false;

  /// Was nach dem Aufrubbeln noch abläuft: Glücksrad, Kettenfall, Wachsendes Feld. Der Gewinn steht da schon fest.
  late final AnimationController _ablauf = AnimationController(vsync: this)
    ..addListener(() => setState(() {}))
    ..addStatusListener((st) {
      if (st == AnimationStatus.completed) _fertig();
    });
  bool _laeuft = false;

  /// Risikoleiter: Betrag, der gerade auf dem Spiel steht, und die erreichte Stufe.
  int? _risiko;
  int _risikoStufe = 0;

  /// Glücksnummern, die auf ihre Ziehung warten.
  Nachziehung? _nachziehung;

  String _message = 'Sorte wählen und Los kaufen';
  bool _big = false;

  /// Selbst gewählte Zahl für die Sorte Wunschzahl.
  int _wunsch = 7;

  static const _grid = 24;
  static const _radius = 0.075;

  AppScope get _app => AppScope.of(context);

  /// Beim ersten Aufbau festhalten: in dispose gibt es keinen Kontext mehr.
  late final Wallet _wallet = AppScope.of(context).wallet;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _wallet;
  }

  @override
  void initState() {
    super.initState();
    _ablauf; // vor dispose anlegen
    SharedPreferences.getInstance().then((prefs) {
      if (!mounted) return;
      _nachziehung = Nachziehung(prefs);
      WidgetsBinding.instance.addPostFrameCallback((_) => _ziehen());
    });
  }

  /// Zieht fällige Glücksnummern, schreibt Gewinne gut und zeigt das Ergebnis.
  void _ziehen() {
    final n = _nachziehung;
    if (n == null || !mounted) return;
    final z = n.auswerten(_rng);
    setState(() {});
    if (z.isEmpty) return;
    final summe = z.fold(0, (a, x) => a + x.summe);
    _app.wallet.credit(summe);
    _app.sfx.play(summe > 0 ? Sound.win : Sound.lose);
    debugLog.info('lose', 'Glücksnummern gezogen: ${z.length} Tage, Gewinn $summe');
    String vier(int x) => '$x'.padLeft(4, '0');
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(summe > 0 ? 'Glücksnummer: +${formatCoins(summe)}' : 'Glücksnummer: kein Treffer'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final x in z) ...[
              Text('Ziehung für den ${x.tag.split('-').reversed.join('.')}: ${vier(x.zahl)}', style: const TextStyle(fontWeight: FontWeight.w700)),
              for (final (nummer, gewinn) in x.lose.take(20)) Text('${vier(nummer)}  ${gewinn > 0 ? '+${formatCoins(gewinn)}' : 'kein Gewinn'}'),
              if (x.lose.length > 20) Text('und ${x.lose.length - 20} weitere'),
              const SizedBox(height: 8),
            ],
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
      ),
    );
  }

  /// Ein Los ist noch nicht abgerechnet: So lange lässt sich kein anderes wählen.
  bool get _active => _los != null && (!_revealed || _risiko != null);

  /// Das Los, das gerade zu sehen ist; beim Losheft die aufgeschlagene Seite.
  RubbelLos? get _sicht => _los == null || _los!.seiten.isEmpty ? _los : _los!.seiten[_seite];

  void _neu(int seiten) {
    _scratch = [for (var i = 0; i < seiten; i++) []];
    _cells = [for (var i = 0; i < seiten; i++) {}];
    _seiteOffen = List.filled(seiten, false);
    _seite = 0;
    _revealed = false;
    _laeuft = false;
    _risiko = null;
    _risikoStufe = 0;
    _big = false;
  }

  void _choose(RubbelSorte s) => setState(() {
        _sorte = s;
        _los = null;
        _neu(1);
        _message = 'Sorte wählen und Los kaufen';
      });

  void _buy() {
    _ziehen();
    if (!_app.wallet.spend(_sorte.price)) {
      setState(() => _message = 'Nicht genug Münzen');
      return;
    }
    _app.sfx.play(Sound.card);
    final los = makeRubbelLos(_sorte, _rng, wunsch: _wunsch);
    _app.wallet.holdPending('rubbel', los.prize);
    if (los.sorte.kind == RubbelKind.gluecksnummer) {
      final n = _nachziehung;
      // Kauf, bevor der Speicher geladen ist: Nummer trotzdem nicht verlieren
      n != null ? n.merken(los.target) : SharedPreferences.getInstance().then((p) => Nachziehung(p).merken(los.target));
    }
    setState(() {
      _los = los;
      _neu(math.max(1, los.seiten.length));
      _message = 'Rubbel frei!';
    });
  }

  void _rub(Offset p, Size size) {
    if (_los == null || _revealed || _laeuft || _seiteOffen[_seite]) return;
    final n = Offset(p.dx / size.width, p.dy / size.height);
    final cover = rubbelCover(_sicht!.sorte.kind);
    var inCover = 0;
    setState(() {
      _scratch[_seite].add(n);
      for (var gx = 0; gx < _grid; gx++) {
        for (var gy = 0; gy < _grid; gy++) {
          final c = Offset((gx + 0.5) / _grid, (gy + 0.5) / _grid);
          if (!cover.contains(c)) continue;
          inCover++;
          final d = Offset((c.dx - n.dx), (c.dy - n.dy) * size.height / size.width);
          if (d.distance < _radius) _cells[_seite].add(gx * _grid + gy);
        }
      }
    });
    if (_cells[_seite].length > inCover * 0.7) _seiteFertig();
  }

  /// Eine Seite ist freigerubbelt. Beim Losheft geht es erst weiter, wenn alle Seiten offen sind.
  void _seiteFertig() {
    final los = _los!;
    if (los.seiten.isEmpty) return _reveal();
    final gewinn = los.seiten[_seite].prize;
    setState(() {
      _seiteOffen[_seite] = true;
      _message = 'Seite ${_seite + 1}: ${gewinn > 0 ? '+${formatCoins(gewinn)}' : 'nichts'} · weiterblättern';
    });
    _app.sfx.play(gewinn > 0 ? Sound.coin : Sound.card);
    if (_seiteOffen.every((x) => x)) _reveal();
  }

  /// Alles aufdecken. Hat das Los noch einen Ablauf, startet er; sonst wird gleich abgerechnet.
  void _reveal() {
    final los = _los;
    if (los == null || _revealed) return;
    if (_laeuft) {
      _ablauf.value = 1; // Überspringen
      return;
    }
    final schritte = losSchritte(los);
    final rad = los.sorte.kind == RubbelKind.grossesrad && los.prize > 0;
    if ((schritte > 0 || rad) && !MediaQuery.disableAnimationsOf(context)) {
      setState(() {
        _laeuft = true;
        _message = rad ? 'Drei Räder: Es dreht sich!' : los.sorte.kind == RubbelKind.kettenfall ? 'Kettenfall!' : 'Das Feld wächst!';
      });
      _app.sfx.play(Sound.coin);
      _ablauf.duration = Duration(milliseconds: rad ? 3200 : 700 * (schritte + 1));
      _ablauf.forward(from: 0);
      return;
    }
    _fertig();
  }

  void _fertig() {
    final los = _los;
    if (los == null || _revealed) return;
    _seiteOffen = List.filled(_seiteOffen.length, true);
    if (los.sorte.kind == RubbelKind.risikoleiter && los.prize > 0) {
      // Noch nicht gutschreiben: Der Betrag kann auf der Leiter steigen oder verloren gehen
      setState(() {
        _revealed = true;
        _laeuft = false;
        _risiko = los.prize;
        _message = 'Gewonnen: ${formatCoins(los.prize)} · Riskieren?';
      });
      _app.sfx.play(Sound.coin);
      return;
    }
    final wallet = _app.wallet;
    wallet.settlePending('rubbel', los.prize);
    debugLog.info('lose', '${los.sorte.name} für ${los.sorte.price}: ${los.prize > 0 ? 'Gewinn ${los.prize}' : 'Niete'} · Stand ${wallet.balance}');
    setState(() {
      _revealed = true;
      _laeuft = false;
      _big = los.prize > los.sorte.price;
      _message = los.prize > los.sorte.price
          ? 'Gewonnen: +${formatCoins(los.prize)}'
          : los.prize == los.sorte.price
              ? 'Einsatz zurück: +${formatCoins(los.prize)}'
              : los.prize > 0
                  ? 'Kleiner Gewinn: +${formatCoins(los.prize)}, weniger als der Einsatz'
                  : 'Leider eine Niete';
    });
    _app.sfx.play(los.prize >= los.sorte.price * 10 ? Sound.bigWin : (los.prize >= los.sorte.price ? Sound.win : (los.prize > 0 ? Sound.coin : Sound.lose)));
    wallet.refillIfBroke(min: _sorte.price);
  }

  /// Eine der drei Türen: zwei bringen das Anderthalbfache, eine verliert alles.
  void _tuer(int i) {
    final r = _risiko;
    if (r == null) return;
    final gut = _rng.nextInt(risikoTueren) != i;
    final neu = gut ? risikoGewinn(r) : 0;
    _app.wallet.holdPending('rubbel', neu);
    if (gut && _risikoStufe + 1 < risikoStufen) {
      _app.sfx.play(Sound.coin);
      setState(() {
        _risiko = neu;
        _risikoStufe++;
        _message = 'Gut gegangen: ${formatCoins(neu)} · Riskieren?';
      });
      return;
    }
    _risikoStufe++;
    _auszahlen(neu);
  }

  void _auszahlen(int betrag) {
    _app.wallet.settlePending('rubbel', betrag);
    debugLog.info('lose', 'Risikoleiter: Stufe $_risikoStufe, ausgezahlt $betrag');
    setState(() {
      _risiko = null;
      _big = betrag > _los!.sorte.price;
      _message = betrag > 0 ? 'Ausgezahlt: +${formatCoins(betrag)}' : 'Falsche Tür, alles weg';
    });
    _app.sfx.play(betrag > 0 ? Sound.win : Sound.lose);
    _app.wallet.refillIfBroke(min: _sorte.price);
  }

  @override
  void dispose() {
    _ablauf.dispose();
    // Ein angefangenes Los wird beim Verlassen aufgedeckt, der Gewinn geht nicht verloren
    final los = _los;
    if (los != null && _active) _wallet.settlePending('rubbel', _risiko ?? los.prize);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final los = _los;
    final s = los?.sorte ?? _sorte;
    return GameFrame(
      minStake: _sorte.price,
      title: 'Rubbellose',
      guide: rubbelGuide(),
      child: _LosFrame(
        chooser: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Row(children: [
              Expanded(
                flex: 2,
                child: PopupMenuButton<String>(
                  key: const ValueKey('losland'),
                  tooltip: 'Lose nach Land',
                  enabled: !_active,
                  position: PopupMenuPosition.under,
                  initialValue: _land ?? 'Alle',
                  onSelected: (v) {
                    _land = v == 'Alle' ? null : v;
                    if (_land != null && _sorte.land != _land) _choose(rubbelSorten.firstWhere((s) => s.land == _land));
                    setState(() {});
                  },
                  itemBuilder: (_) => [
                    for (final l in ['Alle', ...losLaender])
                      PopupMenuItem(value: l, child: Text('${l == 'Alle' ? 'Alle Lose' : l} (${rubbelSorten.where((s) => l == 'Alle' || s.land == l).length})')),
                  ],
                  child: _Feld(links: Icon(Icons.filter_list, color: Palette.of(context).onFelt, size: 20), text: _land ?? 'Alle', an: !_active),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: _LosAuswahl<RubbelSorte>(
                  key: const ValueKey('loswahl'),
                  sorten: [
                    for (final l in losLaender)
                      for (final s in rubbelSorten)
                        if (s.land == l && (_land == null || _land == l))
                          (wert: s, id: s.id, name: s.name, preis: s.price, info: 'Hauptgewinn ${losAmount(s.topPrize)}', farben: s.colors, gruppe: l),
                  ],
                  gewaehlt: _sorte,
                  onWahl: _active ? null : _choose,
                ),
              ),
            ]),
          ),
        ),
        ticket: SizedBox(
          width: 340,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(colors: [Color(s.colors[0]), Color(s.colors[1])], begin: Alignment.topLeft, end: Alignment.bottomRight),
              boxShadow: const [BoxShadow(blurRadius: 12, color: Color(0x66000000))],
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(s.name, style: const TextStyle(fontFamily: displayFont, fontSize: 30, color: Colors.white, shadows: [Shadow(blurRadius: 4)])),
                  ),
                  Text('Hauptgewinn ${losAmount(s.topPrize)} · Los ${losAmount(s.price)}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
                  Text('Gewinnchance ${_odds(s.table)} · mehr als Einsatz ${_oneIn(netWinChance(s.table, s.price))}',
                      style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                  const SizedBox(height: 4),
                  Text(s.rule, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 14)),
                  if (s.kind == RubbelKind.wunschzahl) ...[
                    const SizedBox(height: 8),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      for (var i = 1; i <= 9; i++)
                        Semantics(
                          button: true,
                          selected: i == _wunsch,
                          label: 'Wunschzahl $i',
                          excludeSemantics: true,
                          child: GestureDetector(
                            key: ValueKey('wunsch:$i'),
                            behavior: HitTestBehavior.opaque,
                            onTap: _active ? null : () => setState(() => _wunsch = i),
                            child: Container(
                              width: 32,
                              height: 40,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                color: i == _wunsch ? const Color(0xFFFFD54F) : Colors.white24,
                                border: Border.all(color: Colors.white70),
                              ),
                              child: Text('$i', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: i == _wunsch ? const Color(0xFF241410) : Colors.white)),
                            ),
                          ),
                        ),
                    ]),
                  ],
                  if (s.kind == RubbelKind.losheft) ...[
                    const SizedBox(height: 8),
                    Row(children: [
                      for (final (i, x) in heftSeiten.indexed)
                        Expanded(
                          child: GestureDetector(
                            key: ValueKey('seite:$i'),
                            behavior: HitTestBehavior.opaque,
                            onTap: los == null ? null : () => setState(() => _seite = i),
                            child: Container(
                              height: 40,
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                                color: Color(x.colors[0]).withValues(alpha: i == _seite ? 1 : 0.55),
                                border: Border.all(color: i == _seite ? const Color(0xFFFFD54F) : Colors.white54, width: i == _seite ? 2 : 1),
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(mainAxisSize: MainAxisSize.min, children: [
                                  Text(x.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
                                  if (los != null && _seiteOffen[i]) Icon(Icons.check, key: ValueKey('fertig:$i'), color: const Color(0xFFFFD54F), size: 16),
                                ]),
                              ),
                            ),
                          ),
                        ),
                    ]),
                    const SizedBox(height: 4),
                    Text(heftSeiten[_seite].rule, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                  ],
                  if (s.kind == RubbelKind.gluecksnummer && (_nachziehung?.offen ?? 0) > 0)
                    Text(_nachziehung!.offen == 1 ? '1 Nummer wartet auf die Ziehung' : '${_nachziehung!.offen} Nummern warten auf die Ziehung',
                        style: const TextStyle(color: Color(0xFFFFE082), fontSize: 14, fontWeight: FontWeight.w700)),
                  if (s.kind == RubbelKind.risikoleiter) ...[
                    const SizedBox(height: 8),
                    Row(children: [
                      for (var i = 0; i <= risikoStufen; i++)
                        Expanded(
                          child: Container(
                            height: 34,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(7),
                              color: _revealed && los != null && los.prize > 0 && i == _risikoStufe && (_risiko != null || _message.startsWith('Ausgezahlt'))
                                  ? const Color(0xFFFFD54F)
                                  : Colors.white24,
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _revealed && los != null && los.prize > 0
                                    ? losAmount([for (var k = 0; k < i; k++) k].fold(los.prize, (a, _) => risikoGewinn(a)))
                                    : i == 0 ? 'Gewinn' : const ['', '× 1,5', '× 2,25', '× 3,4', '× 5,1'][i],
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: _revealed && los != null && los.prize > 0 && i == _risikoStufe && (_risiko != null || _message.startsWith('Ausgezahlt'))
                                      ? const Color(0xFF241410)
                                      : Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ]),
                  ],
                  const SizedBox(height: 10),
                  LayoutBuilder(
                    builder: (context, box) {
                      final size = Size(box.maxWidth, box.maxWidth * rubbelAspect(s.kind == RubbelKind.losheft ? heftSeiten[_seite].kind : s.kind));
                      return GestureDetector(
                        onPanStart: (d) => _rub(d.localPosition, size),
                        onPanUpdate: (d) => _rub(d.localPosition, size),
                        onTapDown: (d) => _rub(d.localPosition, size),
                        child: CustomPaint(
                          size: size,
                          painter: _RubbelPainter(
                            _sicht,
                            _scratch[_seite],
                            covered: los != null && !_revealed && !_laeuft && !_seiteOffen[_seite],
                            radius: _radius,
                            lauf: _laeuft ? _ablauf.value : 1,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        message: _message,
        big: _big,
        buttons: [
          if (_risiko case final r?) ...[
            ActionButton(key: const ValueKey('risiko:aus'), primary: true, label: 'Auszahlen: ${formatCoins(r)}', onPressed: () => _auszahlen(r)),
            for (var i = 0; i < risikoTueren; i++) ActionButton(key: ValueKey('tuer:$i'), label: 'Tür ${i + 1}', onPressed: () => _tuer(i)),
          ] else if (_active)
            ActionButton(primary: true, label: _laeuft ? 'Überspringen' : 'Alles aufrubbeln', onPressed: _reveal)
          else
            ActionButton(primary: true, label: 'Los kaufen: ${formatCoins(_sorte.price)}', onPressed: _buy),
        ],
      ),
    );
  }
}

class _RubbelPainter extends CustomPainter {
  _RubbelPainter(this.los, this.scratch, {required this.covered, required this.radius, this.lauf = 1});
  final RubbelLos? los;
  final List<Offset> scratch;
  final bool covered;
  final double radius;

  /// Fortschritt eines Ablaufs nach dem Aufrubbeln, 0 bis 1.
  final double lauf;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    canvas.drawRRect(RRect.fromRectAndRadius(area, const Radius.circular(10)), Paint()..color = const Color(0xFFFFF8E7));
    final l = los;
    if (l == null) {
      losText(canvas, area, 'Los kaufen', const Color(0x66241410), size: 0.1);
      return;
    }
    const ink = Color(0xFF241410);
    const gold = Color(0xFFFFB300);
    void field(Rect r, RubbelFeld f, {bool showNumber = false}) {
      if (!covered && f.winning) {
        canvas.drawRRect(RRect.fromRectAndRadius(r.deflate(2), const Radius.circular(8)), Paint()..color = const Color(0x55FFC107));
        canvas.drawRRect(
          RRect.fromRectAndRadius(r.deflate(2), const Radius.circular(8)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = gold,
        );
      }
      if (showNumber) {
        losText(canvas, Rect.fromLTWH(r.left, r.top, r.width, r.height * 0.6), '${f.number}', ink, size: 0.6);
        losText(canvas, Rect.fromLTWH(r.left, r.top + r.height * 0.58, r.width, r.height * 0.4), losAmount(f.amount), const Color(0xFF6D4C41), size: 0.55);
      } else if (f.symbol.isNotEmpty) {
        paintLosSymbol(canvas, Rect.fromLTWH(r.left, r.top, r.width, r.height * 0.68), f.symbol);
        losText(canvas, Rect.fromLTWH(r.left, r.top + r.height * 0.66, r.width, r.height * 0.32), losAmount(f.amount), ink, size: 0.5);
      } else {
        losText(canvas, r.deflate(3), losAmount(f.amount), ink, size: 0.32);
      }
    }

    void mark(Rect r) {
      canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(8)), Paint()..color = const Color(0x55FFC107));
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(8)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = gold,
      );
    }

    void valueStrip(Rect r, int amount, bool won) {
      final b = r.deflate(4);
      if (won) mark(b);
      canvas.drawLine(Offset(8, r.top), Offset(size.width - 8, r.top), Paint()..color = const Color(0x33241410));
      losText(canvas, Rect.fromLTWH(b.left, b.top, b.width * 0.45, b.height), 'LOSGEWINN', const Color(0xFF6D4C41), size: 0.36);
      losText(canvas, Rect.fromLTWH(b.left + b.width * 0.45, b.top, b.width * 0.55, b.height), losAmount(amount), ink, size: 0.5);
    }

    switch (l.sorte.kind) {
      case RubbelKind.dreiGleiche:
        final cw = size.width / 3, ch = size.height / 2;
        for (var i = 0; i < 6; i++) {
          field(Rect.fromLTWH((i % 3) * cw, (i ~/ 3) * ch, cw, ch).deflate(4), l.fields[i]);
        }
      case RubbelKind.gewinnzahlen:
        final top = size.height * 0.26;
        losText(canvas, Rect.fromLTWH(0, 0, size.width, top * 0.36), 'GEWINNZAHLEN', const Color(0xFF8D6E00), size: 0.8);
        for (var i = 0; i < 2; i++) {
          final c = Offset(size.width * (0.35 + i * 0.3), top * 0.66);
          canvas.drawCircle(c, top * 0.32, Paint()..color = const Color(0xFFFFE082));
          losText(canvas, Rect.fromCircle(center: c, radius: top * 0.32), '${l.winningNumbers[i]}', ink, size: 0.7);
        }
        canvas.drawLine(Offset(8, top), Offset(size.width - 8, top), Paint()..color = const Color(0x33241410));
        losText(canvas, Rect.fromLTWH(0, top, size.width, size.height * 0.08), 'DEINE ZAHLEN', const Color(0xFF8D6E00), size: 0.8);
        final y0 = top + size.height * 0.08;
        final cw = size.width / 4, ch = (size.height - y0) / 2;
        for (var i = 0; i < 8; i++) {
          field(Rect.fromLTWH((i % 4) * cw, y0 + (i ~/ 4) * ch, cw, ch).deflate(3), l.fields[i], showNumber: true);
        }
      case RubbelKind.symbolSuche:
        final cw = size.width / 3, ch = size.height / 3;
        for (var i = 0; i < 9; i++) {
          field(Rect.fromLTWH((i % 3) * cw, (i ~/ 3) * ch, cw, ch).deflate(3), l.fields[i]);
        }
      case RubbelKind.sternenreihe:
        final gh = size.height * 0.8;
        final cw = size.width / 3, ch = gh / 3;
        final win = covered ? <int>{} : {for (final li in sternenLinien) if (li.every((i) => l.grid[i] == 'Stern')) ...li};
        for (var i = 0; i < 9; i++) {
          final r = Rect.fromLTWH((i % 3) * cw, (i ~/ 3) * ch, cw, ch).deflate(4);
          if (win.contains(i)) mark(r);
          paintLosSymbol(canvas, r.deflate(r.shortestSide * 0.06), l.grid[i]);
        }
        valueStrip(Rect.fromLTWH(0, gh, size.width, size.height - gh), l.value, win.isNotEmpty);
      case RubbelKind.zahlenduell:
        final hh = size.height * 0.12;
        losText(canvas, Rect.fromLTWH(0, 0, size.width * 0.28, hh), 'DEINE ZAHL', const Color(0xFF7F0E22), size: 0.45);
        losText(canvas, Rect.fromLTWH(size.width * 0.4, 0, size.width * 0.28, hh), 'GEGNER', const Color(0xFF7F0E22), size: 0.45);
        losText(canvas, Rect.fromLTWH(size.width * 0.68, 0, size.width * 0.32, hh), 'BETRAG', const Color(0xFF7F0E22), size: 0.45);
        final rh = (size.height - hh) / 4;
        for (var i = 0; i < 4; i++) {
          final row = l.rows[i];
          final y = hh + i * rh;
          if (!covered && row.a > row.b) mark(Rect.fromLTWH(0, y, size.width, rh).deflate(2));
          losText(canvas, Rect.fromLTWH(0, y, size.width * 0.28, rh), '${row.a}', ink, size: 0.55);
          losText(canvas, Rect.fromLTWH(size.width * 0.28, y, size.width * 0.12, rh), 'gegen', const Color(0xFF8D6E63), size: 0.18, weight: FontWeight.w600);
          losText(canvas, Rect.fromLTWH(size.width * 0.4, y, size.width * 0.28, rh), '${row.b}', ink, size: 0.55);
          losText(canvas, Rect.fromLTWH(size.width * 0.68, y, size.width * 0.32, rh), losAmount(row.amount), const Color(0xFF6D4C41), size: 0.4);
          if (i > 0) canvas.drawLine(Offset(8, y), Offset(size.width - 8, y), Paint()..color = const Color(0x22241410));
        }
      case RubbelKind.wuerfelwerk:
        final th = size.height * 0.22;
        losText(canvas, Rect.fromLTWH(0, 0, size.width * 0.55, th), 'ZIELSUMME', const Color(0xFF0B3C40), size: 0.3);
        final tc = Offset(size.width * 0.72, th / 2);
        canvas.drawCircle(tc, th * 0.42, Paint()..color = const Color(0xFFFFCC80));
        canvas.drawCircle(tc, th * 0.42, strokeOf(const Color(0xFFB87333), 2));
        losText(canvas, Rect.fromCircle(center: tc, radius: th * 0.42), '${l.target}', ink, size: 0.6);
        final rh = (size.height - th) / 4;
        for (var i = 0; i < 4; i++) {
          final row = l.rows[i];
          final y = th + i * rh;
          if (!covered && row.a + row.b == l.target) mark(Rect.fromLTWH(0, y, size.width, rh).deflate(2));
          paintWuerfel(canvas, Rect.fromLTWH(size.width * 0.06, y, size.width * 0.2, rh), row.a);
          paintWuerfel(canvas, Rect.fromLTWH(size.width * 0.28, y, size.width * 0.2, rh), row.b);
          losText(canvas, Rect.fromLTWH(size.width * 0.52, y, size.width * 0.46, rh), losAmount(row.amount), const Color(0xFF6D4C41), size: 0.42);
        }
      case RubbelKind.wortschatz:
        final wh = size.height * 0.43;
        final set = l.letters.toSet();
        // Gold nur bei echtem Gewinn (mindestens 3 Wörter); bei einer Niete keine Gewinnsignale
        final wortGewinn = !covered && l.words.where((w) => wortVollstaendig(w, set)).length >= 3;
        for (var i = 0; i < 6; i++) {
          final r = Rect.fromLTWH((i % 2) * size.width / 2, (i ~/ 2) * wh / 3, size.width / 2, wh / 3).deflate(3);
          final done = wortGewinn && wortVollstaendig(l.words[i], set);
          if (done) mark(r);
          final word = l.words[i];
          final bw = min(r.width / word.length, r.height * 0.8);
          final x0 = r.center.dx - bw * word.length / 2;
          for (var j = 0; j < word.length; j++) {
            final b = Rect.fromLTWH(x0 + j * bw, r.center.dy - bw / 2, bw, bw).deflate(1.5);
            final have = !covered && set.contains(word[j]);
            canvas.drawRect(b, Paint()..color = have ? const Color(0xFFC8E6C9) : Colors.white);
            canvas.drawRect(b, strokeOf(const Color(0x55241410), 1));
            losText(canvas, b, word[j], ink, size: 0.7);
          }
        }
        losText(canvas, Rect.fromLTWH(0, wh, size.width, size.height * 0.07), 'DEINE BUCHSTABEN', const Color(0xFF1E4D2B), size: 0.7);
        final ly = wh + size.height * 0.07;
        final lh = size.height * 0.34 / 2;
        for (var i = 0; i < 14; i++) {
          final r = Rect.fromLTWH((i % 7) * size.width / 7, ly + (i ~/ 7) * lh, size.width / 7, lh).deflate(4);
          canvas.drawCircle(r.center, r.shortestSide / 2, Paint()..color = const Color(0xFFFFF59D));
          losText(canvas, r, l.letters[i], ink, size: 0.6);
        }
        valueStrip(Rect.fromLTWH(0, ly + 2 * lh, size.width, size.height - ly - 2 * lh), l.value, wortGewinn);
      case RubbelKind.rasterfund:
        final kh = size.height * 0.6;
        final cw = size.width / 4, ch = kh / 4;
        final called = covered ? <int>{} : l.calls.toSet();
        final line = covered ? <int>{} : {for (final li in rasterLinien) if (li.every((i) => called.contains(l.card[i]))) ...li};
        for (var i = 0; i < 16; i++) {
          final r = Rect.fromLTWH((i % 4) * cw, (i ~/ 4) * ch, cw, ch).deflate(3);
          canvas.drawRect(r, Paint()..color = line.contains(i) ? const Color(0x55FFC107) : const Color(0x14241410));
          if (called.contains(l.card[i])) canvas.drawCircle(r.center, r.shortestSide * 0.42, strokeOf(const Color(0xFF0097A7), 3));
          losText(canvas, r, '${l.card[i]}', ink, size: 0.5);
        }
        if (line.isNotEmpty) canvas.drawRect(Rect.fromLTWH(0, 0, size.width, kh).deflate(1), strokeOf(gold, 3));
        losText(canvas, Rect.fromLTWH(0, kh, size.width, size.height * 0.06), 'ABRUFZAHLEN', const Color(0xFF3A1F6E), size: 0.7);
        final cy = kh + size.height * 0.06;
        final nh = size.height * 0.2 / 2;
        for (var i = 0; i < 10; i++) {
          final r = Rect.fromLTWH((i % 5) * size.width / 5, cy + (i ~/ 5) * nh, size.width / 5, nh).deflate(3);
          canvas.drawCircle(r.center, r.shortestSide / 2, Paint()..color = const Color(0xFFB2EBF2));
          losText(canvas, r, '${l.calls[i]}', ink, size: 0.55);
        }
        valueStrip(Rect.fromLTWH(0, cy + 2 * nh, size.width, size.height - cy - 2 * nh), l.value, line.isNotEmpty);
      case RubbelKind.kristallpfad:
        final gh = size.height * 0.82;
        final cw = size.width / 4, ch = gh / 4;
        final way = covered ? null : kristallWeg(l.grid);
        final won = way != null && l.grid[way.last] == 'Kristall';
        for (var i = 0; i < 16; i++) {
          final r = Rect.fromLTWH((i % 4) * cw, (i ~/ 4) * ch, cw, ch).deflate(3);
          canvas.drawRect(r, Paint()..color = way != null && way.contains(i) ? (won ? const Color(0x55FFC107) : const Color(0x33B71C1C)) : const Color(0x10241410));
          paintLosSymbol(canvas, r.deflate(r.shortestSide * 0.1), l.grid[i]);
          if (i == 0) losText(canvas, Rect.fromLTWH(r.left, r.top, r.width, r.height * 0.24), 'START', const Color(0xFF263238), size: 0.8);
        }
        valueStrip(Rect.fromLTWH(0, gh, size.width, size.height - gh), l.value, won);
      default:
        if (euAspect(l.sorte.kind) != null) {
          paintEuLos(canvas, size, l, covered: covered, field: field, mark: mark);
        } else if (weltAspect(l.sorte.kind) != null) {
          paintWeltLos(canvas, size, l, covered: covered, mark: mark, lauf: lauf);
        } else {
          paintMehrLos(canvas, size, l, covered: covered, mark: mark, phase: lauf >= 1 ? losSchritte(l) : (lauf * (losSchritte(l) + 1)).floor());
        }
    }

    if (!covered) return;
    // Silberne Rubbelschicht; freigerubbelte Stellen werden ausgestanzt
    final cf = rubbelCover(l.sorte.kind);
    final coverRect = Rect.fromLTRB(cf.left * size.width, cf.top * size.height, cf.right * size.width, cf.bottom * size.height);
    canvas.saveLayer(area, Paint());
    canvas.drawRRect(
      RRect.fromRectAndRadius(coverRect, const Radius.circular(10)),
      Paint()..shader = const LinearGradient(colors: [Color(0xFFE0E0E0), Color(0xFF9E9E9E), Color(0xFFD6D6D6)], begin: Alignment.topLeft, end: Alignment.bottomRight).createShader(coverRect),
    );
    final rng = math.Random(7);
    for (var i = 0; i < 60; i++) {
      canvas.drawCircle(Offset(coverRect.left + rng.nextDouble() * coverRect.width, coverRect.top + rng.nextDouble() * coverRect.height), 1.5, Paint()..color = const Color(0x55FFFFFF));
    }
    losText(canvas, coverRect, 'HIER RUBBELN', const Color(0x88616161), size: 0.1 * size.height / coverRect.height);
    final clear = Paint()..blendMode = BlendMode.clear;
    for (final p in scratch) {
      canvas.drawCircle(Offset(p.dx * size.width, p.dy * size.height), radius * size.width, clear);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RubbelPainter old) => true;
}

// ================================================================ Pull-Tabs

class PullTabScreen extends StatefulWidget {
  const PullTabScreen({super.key, this.seed});
  final int? seed;

  @override
  State<PullTabScreen> createState() => _PullTabScreenState();
}

class _PullTabScreenState extends State<PullTabScreen> {
  late final math.Random _rng = widget.seed == null ? math.Random.secure() : math.Random(widget.seed);
  PullSorte _sorte = pullSorten.first;
  PullTab? _tab;
  final Set<int> _open = {};
  bool _paid = false;
  String _message = 'Sorte wählen und Los kaufen';
  bool _big = false;

  AppScope get _app => AppScope.of(context);

  /// Beim ersten Aufbau festhalten: in dispose gibt es keinen Kontext mehr.
  late final Wallet _wallet = AppScope.of(context).wallet;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _wallet;
  }
  bool get _active => _tab != null && !_paid;

  void _buy() {
    if (!_app.wallet.spend(_sorte.price)) {
      setState(() => _message = 'Nicht genug Münzen');
      return;
    }
    _app.sfx.play(Sound.card);
    setState(() {
      _tab = makePullTab(_sorte, _rng);
      _open.clear();
      _paid = false;
      _big = false;
      _message = 'Laschen aufreißen!';
    });
  }

  void _pull(int i) {
    if (!_active || _open.contains(i)) return;
    _app.sfx.play(Sound.tick);
    setState(() => _open.add(i));
    if (_open.length == 5) _settle();
  }

  void _all() {
    if (!_active) return;
    setState(() => _open.addAll([0, 1, 2, 3, 4]));
    _settle();
  }

  void _settle() {
    final t = _tab!;
    final wallet = _app.wallet;
    wallet.credit(t.prize);
    debugLog.info('lose', '${t.sorte.name} für ${t.sorte.price}: ${t.prize > 0 ? 'Gewinn ${t.prize}' : 'Niete'} · Stand ${wallet.balance}');
    setState(() {
      _paid = true;
      _big = t.prize > 0;
      _message = t.prize > 0 ? '3 × ${pullSymbole[t.rows[t.winRow].first]}: +${formatCoins(t.prize)}' : 'Leider eine Niete';
    });
    _app.sfx.play(t.prize >= t.sorte.price * 10 ? Sound.bigWin : (t.prize > 0 ? Sound.win : Sound.lose));
    wallet.refillIfBroke(min: _sorte.price);
  }

  @override
  void dispose() {
    final t = _tab;
    if (t != null && !_paid) _wallet.credit(t.prize);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = _tab;
    final s = t?.sorte ?? _sorte;
    final light = Color(s.colors[1]);
    return GameFrame(
      minStake: _sorte.price,
      title: 'Pull-Tabs',
      guide: pullGuide(),
      child: _LosFrame(
        chooser: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: _LosAuswahl<PullSorte>(
              key: const ValueKey('loswahl'),
              sorten: [
                for (final s in pullSorten)
                  (wert: s, id: s.id, name: s.name, preis: s.price, info: 'Gewinnchance ${_odds(s.table)}', farben: s.colors, gruppe: ''),
              ],
              gewaehlt: _sorte,
              onWahl: _active
                  ? null
                  : (s) => setState(() {
                        _sorte = s;
                        _tab = null;
                        _open.clear();
                        _paid = false;
                        _big = false;
                        _message = 'Sorte wählen und Los kaufen';
                      }),
            ),
          ),
        ),
        ticket: Container(
          width: 340,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Color(s.colors[0]),
            borderRadius: BorderRadius.circular(10),
            boxShadow: const [BoxShadow(blurRadius: 12, color: Color(0x66000000))],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(s.name, style: const TextStyle(fontFamily: displayFont, fontSize: 28, color: Colors.white, shadows: [Shadow(blurRadius: 4)])),
              Text('Los ${losAmount(s.price)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              // Gewinnplan auf dem Los
              Container(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                decoration: BoxDecoration(color: const Color(0xFFFFF8E7), borderRadius: BorderRadius.circular(6)),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 2,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final e in s.pays.entries.toList().reversed)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var k = 0; k < 3; k++)
                            SizedBox.square(dimension: 16, child: CustomPaint(painter: _SymPainter(pullSymbole[e.key]))),
                          const SizedBox(width: 3),
                          Text(losAmount(e.value.amount * s.price), style: const TextStyle(color: Color(0xFF241410), fontWeight: FontWeight.w800, fontSize: 13)),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < 5; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: GestureDetector(
                    onTap: () => _pull(i),
                    child: SizedBox(
                      height: 62,
                      child: Stack(
                        children: [
                          // Fenster mit drei Symbolen
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF8E7),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: t != null && _paid && t.winRow == i ? const Color(0xFFFFB300) : const Color(0x33000000),
                                  width: t != null && _paid && t.winRow == i ? 3 : 1,
                                ),
                              ),
                              child: t == null || !_open.contains(i)
                                  ? null
                                  : Row(
                                      children: [
                                        for (final sym in t.rows[i])
                                          Expanded(child: CustomPaint(painter: _SymPainter(pullSymbole[sym]), child: const SizedBox.expand())),
                                      ],
                                    ),
                            ),
                          ),
                          // Lasche, die beim Aufreißen zur Seite gleitet
                          AnimatedPositioned(
                            // nur das Aufreißen ist animiert, beim neuen Los sitzt die Lasche sofort wieder
                            duration: Duration(milliseconds: t != null && _open.contains(i) ? 280 : 0),
                            curve: Curves.easeIn,
                            top: 0,
                            bottom: 0,
                            left: t != null && _open.contains(i) ? 320 : 0,
                            width: 316,
                            child: AnimatedOpacity(
                              duration: Duration(milliseconds: t != null && _open.contains(i) ? 280 : 0),
                              opacity: t != null && _open.contains(i) ? 0 : 1,
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(colors: [light, Color.lerp(light, Colors.white, 0.4)!]),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0x55000000)),
                                ),
                                alignment: Alignment.center,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const SizedBox(width: 8),
                                    Text(t == null ? '' : 'AUFREISSEN  ›', style: const TextStyle(color: Color(0xFF241410), fontWeight: FontWeight.w800, letterSpacing: 1)),
                                    // Perforation
                                    Container(width: 2, margin: const EdgeInsets.symmetric(vertical: 6), color: const Color(0x55000000)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        message: _message,
        big: _big,
        buttons: [
          if (_active)
            ActionButton(primary: true, label: 'Alle aufreißen', onPressed: _all)
          else
            ActionButton(primary: true, label: 'Los kaufen: ${formatCoins(_sorte.price)}', onPressed: _buy),
        ],
      ),
    );
  }
}

class _SymPainter extends CustomPainter {
  _SymPainter(this.name);
  final String name;

  @override
  void paint(Canvas canvas, Size size) => paintLosSymbol(canvas, Offset.zero & size, name);

  @override
  bool shouldRepaint(_SymPainter old) => old.name != name;
}
