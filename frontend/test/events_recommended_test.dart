import 'package:careeriq/features/events/events_models.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

const _size = Size(1440, 7000);
const _banner = 'ℹ️ Events are curated from real Pakistani organizations and universities. '
    "Dates are approximate — click 'Register Now' to verify current schedule and sign up "
    'on the official website.';

Map<String, dynamic> _event(int i, [Map<String, dynamic> changes = const {}]) => {
      'slug': 'event-$i',
      'title': 'Event $i',
      'type': 'career_fair',
      'organizer': 'Organizer $i',
      'city': 'Lahore',
      'venue': 'Hall $i',
      'start_date': '2027-01-29',
      'end_date': '2027-01-31',
      'date_confirmed': i == 1,
      'cost': 'Free',
      'description': 'About event $i',
      'registration_url': 'https://example.com/event-$i',
      'mode': 'onsite',
      'tags': ['CS'],
      ...changes,
    };

Map<String, dynamic> _match(int i) => _event(i, {
      'match_percentage': 100 - i,
      'match_reasons': [
        {'criterion': 'career', 'points': 40, 'max_points': 40, 'matched': true, 'text': 'Reason $i'},
      ],
    });

FakeBackend _backend({List<Map<String, dynamic>>? list, List<Map<String, dynamic>>? queries}) =>
    FakeBackend('full')
      ..overrides['GET /recommendations/for-me'] = noFieldCards
      ..overrides['GET /events'] = ((RequestOptions o) {
        queries?.add(o.queryParameters);
        return FakeBackend.json({'items': list ?? [_event(8)]});
      })
      ..overrides['GET /events/recommended'] = ((_) => FakeBackend.json({
            'status': 'ready',
            'items': [for (var i = 1; i <= 5; i++) _match(i)],
            'based_on': ['Software Engineer'],
            'city': 'Lahore',
          }));

/// The start page shows first; its layout problems belong to its own test.
Future<void> _open(AppHarness app) async =>
    expect(await app.collectErrors(() => app.open('/events', size: _size)), isEmpty);

List<String> _mockLauncher() {
  final urls = <String>[];
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('plugins.flutter.io/url_launcher');
  messenger.setMockMethodCallHandler(channel, (call) async {
    if (call.method == 'launch') urls.add((call.arguments as Map)['url'] as String);
    return true;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  return urls;
}

void main() {
  setUpAll(loadRealFonts);

  test('calendar link covers every day and marks estimated dates', () {
    final sure = Event.fromJson(_event(1)).calendarUrl;
    expect(sure.host, 'calendar.google.com');
    expect(sure.queryParameters['dates'], '20270129/20270201');
    expect(sure.queryParameters['text'], 'Event 1');
    expect(sure.queryParameters['location'], 'Hall 1, Lahore');
    expect(Event.fromJson(_event(2)).calendarUrl.queryParameters['text'],
        'Event 2 (date to be confirmed)');
  });

  testWidgets('shows the banner, five matches above the list, and reasons', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final app = AppHarness(tester, _backend());
    await _open(app);
    expect(find.text(_banner), findsOneWidget);
    expect(find.text('⭐ Recommended For You'), findsOneWidget);
    expect(find.text('Based on Software Engineer and your city (Lahore).'), findsOneWidget);
    expect(find.text('🥇 99% match'), findsOneWidget);
    expect(find.text('🥈 98% match'), findsOneWidget);
    expect(find.text('🥉 97% match'), findsOneWidget);
    expect(find.text('96% match'), findsOneWidget);
    expect(find.text('🎟️ Register Now'), findsNWidgets(6));
    expect(find.text('Confirmed date\n2027'), findsOneWidget);
    expect(find.text('Approximate date\n2027'), findsNWidgets(5));
    expect(tester.getTopLeft(find.text('🥇 99% match')).dy,
        lessThan(tester.getTopLeft(find.text('All upcoming events')).dy));

    expect(find.text('Reason 1'), findsNothing);
    await tester.tap(find.text('Why this match?').first);
    await app.settle();
    expect(find.text('Reason 1'), findsOneWidget);
    expect(find.text('40/40'), findsOneWidget);
    await app.close();
  });

  testWidgets('Register Now and Add to Calendar open the right pages', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final urls = _mockLauncher();
    final app = AppHarness(tester, _backend());
    await _open(app);
    await tester.tap(find.text('🎟️ Register Now').at(1));
    await app.settle();
    await tester.tap(find.text('Add to Calendar').at(1));
    await app.settle();
    expect(urls.first, 'https://example.com/event-2');
    expect(urls.last, startsWith('https://calendar.google.com/calendar/render?'));
    await app.close();
  });

  testWidgets('filters are sent to the server and can be combined', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final queries = <Map<String, dynamic>>[];
    final app = AppHarness(tester, _backend(queries: queries));
    await _open(app);
    expect(queries.last, isEmpty);
    for (final (chip, expected) in [
      ('Hackathon', {'type': 'hackathon'}),
      ('Online', {'type': 'hackathon', 'mode': 'online'}),
      ('Free only', {'type': 'hackathon', 'mode': 'online', 'cost': 'free'}),
      ('This Month', {'type': 'hackathon', 'mode': 'online', 'cost': 'free', 'range': 'month'}),
      ('All cities', {'type': 'hackathon', 'cost': 'free', 'range': 'month'}),
      ('Paid', {'type': 'hackathon', 'cost': 'paid', 'range': 'month'}),
      ('Next 3 Months', {'type': 'hackathon', 'cost': 'paid', 'range': '3months'}),
      ('Upcoming', {'type': 'hackathon', 'cost': 'paid'}),
    ]) {
      // "Online" is also a label in the header; the chip comes last.
      await tester.tap(find.text(chip).last);
      await app.settle();
      expect(queries.last, expected, reason: chip);
    }
    await app.close();
  });

  testWidgets('ongoing events have no date, and empty states explain themselves', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final backend = _backend(list: [
      _event(8, {'recurs': 'ongoing', 'cost': 'See website'}),
    ])
      ..overrides['GET /events/recommended'] =
          ((_) => FakeBackend.json({'status': 'needs_info', 'items': [], 'based_on': [], 'city': ''}));
    final app = AppHarness(tester, backend);
    await _open(app);
    expect(find.text('All year round'), findsOneWidget);
    expect(find.text('Cost: see website'), findsOneWidget);
    expect(find.text('Add to Calendar'), findsNothing);
    expect(find.textContaining('Complete an assessment'), findsOneWidget);
    await app.close();
  });
}
