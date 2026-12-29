import 'package:careeriq/features/internships/internships_models.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';
import 'support/layout_suite.dart';

final _live = {
  'slug': 'live-acme-data-intern',
  'title': 'Graphic Design and Content Creation Intern (remote position)',
  'company': 'Center for International Sustainable Development Law',
  'location': 'Remote (Pakistan + 101 more)',
  'mode': 'remote',
  'duration_months': null,
  'stipend_pkr': 0,
  'is_paid': true,
  'salary_text': 'USD 15,000-20,000/yr',
  'deadline': '2099-01-01',
  'requirements': <String>[],
  'responsibilities': 'Work with a distributed team on real projects. ' * 6,
  'apply_url': 'https://himalayas.app/companies/acme/jobs/data-intern',
  'is_live': true,
  'source': 'Himalayas',
  'fetched_at':
      DateTime.now().toUtc().subtract(const Duration(hours: 3, minutes: 5)).toIso8601String(),
};

final _featured = {
  'slug': 'systems-ltd',
  'title': 'Software Engineering Intern',
  'company': 'Systems Limited',
  'location': 'Lahore',
  'mode': 'onsite',
  'duration_months': 3,
  'stipend_pkr': 50000,
  'is_paid': true,
  'deadline': '2099-02-28',
  'requirements': ['Git basics'],
  'apply_url': 'https://www.systemsltd.com/careers',
  'is_live': false,
};

FakeBackend _backend() => FakeBackend('full')
  ..overrides['GET /internships'] = ((_) => FakeBackend.json({
        'items': [_live, _featured],
      }))
  ..overrides['GET /internships/stats'] = ((_) => FakeBackend.json({
        'total': 54, 'live_count': 29, 'featured_count': 25,
        'paid': 27, 'remote': 33, 'hybrid': 9,
      }));

void main() {
  setUpAll(loadRealFonts);

  test('updatedAgo', () {
    final now = DateTime.utc(2026, 1, 2, 12);
    String at(Duration age) => updatedAgo(now.subtract(age), now: now);
    expect(at(const Duration(seconds: 20)), 'Updated just now');
    expect(at(const Duration(minutes: 5)), 'Updated 5 minutes ago');
    expect(at(const Duration(minutes: 61)), 'Updated 1 hour ago');
    expect(at(const Duration(hours: 50)), 'Updated 2 days ago');
  });

  testWidgets('shows badges, counts and age, and Apply opens the link', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final launched = <String>[];
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      launched.add((call.arguments as Map)['url'] as String);
      return true;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

    final app = AppHarness(tester, _backend());
    // The start page shows first; its layout problems belong to its own test.
    final errors = await app.collectErrors(
      () => app.open('/internships', size: const Size(1440, 2000)),
    );
    expect(errors, isEmpty);
    expect(find.text('29 Live | 25 Featured'), findsOneWidget);
    expect(find.text('LIVE'), findsOneWidget);
    expect(find.text('FEATURED'), findsOneWidget);
    expect(find.text('Sample'), findsOneWidget); // featured card only
    final note = find.text('Live section shows real internships from the Himalayas API, '
        'refreshed every 6 hours. '
        'Featured section shows curated sample data.');
    expect(note, findsOneWidget);
    // Above the cards, below the filters.
    expect(tester.getBottomLeft(note).dy, lessThan(tester.getTopLeft(find.text('LIVE')).dy));
    expect(tester.getTopLeft(note).dy, greaterThan(tester.getBottomLeft(find.text('Paid only')).dy));
    expect(find.text('USD 15,000-20,000/yr'), findsOneWidget);
    expect(find.text('PKR 50k/mo'), findsOneWidget);
    expect(find.text('Updated 3 hours ago · via Himalayas'), findsOneWidget);
    expect(find.textContaining('months'), findsOneWidget);
    // The API gives the listing's end date, which is not the application deadline.
    expect(find.text('Listed until 2099-01-01'), findsOneWidget);
    expect(find.text('Apply by 2099-02-28'), findsOneWidget);

    // With a real mouse: hovering tilts the card, which must stay clickable.
    final apply = tester.getCenter(find.text('Apply now').first);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(apply);
    await app.settle();
    await mouse.moveTo(apply + const Offset(2, 2));
    await app.settle();
    await mouse.down(apply + const Offset(2, 2));
    await mouse.up();
    await app.settle();
    expect(launched, ['https://himalayas.app/companies/acme/jobs/data-intern']);
    await app.close();
  });

  testWidgets('live cards fit every screen', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final failures = <String>[];
    for (final (name, size, scale) in layoutCases) {
      final app = AppHarness(tester, _backend());
      final errors = await app.collectErrors(() async {
        await app.open('/internships', size: size, textScale: scale);
        await app.close();
      });
      failures.addAll(errors.toSet().map((e) => '[$name] $e'));
    }
    expect(failures, isEmpty, reason: failures.join('\n'));
  });
}
