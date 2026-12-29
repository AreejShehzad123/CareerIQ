import 'dart:convert';
import 'dart:io';

import 'package:careeriq/app.dart';
import 'package:careeriq/core/network/api_client.dart';
import 'package:careeriq/core/router/app_router.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
// The only supported way to stop google_fonts from using the network in tests.
// ignore: implementation_imports
import 'package:google_fonts/src/google_fonts_base.dart' as google_fonts;
import 'package:shared_preferences/shared_preferences.dart';

/// Responses recorded from the real backend by
/// `backend/scripts/export_ui_fixtures.py`.
final Map<String, dynamic> apiFixtures =
    jsonDecode(File('test/fixtures/api.json').readAsStringSync()) as Map<String, dynamic>;

/// Serves [apiFixtures] in place of the network.
class FakeBackend implements HttpClientAdapter {
  FakeBackend(this.account);

  /// 'full', 'empty', or null for a signed-out visitor.
  final String? account;
  final List<String> requests = [];
  final Map<String, ResponseBody Function(RequestOptions)> overrides = {};

  Map<String, dynamic> get _data => apiFixtures[account] as Map<String, dynamic>;

  static ResponseBody json(Object? body, {int status = 200}) => ResponseBody.fromString(
        jsonEncode(body),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  Map<String, dynamic> get session => {
        'user': _data['user'],
        'tokens': {'access_token': 'test', 'refresh_token': 'test', 'expires_in': 1800},
      };

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final key = '${options.method} ${options.path}';
    requests.add(key);
    final override = overrides[key];
    if (override != null) return override(options);
    if (options.path == '/auth/refresh' || options.path == '/auth/login') return json(session);
    if (options.method != 'GET') return json({'ok': true});

    final responses = _data['responses'] as Map<String, dynamic>;
    final query = Uri(queryParameters: {
      for (final e in options.queryParameters.entries) e.key: '${e.value}',
    }).query;
    final hit = responses['${options.path}?${Uri.decodeComponent(query)}'] ??
        responses[options.path] ??
        // Same endpoint recorded with other filters.
        responses.entries
            .where((e) => e.key.startsWith('${options.path}?'))
            .map((e) => e.value)
            .firstOrNull;
    if (hit == null) {
      return json({
        'error': {'message': 'No fixture for $key'},
      }, status: 404);
    }
    return json((hit as Map)['body'], status: hit['status'] as int);
  }

  @override
  void close({bool force = false}) {}
}

/// Leaves "Recommended for your field" without cards, for tests that count or tap the
/// cards of the other sections. Its own tests are in for_field_test.dart.
ResponseBody noFieldCards(RequestOptions _) => FakeBackend.json({'status': 'needs_assessment'});

class _RobotoManifest implements AssetManifest {
  @override
  List<String> listAssets() => [
        for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold'])
          'google_fonts/PlusJakartaSans-$weight.ttf',
      ];

  @override
  List<AssetMetadata>? getAssetVariants(String key) => null;
}

/// Flutter's default test font draws every glyph as a wide square, which makes
/// overflow checks meaningless. Use the Roboto files that ship with the SDK.
Future<void> loadRealFonts() async {
  final root = Platform.environment['FLUTTER_ROOT']!;
  Future<ByteData> read(String name) async => ByteData.sublistView(
      await File('$root/bin/cache/artifacts/material_fonts/$name').readAsBytes());

  final regular = await read('roboto-regular.ttf');
  await (FontLoader('MaterialIcons')..addFont(read('materialicons-regular.otf'))).load();
  await (FontLoader('Roboto')..addFont(Future.value(regular))).load();

  google_fonts.assetManifest = _RobotoManifest();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMessageHandler('flutter/assets', (message) async {
    final key = Uri.decodeFull(utf8.decode(Uint8List.sublistView(message!)));
    if (key.startsWith('google_fonts/')) return regular;
    final file = File('build/unit_test_assets/$key');
    return file.existsSync() ? ByteData.sublistView(file.readAsBytesSync()) : null;
  });
}

class AppHarness {
  AppHarness(this.tester, this.backend);

  final WidgetTester tester;
  final FakeBackend backend;
  final List<String> errors = [];
  late ProviderContainer container;

  /// Starts the real app on [route] with a screen of [size].
  Future<void> open(String route, {Size size = const Size(412, 915), double textScale = 1}) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    SharedPreferences.setMockInitialValues({
      if (backend.account != null) ...{
        'auth.user': jsonEncode(backend.session['user']),
        'auth.access': 'test',
        'auth.refresh': 'test',
        'auth.remember': true,
      },
    });
    container = ProviderContainer(overrides: [
      apiClientProvider.overrideWith(
        (ref) => ApiClient('http://test')..dio.httpClientAdapter = backend,
      ),
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const CareerIqApp(),
    ));
    await settle();
    if (route != '/') {
      // Problems on the start page belong to that page's own test.
      errors.clear();
      container.read(routerProvider).go(route);
      await settle();
    }
  }

  /// pumpAndSettle never returns here: several widgets animate forever.
  Future<void> settle() async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.pump(const Duration(seconds: 10));
  }

  /// Runs [body] and returns every Flutter error raised meanwhile.
  Future<List<String>> collectErrors(Future<void> Function() body) async {
    final previous = FlutterError.onError;
    // Describe errors right away: the widgets involved are gone later.
    FlutterError.onError = (e) =>
        errors.add('${e.exceptionAsString().split('\n').first}${_location(e)}');
    try {
      await body();
    } finally {
      FlutterError.onError = previous;
    }
    final found = [...errors];
    errors.clear();
    return found;
  }

  /// The app source line responsible, e.g. ` at login_screen.dart:88:15`.
  static String _location(FlutterErrorDetails e) {
    final text = e
        .toDiagnosticsNode(style: DiagnosticsTreeStyle.error)
        .toStringDeep(wrapWidth: 10000);
    final match = RegExp(r'(?:frontend/lib/|package:careeriq/)[\w/]*?(\w+\.dart:\d+:\d+)').firstMatch(text);
    return match == null ? '' : ' at ${match.group(1)}';
  }
}

void harnessTearDown(WidgetTester tester) {
  tester.view.reset();
  tester.platformDispatcher.clearAllTestValues();
}
