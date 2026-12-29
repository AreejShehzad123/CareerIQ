import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

const _url = 'GET /universities/recommended';

Map<String, dynamic> _match(int i) => {
      'slug': 'uni-$i',
      'name': 'University Number $i',
      'short': 'UNI$i',
      'city': 'Karachi',
      'province': 'Sindh',
      'sector': 'public',
      'fee_range': '25000-80000',
      'programs': ['computer_science'],
      'admission_test': 'Entry test',
      'website': 'https://example.edu.pk/',
      'has_hostel': true,
      'hostel_type': i == 1 ? 'Only Girls' : 'Boys & Girls separate',
      'has_scholarships': true,
      'has_transport': i != 1,
      'gender_policy': 'Co-ed',
      'match_percent': 100 - i,
      'reasons': [
        {'criterion': 'programs', 'points': 33.5, 'max_points': 35, 'matched': true, 'text': 'Reason for uni $i'},
      ],
    };

void main() {
  setUpAll(loadRealFonts);

  testWidgets('shows five matches, badges, reasons and applies preferences', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final queries = <Map<String, dynamic>>[];
    final backend = FakeBackend('full')
      ..overrides['GET /recommendations/for-me'] = noFieldCards
      ..overrides['GET /universities'] = ((_) => FakeBackend.json({'items': []}))
      ..overrides[_url] = ((RequestOptions o) {
        queries.add(o.queryParameters);
        return FakeBackend.json({
          'items': [for (var i = 1; i <= 5; i++) _match(i)],
          'based_on': ['Software Engineer'],
          'preferences': {'province': 'Sindh'},
        });
      });
    final app = AppHarness(tester, backend);
    final errors = await app.collectErrors(
      () => app.open('/universities', size: const Size(1440, 3000)),
    );
    expect(errors, isEmpty);

    expect(find.text('⭐ Recommended For You'), findsOneWidget);
    expect(find.textContaining('Based on Software Engineer'), findsOneWidget);
    expect(find.textContaining('% match'), findsNWidgets(5));
    expect(find.text('99% match'), findsOneWidget);
    // Above the full list.
    expect(tester.getTopLeft(find.text('99% match')).dy,
        lessThan(tester.getTopLeft(find.text('All universities')).dy));

    expect(find.text('🏠 Hostel'), findsNWidgets(4));
    expect(find.text('🏠 Hostel (Only Girls)'), findsOneWidget);
    expect(find.text('🎓 Scholarships'), findsNWidgets(5));
    expect(find.text('🚌 Transport'), findsNWidgets(4));
    expect(find.text('👥 Co-ed'), findsNWidgets(5));

    expect(find.text('Reason for uni 1'), findsNothing);
    await tester.tap(find.text('Why this match?').first);
    await app.settle();
    expect(find.text('Reason for uni 1'), findsOneWidget);
    expect(find.text('Reason for uni 2'), findsNothing);
    expect(find.text('34/35'), findsOneWidget);

    expect(queries.last, isEmpty);
    await tester.tap(find.text('Up to 200k'));
    await tester.tap(find.text('Yes'));
    await app.settle();
    expect(queries.last, {'budget_max': 200000, 'needs_hostel': 'true'});
    await app.close();
  });

  testWidgets('explains what to do when there is nothing to go on', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final backend = FakeBackend('empty')
      ..overrides[_url] = ((_) => FakeBackend.json({'items': [], 'based_on': []}));
    final app = AppHarness(tester, backend);
    // The start page shows first; its layout problems belong to its own test.
    final errors = await app.collectErrors(
      () => app.open('/universities', size: const Size(1440, 3000)),
    );
    expect(errors, isEmpty);
    expect(find.textContaining('Complete an assessment'), findsOneWidget);
    expect(find.textContaining('% match'), findsNothing);
    await app.close();
  });
}
