import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

const _size = Size(1440, 7000);
const _banner = 'ℹ️ CareerIQ features Verified Public Profiles (real Pakistani public figures you can connect '
    'with directly on LinkedIn) and Sample Profiles (representative mentors — click '
    "'Find Real Mentors Like This' to search for similar professionals). Production version will "
    'integrate with ADPList and direct partnerships with Pakistani alumni networks for verified '
    'mentor onboarding.';
const _disclaimer = 'Featured public Pakistani professional. Not affiliated with CareerIQ. For '
    'educational FYP demonstration only. Production version will require explicit mentor permissions.';
const _profile = 'https://www.linkedin.com/in/real-1';
const _search = 'https://www.linkedin.com/search/results/people/?keywords=Pakistani+Engineer+2';

Map<String, dynamic> _mentor(int i, {bool verified = false}) => {
      'slug': 'mentor-$i',
      'name': 'Mentor $i',
      'role': 'Role $i',
      'company': 'Company $i',
      'city': 'Lahore',
      'is_verified': verified,
      'linkedin_url': verified ? _profile : _search,
      'expertise': ['Skill $i'],
      'bio': 'About mentor $i',
      'mentorship_focus': 'Focus $i',
      'image_initial': 'M$i',
      if (!verified) ...{'rating': 4.9, 'sessions_count': 20 + i, 'available': true, 'session_rate_pkr': 0},
    };

Map<String, dynamic> _match(int i, {bool verified = false}) => {
      ..._mentor(i, verified: verified),
      'match_percentage': 100 - i,
      'match_reasons': [
        {'criterion': 'field', 'points': 30, 'max_points': 30, 'matched': true, 'text': 'Reason $i'},
      ],
    };

FakeBackend _backend({List<Map<String, dynamic>>? queries}) => FakeBackend('full')
  ..overrides['GET /mentors'] = ((RequestOptions o) {
    queries?.add(o.queryParameters);
    return FakeBackend.json({'items': [_mentor(8)]});
  })
  ..overrides['GET /mentors/recommended'] = ((_) => FakeBackend.json({
        'status': 'ready',
        'items': [_match(1, verified: true), _match(2), _match(3)],
        'based_on': ['Software Engineer'],
        'field_of_study': 'Computer Science',
      }));

/// The start page shows first; its layout problems belong to its own test.
Future<void> _open(AppHarness app) async =>
    expect(await app.collectErrors(() => app.open('/mentors', size: _size)), isEmpty);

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

  testWidgets('shows the banner, three matches above the list, badges and reasons', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final app = AppHarness(tester, _backend());
    await _open(app);
    expect(find.text(_banner), findsOneWidget);
    expect(find.text('Based on your field (Computer Science) and Software Engineer.'), findsOneWidget);
    expect(find.text('🥇 99% MATCH'), findsOneWidget);
    expect(find.text('🥈 98% MATCH'), findsOneWidget);
    expect(find.text('🥉 97% MATCH'), findsOneWidget);
    expect(find.text('✓ Verified Public Profile'), findsOneWidget);
    expect(find.textContaining('Verified Mentor'), findsNothing);
    expect(find.text('ℹ️ Sample Profile'), findsNWidgets(3));
    expect(find.text('4.9 (22 sessions)'), findsOneWidget);
    // A real person gets no invented rating and cannot be "booked".
    expect(find.textContaining(' sessions)'), findsNWidgets(3));
    expect(find.text('📅 Book Session'), findsNWidgets(3));
    expect(find.text(_disclaimer), findsOneWidget);
    expect(tester.getTopLeft(find.text('🥇 99% MATCH')).dy,
        lessThan(tester.getTopLeft(find.text('All mentors')).dy));

    expect(find.text('Reason 1'), findsNothing);
    await tester.tap(find.text('Why this match?').first);
    await app.settle();
    expect(find.text('Reason 1'), findsOneWidget);
    await app.close();
  });

  testWidgets('LinkedIn buttons open the profile or the search', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final urls = _mockLauncher();
    final app = AppHarness(tester, _backend());
    await _open(app);
    await tester.tap(find.text('🔗 View LinkedIn Profile'));
    await app.settle();
    await tester.tap(find.text('🔍 Find Real Mentors Like This').first);
    await app.settle();
    expect(urls, [_profile, _search]);
    await app.close();
  });

  testWidgets('booking a sample explains itself and offers the search', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final urls = _mockLauncher();
    final app = AppHarness(tester, _backend());
    await _open(app);
    await tester.tap(find.text('📅 Book Session').first);
    await app.settle();
    expect(find.text('This is a sample profile'), findsOneWidget);
    expect(urls, isEmpty);
    await tester.tap(find.text('Search LinkedIn'));
    await app.settle();
    expect(find.text('This is a sample profile'), findsNothing);
    expect(urls, [_search]);
    await app.close();
  });

  testWidgets('search and expertise filter are sent together', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final queries = <Map<String, dynamic>>[];
    final app = AppHarness(tester, _backend(queries: queries));
    await _open(app);
    expect(queries.last, isEmpty);
    await tester.tap(find.text('Finance'));
    await app.settle();
    expect(queries.last, {'category': 'finance'});
    await tester.enterText(find.byType(EditableText).first, 'cfa ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await app.settle();
    expect(queries.last, {'q': 'cfa', 'category': 'finance'});
    await tester.tap(find.text('All'));
    await app.settle();
    expect(queries.last, {'q': 'cfa'});
    await app.close();
  });

  for (final (status, text) in [
    ('needs_info', 'Complete an assessment'),
    ('ready', "We don't have a mentor for your field yet"),
  ]) {
    testWidgets('empty recommendations explain themselves ($status)', (tester) async {
      addTearDown(() => harnessTearDown(tester));
      final backend = _backend()
        ..overrides['GET /mentors/recommended'] = ((_) =>
            FakeBackend.json({'status': status, 'items': [], 'based_on': [], 'field_of_study': ''}));
      final app = AppHarness(tester, backend);
      await _open(app);
      expect(find.textContaining(text), findsOneWidget);
      await app.close();
    });
  }
}
