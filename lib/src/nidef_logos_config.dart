import 'package:http/http.dart' as http;

/// Behavior knobs for logo loading.
class NidefLogosConfig {
  /// Whether the package may download SVG files from nidef.et.
  ///
  /// Set this to false when every logo you use is bundled as an asset.
  bool allowRuntimeFetching = true;

  /// Client used to download logo files.
  ///
  /// When this is null, the package uses a shared [http.Client].
  /// If you supply a client, you are responsible for closing it.
  http.Client? httpClient;
}

/// Shared configuration used by [NidefLogos].
final NidefLogosConfig sharedNidefLogosConfig = NidefLogosConfig();
