/// Theme slot published for a logo on nidef.et.
enum NidefLogoTheme {
  /// Full-color primary mark. Catalog value `colour`.
  colour,

  /// Single-color mark. Catalog value `mono`.
  mono,

  /// Mark intended for a dark background. Catalog value `on-dark`.
  onDark,
}

/// Category used to group logos, matching the nidef.et catalog.
enum NidefLogoCategory {
  /// Technology and software marks.
  technology('Technology'),

  /// Banks, payments, and other finance marks.
  finance('Finance'),

  /// Government and public-institution marks.
  government('Government'),

  /// Schools, universities, and other education marks.
  education('Education'),

  /// Hospitals and other health marks.
  health('Health'),

  /// Media, arts, and culture marks.
  culture('Culture'),

  /// Marks that do not fall into another category.
  other('Other');

  const NidefLogoCategory(this.label);

  /// Display label for this category.
  final String label;
}

/// A verified SVG file in the pinned catalog.
class NidefLogoFile {
  /// Creates a catalog file record.
  const NidefLogoFile({
    required this.url,
    required this.sha256,
    required this.bytes,
  });

  /// HTTPS URL on nidef.et.
  final String url;

  /// Lower-case SHA-256 of the file bytes.
  final String sha256;

  /// Expected file length in bytes.
  final int bytes;
}

/// Parsed SVG view box.
class NidefLogoViewBox {
  /// Creates a view box from the catalog `viewBox` string.
  const NidefLogoViewBox(this.minX, this.minY, this.width, this.height);

  /// Minimum x.
  final double minX;

  /// Minimum y.
  final double minY;

  /// Width of the view box.
  final double width;

  /// Height of the view box.
  final double height;

  /// Width divided by height.
  double get aspectRatio => width / height;
}

/// One theme variant of a logo.
class NidefLogoVariant {
  /// Creates a catalog variant.
  const NidefLogoVariant({
    required this.key,
    required this.label,
    required this.theme,
    required this.viewBox,
    required this.file,
    this.fallbackOf,
  });

  /// Catalog variant key, for example `primary-color`.
  final String key;

  /// Short label, for example `Primary` or `Black`.
  final String label;

  /// Theme slot this variant fills.
  final NidefLogoTheme theme;

  /// Intrinsic bounds of the SVG.
  final NidefLogoViewBox viewBox;

  /// SVG file for this variant.
  final NidefLogoFile file;

  /// Variant key whose artwork this one reuses, when set.
  final String? fallbackOf;

  /// Width divided by height.
  double get aspectRatio => viewBox.aspectRatio;
}

/// One logo in the pinned nidef.et catalog.
class NidefLogo {
  /// Creates a catalog logo record.
  const NidefLogo({
    required this.name,
    required this.slug,
    required this.sdkName,
    required this.methodName,
    required this.category,
    required this.description,
    required this.accessibleDescription,
    required this.attribution,
    required this.copyrightNotice,
    required this.tags,
    required this.embeddingAllowed,
    required this.defaultVariantKey,
    required this.rightsNotice,
    required this.usageGuidance,
    required this.revision,
    required this.variants,
  });

  /// Display name.
  final String name;

  /// Catalog slug.
  final String slug;

  /// SDK identifier from the catalog, for example `AbayBankLogo`.
  final String sdkName;

  /// Generated Dart member name, for example `abayBank`.
  final String methodName;

  /// Catalog category.
  final NidefLogoCategory category;

  /// Short description from the catalog.
  final String description;

  /// Text alternative for the mark.
  final String accessibleDescription;

  /// Attribution line from the catalog.
  final String attribution;

  /// Copyright notice from the catalog. Empty when the catalog has none.
  final String copyrightNotice;

  /// Search tags from the catalog.
  final List<String> tags;

  /// Whether nidef.et allows this mark to be embedded.
  final bool embeddingAllowed;

  /// Variant key used when the caller does not pick a theme.
  final String defaultVariantKey;

  /// Trademark notice published with the logo.
  final String rightsNotice;

  /// Usage guidance published with the logo.
  final String usageGuidance;

  /// Catalog revision of this logo.
  final int revision;

  /// Theme variants, including slots that reuse another file.
  final List<NidefLogoVariant> variants;

  /// The variant selected by [defaultVariantKey].
  NidefLogoVariant get defaultVariant => variantFor(null);

  /// Resolves [theme], or the default variant when [theme] is null.
  ///
  /// A theme with no dedicated slot uses the default variant.
  NidefLogoVariant variantFor(NidefLogoTheme? theme) {
    if (theme == null) {
      return variants.firstWhere(
        (NidefLogoVariant variant) => variant.key == defaultVariantKey,
      );
    }
    for (final variant in variants) {
      if (variant.theme == theme) {
        return variant;
      }
    }
    return variantFor(null);
  }

  @override
  String toString() => name;
}

/// A category group of logos.
///
/// Generated groups add a field for each logo, in the style of
/// `flutter_any_logo`.
abstract class NidefLogoGroup {
  /// Creates a category group.
  const NidefLogoGroup();

  /// Category this group represents.
  NidefLogoCategory get category;

  /// Logos in this group, sorted by display name.
  List<NidefLogo> get values;

  /// Display label.
  String get label => category.label;
}
