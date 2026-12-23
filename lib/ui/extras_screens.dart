import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/debug_log.dart';
import '../core/net/lan.dart';
import '../core/net/lan_table.dart';
import '../core/scope.dart';
import '../core/settings.dart';
import '../core/sfx.dart';
import '../core/stil.dart';
import '../core/theme.dart';
import '../games/claw/claw_art.dart';
import '../games/claw/claw_engine.dart';
import '../games/extra/kit.dart' show ArtPaint;
import '../games/lose/lose_art.dart' show paintWuerfel;
import 'card_art.dart';
import 'widgets.dart';

/// Rahmen für die Seiten außerhalb der Spiele.
class _Seite extends StatelessWidget {
  const _Seite({required this.titel, required this.kinder});
  final String titel;
  final List<Widget> kinder;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(backgroundColor: p.bg, foregroundColor: p.ink, title: FittedBox(child: Text(titel)), actions: const [Padding(padding: EdgeInsets.only(right: 10), child: Center(child: SizedBox(width: 130, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: BalanceBadge()))))]),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 820), child: ListView(padding: const EdgeInsets.all(16), children: kinder)),
        ),
      ),
    );
  }
}

Widget _titel(BuildContext context, String t, [String? unter]) {
  final p = Palette.of(context);
  return Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 8),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(t, style: TextStyle(color: p.ink, fontSize: 20, fontWeight: FontWeight.w800)),
      if (unter != null) Text(unter, style: TextStyle(color: p.inkSoft, fontSize: 15)),
    ]),
  );
}

// ================================================================ Münzen-Laden

/// Eine Ware: Art (ruecken, tisch, wuerfel), Index und Preis.
class Ware {
  const Ware(this.art, this.index, this.name, this.preis);
  final String art;
  final int index;
  final String name;
  final int preis;
  String get id => '$art$index';
}

final ladenWaren = <Ware>[
  for (final (i, n) in kartenRuecken.indexed) Ware('ruecken', i, n, i < 3 ? 0 : 2000 + (i - 3) * 1500),
  for (final (i, t) in tischFarben.indexed) Ware('tisch', i, t.$1, i == 0 ? 0 : 2500 + (i - 1) * 1000),
  for (final (i, w) in wuerfelStile.indexed) Ware('wuerfel', i, w.$1, i == 0 ? 0 : 1500 + (i - 1) * 1500),
];

Set<String> ladenBesitz(Settings s) => {
      for (final w in ladenWaren) if (w.preis == 0) w.id,
      ...switch (s.loadGame('laden')?['besitz']) { final List l => [for (final x in l) '$x'], _ => const <String>[] },
    };

class LadenScreen extends StatelessWidget {
  const LadenScreen({super.key});

  static int gewaehlt(Settings s, String art) => switch (art) { 'ruecken' => s.cardBack, 'tisch' => s.tisch, _ => s.wuerfel };
  static void waehle(Settings s, Ware w) {
    switch (w.art) {
      case 'ruecken':
        s.cardBack = w.index;
      case 'tisch':
        s.tisch = w.index;
      default:
        s.wuerfel = w.index;
    }
  }

  void _tipp(BuildContext context, Ware w) {
    final app = AppScope.of(context);
    final besitz = ladenBesitz(app.settings);
    if (!besitz.contains(w.id)) {
      if (!app.wallet.spend(w.preis)) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dafür reichen deine Münzen noch nicht')));
        return;
      }
      app.settings.saveGame('laden', {
        'besitz': [for (final x in {...besitz, w.id}) x],
      });
      app.sfx.play(Sound.coin);
    } else {
      app.sfx.play(Sound.tick);
    }
    waehle(app.settings, w);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = Palette.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([app.settings, app.wallet]),
      builder: (context, _) {
        final besitz = ladenBesitz(app.settings);
        Widget karte(Ware w) {
          final an = gewaehlt(app.settings, w.art) == w.index, hat = besitz.contains(w.id);
          return SizedBox(
            width: 113,
            child: Material(
              color: p.panel,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: an ? p.accent : p.panelEdge, width: an ? 3 : 1.5)),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _tipp(context, w),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(
                      height: 78,
                      width: 96,
                      child: switch (w.art) {
                        'ruecken' => Center(child: ClipRRect(borderRadius: BorderRadius.circular(5), child: CustomPaint(size: const Size(78 * cardAspect, 78), painter: CardBackPainter(w.index)))),
                        'tisch' => ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: CustomPaint(painter: w.index == 0 ? FeltPainter(p.felt, p.feltEdge) : FeltPainter(tischFarben[w.index].$2, tischFarben[w.index].$3)),
                          ),
                        _ => CustomPaint(painter: ArtPaint((c, s) => paintWuerfel(c, Offset.zero & s, 5, stil: w.index))),
                      },
                    ),
                    const SizedBox(height: 6),
                    FittedBox(child: Text(w.name, style: TextStyle(color: p.ink, fontWeight: FontWeight.w700))),
                    FittedBox(
                      child: Text(an ? 'Ausgewählt' : (hat ? 'Gehört dir' : '${formatCoins(w.preis)} Münzen'),
                          style: TextStyle(color: an || !hat ? p.accent : p.inkSoft, fontSize: 13, fontWeight: FontWeight.w700)),
                    ),
                  ]),
                ),
              ),
            ),
          );
        }

        List<Widget> regal(String art) => [Wrap(spacing: 9, runSpacing: 10, children: [for (final w in ladenWaren) if (w.art == art) karte(w)])];
        return _Seite(titel: 'Münzen-Laden', kinder: [
          Text('Hier gibt es Verzierungen für deine Spielmünzen. Einmal gekauft, gehören sie dir und lassen sich jederzeit wechseln. Echtes Geld kommt nirgends vor.', style: TextStyle(color: p.inkSoft, fontSize: 15)),
          _titel(context, 'Kartenrücken'),
          ...regal('ruecken'),
          _titel(context, 'Tischfarben', 'Für alle Spiele mit Filztisch'),
          ...regal('tisch'),
          _titel(context, 'Würfel', 'Für Zehntausend, Mäxchen, Schocken und die Würfel auf den Losen'),
          ...regal('wuerfel'),
        ]);
      },
    );
  }
}

// ================================================================ Vitrine

/// Einen am Greifautomaten gewonnenen Preis in die Vitrine stellen.
void vitrineLege(Settings s, int sorte) {
  final v = vitrine(s);
  v[sorte]++;
  s.saveGame('vitrine', {'anzahl': v});
}

List<int> vitrine(Settings s) {
  final l = s.loadGame('vitrine')?['anzahl'];
  return [for (var i = 0; i < prizeKinds.length; i++) l is List && i < l.length ? (l[i] as num).toInt() : 0];
}

class VitrineScreen extends StatelessWidget {
  const VitrineScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final v = vitrine(AppScope.of(context).settings);
    final summe = v.fold(0, (a, b) => a + b);
    return _Seite(titel: 'Vitrine', kinder: [
      Text(
        summe == 0 ? 'Noch leer. Jeder Preis, den du an einem der beiden Greifautomaten gewinnst, steht danach hier.' : 'Deine Preise von den Greifautomaten: $summe Stück, ${v.where((x) => x > 0).length} von ${v.length} Sorten.',
        style: TextStyle(color: p.inkSoft, fontSize: 15),
      ),
      const SizedBox(height: 12),
      for (final (i, k) in prizeKinds.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${k.name}: ${v[i]}', style: TextStyle(color: p.ink, fontSize: 17, fontWeight: FontWeight.w800)),
            SizedBox(height: 84, child: CustomPaint(painter: ArtPaint((c, s) => _regal(c, s, i, v[i])))),
          ]),
        ),
    ]);
  }

  static void _regal(Canvas c, Size s, int sorte, int n) {
    final r = Offset.zero & s;
    c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(8)), Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3A2116), Color(0xFF5A3420)]).createShader(r));
    c.drawRect(Rect.fromLTWH(0, s.height - 12, s.width, 12), Paint()..color = const Color(0xFF8D5A2B));
    const g = 52.0;
    final platz = math.max(1, ((s.width - 16) / (g * 1.05)).floor());
    if (n == 0) {
      paintClawPrize(c, Offset(8 + g / 2, s.height - 12 - g * 0.5), g, sorte, dim: 0.85);
      return;
    }
    final zeig = math.min(n, platz);
    for (var k = 0; k < zeig; k++) {
      paintClawPrize(c, Offset(8 + g / 2 + k * g * 1.05, s.height - 12 - g * 0.5), g, sorte);
    }
    c.drawRect(Rect.fromLTWH(0, 0, s.width, s.height), Paint()..shader = const LinearGradient(colors: [Color(0x22FFFFFF), Color(0x00FFFFFF), Color(0x18FFFFFF)]).createShader(r));
  }
}

// ================================================================ Spieleabend

/// Punktetafel für einen Abend mit mehreren Leuten: Wer wie gut war, wird nach jedem Spiel eingetragen.
class SpieleabendScreen extends StatefulWidget {
  const SpieleabendScreen({super.key});
  @override
  State<SpieleabendScreen> createState() => _SpieleabendState();
}

class _SpieleabendState extends State<SpieleabendScreen> {
  static const _id = 'spieleabend';
  final _neu = TextEditingController(), _spiel = TextEditingController();
  List<String> _leute = [];

  /// Je Runde: Spielname und Punkte je Person.
  List<(String, Map<String, int>)> _runden = [];
  final List<String> _platz = [];
  bool _geladen = false;

  Settings get _st => AppScope.of(context).settings;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_geladen) return;
    _geladen = true;
    final d = _st.loadGame(_id);
    if (d == null) return;
    try {
      _lies(d);
    } catch (_) {
      _st.clearGame(_id);
      _leute = [];
      _runden = [];
    }
  }

  @override
  void dispose() {
    unawaited(_schliesse());
    _neu.dispose();
    _spiel.dispose();
    _adresse.dispose();
    super.dispose();
  }

  Map<String, Object?> get _daten => {
        'leute': _leute,
        'runden': [for (final (s, p) in _runden) {'spiel': s, 'punkte': p}],
      };

  void _lies(Map<dynamic, dynamic> d) {
    final leute = [for (final x in d['leute'] as List) '$x'];
    final runden = [
      for (final r in d['runden'] as List) ('${(r as Map)['spiel']}', {for (final e in (r['punkte'] as Map).entries) '${e.key}': (e.value as num).toInt()}),
    ];
    _leute = leute;
    _runden = runden;
    _platz.removeWhere((n) => !leute.contains(n));
  }

  void _sichere() {
    if (_gast != null) return;
    _st.saveGame(_id, _daten);
    _host?.lan.broadcast({'t': 'abend', ..._daten});
  }

  // ---------------------------------------------------------------- WLAN

  // Ein Gerät führt die Tafel, alle anderen sehen sie und dürfen Namen und Spiele eintragen.
  NetTableHost? _host;
  NetTableGuest? _gast;
  LanBrowser? _suche;
  StreamSubscription<Object?>? _abo;
  List<LanTable> _tische = [];
  List<String> _adressen = [];
  final _adresse = TextEditingController();
  String _netz = '';
  bool _da = false; // als Gast: Stand ist angekommen

  Future<void> _schliesse() async {
    final a = _abo, h = _host, g = _gast, s = _suche;
    _abo = null;
    _host = null;
    _gast = null;
    _suche = null;
    await a?.cancel();
    await h?.close();
    await g?.close();
    await s?.close();
  }

  Future<void> _teile() async {
    final n = '${_st.loadGame('netz')?['name'] ?? ''}'.trim();
    final h = NetTableHost(game: 'spieleabend', hostName: n.isEmpty ? (_leute.isEmpty ? 'Spieleabend' : _leute.first) : n, info: 'Spieleabend');
    h.onMove = (s, m) {
      if (!mounted) return;
      switch (m['t']) {
        case 'dazu':
          _nimmAuf('${m['name']}');
        case 'runde':
          final platz = [for (final x in m['platz'] as List) '$x'];
          if (platz.length == _leute.length && platz.toSet().containsAll(_leute)) _trageEin('${m['spiel']}', platz);
      }
    };
    try {
      await h.open();
    } catch (e) {
      debugLog.warn('netz', 'Spieleabend teilen: $e');
      await h.close();
      if (mounted) setState(() => _netz = 'Die Tafel konnte nicht geteilt werden');
      return;
    }
    final adr = await localAddresses();
    if (!mounted) return h.close();
    _abo = h.changed.listen((_) {
      // Wer neu dazukommt, bekommt den ganzen Stand
      h.lan.broadcast({'t': 'abend', ..._daten});
      if (mounted) setState(() {});
    });
    setState(() {
      _host = h;
      _adressen = adr;
      _netz = '';
    });
  }

  Future<void> _sucheTafel() async {
    final b = LanBrowser('spieleabend');
    await b.start();
    if (!mounted) return b.close();
    _abo = b.tables.listen((t) {
      if (mounted) setState(() => _tische = t);
    });
    setState(() {
      _suche = b;
      _tische = b.current;
      _netz = '';
    });
  }

  Future<void> _tritt(String adresse, int port) async {
    final n = '${_st.loadGame('netz')?['name'] ?? ''}'.trim();
    final g = NetTableGuest(n.isEmpty ? 'Gast' : n);
    g.onMessage = (m) {
      if (!mounted || m['t'] != 'abend') return;
      try {
        setState(() {
          _lies(m);
          _da = true;
        });
      } catch (e) {
        debugLog.warn('netz', 'Spieleabend: $e');
      }
    };
    try {
      await g.join(adresse, port);
    } catch (e) {
      debugLog.warn('netz', 'Spieleabend beitreten: $e');
      await g.close();
      if (mounted) setState(() => _netz = 'Keine Tafel unter dieser Adresse');
      return;
    }
    await _schliesse();
    if (!mounted) return g.close();
    _abo = g.changed.listen((_) {
      if (mounted && !g.lan.connected) _verlasse('Die Tafel wird nicht mehr geteilt');
    });
    setState(() => _gast = g);
  }

  Future<void> _verlasse([String text = '']) async {
    final gast = _gast != null;
    final zu = _schliesse();
    setState(() {
      _netz = text;
      _tische = [];
      _da = false;
      if (gast) {
        // Zurück zur eigenen Tafel auf diesem Gerät
        _leute = [];
        _runden = [];
        _platz.clear();
        final d = _st.loadGame(_id);
        if (d != null) _lies(d);
      }
    });
    await zu;
  }

  List<Widget> _wlan(BuildContext context, TextStyle stil) => [
        _titel(context, 'Im WLAN', _host != null ? 'Deine Tafel ist offen' : _gast != null ? 'Du siehst die Tafel eines anderen Geräts' : 'Alle sehen dieselbe Tafel auf ihrem eigenen Gerät'),
        if (_host case final h?) ...[
          Text(h.seats.isEmpty ? 'Noch niemand verbunden' : 'Verbunden: ${h.seats.values.map((s) => s.name).join(', ')}', style: stil),
          Text('Von Hand beitreten: ${_adressen.isEmpty ? '–' : _adressen.map((a) => '$a:${h.lan.port}').join(' oder ')}', style: stil.copyWith(fontSize: 14)),
          const SizedBox(height: 8),
        ],
        if (_suche != null) ...[
          if (_tische.isEmpty) Text('Suche im WLAN …', style: stil),
          for (final t in _tische)
            Card(child: ListTile(title: Text(t.name), subtitle: Text(t.address), trailing: const Icon(Icons.login), onTap: () => _tritt(t.address, t.port))),
          TextField(controller: _adresse, style: stil, keyboardType: TextInputType.url, decoration: const InputDecoration(isDense: true, hintText: 'Von Hand: Adresse:Port')),
          const SizedBox(height: 8),
        ],
        if (_netz.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_netz, style: stil)),
        Wrap(spacing: 10, runSpacing: 10, children: [
          if (_host == null && _gast == null && _suche == null) ...[
            ActionButton(label: 'Tafel teilen', onPressed: _teile),
            ActionButton(label: 'Tafel ansehen', onPressed: _sucheTafel),
          ] else ...[
            if (_suche != null)
              ActionButton(
                label: 'Verbinden',
                onPressed: () {
                  final t = _adresse.text.trim().split(':');
                  final port = t.length == 2 ? int.tryParse(t[1]) : null;
                  if (port != null) _tritt(t[0], port);
                },
              ),
            ActionButton(label: _host != null ? 'Nicht mehr teilen' : 'Verlassen', onPressed: _verlasse),
          ],
        ]),
      ];

  void _dazu() {
    final n = _neu.text.trim();
    if (n.isEmpty) return;
    if (_gast case final g?) {
      g.send({'t': 'dazu', 'name': n});
      _neu.clear();
      return;
    }
    if (_nimmAuf(n)) _neu.clear();
  }

  bool _nimmAuf(String name) {
    var n = name.trim();
    if (n.length > 24) n = n.substring(0, 24);
    if (n.isEmpty || _leute.contains(n) || _leute.length >= 10) return false;
    setState(() => _leute.add(n));
    _platz.clear();
    _sichere();
    return true;
  }

  int _summe(String n) => _runden.fold(0, (a, r) => a + (r.$2[n] ?? 0));

  void _eintragen() {
    if (_gast case final g?) {
      g.send({'t': 'runde', 'spiel': _spiel.text, 'platz': _platz});
    } else {
      _trageEin(_spiel.text, [..._platz]);
    }
    setState(() {
      _platz.clear();
      _spiel.clear();
    });
  }

  void _trageEin(String spiel, List<String> platz) {
    final s = spiel.trim(), n = platz.length;
    setState(() {
      // Letzter Platz 0 Punkte, darüber je einer mehr, der Sieger bekommt einen extra
      _runden.add((
        s.isEmpty ? 'Runde ${_runden.length + 1}' : (s.length > 40 ? s.substring(0, 40) : s),
        {for (final (i, l) in platz.indexed) l: n - 1 - i + (i == 0 ? 1 : 0)},
      ));
    });
    _sichere();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final rang = [..._leute]..sort((a, b) => _summe(b) - _summe(a));
    final stil = TextStyle(color: p.ink, fontSize: 16);
    return _Seite(titel: 'Spieleabend', kinder: [
      Text('Punktetafel für euren Abend. Spielt, was ihr wollt, am selben Gerät oder im WLAN, und tragt nach jedem Spiel die Reihenfolge ein. Der Stand bleibt auf diesem Gerät gespeichert.', style: TextStyle(color: p.inkSoft, fontSize: 15)),
      if (_gast != null && !_da) Text('Warte auf die Tafel …', style: stil),
      _titel(context, 'Wer spielt mit?', 'Bis zu zehn Leute'),
      Row(children: [
        Expanded(child: TextField(controller: _neu, style: stil, decoration: const InputDecoration(isDense: true, hintText: 'Name'), onSubmitted: (_) => _dazu())),
        const SizedBox(width: 10),
        ActionButton(label: 'Dazu', onPressed: _dazu),
      ]),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final n in _leute)
          InputChip(
            label: Text(n),
            onDeleted: _gast != null ? null : () {
              setState(() {
                _leute.remove(n);
                _platz.remove(n);
              });
              _sichere();
            },
          ),
      ]),
      if (_leute.length >= 2) ...[
        _titel(context, 'Tabelle', _runden.isEmpty ? null : '${_runden.length} ${_runden.length == 1 ? 'Spiel' : 'Spiele'}'),
        for (final (i, n) in rang.indexed)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(color: p.panel, borderRadius: BorderRadius.circular(10), border: Border.all(color: i == 0 && _runden.isNotEmpty ? p.accent : p.panelEdge, width: 2)),
            child: Row(children: [
              SizedBox(width: 34, child: Text('${1 + rang.where((x) => _summe(x) > _summe(n)).length}.', style: stil.copyWith(fontWeight: FontWeight.w800))),
              Expanded(child: Text(n, overflow: TextOverflow.ellipsis, style: stil.copyWith(fontWeight: FontWeight.w700))),
              Text('${_summe(n)} ${_summe(n) == 1 ? 'Punkt' : 'Punkte'}', style: TextStyle(color: p.accent, fontSize: 16, fontWeight: FontWeight.w800)),
            ]),
          ),
        _titel(context, 'Spiel eintragen', _platz.length < _leute.length ? 'Tippt die Namen in der Reihenfolge an, der Sieger zuerst' : 'Reihenfolge steht'),
        TextField(controller: _spiel, style: stil, decoration: const InputDecoration(isDense: true, hintText: 'Welches Spiel? (freiwillig)')),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final n in _leute)
            ChoiceChip(
              label: Text(_platz.contains(n) ? '${_platz.indexOf(n) + 1}. $n' : n),
              selected: _platz.contains(n),
              onSelected: (_) => setState(() => _platz.contains(n) ? _platz.remove(n) : _platz.add(n)),
            ),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 10, runSpacing: 10, children: [
          ActionButton(primary: true, label: 'Eintragen', onPressed: _platz.length == _leute.length ? _eintragen : null),
          if (_gast == null && _runden.isNotEmpty)
            ActionButton(
                label: 'Letztes löschen',
                onPressed: () {
                  setState(() => _runden.removeLast());
                  _sichere();
                }),
          if (_gast == null && _runden.isNotEmpty)
            ActionButton(
                label: 'Neuer Abend',
                onPressed: () async {
                  final ja = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: const Text('Neuer Abend?'),
                      content: const Text('Alle eingetragenen Spiele werden gelöscht, die Namen bleiben.'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
                        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Löschen')),
                      ],
                    ),
                  );
                  if (ja != true || !mounted) return;
                  setState(() => _runden.clear());
                  _sichere();
                }),
        ]),
        if (_runden.isNotEmpty) _titel(context, 'Verlauf'),
        for (final (s, pt) in _runden.reversed)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text('$s: ${(pt.entries.toList()..sort((a, b) => b.value - a.value)).map((e) => '${e.key} ${e.value}').join(', ')}', style: TextStyle(color: p.inkSoft, fontSize: 15)),
          ),
      ],
      ..._wlan(context, stil),
    ]);
  }
}
