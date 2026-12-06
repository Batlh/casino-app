import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'debug_log.dart';

/// Münzkonto. Münzen haben keinen Geldwert und lassen sich weder kaufen
/// noch auszahlen.
class Wallet extends ChangeNotifier {
  Wallet(SharedPreferences prefs, {DateTime Function()? clock})
      : _prefs = prefs,
        _clock = clock ?? DateTime.now,
        tournament = false {
    _balance = prefs.getInt(_balanceKey) ?? startBalance;
    _lastBonus = prefs.getString(_bonusKey);
    // Offene Lose aus einer abgebrochenen Sitzung (App beendet, bevor aufgedeckt wurde): genau einmal gutschreiben
    for (final k in prefs.getKeys().where((k) => k.startsWith(_pendingPrefix)).toList()) {
      final amount = prefs.getInt(k) ?? 0;
      prefs.remove(k);
      if (amount > 0) {
        _balance += amount;
        prefs.setInt(_balanceKey, _balance);
        debugLog.info('münzen', 'Offenes Los aus der letzten Sitzung gutgeschrieben: +$amount');
      }
    }
  }

  /// Turnierchips am Netztisch: nur im Speicher, kein Tagesbonus, kein Nachfüllen (wer pleite ist, ist raus).
  Wallet.tournament(int chips)
      : _prefs = null,
        _clock = DateTime.now,
        tournament = true {
    _balance = chips;
  }

  final bool tournament;

  static const startBalance = 5000;
  static const dailyBonus = 1000;
  static const refillAmount = 2000;

  /// Kleinster Einsatz in allen Spielen. Darunter wird nachgefüllt.
  static const minBet = 10;

  static const _balanceKey = 'wallet.balance';
  static const _pendingPrefix = 'wallet.pending.';
  static const _bonusKey = 'wallet.lastBonus';

  final SharedPreferences? _prefs;
  final DateTime Function() _clock;
  late int _balance;
  String? _lastBonus;

  /// Zählt hoch, sobald nachgefüllt wurde. Die Oberfläche zeigt dann einen Hinweis.
  final ValueNotifier<int> refills = ValueNotifier<int>(0);

  /// Wie viel zuletzt nachgefüllt wurde.
  int lastRefill = refillAmount;

  int get balance => _balance;

  String get _today {
    final d = _clock();
    return '${d.year}-${d.month}-${d.day}';
  }

  bool get bonusAvailable => !tournament && _lastBonus != _today;

  bool canAfford(int amount) => amount <= _balance;

  /// Zieht den Einsatz ab. Liefert false, wenn das Guthaben nicht reicht.
  /// Beobachter für Statistik und Erfolge (setzt Progress).
  void Function(int amount)? onSpend;
  void Function(int amount)? onCredit;
  void Function()? onBonus;

  bool spend(int amount) {
    if (amount <= 0 || amount > _balance) {
      _log('Einsatz $amount abgelehnt');
      return false;
    }
    _set(_balance - amount);
    _log('Einsatz −$amount');
    onSpend?.call(amount);
    return true;
  }

  void credit(int amount) {
    if (amount <= 0) return;
    _set(_balance + amount);
    _log('Gewinn +$amount');
    onCredit?.call(amount);
  }

  /// Merkt sich den schon feststehenden Gewinn eines gekauften, noch nicht aufgedeckten Loses ([slot] je Spiel).
  /// Wird die App vor dem Aufdecken beendet, schreibt der nächste Start ihn genau einmal gut.
  void holdPending(String slot, int amount) => _prefs?.setInt('$_pendingPrefix$slot', amount);

  /// Schreibt den gemerkten Gewinn gut und löscht den Merker. Ein zweiter Aufruf bewirkt nichts.
  int settlePending(String slot, int amount) {
    final key = '$_pendingPrefix$slot';
    if (_prefs != null && !_prefs.containsKey(key)) return 0;
    _prefs?.remove(key);
    credit(amount);
    return amount;
  }

  /// Belohnung (Tagesaufgabe, Erfolg): Münzen dazu, zählt aber nicht als Gewinn eines Spiels.
  void addReward(int amount) {
    if (amount <= 0) return;
    _set(_balance + amount);
    _log('Belohnung +$amount');
  }

  /// Schreibt den Tagesbonus gut. Liefert den Betrag, oder 0 wenn er schon abgeholt ist.
  int claimBonus() {
    if (!bonusAvailable) return 0;
    _lastBonus = _today;
    _prefs?.setString(_bonusKey, _lastBonus!);
    _set(_balance + dailyBonus);
    _log('Tagesbonus +$dailyBonus');
    onBonus?.call();
    return dailyBonus;
  }

  /// Am Ende einer Runde und beim Öffnen eines Spiels aufrufen. Wer den kleinsten Einsatz des Spiels ([min])
  /// nicht mehr bezahlen kann, bekommt neue Münzen, mindestens so viele, dass es wieder reicht.
  bool refillIfBroke({int min = minBet}) {
    final need = math.max(min, minBet);
    if (tournament || _balance >= need) return false;
    lastRefill = math.max(refillAmount, need - _balance);
    _set(_balance + lastRefill);
    _log('Nachgefüllt +$lastRefill');
    refills.value++;
    return true;
  }

  void _log(String what) =>
      debugLog.detail(tournament ? 'turnier.chips' : 'münzen', '${debugLog.screen}: $what, Stand $_balance');

  void _set(int value) {
    _balance = value;
    _prefs?.setInt(_balanceKey, value);
    notifyListeners();
  }

  @override
  void dispose() {
    refills.dispose();
    super.dispose();
  }
}
