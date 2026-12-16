import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

/// Downloads the current nidef.et catalog and regenerates the pinned logo data
/// and the `NidefLogos` members.
///
/// Run from anywhere inside the package:
///
/// ```sh
/// dart run tool/update_catalog.dart
/// ```
Future<void> main() async {
  final root = _packageRoot(Directory.current);
  final client = http.Client();
  try {
    final catalog =
        await _getJson(client, Uri.parse('https://nidef.et/api/v1/catalog'));
    if (catalog['schemaVersion'] != 1) {
      throw StateError(
        'Unsupported catalog schemaVersion: ${catalog['schemaVersion']}',
      );
    }
    final releaseId = catalog['releaseId'] as String;
    final generation = catalog['generation'] as int;
    final manifestRef = catalog['manifest'] as Map<String, dynamic>;
    final manifestBytes = await _getVerifiedBytes(client, manifestRef);
    final manifest =
        jsonDecode(utf8.decode(manifestBytes)) as Map<String, dynamic>;
    final logosRef = manifest['logos'] as Map<String, dynamic>;
    final logosBytes = await _getVerifiedBytes(client, logosRef);
    final logosJson = jsonDecode(utf8.decode(logosBytes)) as List<dynamic>;

    final parsed = <_Logo>[];
    for (final entry in logosJson) {
      parsed.add(_Logo.parse(entry as Map<String, dynamic>));
    }
    parsed.sort(
      (_Logo a, _Logo b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    _checkMethodNames(parsed);

    final generated = Directory(
      '${root.path}${Platform.pathSeparator}lib${Platform.pathSeparator}src${Platform.pathSeparator}generated',
    );
    generated.createSync(recursive: true);
    final logosSha = sha256.convert(logosBytes).toString();
    File('${generated.path}${Platform.pathSeparator}nidef_logo_catalog.g.dart')
        .writeAsStringSync(
      _catalogSource(
        releaseId: releaseId,
        generation: generation,
        logosSha256: logosSha,
        logos: parsed,
      ),
    );
    File('${generated.path}${Platform.pathSeparator}nidef_logos.g.dart')
        .writeAsStringSync(_apiSource(parsed));

    stdout.writeln(
      'Pinned ${parsed.length} logos from release $releaseId '
      '(generation $generation).',
    );
  } finally {
    client.close();
  }
}

Directory _packageRoot(Directory start) {
  var dir = start;
  while (true) {
    final pubspec = File('${dir.path}${Platform.pathSeparator}pubspec.yaml');
    if (pubspec.existsSync() &&
        pubspec.readAsStringSync().contains('name: nidef_logos')) {
      return dir;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) {
      throw StateError(
        'Could not find the nidef_logos package from ${start.path}.',
      );
    }
    dir = parent;
  }
}

Future<Map<String, dynamic>> _getJson(http.Client client, Uri uri) async {
  final bytes = await _getBytes(client, uri);
  final decoded = jsonDecode(utf8.decode(bytes));
  if (decoded is! Map) {
    throw StateError('Expected a JSON object from $uri');
  }
  return Map<String, dynamic>.from(decoded);
}

Future<List<int>> _getVerifiedBytes(
  http.Client client,
  Map<String, dynamic> ref,
) async {
  final url = ref['url'] as String;
  final expectedSha = (ref['sha256'] as String).toLowerCase();
  final expectedBytes = ref['bytes'] as int;
  _requireNidefUrl(url);
  final bytes = await _getBytes(client, Uri.parse(url));
  final actualSha = sha256.convert(bytes).toString();
  if (bytes.length != expectedBytes || actualSha != expectedSha) {
    throw StateError('Catalog file $url did not match its published hash.');
  }
  return bytes;
}

Future<List<int>> _getBytes(http.Client client, Uri uri) async {
  _requireNidefUrl(uri.toString());
  final response = await client.get(uri);
  final resolved = response.request?.url;
  if (resolved != null &&
      (resolved.scheme != 'https' || resolved.host != 'nidef.et')) {
    throw StateError(
        'Refusing to follow a redirect outside nidef.et: $resolved');
  }
  if (response.statusCode != 200) {
    throw StateError('GET $uri failed with HTTP ${response.statusCode}.');
  }
  return response.bodyBytes;
}

void _requireNidefUrl(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https' || uri.host != 'nidef.et') {
    throw StateError('Refusing a catalog URL outside https://nidef.et: $url');
  }
}

void _checkMethodNames(List<_Logo> logos) {
  final seen = <String, _Logo>{};
  for (final logo in logos) {
    final previous = seen[logo.methodName];
    if (previous != null) {
      throw StateError(
        'Method ${logo.methodName} is used by both ${previous.slug} and ${logo.slug}.',
      );
    }
    seen[logo.methodName] = logo;
  }
}

const Map<String, String> _categoryClasses = <String, String>{
  'technology': 'NidefTechnologyLogos',
  'finance': 'NidefFinanceLogos',
  'government': 'NidefGovernmentLogos',
  'education': 'NidefEducationLogos',
  'health': 'NidefHealthLogos',
  'culture': 'NidefCultureLogos',
  'other': 'NidefOtherLogos',
};

const List<String> _categoryOrder = <String>[
  'technology',
  'finance',
  'government',
  'education',
  'health',
  'culture',
  'other',
];

String _catalogSource({
  required String releaseId,
  required int generation,
  required String logosSha256,
  required List<_Logo> logos,
}) {
  final buffer = StringBuffer()
    ..writeln('// Generated by tool/update_catalog.dart. Do not edit by hand.')
    ..writeln()
    ..writeln("import '../nidef_logo.dart';")
    ..writeln()
    ..writeln('/// Release id of the pinned nidef.et catalog.')
    ..writeln("const String kNidefCatalogReleaseId = ${_dart(releaseId)};")
    ..writeln()
    ..writeln('/// Catalog generation of [kNidefCatalogReleaseId].')
    ..writeln('const int kNidefCatalogGeneration = $generation;')
    ..writeln()
    ..writeln('/// SHA-256 of the pinned logos.json file.')
    ..writeln("const String kNidefLogosSha256 = ${_dart(logosSha256)};")
    ..writeln();

  for (final logo in logos) {
    buffer
      ..writeln('/// ${logo.name}.')
      ..writeln(
        'const NidefLogo ${_constName(logo.methodName)} = NidefLogo(',
      )
      ..writeln('  name: ${_dart(logo.name)},')
      ..writeln('  slug: ${_dart(logo.slug)},')
      ..writeln('  sdkName: ${_dart(logo.sdkName)},')
      ..writeln('  methodName: ${_dart(logo.methodName)},')
      ..writeln('  category: NidefLogoCategory.${logo.category},')
      ..writeln('  description: ${_dart(logo.description)},')
      ..writeln(
        '  accessibleDescription: ${_dart(logo.accessibleDescription)},',
      )
      ..writeln('  attribution: ${_dart(logo.attribution)},')
      ..writeln('  copyrightNotice: ${_dart(logo.copyrightNotice)},')
      ..writeln('  tags: <String>[${_stringList(logo.tags)}],')
      ..writeln('  embeddingAllowed: ${logo.embeddingAllowed},')
      ..writeln('  defaultVariantKey: ${_dart(logo.defaultVariantKey)},')
      ..writeln('  rightsNotice: ${_dart(logo.rightsNotice)},')
      ..writeln('  usageGuidance: ${_dart(logo.usageGuidance)},')
      ..writeln('  revision: ${logo.revision},')
      ..writeln('  variants: <NidefLogoVariant>[');
    for (final variant in logo.variants) {
      buffer
        ..writeln('    NidefLogoVariant(')
        ..writeln('      key: ${_dart(variant.key)},')
        ..writeln('      label: ${_dart(variant.label)},')
        ..writeln('      theme: NidefLogoTheme.${variant.theme.name},')
        ..writeln(
          '      viewBox: NidefLogoViewBox(${_num(variant.minX)}, ${_num(variant.minY)}, ${_num(variant.width)}, ${_num(variant.height)}),',
        )
        ..writeln('      file: NidefLogoFile(')
        ..writeln('        url: ${_dart(variant.url)},')
        ..writeln('        sha256: ${_dart(variant.sha256)},')
        ..writeln('        bytes: ${variant.bytes},')
        ..writeln('      ),');
      if (variant.fallbackOf != null) {
        buffer.writeln('      fallbackOf: ${_dart(variant.fallbackOf!)},');
      }
      buffer.writeln('    ),');
    }
    buffer
      ..writeln('  ],')
      ..writeln(');')
      ..writeln();
  }

  buffer
    ..writeln('/// Logos in the pinned catalog, sorted by display name.')
    ..writeln('const List<NidefLogo> kNidefLogos = <NidefLogo>[');
  for (final logo in logos) {
    buffer.writeln('  ${_constName(logo.methodName)},');
  }
  buffer
    ..writeln('];')
    ..writeln();
  return buffer.toString();
}

String _apiSource(List<_Logo> logos) {
  final byCategory = <String, List<_Logo>>{};
  for (final category in _categoryOrder) {
    byCategory[category] = <_Logo>[];
  }
  for (final logo in logos) {
    final bucket = byCategory[logo.category];
    if (bucket == null) {
      throw StateError('Unknown category ${logo.category} on ${logo.slug}.');
    }
    bucket.add(logo);
  }

  final buffer = StringBuffer()
    ..writeln('// Generated by tool/update_catalog.dart. Do not edit by hand.')
    ..writeln()
    ..writeln("import '../nidef_logo.dart';")
    ..writeln("import '../nidef_logos_base.dart';")
    ..writeln("import '../nidef_logos_config.dart';")
    ..writeln("import '../nidef_logos_registry.dart';")
    ..writeln("import 'nidef_logo_catalog.g.dart';")
    ..writeln()
    ..writeln('/// Logos from the pinned nidef.et catalog.')
    ..writeln('abstract final class NidefLogos {')
    ..writeln('  /// Shared configuration.')
    ..writeln(
        '  static final NidefLogosConfig config = sharedNidefLogosConfig;')
    ..writeln()
    ..writeln('  /// Release id of the pinned nidef.et catalog.')
    ..writeln('  static String get catalogReleaseId => kNidefCatalogReleaseId;')
    ..writeln()
    ..writeln('  /// Catalog generation of [catalogReleaseId].')
    ..writeln('  static int get catalogGeneration => kNidefCatalogGeneration;')
    ..writeln()
    ..writeln('  /// SHA-256 of the pinned logos.json file.')
    ..writeln('  static String get logosSha256 => kNidefLogosSha256;')
    ..writeln()
    ..writeln('  /// Logos shipped in this package, sorted by name.')
    ..writeln('  static List<NidefLogo> get logos => nidefLogos;')
    ..writeln()
    ..writeln('  /// Category groups, in catalog order.')
    ..writeln(
        '  static const List<NidefLogoGroup> categories = <NidefLogoGroup>[');
  for (final category in _categoryOrder) {
    buffer.writeln('    $category,');
  }
  buffer
    ..writeln('  ];')
    ..writeln()
    ..writeln(
      '  /// Resolves [name] by display name, slug, SDK name, or method name.',
    )
    ..writeln(
        '  static NidefLogo? metadata(String name) => lookupNidefLogo(name);')
    ..writeln()
    ..writeln('  /// Resolves [name], or throws when it is not in the catalog.')
    ..writeln('  static NidefLogo get(String name) {')
    ..writeln('    final logo = lookupNidefLogo(name);')
    ..writeln('    if (logo == null) {')
    ..writeln('      throw ArgumentError.value(')
    ..writeln('        name,')
    ..writeln("        'name',")
    ..writeln(
      "        'is not in the nidef.et catalog pinned by this version of nidef_logos.',",
    )
    ..writeln('      );')
    ..writeln('    }')
    ..writeln('    return logo;')
    ..writeln('  }')
    ..writeln()
    ..writeln('  /// Completes when logo loads started so far have finished.')
    ..writeln('  static Future<void> pendingLogos() {')
    ..writeln('    return Future.wait(pendingLogoFutures);')
    ..writeln('  }')
    ..writeln()
    ..writeln('  /// Generated member name to logo.')
    ..writeln(
      '  static Map<String, NidefLogo> asMap() => nidefLogosByMethodName();',
    )
    ..writeln();

  for (final category in _categoryOrder) {
    final type = _categoryClasses[category]!;
    final label = category[0].toUpperCase() + category.substring(1);
    buffer
      ..writeln('  /// $label logos.')
      ..writeln('  static const $type $category = $type();')
      ..writeln();
  }

  final methods = logos.toList()
    ..sort(
      (_Logo a, _Logo b) => a.methodName.compareTo(b.methodName),
    );
  for (final logo in methods) {
    buffer
      ..writeln('  /// ${logo.name}.')
      ..writeln(
        '  static const NidefLogo ${logo.methodName} = ${_constName(logo.methodName)};',
      )
      ..writeln();
  }
  buffer.writeln('}');

  for (final category in _categoryOrder) {
    final type = _categoryClasses[category]!;
    final members = byCategory[category]!
      ..sort((_Logo a, _Logo b) => a.methodName.compareTo(b.methodName));
    buffer
      ..writeln()
      ..writeln(
          '/// ${category[0].toUpperCase()}${category.substring(1)} logos.')
      ..writeln('class $type extends NidefLogoGroup {')
      ..writeln('  /// Creates the $category group.')
      ..writeln('  const $type() : super();')
      ..writeln()
      ..writeln('  @override')
      ..writeln(
          '  NidefLogoCategory get category => NidefLogoCategory.$category;')
      ..writeln()
      ..writeln('  @override')
      ..writeln('  List<NidefLogo> get values => _${category}Logos;')
      ..writeln();
    for (final logo in members) {
      buffer
        ..writeln('  /// ${logo.name}.')
        ..writeln(
          '  NidefLogo get ${logo.methodName} => NidefLogos.${logo.methodName};',
        )
        ..writeln();
    }
    buffer.writeln('}');
  }

  buffer.writeln();
  for (final category in _categoryOrder) {
    buffer
      ..writeln(
        'final List<NidefLogo> _${category}Logos = List<NidefLogo>.unmodifiable(',
      )
      ..writeln('  kNidefLogos.where(')
      ..writeln(
        '    (NidefLogo logo) => logo.category == NidefLogoCategory.$category,',
      )
      ..writeln('  ),')
      ..writeln(');')
      ..writeln();
  }
  return buffer.toString();
}

String _constName(String methodName) =>
    'kNidefLogo${methodName[0].toUpperCase()}${methodName.substring(1)}';

String _stringList(List<String> values) {
  if (values.isEmpty) {
    return '';
  }
  return values.map(_dart).join(', ');
}

String _num(double value) {
  if (value == value.roundToDouble()) {
    return value.toStringAsFixed(1);
  }
  return value.toString();
}

String _dart(String value) => jsonEncode(value).replaceAll(r'$', r'\$');

const Set<String> _reserved = <String>{
  'abstract',
  'as',
  'assert',
  'async',
  'await',
  'break',
  'case',
  'catch',
  'categories',
  'category',
  'class',
  'config',
  'const',
  'continue',
  'covariant',
  'culture',
  'default',
  'deferred',
  'do',
  'dynamic',
  'education',
  'else',
  'enum',
  'export',
  'extends',
  'extension',
  'external',
  'factory',
  'false',
  'final',
  'finally',
  'finance',
  'for',
  'function',
  'get',
  'government',
  'health',
  'hide',
  'if',
  'id',
  'implements',
  'import',
  'in',
  'interface',
  'is',
  'label',
  'late',
  'library',
  'logos',
  'metadata',
  'mixin',
  'new',
  'null',
  'of',
  'on',
  'operator',
  'other',
  'part',
  'required',
  'rethrow',
  'return',
  'set',
  'show',
  'static',
  'super',
  'switch',
  'sync',
  'technology',
  'this',
  'throw',
  'true',
  'try',
  'typedef',
  'values',
  'var',
  'void',
  'while',
  'with',
  'yield',
};

final RegExp _identifier = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');

String _methodName(String sdkName, String slug) {
  String? candidate;
  if (sdkName.endsWith('Logo') && sdkName.length > 4) {
    final raw = sdkName.substring(0, sdkName.length - 4);
    if (raw.isNotEmpty) {
      candidate = raw[0].toLowerCase() + raw.substring(1);
    }
  }
  if (candidate == null || !_identifier.hasMatch(candidate)) {
    if (sdkName.startsWith('Logo') && sdkName.length > 4) {
      candidate = 'logo${sdkName.substring(4)}';
    }
  }
  if (candidate == null || !_identifier.hasMatch(candidate)) {
    candidate = _camel(slug);
  }
  if (!_identifier.hasMatch(candidate)) {
    throw StateError('Cannot build a Dart method name from $sdkName / $slug');
  }
  if (_reserved.contains(candidate)) {
    candidate = '${candidate}Logo';
  }
  if (_reserved.contains(candidate) || !_identifier.hasMatch(candidate)) {
    throw StateError('Reserved method name for $sdkName / $slug');
  }
  return candidate;
}

String _camel(String slug) {
  final parts = slug
      .split(RegExp(r'[^A-Za-z0-9]+'))
      .where((String part) => part.isNotEmpty);
  final buffer = StringBuffer();
  var first = true;
  for (final part in parts) {
    if (first) {
      buffer.write(part.toLowerCase());
      first = false;
    } else {
      buffer.write(part[0].toUpperCase() + part.substring(1).toLowerCase());
    }
  }
  return buffer.toString();
}

class _Variant {
  _Variant({
    required this.key,
    required this.label,
    required this.theme,
    required this.minX,
    required this.minY,
    required this.width,
    required this.height,
    required this.url,
    required this.sha256,
    required this.bytes,
    required this.fallbackOf,
  });

  final String key;
  final String label;
  final NidefThemeName theme;
  final double minX;
  final double minY;
  final double width;
  final double height;
  final String url;
  final String sha256;
  final int bytes;
  final String? fallbackOf;
}

enum NidefThemeName { colour, mono, onDark }

class _Logo {
  _Logo({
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

  factory _Logo.parse(Map<String, dynamic> json) {
    final slug = json['slug'] as String;
    final sdkName = json['sdkName'] as String;
    final category = json['category'] as String;
    if (!_categoryClasses.containsKey(category)) {
      throw StateError('$slug has an unknown category: $category');
    }
    final variantsJson = json['variants'] as List<dynamic>;
    if (variantsJson.isEmpty) {
      throw StateError('$slug has no variants.');
    }
    final variants = <_Variant>[];
    for (final entry in variantsJson) {
      variants.add(_parseVariant(slug, entry as Map<String, dynamic>));
    }
    final defaultKey = json['defaultVariantKey'] as String;
    if (!variants.any((_Variant variant) => variant.key == defaultKey)) {
      throw StateError('$slug default variant $defaultKey is missing.');
    }
    final rights = json['rights'] as Map<String, dynamic>;
    return _Logo(
      name: json['name'] as String,
      slug: slug,
      sdkName: sdkName,
      methodName: _methodName(sdkName, slug),
      category: category,
      description: json['description'] as String? ?? '',
      accessibleDescription: json['accessibleDescription'] as String? ?? '',
      attribution: json['attribution'] as String? ?? '',
      copyrightNotice: json['copyrightNotice'] as String? ?? '',
      tags: _tags(json['tags']),
      embeddingAllowed: json['embeddingAllowed'] as bool,
      defaultVariantKey: defaultKey,
      rightsNotice: rights['notice'] as String? ?? '',
      usageGuidance: rights['usageGuidance'] as String? ?? '',
      revision: json['revision'] as int,
      variants: variants,
    );
  }

  final String name;
  final String slug;
  final String sdkName;
  final String methodName;
  final String category;
  final String description;
  final String accessibleDescription;
  final String attribution;
  final String copyrightNotice;
  final List<String> tags;
  final bool embeddingAllowed;
  final String defaultVariantKey;
  final String rightsNotice;
  final String usageGuidance;
  final int revision;
  final List<_Variant> variants;
}

_Variant _parseVariant(String slug, Map<String, dynamic> json) {
  final key = json['key'] as String;
  final theme = switch (json['theme'] as String) {
    'colour' => NidefThemeName.colour,
    'mono' => NidefThemeName.mono,
    'on-dark' => NidefThemeName.onDark,
    final other => throw StateError('$slug variant $key has theme $other.'),
  };
  final svg = json['svg'] as Map<String, dynamic>;
  final mediaType = svg['mediaType'] as String;
  if (!mediaType.startsWith('image/svg+xml')) {
    throw StateError('$slug variant $key is $mediaType, not an SVG.');
  }
  final viewBox = _viewBox(slug, json['viewBox'] as String);
  _requireNidefUrl(svg['url'] as String);
  return _Variant(
    key: key,
    label: json['label'] as String? ?? key,
    theme: theme,
    minX: viewBox[0],
    minY: viewBox[1],
    width: viewBox[2],
    height: viewBox[3],
    url: svg['url'] as String,
    sha256: (svg['sha256'] as String).toLowerCase(),
    bytes: svg['bytes'] as int,
    fallbackOf: json['fallbackOf'] as String?,
  );
}

List<double> _viewBox(String slug, String raw) {
  final parts = raw.trim().split(RegExp(r'[\s,]+'));
  if (parts.length != 4) {
    throw StateError('$slug has a viewBox that is not four numbers: $raw');
  }
  final values = parts.map(double.parse).toList();
  if (values[2] <= 0 || values[3] <= 0) {
    throw StateError('$slug has a non-positive viewBox: $raw');
  }
  return values;
}

List<String> _tags(Object? value) {
  if (value == null) {
    return const <String>[];
  }
  if (value is! List) {
    throw StateError('Expected tags to be a list.');
  }
  return value.map((Object? tag) => tag as String).toList();
}
