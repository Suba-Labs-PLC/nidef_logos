import 'dart:async';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/http.dart' as http;

import 'file_io.dart' if (dart.library.io) 'file_io_desktop_and_mobile.dart'
    as file_io;
import 'nidef_logo.dart';
import 'nidef_logos_config.dart';

final Map<String, Uint8List> _memory = <String, Uint8List>{};
final Map<String, Future<Uint8List>> _inFlight = <String, Future<Uint8List>>{};

/// Futures for logo files that are still loading.
final Set<Future<void>> pendingLogoFutures = <Future<void>>{};

final http.Client _httpClient = http.Client();

/// Asset manifest override used by tests. Production loads [rootBundle].
@visibleForTesting
AssetManifest? nidefLogoAssetManifest;

var _manifestLookupFailed = false;

/// Drops cached logos and bookkeeping so tests can load a file again.
@visibleForTesting
void resetNidefLogosStateForTest() {
  _memory.clear();
  _inFlight.clear();
  pendingLogoFutures.clear();
  nidefLogoAssetManifest = null;
  _manifestLookupFailed = false;
}

/// Bytes already stored in memory for [sha256], if this session loaded them.
@visibleForTesting
Uint8List? peekNidefLogoBytes(String sha256) => _memory[sha256.toLowerCase()];

/// Downloads [file] from nidef.et and checks it against the catalog.
@visibleForTesting
Future<Uint8List> fetchNidefLogoFile(NidefLogoFile file) => _fetch(file);

/// Loads the SVG for [logo], using memory, assets, the device cache, then HTTPS.
Future<Uint8List> loadNidefLogoBytes(
  NidefLogo logo, {
  NidefLogoTheme? theme,
}) {
  final variant = logo.variantFor(theme);
  final future = _load(logo, variant);
  final tracked = future.then<void>((Uint8List _) {});
  pendingLogoFutures.add(tracked);
  tracked.whenComplete(() => pendingLogoFutures.remove(tracked)).ignore();
  return future;
}

Future<Uint8List> _load(NidefLogo logo, NidefLogoVariant variant) {
  final hash = variant.file.sha256.toLowerCase();
  final cached = _memory[hash];
  if (cached != null) {
    return Future<Uint8List>.value(cached);
  }
  return _inFlight.putIfAbsent(hash, () async {
    try {
      final bytes = await _loadUncached(logo, variant);
      _memory[hash] = bytes;
      return bytes;
    } finally {
      _inFlight.remove(hash);
    }
  });
}

Future<Uint8List> _loadUncached(
  NidefLogo logo,
  NidefLogoVariant variant,
) async {
  final file = variant.file;
  if (!logo.embeddingAllowed) {
    throw StateError(
      'nidef.et does not allow embedding "${logo.name}".',
    );
  }

  final assetPath = findNidefLogoAssetPath(
    logo: logo,
    variant: variant,
    manifest: await _assetPaths(),
  );
  if (assetPath != null) {
    final data = await rootBundle.load(assetPath);
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    _requireMatch(bytes, file);
    return Uint8List.fromList(bytes);
  }

  final stored = await _readDeviceCache(file);
  if (stored != null) {
    return stored;
  }

  if (!sharedNidefLogosConfig.allowRuntimeFetching) {
    throw Exception(
      'NidefLogos.config.allowRuntimeFetching is false but '
      '${logo.slug}/${variant.key}.svg was not found in the application '
      'assets. Bundle that file, or ${logo.slug}-${variant.key}.svg, in a '
      'folder listed under flutter.assets.',
    );
  }

  final bytes = await _fetch(file);
  if (!file_io.isTest) {
    unawaited(
      file_io
          .saveLogoToDeviceFileSystem(fileHash: file.sha256, bytes: bytes)
          .catchError((Object error) {
        debugPrint(
          'nidef_logos could not cache ${logo.slug}/${variant.key}: $error',
        );
        return Future<void>.value();
      }),
    );
  }
  return bytes;
}

Future<Uint8List?> _readDeviceCache(NidefLogoFile file) async {
  try {
    final data = await file_io.loadLogoFromDeviceFileSystem(
      fileHash: file.sha256,
    );
    if (data == null) {
      return null;
    }
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    if (!_matches(bytes, file)) {
      return null;
    }
    return Uint8List.fromList(bytes);
  } on Object {
    return null;
  }
}

/// Returns the asset path for [variant], or null when [manifest] has no match.
@visibleForTesting
String? findNidefLogoAssetPath({
  required NidefLogo logo,
  required NidefLogoVariant variant,
  required List<String>? manifest,
}) {
  if (manifest == null) {
    return null;
  }
  final suffixes = <String>[
    '${logo.slug}/${variant.key}'.toLowerCase(),
    '${logo.slug}-${variant.key}'.toLowerCase(),
  ];
  const extension = '.svg';
  for (final asset in manifest) {
    final normalized = asset.replaceAll('\\', '/').toLowerCase();
    if (!normalized.endsWith(extension)) {
      continue;
    }
    final withoutExtension = normalized.substring(
      0,
      normalized.length - extension.length,
    );
    for (final suffix in suffixes) {
      if (withoutExtension.endsWith(suffix)) {
        return asset;
      }
    }
  }
  return null;
}

Future<List<String>?> _assetPaths() async {
  if (_manifestLookupFailed) {
    return null;
  }
  try {
    nidefLogoAssetManifest ??=
        await AssetManifest.loadFromAssetBundle(rootBundle);
    return nidefLogoAssetManifest!.listAssets();
  } on Object {
    _manifestLookupFailed = true;
    return null;
  }
}

Future<Uint8List> _fetch(NidefLogoFile file) async {
  final uri = Uri.tryParse(file.url);
  if (uri == null || uri.scheme != 'https' || uri.host != 'nidef.et') {
    throw Exception(
      'Refusing to fetch a logo outside https://nidef.et: ${file.url}',
    );
  }
  final client = sharedNidefLogosConfig.httpClient ?? _httpClient;
  final http.Response response;
  try {
    response = await client.get(uri);
  } on Object catch (error) {
    throw Exception('Failed to load logo ${file.url}: $error');
  }
  final resolved = response.request?.url;
  if (resolved != null &&
      (resolved.scheme != 'https' || resolved.host != 'nidef.et')) {
    throw Exception(
      'Refusing to follow a logo redirect outside https://nidef.et: $resolved',
    );
  }
  if (response.statusCode != 200) {
    throw Exception(
      'Failed to load logo ${file.url} (HTTP ${response.statusCode}).',
    );
  }
  final bytes = Uint8List.fromList(response.bodyBytes);
  _requireMatch(bytes, file);
  return bytes;
}

void _requireMatch(Uint8List bytes, NidefLogoFile file) {
  if (!_matches(bytes, file)) {
    throw Exception(
      'File from ${file.url} did not match the catalog length and SHA-256.',
    );
  }
}

bool _matches(Uint8List bytes, NidefLogoFile file) {
  if (bytes.length != file.bytes) {
    return false;
  }
  return sha256.convert(bytes).toString() == file.sha256.toLowerCase();
}

/// Builds the widget returned by `NidefLogo.image`.
Widget buildNidefLogoImage({
  required NidefLogo logo,
  required NidefLogoTheme? theme,
  required Key? imageKey,
  required double? width,
  required double? height,
  required BoxFit fit,
  required AlignmentGeometry alignment,
  required Color? color,
  required BlendMode colorBlendMode,
  required ColorFilter? colorFilter,
  required String? semanticLabel,
  required bool excludeFromSemantics,
  required bool matchTextDirection,
  required bool allowDrawingOutsideViewBox,
  required Clip clipBehavior,
  required WidgetBuilder? placeholderBuilder,
  required Widget Function(BuildContext context, Object error)? errorBuilder,
}) {
  final variant = logo.variantFor(theme);
  final cached = _memory[variant.file.sha256.toLowerCase()];
  final filter = colorFilter ??
      (color == null ? null : ColorFilter.mode(color, colorBlendMode));
  final label = semanticLabel ?? logo.accessibleDescription;
  if (cached != null) {
    return _svgPicture(
      bytes: cached,
      imageKey: imageKey,
      width: width,
      height: height,
      fit: fit,
      alignment: alignment,
      colorFilter: filter,
      semanticLabel: label,
      excludeFromSemantics: excludeFromSemantics,
      matchTextDirection: matchTextDirection,
      allowDrawingOutsideViewBox: allowDrawingOutsideViewBox,
      clipBehavior: clipBehavior,
      placeholderBuilder: placeholderBuilder,
    );
  }
  return _NidefLogoLoading(
    logo: logo,
    theme: theme,
    imageKey: imageKey,
    width: width,
    height: height,
    fit: fit,
    alignment: alignment,
    colorFilter: filter,
    semanticLabel: label,
    excludeFromSemantics: excludeFromSemantics,
    matchTextDirection: matchTextDirection,
    allowDrawingOutsideViewBox: allowDrawingOutsideViewBox,
    clipBehavior: clipBehavior,
    placeholderBuilder: placeholderBuilder,
    errorBuilder: errorBuilder,
  );
}

class _NidefLogoLoading extends StatefulWidget {
  const _NidefLogoLoading({
    required this.logo,
    required this.theme,
    required this.imageKey,
    required this.width,
    required this.height,
    required this.fit,
    required this.alignment,
    required this.colorFilter,
    required this.semanticLabel,
    required this.excludeFromSemantics,
    required this.matchTextDirection,
    required this.allowDrawingOutsideViewBox,
    required this.clipBehavior,
    required this.placeholderBuilder,
    required this.errorBuilder,
  });

  final NidefLogo logo;
  final NidefLogoTheme? theme;
  final Key? imageKey;
  final double? width;
  final double? height;
  final BoxFit fit;
  final AlignmentGeometry alignment;
  final ColorFilter? colorFilter;
  final String semanticLabel;
  final bool excludeFromSemantics;
  final bool matchTextDirection;
  final bool allowDrawingOutsideViewBox;
  final Clip clipBehavior;
  final WidgetBuilder? placeholderBuilder;
  final Widget Function(BuildContext context, Object error)? errorBuilder;

  @override
  State<_NidefLogoLoading> createState() => _NidefLogoLoadingState();
}

class _NidefLogoLoadingState extends State<_NidefLogoLoading> {
  late Future<Uint8List> _bytes;

  @override
  void initState() {
    super.initState();
    _bytes = loadNidefLogoBytes(widget.logo, theme: widget.theme);
  }

  @override
  void didUpdateWidget(_NidefLogoLoading oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.logo != widget.logo || oldWidget.theme != widget.theme) {
      _bytes = loadNidefLogoBytes(widget.logo, theme: widget.theme);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _bytes,
      builder: (BuildContext context, AsyncSnapshot<Uint8List> snapshot) {
        final bytes = snapshot.data;
        if (bytes != null) {
          return _svgPicture(
            bytes: bytes,
            imageKey: widget.imageKey,
            width: widget.width,
            height: widget.height,
            fit: widget.fit,
            alignment: widget.alignment,
            colorFilter: widget.colorFilter,
            semanticLabel: widget.semanticLabel,
            excludeFromSemantics: widget.excludeFromSemantics,
            matchTextDirection: widget.matchTextDirection,
            allowDrawingOutsideViewBox: widget.allowDrawingOutsideViewBox,
            clipBehavior: widget.clipBehavior,
            placeholderBuilder: widget.placeholderBuilder,
          );
        }
        if (snapshot.hasError) {
          debugPrint(
            'nidef_logos could not load ${widget.logo.slug}: ${snapshot.error}',
          );
          final errorBuilder = widget.errorBuilder;
          if (errorBuilder != null) {
            return errorBuilder(context, snapshot.error!);
          }
        } else if (widget.placeholderBuilder != null) {
          return widget.placeholderBuilder!(context);
        }
        return SizedBox(width: widget.width, height: widget.height);
      },
    );
  }
}

Widget _svgPicture({
  required Uint8List bytes,
  required Key? imageKey,
  required double? width,
  required double? height,
  required BoxFit fit,
  required AlignmentGeometry alignment,
  required ColorFilter? colorFilter,
  required String semanticLabel,
  required bool excludeFromSemantics,
  required bool matchTextDirection,
  required bool allowDrawingOutsideViewBox,
  required Clip clipBehavior,
  required WidgetBuilder? placeholderBuilder,
}) {
  return SvgPicture.memory(
    bytes,
    key: imageKey,
    width: width,
    height: height,
    fit: fit,
    alignment: alignment,
    colorFilter: colorFilter,
    semanticsLabel: semanticLabel,
    excludeFromSemantics: excludeFromSemantics,
    matchTextDirection: matchTextDirection,
    allowDrawingOutsideViewBox: allowDrawingOutsideViewBox,
    clipBehavior: clipBehavior,
    placeholderBuilder: placeholderBuilder,
  );
}
