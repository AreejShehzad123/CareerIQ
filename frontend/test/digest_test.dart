import 'package:careeriq/features/digest/widgets/digest_cards.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

Map<String, dynamic> _fixture(String path, [String account = 'full']) =>
    ((apiFixtures[account]['responses'] as Map)[path] as Map)['body'] as Map<String, dynamic>;

const _tall = Size(1280, 3000);

void main() {
  setUpAll(loadRealFonts);

  Future<AppHarness> open(WidgetTester tester, FakeBackend backend) async {
    addTearDown(() => harnessTearDown(tester));
    final app = AppHarness(tester, backend);
    await app.open('/digest', size: _tall);
    return app;
  }

  Finder heart(String title, String tooltip) => find.descendant(
        of: find.ancestor(of: find.text(title), matching: find.byWidgetPredicate((w) => w is TipRow || w is TipOfDayCard)),
        matching: find.byTooltip(tooltip),
      );

  testWidgets('shows tips, field tip, quote, fact, saved tips and sources', (tester) async {
    final today = _fixture('/digest/today');
    final backend = FakeBackend('full')
      ..overrides['GET /digest/daily-quote'] = ((_) => FakeBackend.json({
            'body': 'Small steps add up.',
            'author': 'Someone',
            'source': 'ZenQuotes',
            'source_url': 'https://zenquotes.io/',
            'is_live': true,
            'updated_at': '2099-01-02T09:05:00Z',
          }))
      ..overrides['GET /digest/daily-fact'] = ((_) => FakeBackend.json({
            'body': 'Honey does not spoil easily.',
            'source': 'Useless Facts',
            'source_url': 'https://uselessfacts.jsph.pl/',
            'is_live': true,
            'updated_at': '2099-01-01T09:05:00Z',
          }));
    final app = await open(tester, backend);

    expect(find.text(today['tip_of_day']['title'] as String), findsWidgets);
    expect(find.text('FOR YOUR FIELD: TECHNOLOGY'), findsOneWidget);
    expect(find.text('"Small steps add up."'), findsOneWidget);
    expect(find.text('— Someone'), findsOneWidget);
    expect(find.text('Daily quote powered by ZenQuotes'), findsOneWidget);
    expect(find.text('Honey does not spoil easily.'), findsOneWidget);
    for (final tip in today['more_tips'] as List) {
      expect(find.text(tip['title'] as String), findsWidgets);
    }
    expect(find.text('My Saved Tips (2)'), findsOneWidget);
    expect(find.text('•  ZenQuotes API (daily quotes)'), findsOneWidget);
    expect(find.text('•  Useless Facts API (facts)'), findsOneWidget);
    expect(find.text('•  CareerIQ curated tips (rotating daily)'), findsOneWidget);
    // The newest of the three times.
    expect(find.text('Last updated: ${digestTime(DateTime.utc(2099, 1, 2, 9, 5))}'), findsOneWidget);
    await app.close();
  });

  testWidgets('a local fallback is not credited to the outside services', (tester) async {
    final app = await open(tester, FakeBackend('full')); // recorded without the network
    expect(find.text('From the CareerIQ quote collection'), findsOneWidget);
    expect(find.text('From the CareerIQ fact collection'), findsOneWidget);
    expect(find.textContaining('ZenQuotes'), findsNothing);
    await app.close();
  });

  testWidgets('a quote and fact are shown even if their requests fail', (tester) async {
    final backend = FakeBackend('full');
    for (final path in ['daily-quote', 'daily-fact']) {
      backend.overrides['GET /digest/$path'] = (_) => FakeBackend.json({}, status: 500);
    }
    final app = await open(tester, backend);
    expect(find.textContaining('A journey of a thousand miles'), findsOneWidget);
    expect(find.textContaining('al-Khwarizmi'), findsOneWidget);
    await app.close();
  });

  testWidgets('without a matching field there are only general tips', (tester) async {
    final backend = FakeBackend('empty')
      ..overrides['GET /digest/today'] =
          ((_) => FakeBackend.json({..._fixture('/digest/today'), 'field_tip': null}));
    final app = await open(tester, backend);
    expect(find.textContaining('FOR YOUR FIELD'), findsNothing);
    expect(find.text('TIP OF THE DAY'), findsOneWidget);
    expect(find.text('Tap the heart on any tip to keep it here.'), findsOneWidget);
    await app.close();
  });

  testWidgets('the heart saves a tip and removes it again', (tester) async {
    final tip = _fixture('/digest/today')['tip_of_day'] as Map<String, dynamic>;
    final title = tip['title'] as String;
    final backend = FakeBackend('empty');
    final app = await open(tester, backend);

    await tester.tap(heart(title, 'Save tip').first);
    await app.settle();
    expect(backend.requests, contains('PUT /digest/saved/${tip['id']}'));
    expect(find.text('My Saved Tips (1)'), findsOneWidget);
    expect(find.text(title), findsNWidgets(2));

    await tester.tap(heart(title, 'Remove from saved tips').first);
    await app.settle();
    expect(backend.requests, contains('DELETE /digest/saved/${tip['id']}'));
    expect(find.text('My Saved Tips'), findsOneWidget);
    expect(find.text(title), findsOneWidget);
    await app.close();
  });

  testWidgets('the heart changes back if saving fails', (tester) async {
    final tip = _fixture('/digest/today')['tip_of_day'] as Map<String, dynamic>;
    final backend = FakeBackend('empty')
      ..overrides['PUT /digest/saved/${tip['id']}'] = ((_) => FakeBackend.json({}, status: 500));
    final app = await open(tester, backend);
    await tester.tap(heart(tip['title'] as String, 'Save tip').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('could not be updated'), findsOneWidget);
    expect(find.text('My Saved Tips'), findsOneWidget);
    await app.close();
  });

  testWidgets('new content appears when the day changes while the page is open', (tester) async {
    final today = _fixture('/digest/today');
    var day = 1;
    final backend = FakeBackend('full')
      ..overrides['GET /digest/today'] = ((_) => FakeBackend.json({
            ...today,
            'tip_of_day': {...today['tip_of_day'] as Map, 'id': 'day-$day', 'title': 'Tip of day $day'},
            'next_update_at': DateTime.now().toUtc().add(const Duration(hours: 1)).toIso8601String(),
          }));
    final app = await open(tester, backend);
    expect(find.text('Tip of day 1'), findsOneWidget);
    day = 2;
    await tester.pump(const Duration(minutes: 55));
    await app.settle();
    expect(find.text('Tip of day 1'), findsOneWidget);
    await tester.pump(const Duration(minutes: 6));
    await app.settle();
    expect(find.text('Tip of day 2'), findsOneWidget);
    expect(find.text('Tip of day 1'), findsNothing);
    expect(backend.requests.where((r) => r == 'GET /digest/daily-quote'), hasLength(2));
    await app.close();
  });

  testWidgets('a failed page can be loaded again', (tester) async {
    final backend = FakeBackend('full')
      ..overrides['GET /digest/today'] = ((_) => FakeBackend.json({}, status: 500));
    final app = await open(tester, backend);
    expect(find.text('TIP OF THE DAY'), findsNothing);
    backend.overrides.clear();
    await tester.tap(find.text('Try again'));
    await app.settle();
    expect(find.text('TIP OF THE DAY'), findsOneWidget);
    await app.close();
  });
}
