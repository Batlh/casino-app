import 'package:flutter/material.dart';

/// Aussehen, das überall gilt und von gemalten Karten und Würfeln direkt gelesen wird. Gesetzt aus den Einstellungen.

/// Vierfarbenblatt: Karo blau, Kreuz grün, damit sich alle vier Farben unterscheiden.
final vierfarben = ValueNotifier<bool>(false);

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
