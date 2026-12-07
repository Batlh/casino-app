// Kettenversuch Stufe 3: gesamte Flipper-Suite mit glatten Wandketten (PinballTable.debugSmoothChains = true):
// B-Test (2400 Starts, 1933/2310, Abschussreihe, 480 Starts) und alle Bestandstische (pinball_test, pinball_stuck_test).
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/pinball/pinball_table.dart';

import 'neonstadt_v10_b_test.dart' as b;
import 'pinball_stuck_test.dart' as stuck;
import 'pinball_test.dart' as pin;

void main() {
  setUpAll(() => PinballTable.debugSmoothChains = true);
  tearDownAll(() => PinballTable.debugSmoothChains = false);
  test('Kette ist eingeschaltet', () => expect(PinballTable.debugSmoothChains, isTrue));
  group('B-Test mit Kette', b.main);
  group('Bestandstische mit Kette', pin.main);
  group('Hänger mit Kette', stuck.main);
}
