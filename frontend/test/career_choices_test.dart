import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

const _size = Size(1440, 1400);
const _notice = 'We may use your saved careers, without your name or email, to improve '
    "CareerIQ's recommendations in future. Saving is optional, and you can unsave at any time.";

/// The recorded account, with choices that can be saved and removed.
FakeBackend _backend(Set<String> saved, {bool fail = false}) {
  final backend = FakeBackend('full')
    ..overrides['GET /career-choices'] = ((_) => FakeBackend.json({
          'items': [for (final s in saved) {'career_slug': s}],
        }));
  final responses = (apiFixtures['full'] as Map)['responses'] as Map;
  for (final c in ((responses['/recommendations'] as Map)['body'] as Map)['items'] as List) {
    final slug = (c as Map)['slug'] as String;
    backend.overrides['POST /career-choices/$slug'] = (_) {
      if (fail) return FakeBackend.json({'error': {'message': 'The server is busy.'}}, status: 503);
      saved.add(slug);
      return FakeBackend.json({'saved': true});
    };
    backend.overrides['DELETE /career-choices/$slug'] = (_) {
      saved.remove(slug);
      return FakeBackend.json({'saved': false});
    };
  }
  return backend;
}

void main() {
  setUpAll(loadRealFonts);

  testWidgets('a career can be saved and removed again', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final saved = <String>{};
    final app = AppHarness(tester, _backend(saved));
    expect(await app.collectErrors(() => app.open('/careers', size: _size)), isEmpty);
    expect(find.text('Saved'), findsNothing);

    await tester.tap(find.text('Save this career').first);
    await app.settle();
    expect(saved, hasLength(1));
    expect(find.text('Saved'), findsOneWidget);

    await tester.tap(find.text('Saved'));
    await app.settle();
    expect(saved, isEmpty);
    expect(find.text('Saved'), findsNothing);
    await app.close();
  });

  testWidgets('the detail page shows a saved career', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final slug = apiFixtures['career'] as String;
    final app = AppHarness(tester, _backend({slug}));
    expect(await app.collectErrors(() => app.open('/careers/$slug', size: _size)), isEmpty);
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text(_notice), findsNothing); // only on the Career matches page
    await app.close();
  });

  testWidgets('a failed save is told and not shown as saved', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final app = AppHarness(tester, _backend({}, fail: true));
    await app.collectErrors(() => app.open('/careers', size: _size));
    await tester.tap(find.text('Save this career').first);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('The server is busy.'), findsOneWidget);
    expect(find.text('Saved'), findsNothing);
    await app.close();
  });

  testWidgets('all 59 careers and one notice are shown', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    // Answers like the server: no more careers than the page asks for.
    final all = [
      for (var i = 1; i <= 59; i++)
        {'slug': 'career-$i', 'title': 'Career $i', 'field': 'Field', 'overall': 100 - i},
    ];
    final backend = _backend({})
      ..overrides['GET /recommendations'] = ((RequestOptions o) => FakeBackend.json({
            'status': 'ready',
            'total': all.length,
            'items': all.take(int.parse('${o.queryParameters['per_page']}')).toList(),
            'components_used': ['skills'],
          }));
    final app = AppHarness(tester, backend);
    expect(await app.collectErrors(() => app.open('/careers', size: const Size(1440, 16000))), isEmpty);
    for (var i = 1; i <= 59; i++) {
      expect(find.text('Career $i'), findsOneWidget);
    }
    expect(find.text('Save this career'), findsNWidgets(59));
    expect(find.text(_notice), findsOneWidget);
    await app.close();
  });

  testWidgets('the page makes no claim about accuracy', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final app = AppHarness(tester, _backend({}));
    await app.collectErrors(() => app.open('/careers', size: _size));
    expect(find.textContaining('Complete more assessments to make your matches more complete'), findsOneWidget);
    expect(find.textContaining(RegExp('accura', caseSensitive: false)), findsNothing);
    await app.close();
  });
}
