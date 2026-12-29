import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';
import 'support/layout_suite.dart';

const _cert = {
  'slug': 'cissp', 'name': 'CISSP (Certified Information Systems Security Professional)', 'provider': 'ISC2',
  'fields': ['cybersecurity'], 'level': 'advanced', 'duration_months': 6, 'cost_usd': 749, 'hours': 200,
  'has_exam': true, 'industry_recognition': 10, 'skills': ['Security'],
  'provider_url': 'https://www.isc2.org/', 'logo_color': '#006747',
};

/// A backend that remembers one tracked certification.
class _Tracker {
  Map<String, dynamic>? mine = {'status': 'in_progress', 'progress_percent': 40};
  final List<Object?> saved = [];

  late final backend = FakeBackend('full')
    ..overrides['GET /recommendations/for-me'] = noFieldCards
    ..overrides['GET /certifications'] = ((_) => FakeBackend.json({'items': [_cert]}))
    ..overrides['GET /certifications/recommended'] =
        ((_) => FakeBackend.json({'status': 'needs_info', 'items': <Object>[]}))
    ..overrides['GET /certifications/mine'] = ((_) => FakeBackend.json({
          'items': [if (mine != null) {..._cert, ...mine!}],
          'stats': {'total': 1, 'planned': 0, 'in_progress': 1, 'completed': 0, 'total_hours': 200},
        }))
    ..overrides['POST /certifications/mine/cissp'] = ((options) {
      saved.add(options.data);
      mine = Map<String, dynamic>.from(options.data as Map);
      return FakeBackend.json({'ok': true});
    })
    ..overrides['DELETE /certifications/mine/cissp'] = ((_) {
      mine = null;
      return FakeBackend.json({'ok': true});
    });
}

void main() {
  setUpAll(loadRealFonts);

  testWidgets('a tracked certification can be updated and removed', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final tracker = _Tracker();
    final app = AppHarness(tester, tracker.backend);
    final errors = await app.collectErrors(() async {
      await app.open('/certifications', size: const Size(1440, 2400));
      // Adding it again from the catalog would throw the progress away.
      expect(find.text('Add to tracker'), findsNothing);
      expect(find.text('40%'), findsOneWidget);

      await tester.tap(find.text('Update progress'));
      await app.settle();
      expect(find.text('Progress: 40%'), findsOneWidget);
      await tester.tap(find.byType(Slider)); // the middle of the bar
      await app.settle();
      await tester.tap(find.text('Save'));
      await app.settle();
      expect((tracker.saved.single! as Map)['status'], 'in_progress');
      expect((tracker.saved.single! as Map)['progress_percent'], inInclusiveRange(45, 50));

      await tester.tap(find.text('Update progress'));
      await app.settle();
      await tester.tap(find.text('Remove'));
      await app.settle();
      expect(find.text('Add to tracker'), findsOneWidget);
      await app.close();
    });
    expect(errors, isEmpty);
  });

  testWidgets('the progress dialog fits every screen', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    final failures = <String>[];
    for (final (name, size, scale) in layoutCases.where((c) => c.$2.height > 1000)) {
      final app = AppHarness(tester, _Tracker().backend);
      final errors = await app.collectErrors(() async {
        await app.open('/certifications', size: size, textScale: scale);
        await tester.tap(find.text('Update progress'));
        await app.settle();
        await app.close();
      });
      failures.addAll(errors.toSet().map((e) => '[$name] $e'));
    }
    expect(failures, isEmpty, reason: failures.join('\n'));
  });
}
