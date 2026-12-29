import 'dart:convert';

import 'package:careeriq/features/achievements/achievements_models.dart';
import 'package:careeriq/features/achievements/achievements_providers.dart';
import 'package:careeriq/features/achievements/certificate_pdf.dart';
import 'package:careeriq/features/achievements/widgets/certificates_section.dart';
import 'package:careeriq/shared/save_pdf.dart';
import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

Map<String, dynamic> _my(String account) =>
    ((apiFixtures[account]['responses'] as Map)['/achievements/my'] as Map)['body'] as Map<String, dynamic>;

Certificate _certificate({String name = 'Ayan Test Khan'}) => Certificate(
      type: 'level-5',
      title: 'Level 5 Certificate',
      achievement: 'reaching Level 5 on the CareerIQ career guidance platform',
      earned: true,
      progress: const Progress(5, 5),
      name: name,
      issuedOn: DateTime(2026, 12, 5),
      credentialId: 'CIQ-0123456789',
    );

void main() {
  setUpAll(loadRealFonts);

  Future<AppHarness> open(WidgetTester tester, FakeBackend backend, [String route = '/achievements']) async {
    addTearDown(() => harnessTearDown(tester));
    final app = AppHarness(tester, backend);
    await app.open(route, size: const Size(1280, 5000));
    return app;
  }

  testWidgets('shows streak, weekly challenges, certificates and badge progress', (tester) async {
    final my = _my('full');
    final app = await open(tester, FakeBackend('full'));
    expect(find.text('Daily Login Streak'), findsOneWidget);
    expect(find.text('1 day'), findsOneWidget);
    expect(find.text('2 days to the 3-day badge (+100 XP)'), findsOneWidget);
    for (final days in [3, 7, 14, 30, 100]) {
      expect(find.text('$days days'), findsWidgets);
    }
    expect(find.text('Weekly Challenges'), findsOneWidget);
    for (final c in my['weekly']['challenges'] as List) {
      expect(find.text(c['title'] as String), findsOneWidget);
    }
    expect(find.textContaining('+500 XP and the Weekly Champion badge'), findsOneWidget);
    for (final c in my['certificates'] as List) {
      expect(find.text(c['title'] as String), findsOneWidget);
    }
    expect(find.text('Download PDF'), findsNWidgets((my['certificates'] as List).where((c) => c['earned'] == true).length));
    expect(find.text('Week Warrior'), findsOneWidget);
    expect(find.text('1/7'), findsOneWidget);
    expect(find.text('+500 XP per week'), findsOneWidget);
    await app.close();
  });

  testWidgets('a finished week and a full streak are celebrated in words', (tester) async {
    final my = jsonDecode(jsonEncode(_my('full'))) as Map<String, dynamic>;
    my['weekly']['completed'] = true;
    my['weekly']['weeks_won'] = 2;
    for (final m in my['streak']['milestones'] as List) {
      m['earned'] = true;
    }
    final app = await open(tester, FakeBackend('full')..overrides['GET /achievements/my'] = ((_) => FakeBackend.json(my)));
    expect(find.textContaining('You are a Weekly Champion'), findsOneWidget);
    expect(find.text('Weeks won: 2'), findsOneWidget);
    expect(find.text('You have earned every streak badge!'), findsOneWidget);
    await app.close();
  });

  testWidgets('a challenge leads to the page where it is done', (tester) async {
    final my = jsonDecode(jsonEncode(_my('empty'))) as Map<String, dynamic>;
    (my['weekly']['challenges'] as List).first['route'] = '/study';
    final app = await open(tester, FakeBackend('empty')..overrides['GET /achievements/my'] = ((_) => FakeBackend.json(my)));
    await tester.tap(find.text((my['weekly']['challenges'] as List).first['title'] as String));
    await app.settle();
    expect(app.backend.requests, contains('GET /study/overview'));
    await app.close();
  });

  testWidgets('downloads an earned certificate as a PDF', (tester) async {
    addTearDown(() => harnessTearDown(tester));
    Uint8List? saved;
    String? filename;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1200, 900);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        savePdfProvider.overrideWithValue((bytes, name) async {
          saved = bytes;
          filename = name;
        }),
      ],
      child: MaterialApp(home: Scaffold(body: CertificatesSection(certificates: [_certificate()]))),
    ));
    expect(find.text('Issued on 5 December 2026'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.text('Download PDF'));
      for (var i = 0; i < 100 && saved == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pump();
    expect(find.text('Your certificate is ready.'), findsOneWidget);
    expect(filename, 'careeriq-level-5-certificate.pdf');
    expect(ascii.decode(saved!.sublist(0, 5)), '%PDF-');
  });

  test('every name gives a one-page certificate', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final name in ['A B', 'Muhammad Abdullah Khan Yousafzai ' * 3, 'محمد علی', 'Zoë Łukasz']) {
      final pdf = latin1.decode(await buildCertificatePdf(_certificate(name: name)));
      expect(RegExp(r'/Type\s*/Page[^s]').allMatches(pdf).length, 1, reason: name);
    }
  });

  test('LinkedIn form is filled in without personal details', () {
    final url = _certificate().linkedInUrl;
    expect(url.host, 'www.linkedin.com');
    expect(url.path, '/profile/add');
    expect(url.queryParameters, {
      'startTask': 'CERTIFICATION_NAME',
      'name': 'CareerIQ Level 5 Certificate',
      'organizationName': 'CareerIQ',
      'issueYear': '2026',
      'issueMonth': '12',
      'certId': 'CIQ-0123456789',
    });
  });

  testWidgets('confetti only for badges that are new', (tester) async {
    final my = {..._my('full'), 'new_badges': <String>[]};
    final backend = FakeBackend('full')..overrides['GET /achievements/my'] = ((_) => FakeBackend.json(my));
    final app = await open(tester, backend);
    bool playing() => tester
        .widgetList<ConfettiWidget>(find.byType(ConfettiWidget))
        .any((w) => w.confettiController.state == ConfettiControllerState.playing);

    Future<void> reload() async {
      app.container.invalidate(myAchievementsProvider);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    await reload();
    expect(playing(), isFalse);
    my['new_badges'] = ['first-steps'];
    await reload();
    expect(playing(), isTrue);
    await app.close();
  });

  testWidgets('visits to scholarships and universities are reported', (tester) async {
    final app = await open(tester, FakeBackend('full'), '/scholarships');
    expect(app.backend.requests, contains('POST /achievements/track/scholarship_view'));
    await app.close();
    final next = await open(tester, FakeBackend('full'), '/universities');
    expect(next.backend.requests, contains('POST /achievements/track/university_view'));
    await next.close();
  });
}
