import 'package:careeriq/features/numerology/numerology_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

Map<String, dynamic> _number(String key, String label, int? n) => {
      'key': key,
      'label': label,
      'number': n,
      'about': 'About $label.',
      'source': 'From somewhere',
      'calculation': '1 + 2 = 3',
      'meaning': n == null
          ? null
          : {
              'number': n,
              'is_master': n > 9,
              'title': 'Title $key',
              'meaning': 'Meaning $key.',
              'keywords': ['curious'],
              'strengths': ['Strength $key'],
              'challenges': ['Challenge $key'],
              'guidance': 'Guidance $key.',
              'work_style': '',
              'career_paths': <String>[],
            },
    };

Map<String, dynamic> _year(int year, int number, String theme) => {
      'year': year,
      'number': number,
      'theme': theme,
      'summary': 'Summary $year',
      'opportunities': ['Opportunity $year'],
      'challenges': ['Challenge $year'],
    };

Map<String, dynamic> _profile({int? personality = 1}) => {
      'has_profile': true,
      'profile': {'full_name': 'Areej', 'birth_date': '2003-01-15'},
      'numbers': [
        _number('life_path', 'Life Path', 3),
        _number('destiny', 'Destiny', 3),
        _number('soul_urge', 'Soul Urge', 11),
        _number('personality', 'Personality', personality),
        _number('birthday', 'Birth Day', 6),
      ],
      'lucky': {
        'numbers': [1, 3, 5],
        'colors': [
          {'name': 'Gold', 'hex': '#F5B942'}
        ],
        'gemstones': ['Amethyst'],
        'days': ['Thursday'],
      },
      'personal_years': [_year(2027, 9, 'Letting go'), _year(2026, 8, 'Reward')],
      'careers': {
        'top': [
          for (final t in ['Creative arts', 'Writer', 'Artist', 'Designer', 'Marketing'])
            {
              'title': t,
              'matches': ['Life Path', 'Destiny']
            },
        ],
        'complementary': ['Public Speaker'],
        'why': ['Because of your Life Path.'],
        'note': 'Combine with career assessment for best results',
      },
      'note': 'Numerology is a traditional reflection tool.',
    };

void main() {
  setUpAll(loadRealFonts);

  Future<AppHarness> open(WidgetTester tester, Map<String, dynamic> profile,
      {String route = '/numerology', Size size = const Size(1280, 4000)}) async {
    addTearDown(() => harnessTearDown(tester));
    final backend = FakeBackend('full')
      ..overrides['GET /numerology/profile'] = (_) => FakeBackend.json(profile);
    final app = AppHarness(tester, backend);
    await app.open(route, size: size);
    return app;
  }

  test('the shared text has the numbers but not the birth date', () {
    final text = NumerologyProfile.fromJson(_profile(personality: null))!.shareText;
    expect(text, contains('Soul Urge: 11 - Title soul_urge'));
    expect(text, contains('My 2027: Letting go'));
    expect(text, isNot(contains('2003')));
    expect(text, isNot(contains('null')));
  });

  testWidgets('shows all numbers, careers, lucky features, year and note', (tester) async {
    final app = await open(tester, _profile());
    for (final label in ['Life Path', 'Destiny', 'Soul Urge', 'Personality', 'Birth Day']) {
      expect(find.textContaining('$label Number'), findsOneWidget, reason: label);
    }
    for (final text in [
      '11',
      'Master number',
      'Share',
      'Creative arts',
      'Writer',
      'Artist',
      'Designer',
      'Marketing',
      'Public Speaker',
      'Because of your Life Path.',
      'Note: Combine with career assessment for best results',
      'Gold',
      'Amethyst',
      'Thursday',
      'Letting go',
      'Opportunity 2027',
      'Challenge 2027',
      'Numerology is a traditional reflection tool.',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    await app.close();
  });

  testWidgets('a number card opens and closes', (tester) async {
    final app = await open(tester, _profile());
    expect(find.text('Guidance life_path.'), findsNothing);
    await tester.tap(find.text('Show more').first);
    await app.settle();
    for (final text in ['Strength life_path', 'Challenge life_path', 'Guidance life_path.', 'curious']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    await tester.tap(find.text('Show less'));
    await app.settle();
    expect(find.text('Guidance life_path.'), findsNothing);
    await app.close();
  });

  testWidgets('the other year can be chosen', (tester) async {
    final app = await open(tester, _profile());
    await tester.tap(find.text('2026'));
    await app.settle();
    expect(find.text('Reward'), findsOneWidget);
    expect(find.text('Letting go'), findsNothing);
    await app.close();
  });

  testWidgets('Recalculate opens the filled-in form, which saves', (tester) async {
    final app = await open(tester, _profile());
    await tester.tap(find.text('Recalculate'));
    await app.settle();
    // It used to open an empty page.
    expect(find.text('Calculate Your Numbers'), findsOneWidget);
    expect(find.text('Areej'), findsOneWidget);
    expect(find.text('2003-01-15'), findsOneWidget);
    await tester.tap(find.text('Calculate my numbers'));
    await app.settle();
    expect(app.backend.requests, contains('POST /numerology/profile'));
    expect(find.text('Your Five Numbers'), findsOneWidget);
    await app.close();
  });

  testWidgets('Career insights opens its page, and back returns', (tester) async {
    final app = await open(tester, _profile());
    await tester.tap(find.text('Career insights'));
    await app.settle();
    expect(app.backend.requests, contains('GET /numerology/career-insights'));
    for (final text in ['Career Insights', 'Careers that align', 'Your natural strengths', 'Your work style']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    await tester.tap(find.byIcon(Icons.arrow_back));
    await app.settle();
    expect(find.text('Your Five Numbers'), findsOneWidget);
    await app.close();
  });

  testWidgets('the form of a new student starts with the account name', (tester) async {
    final app = await open(tester, {'has_profile': false}, route: '/numerology/edit');
    final name = (app.backend.session['user'] as Map)['full_name'] as String;
    expect(find.widgetWithText(TextFormField, name), findsOneWidget);
    await app.close();
  });

  testWidgets('a name in another script is explained and not sent', (tester) async {
    final app = await open(tester, _profile(), route: '/numerology/edit');
    await tester.enterText(find.byType(TextFormField).first, 'اریج');
    await tester.tap(find.text('Calculate my numbers'));
    await app.settle();
    expect(find.textContaining('in English letters'), findsOneWidget);
    expect(app.backend.requests, isNot(contains('POST /numerology/profile')));
    await app.close();
  });

  testWidgets('opened cards fit a small phone, also without a number', (tester) async {
    final app = await open(tester, _profile(personality: null), size: const Size(320, 9000));
    final errors = await app.collectErrors(() async {
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.text('Show more').first);
        await app.settle();
      }
    });
    expect(errors, isEmpty);
    expect(find.text('No number'), findsOneWidget);
    expect(find.text('Show less'), findsNWidgets(4));
    await app.close();
  });
}
