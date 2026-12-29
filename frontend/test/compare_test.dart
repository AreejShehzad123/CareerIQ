import 'package:careeriq/features/compare/compare_providers.dart';
import 'package:careeriq/shared/widgets/gradient_button.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

const _phone = Size(360, 740);
const _desktop = Size(1280, 800);
const _path = 'GET /compare/careers';

void main() {
  setUpAll(loadRealFonts);

  final button = find.widgetWithText(GradientButton, 'Compare Careers');

  int compareCalls(AppHarness app) => app.backend.requests.where((r) => r == _path).length;

  Future<void> tapCareer(WidgetTester tester, AppHarness app, String title) async {
    await tester.ensureVisible(find.text(title));
    await app.settle();
    await tester.tap(find.text(title));
    await app.settle();
  }

  Future<void> run(WidgetTester tester, Size size, Future<void> Function(AppHarness app) body,
      {double textScale = 1}) async {
    addTearDown(() => harnessTearDown(tester));
    final app = AppHarness(tester, FakeBackend('full'));
    final errors = await app.collectErrors(() async {
      await app.open('/compare', size: size, textScale: textScale);
      await body(app);
      await app.close();
    });
    expect(errors, isEmpty, reason: errors.join('\n'));
  }

  for (final size in [_phone, _desktop]) {
    final name = '${size.width.toInt()} wide';

    testWidgets('a quick pick selects its careers and the button shows them, $name',
        (tester) async {
      await run(tester, size, (app) async {
        expect(button, findsNothing);
        await tapCareer(tester, app, 'Data vs AI');
        expect(app.container.read(selectedCareerSlugsProvider), ['data-scientist', 'ml-engineer']);
        expect(compareCalls(app), 0);

        await tester.tap(button);
        await app.settle();
        expect(compareCalls(app), 1);
        for (final row in [
          'Average salary', 'Market demand', 'Career growth', 'Top employers', 'Required skills',
        ]) {
          expect(find.text(row), findsOneWidget);
        }
        expect(find.text('Machine learning 5/5'), findsOneWidget);
        // The page moved to the results by itself.
        final y = tester.getTopLeft(find.text('Average salary')).dy;
        expect(y, inInclusiveRange(0, size.height));
      });
    });

    testWidgets('three careers can be compared and a fourth is refused, $name', (tester) async {
      await run(tester, size, (app) async {
        await tapCareer(tester, app, 'Accountant');
        expect(find.textContaining('Pick 1 more'), findsOneWidget);
        await tester.tap(button);
        await app.settle();
        expect(compareCalls(app), 0);

        await tapCareer(tester, app, 'Data Scientist');
        // On the second page of the catalog.
        await tapCareer(tester, app, 'Web Developer');
        await tapCareer(tester, app, 'Civil Engineer');
        expect(find.textContaining('up to 3 careers. Remove'), findsOneWidget);
        expect(app.container.read(selectedCareerSlugsProvider),
            ['accountant', 'data-scientist', 'web-developer']);

        await tester.tap(button);
        await app.settle();
        expect(find.text('Average salary'), findsOneWidget);
        // Another selection has not been compared yet.
        await tapCareer(tester, app, 'Web Developer');
        expect(find.text('Average salary'), findsNothing);
        expect(find.text('Ready to compare'), findsOneWidget);
      });
    });
  }

  testWidgets('a career without market data says so', (tester) async {
    await run(tester, _phone, (app) async {
      await tapCareer(tester, app, 'Software Engineer');
      await tapCareer(tester, app, 'Civil Engineer');
      await tester.tap(button);
      await app.settle();
      // Three salaries, demand, growth, employers, hot skills and remote work.
      expect(find.text('No data'), findsNWidgets(8));
      expect(find.textContaining('PKR 0'), findsNothing);
    });
  });

  testWidgets('a failed comparison can be tried again', (tester) async {
    await run(tester, _phone, (app) async {
      app.backend.overrides[_path] = (RequestOptions _) => FakeBackend.json({
            'error': {'message': 'The server is busy.'},
          }, status: 500);
      await tapCareer(tester, app, 'Data vs AI');
      await tester.tap(button);
      await tester.pump();
      expect(find.text('Comparing careers...'), findsOneWidget);
      await app.settle();
      expect(find.text('The server is busy.'), findsOneWidget);

      app.backend.overrides.clear();
      await tester.ensureVisible(find.text('Try again'));
      await app.settle();
      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(find.text('Comparing careers...'), findsOneWidget);
      await app.settle();
      expect(find.text('Average salary'), findsOneWidget);
    });
  });

  testWidgets('the comparison fits a phone with large text', (tester) async {
    await run(tester, _phone, textScale: 1.3, (app) async {
      await tapCareer(tester, app, 'Data vs AI');
      await tester.tap(button);
      await app.settle();
      expect(find.text('Average salary'), findsOneWidget);
    });
  });
}
