import 'generated/nidef_logo_catalog.g.dart';
import 'nidef_logo.dart';

export 'generated/nidef_logo_catalog.g.dart'
    show kNidefCatalogGeneration, kNidefCatalogReleaseId, kNidefLogosSha256;

final Map<String, NidefLogo> _byKey = <String, NidefLogo>{};

/// Every logo in the pinned catalog, sorted by name.
List<NidefLogo> get nidefLogos => List<NidefLogo>.unmodifiable(kNidefLogos);

/// Looks up a logo by display name, slug, SDK name, or method name.
///
/// Matching ignores case and surrounding whitespace.
NidefLogo? lookupNidefLogo(String name) {
  _ensureIndex();
  return _byKey[name.trim().toLowerCase()];
}

/// Generated method name to logo.
Map<String, NidefLogo> nidefLogosByMethodName() {
  _ensureIndex();
  final map = <String, NidefLogo>{};
  for (final logo in kNidefLogos) {
    map[logo.methodName] = logo;
  }
  return Map<String, NidefLogo>.unmodifiable(map);
}

var _indexReady = false;

void _ensureIndex() {
  if (_indexReady) {
    return;
  }
  for (final logo in kNidefLogos) {
    _byKey.putIfAbsent(logo.name.toLowerCase(), () => logo);
    _byKey.putIfAbsent(logo.slug.toLowerCase(), () => logo);
    _byKey.putIfAbsent(logo.sdkName.toLowerCase(), () => logo);
    _byKey.putIfAbsent(logo.methodName.toLowerCase(), () => logo);
  }
  _indexReady = true;
}
