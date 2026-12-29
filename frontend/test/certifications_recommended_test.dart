import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

const _url = 'GET /certifications/recommended';
const _size = Size(1440, 9000);
const _banner =
    "All certifications are real. Click 'Visit Provider' to verify and enroll officially.";

Map<String, dynamic> _cert(int i) => {
      'slug': 'cert-$i',
      'name': 'Certification $i',
      'provider': 'Provider $i',
      'fields': ['cloud'],
      'level': 'beginner',
      'duration_months': 2,
      'cost_usd': 100,
      'hours': 40,
      'has_exam': true,
      'industry_recognition': 9,
      'skills': ['Cloud'],
      'provider_url': 'https://example.com/cert-$i',
      'logo_color': '#FF9900',
    };

Map<String, dynamic> _match(int i) => {
      ..._cert(i),
      'match_percent': 100 - i,
      'reasons': [
        {'criterion': 'career', 'points': 50, 'max_points': 50, 'matched': true, 'text': 'Reason $i'},
      ],
    };

/// Answers url_launcher and returns the calls it received.
List<Map<Object?, Object?>> _mockLauncher({required bool succeeds}) {
  final calls = <Map<Object?, Object?>>[];
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('plugins.flutter.io/url_launcher');
  messenger.setMockMethodCallHandler(channel, (call) async {
    if (call.method == 'launch') calls.add(call.arguments as Map<Object?, Object?>);
    return succeeds;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  return calls;
}

FakeBackend _backend(Map<String, dynamic> recommended) => FakeBackend('full')
  ..overrides['GET /recommendations/for-me'] = noFieldCards
  ..overrides['GET /certifications'] = ((_) => FakeBackend.json({
        'items': [_cert(1), _cert(8)],
      }))
  ..overrides[_url] = ((_) => FakeBackend.json(recommended));

final _five = {
  'status': 'ready',
  'items': [for (var i = 1; i <= 5; i++) _match(i)],
  'based_on': ['Cloud Engineer'],
  'skill_level_used': true,
  'has_career_match': true,
};

/// The start page shows first; its layout problems belong to its own test.
Future<void> _open(AppHarness app) async => expect(
    await app.collectErrors(() => app.open('/certifications', size: _size)), isEmpty);

void main() {
  setUpAll(loadRealFonts);

  testWidgets('shows the banner, five matches above the catalog, and reasons', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final app = AppHarness(tester, _backend(_five));
    await _open(app);

    expect(find.text(_banner), findsOneWidget);
    expect(find.text('⭐ Recommended For You'), findsOneWidget);
    expect(find.text('Based on Cloud Engineer and your skill level.'), findsOneWidget);
    expect(find.textContaining('% match'), findsNWidgets(5));
    expect(tester.getTopLeft(find.text('99% match')).dy,
        lessThan(tester.getTopLeft(find.text('All certifications')).dy));
    // Every card: five matches and two in the catalog.
    expect(find.text('🔗 Visit Provider'), findsNWidgets(7));

    expect(find.text('Reason 1'), findsNothing);
    await tester.tap(find.text('Why this match?').first);
    await app.settle();
    expect(find.text('Reason 1'), findsOneWidget);
    expect(find.text('50/50'), findsOneWidget);
    await app.close();
  });

  testWidgets('Visit Provider opens the official page outside the app', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final calls = _mockLauncher(succeeds: true);
    final app = AppHarness(tester, _backend(_five));
    await _open(app);
    await tester.tap(find.text('🔗 Visit Provider').at(1));
    await app.settle();
    expect(calls.single['url'], 'https://example.com/cert-2');
    expect(calls.single['useWebView'], isFalse);
    expect(find.textContaining('Could not open'), findsNothing);
    await app.close();
  });

  testWidgets('says so when the page cannot be opened', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    _mockLauncher(succeeds: false);
    final app = AppHarness(tester, _backend(_five));
    await _open(app);
    await tester.tap(find.text('🔗 Visit Provider').first);
    await app.settle();
    expect(find.text('Could not open https://example.com/cert-1'), findsOneWidget);
    await app.close();
  });

  testWidgets('explains what to do when there is nothing to go on', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final app = AppHarness(tester, _backend({'status': 'needs_info', 'items': [], 'based_on': []}));
    await _open(app);
    expect(find.textContaining('Complete an assessment'), findsOneWidget);
    expect(find.textContaining('% match'), findsNothing);
    await app.close();
  });

  testWidgets('is honest when no certification fits the career', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final app = AppHarness(
        tester, _backend({..._five, 'based_on': ['Nurse'], 'has_career_match': false}));
    await _open(app);
    expect(find.textContaining('We have no certifications for Nurse yet'), findsOneWidget);
    await app.close();
  });
}
