import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:nidef_logos/nidef_logos.dart';
import 'package:nidef_logos/src/nidef_logos_base.dart';

void main() {
  setUp(() {
    NidefLogos.config
      ..allowRuntimeFetching = true
      ..httpClient = null;
    resetNidefLogosStateForTest();
  });

  tearDown(() {
    NidefLogos.config.httpClient?.close();
    NidefLogos.config
      ..allowRuntimeFetching = true
      ..httpClient = null;
    resetNidefLogosStateForTest();
  });

  test('matches bundled svg asset paths', () {
    final logo = NidefLogos.abayBank;
    final variant = logo.defaultVariant;
    expect(
      findNidefLogoAssetPath(
        logo: logo,
        variant: variant,
        manifest: <String>['assets/${logo.slug}/${variant.key}.svg'],
      ),
      'assets/${logo.slug}/${variant.key}.svg',
    );
    expect(
      findNidefLogoAssetPath(
        logo: logo,
        variant: variant,
        manifest: <String>['assets\\${logo.slug}-${variant.key}.svg'],
      ),
      'assets\\${logo.slug}-${variant.key}.svg',
    );
    expect(
      findNidefLogoAssetPath(
        logo: logo,
        variant: variant,
        manifest: const <String>['assets/other.svg'],
      ),
      isNull,
    );
  });

  test('refuses a logo URL outside nidef.et', () {
    expect(
      () => fetchNidefLogoFile(
        const NidefLogoFile(
          url: 'https://example.com/logo.svg',
          sha256: 'abc',
          bytes: 1,
        ),
      ),
      throwsA(
        isA<Exception>().having(
          (Exception error) => error.toString(),
          'message',
          contains('outside https://nidef.et'),
        ),
      ),
    );
  });

  test('rejects a file that does not match the catalog hash', () async {
    final client = _BytesClient(
      utf8.encode('<svg xmlns="http://www.w3.org/2000/svg"/>'),
      200,
    );
    NidefLogos.config.httpClient = client;
    await expectLater(NidefLogos.logo360Ground.bytes(), throwsException);
    expect(client.calls, 1);
    expect(
        peekNidefLogoBytes(NidefLogos.logo360Ground.defaultVariant.file.sha256),
        isNull);
  });

  test('does not hit the network when runtime fetching is disabled', () async {
    final client = _BytesClient(const <int>[], 200);
    NidefLogos.config
      ..allowRuntimeFetching = false
      ..httpClient = client;
    await expectLater(NidefLogos.logo360Ground.bytes(), throwsException);
    expect(client.calls, 0);
  });

  test('downloads 360 Ground and reuses the copy for a fallback theme',
      () async {
    final client = HttpOverrides.runZoned(
      () => IOClient(HttpClient()),
      createHttpClient: (SecurityContext? context) =>
          _DirectHttpOverrides().createHttpClient(context),
    );
    NidefLogos.config.httpClient = client;
    final file = NidefLogos.logo360Ground.defaultVariant.file;
    final bytes = await NidefLogos.logo360Ground.bytes();
    expect(bytes.length, file.bytes);

    final offline = _BytesClient(const <int>[], 500);
    NidefLogos.config.httpClient = offline;
    final again = await NidefLogos.logo360Ground.bytes(
      theme: NidefLogoTheme.mono,
    );
    expect(again, bytes);
    expect(offline.calls, 0);
    client.close();
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('draws a downloaded logo', (WidgetTester tester) async {
    final client = HttpOverrides.runZoned(
      () => IOClient(HttpClient()),
      createHttpClient: (SecurityContext? context) =>
          _DirectHttpOverrides().createHttpClient(context),
    );
    NidefLogos.config.httpClient = client;
    await tester.runAsync(() => NidefLogos.logo360Ground.bytes());
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: NidefLogos.logo360Ground.image(height: 48)),
      ),
    );
    expect(find.byType(SvgPicture), findsOneWidget);
  }, timeout: const Timeout(Duration(minutes: 2)));
}

class _BytesClient extends http.BaseClient {
  _BytesClient(this.body, this.statusCode);

  final List<int> body;
  final int statusCode;
  int calls = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    calls += 1;
    return http.StreamedResponse(
      Stream<List<int>>.value(body),
      statusCode,
      request: request,
    );
  }

  @override
  void close() {}
}

/// Uses the real dart:io client. Flutter tests replace [HttpClient] with a fake
/// that answers every request with HTTP 400.
class _DirectHttpOverrides extends HttpOverrides {
  @override
  // The base implementation builds a real client. Calling it here skips the
  // fake client installed by flutter_test.
  // ignore: unnecessary_overrides
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context);
  }
}
