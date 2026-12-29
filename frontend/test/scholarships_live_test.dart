import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';
import 'support/layout_suite.dart';

final _live = {
  'slug': 'live-laidlaw',
  'name': 'Laidlaw Women\u2019s Leadership MBA Scholarships at Top European Business Schools',
  'provider': 'Laidlaw Foundation and partner universities in several countries',
  'level': 'masters',
  'country': 'UK, France, Spain, Switzerland',
  'funding_type': 'partial',
  'amount_usd': 0,
  'deadline': '',
  'deadline_text': 'Coincides with MBA admission rounds of each school',
  'eligibility': 'Women with financial need and leadership potential. ' * 5,
  'application_url': 'https://www.scholars4dev.com/laidlaw/',
  'source': 'Scholars4Dev',
  'is_live': true,
};
final _curated = {
  'slug': 'daad', 'name': 'DAAD', 'provider': 'DAAD', 'level': 'masters_phd', 'country': 'Germany',
  'funding_type': 'full', 'amount_usd': 30000, 'deadline': '2099-10-31',
  'eligibility': 'Degree holders.', 'application_url': 'https://www.daad.de/en/', 'is_live': false,
};

FakeBackend _backend() => FakeBackend('full')
  ..overrides['GET /scholarships'] = ((_) => FakeBackend.json({'items': [_live, _curated]}))
  ..overrides['GET /scholarships/stats'] = ((_) => FakeBackend.json({
        'total': 40, 'live_count': 15, 'fully_funded': 20, 'local': 10, 'international': 30,
      }));

void main() {
  setUpAll(loadRealFonts);

  testWidgets('every button opens its own website', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final launched = <String>[];
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      launched.add((call.arguments as Map)['url'] as String);
      return true;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

    final app = AppHarness(tester, _backend());
    final errors = await app.collectErrors(() => app.open('/scholarships', size: const Size(1440, 2000)));
    expect(errors, isEmpty);
    expect(find.text('Live now'), findsOneWidget);
    expect(find.text('LIVE'), findsOneWidget); // not on the curated card
    expect(find.text('via Scholars4Dev'), findsOneWidget);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    for (var i = 0; i < 2; i++) {
      final at = tester.getCenter(find.text('View details').at(i));
      await mouse.moveTo(at);
      await app.settle();
      await mouse.down(at);
      await mouse.up();
      await app.settle();
    }
    expect(launched, ['https://www.scholars4dev.com/laidlaw/', 'https://www.daad.de/en/']);
    await app.close();
  });

  testWidgets('live cards fit every screen', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final failures = <String>[];
    for (final (name, size, scale) in layoutCases) {
      final app = AppHarness(tester, _backend());
      final errors = await app.collectErrors(() async {
        await app.open('/scholarships', size: size, textScale: scale);
        await app.close();
      });
      failures.addAll(errors.toSet().map((e) => '[$name] $e'));
    }
    expect(failures, isEmpty, reason: failures.join('\n'));
  });
}
