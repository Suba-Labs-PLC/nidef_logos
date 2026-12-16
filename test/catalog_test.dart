import 'package:flutter_test/flutter_test.dart';
import 'package:nidef_logos/nidef_logos.dart';

void main() {
  test('pins a catalog of unique logos', () {
    final logos = NidefLogos.logos;
    expect(logos, isNotEmpty);
    expect(NidefLogos.catalogReleaseId, isNotEmpty);
    expect(NidefLogos.catalogGeneration, greaterThan(0));
    expect(NidefLogos.logosSha256, hasLength(64));

    final slugs = logos.map((NidefLogo logo) => logo.slug).toSet();
    final methods = logos.map((NidefLogo logo) => logo.methodName).toSet();
    expect(slugs, hasLength(logos.length));
    expect(methods, hasLength(logos.length));
    expect(NidefLogos.asMap().keys, methods);

    final grouped = NidefLogos.categories
        .expand((NidefLogoGroup group) => group.values)
        .toList();
    expect(grouped, hasLength(logos.length));
    expect(grouped.map((NidefLogo logo) => logo.slug).toSet(), slugs);
  });

  test('exposes named handles for a logo and its category', () {
    expect(NidefLogos.logo360Ground.slug, '360-ground');
    expect(NidefLogos.logo360Ground.sdkName, 'Logo360Ground');
    expect(NidefLogos.logo360Ground.category, NidefLogoCategory.technology);
    expect(
      NidefLogos.technology.logo360Ground,
      same(NidefLogos.logo360Ground),
    );
    expect(
      NidefLogos.technology.values,
      contains(NidefLogos.logo360Ground),
    );

    expect(NidefLogos.abayBank.category, NidefLogoCategory.finance);
    expect(NidefLogos.finance.abayBank, same(NidefLogos.abayBank));
    expect(NidefLogos.get('Abay Bank'), NidefLogos.abayBank);
    expect(NidefLogos.get('abay-bank'), NidefLogos.abayBank);
    expect(NidefLogos.get('AbayBankLogo'), NidefLogos.abayBank);
    expect(NidefLogos.metadata('missing'), isNull);
    expect(() => NidefLogos.get('missing'), throwsArgumentError);
  });

  test('every variant is an SVG on nidef.et', () {
    for (final logo in NidefLogos.logos) {
      expect(logo.embeddingAllowed, isTrue);
      expect(logo.defaultVariant.key, logo.defaultVariantKey);
      expect(logo.rightsNotice, isNotEmpty);
      for (final variant in logo.variants) {
        final uri = Uri.parse(variant.file.url);
        expect(uri.scheme, 'https');
        expect(uri.host, 'nidef.et');
        expect(variant.file.sha256, hasLength(64));
        expect(variant.file.bytes, greaterThan(0));
        expect(variant.viewBox.width, greaterThan(0));
        expect(variant.aspectRatio, greaterThan(0));
      }
      expect(
        logo.variantFor(NidefLogoTheme.colour).theme,
        NidefLogoTheme.colour,
      );
      expect(logo.variantFor(NidefLogoTheme.mono).theme, NidefLogoTheme.mono);
      expect(
        logo.variantFor(NidefLogoTheme.onDark).theme,
        NidefLogoTheme.onDark,
      );
    }
  });

  test('fallback slots can share the primary file', () {
    final logo = NidefLogos.logo360Ground;
    final colour = logo.variantFor(NidefLogoTheme.colour);
    final mono = logo.variantFor(NidefLogoTheme.mono);
    expect(mono.fallbackOf, colour.key);
    expect(mono.file.sha256, colour.file.sha256);
  });
}
