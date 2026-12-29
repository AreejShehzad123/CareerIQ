import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_harness.dart';

/// Tall screens put a whole page in view, so nothing hides below the fold.
const _tall = 6000.0;

const layoutCases = <(String, Size, double)>[
  ('small phone 320', Size(320, _tall), 1),
  ('phone 360 with large text', Size(360, _tall), 1.3),
  ('phone 412', Size(412, _tall), 1),
  ('landscape phone', Size(740, 360), 1),
  ('large phone 600', Size(600, _tall), 1),
  ('tablet 768', Size(768, _tall), 1),
  ('small laptop 920', Size(920, _tall), 1),
  ('laptop 1100', Size(1100, _tall), 1.15),
  ('desktop 1440', Size(1440, _tall), 1),
];

/// One test per route: renders it at every size and fails on any overflow,
/// layout assertion or build exception.
void layoutSuite(String? account, List<String> routes) {
  setUpAll(loadRealFonts);

  for (final route in routes) {
    testWidgets('$route fits every screen (${account ?? 'visitor'})', (tester) async {
      addTearDown(() => harnessTearDown(tester));
      final failures = <String>[];
      for (final (name, size, scale) in layoutCases) {
        final app = AppHarness(tester, FakeBackend(account));
        final errors = await app.collectErrors(() async {
          await app.open(route, size: size, textScale: scale);
          await app.close();
        });
        failures.addAll(errors.toSet().map((e) => '[$name] $e'));
      }
      expect(failures, isEmpty, reason: failures.join('\n'));
    });
  }
}
