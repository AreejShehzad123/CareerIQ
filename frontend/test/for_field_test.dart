import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:careeriq/core/router/app_router.dart';

import 'support/app_harness.dart';
import 'support/layout_suite.dart';

const _title = '🎯 Recommended for your field';
const _size = Size(1440, 9000);

final _cert = {
  'slug': 'live-coursera-law', 'name': 'Introduction to English Common Law for International Students',
  'provider': 'University of London and several partner institutions / Coursera', 'kind': 'Professional Certificate',
  'fields': ['law'], 'level': '', 'skills': <String>[], 'provider_url': 'https://www.coursera.org/specializations/law',
  'source': 'Coursera', 'is_live': true, 'match_percent': 100,
  'why_recommended': 'Matches your field: Law, and your career match: Lawyer',
  'reasons': [
    {'criterion': 'career', 'points': 50, 'max_points': 50, 'matched': true, 'text': 'Relevant to Law'},
  ],
};
final _event = {
  'slug': 'live-cfp-1', 'title': 'International Conference on Law', 'type': 'conference', 'organizer': '',
  'city': 'Oxford, United Kingdom', 'venue': '', 'mode': 'onsite', 'start_date': '2099-09-01',
  'end_date': '2099-09-03', 'date_confirmed': true, 'cost': 'See website', 'tags': <String>[],
  'description': 'Research conference listed under Law on WikiCFP. ' * 3,
  'registration_url': 'http://www.wikicfp.com/cfp/servlet/event.showcfp?eventid=1',
  'source': 'WikiCFP', 'is_live': true, 'match_percentage': 80, 'match_reasons': <Object>[],
  'why_recommended': 'Matches your field: Law, and your career match: Lawyer',
};

FakeBackend _backend(Map<String, dynamic> body) => FakeBackend('full')
  ..overrides['GET /recommendations/for-me'] = ((_) => FakeBackend.json({
        'status': 'ready', 'field': 'Law', 'field_used': true, 'careers': ['Lawyer'], ...body,
      }));

Map<String, dynamic> _items(List<Object> items, [String message = '']) =>
    {'items': items, 'message': message};

void main() {
  setUpAll(loadRealFonts);

  for (final page in ['universities', 'events', 'certifications']) {
    testWidgets('$page: real answers show a reason on every card', (tester) async {
      addTearDown(() => harnessTearDown(tester));
      final app = AppHarness(tester, FakeBackend('full'));
      expect(await app.collectErrors(() => app.open('/$page', size: _size)), isEmpty);
      expect(find.text(_title), findsOneWidget);
      expect(find.textContaining('based on your field (Computer Science)'), findsOneWidget);
      expect(find.textContaining('Matches your'), findsNWidgets(3));
      expect(find.text('⭐ Recommended For You'), findsOneWidget); // the older section stays
      await app.close();
    });

    testWidgets('$page: before an assessment it asks for one', (tester) async {
      addTearDown(() => harnessTearDown(tester));
      final app = AppHarness(tester, FakeBackend('empty'));
      await app.collectErrors(() => app.open('/$page', size: _size));
      expect(find.textContaining('Matches your'), findsNothing);
      await tester.tap(find.text('Complete your assessment'));
      await app.settle();
      expect(app.container.read(routerProvider).routerDelegate.currentConfiguration.uri.path, '/personality');
      await app.close();
    });
  }

  testWidgets('a live certificate shows its source and no invented facts', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final app = AppHarness(tester, _backend({'certifications': _items([_cert])})
      ..overrides['GET /certifications'] = ((_) => FakeBackend.json({'items': <Object>[]}))
      ..overrides['GET /certifications/recommended'] = ((_) => FakeBackend.json({'items': <Object>[]})));
    expect(await app.collectErrors(() => app.open('/certifications', size: _size)), isEmpty);
    expect(find.text('LIVE'), findsOneWidget);
    expect(find.text('via Coursera'), findsOneWidget);
    expect(find.text('Professional Certificate. Price and duration: see website.'), findsOneWidget);
    for (final invented in ['FREE', '0h', '0 mo', '5/10 industry recognition', 'BEGINNER', 'Add to tracker']) {
      expect(find.text(invented), findsNothing, reason: invented);
    }
    await app.close();
  });

  testWidgets('a live event shows its source and place', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final app = AppHarness(tester, _backend({'events': _items([_event])}));
    expect(await app.collectErrors(() => app.open('/events', size: _size)), isEmpty);
    expect(find.text('via WikiCFP'), findsOneWidget);
    expect(find.text('Oxford, United Kingdom'), findsOneWidget);
    await app.close();
  });

  testWidgets('a gap and a missing field are said plainly', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    const gap = 'We have no certifications for Lawyer yet.';
    final app = AppHarness(
        tester, _backend({'field': '', 'field_used': false, 'certifications': _items([], gap)}));
    expect(await app.collectErrors(() => app.open('/certifications', size: _size)), isEmpty);
    expect(find.text(gap), findsOneWidget);
    expect(find.textContaining('Add your field of study'), findsOneWidget);
    await tester.tap(find.text('Open profile'));
    await app.settle();
    expect(app.container.read(routerProvider).routerDelegate.currentConfiguration.uri.path, '/profile');
    await app.close();
  });

  for (final (page, item) in [('certifications', _cert), ('events', _event)]) {
    testWidgets('live $page fit every screen', (tester) async {
      addTearDown(() => harnessTearDown(tester));
      final failures = <String>[];
      for (final (name, size, scale) in layoutCases) {
        final app = AppHarness(tester, _backend({page: _items([item]), 'field_used': false}));
        final errors = await app.collectErrors(() async {
          await app.open('/$page', size: size, textScale: scale);
          await app.close();
        });
        failures.addAll(errors.toSet().map((e) => '[$name] $e'));
      }
      expect(failures, isEmpty, reason: failures.join('\n'));
    });
  }
}
