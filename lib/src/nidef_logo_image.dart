import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import 'nidef_logo.dart';
import 'nidef_logos_base.dart';

/// Builds the widget shown when a logo fails to load.
typedef NidefLogoErrorBuilder = Widget Function(
  BuildContext context,
  Object error,
);

/// Drawing helpers for a [NidefLogo].
extension NidefLogoImage on NidefLogo {
  /// Verified SVG bytes for [theme], or the default variant when [theme] is null.
  ///
  /// Lookup order is memory, a bundled asset, the on-device cache, then HTTPS.
  Future<Uint8List> bytes({NidefLogoTheme? theme}) {
    return loadNidefLogoBytes(this, theme: theme);
  }

  /// A widget that draws this logo.
  ///
  /// [width], [height], [fit], [alignment], and [color] match the usual
  /// `Image` arguments used by `flutter_any_logo`. The file is an SVG, so
  /// [colorFilter] tints the mark. When both [color] and [colorFilter] are
  /// set, [colorFilter] is used.
  ///
  /// [theme] selects `colour`, `mono`, or `onDark`. Omit it for the catalog
  /// default, which is the colour mark.
  Widget image({
    Key? key,
    NidefLogoTheme? theme,
    double? width,
    double? height,
    BoxFit fit = BoxFit.contain,
    AlignmentGeometry alignment = Alignment.center,
    Color? color,
    BlendMode colorBlendMode = BlendMode.srcIn,
    ColorFilter? colorFilter,
    String? semanticLabel,
    bool excludeFromSemantics = false,
    bool matchTextDirection = false,
    bool allowDrawingOutsideViewBox = false,
    Clip clipBehavior = Clip.hardEdge,
    WidgetBuilder? placeholderBuilder,
    NidefLogoErrorBuilder? errorBuilder,
  }) {
    return buildNidefLogoImage(
      logo: this,
      theme: theme,
      imageKey: key,
      width: width,
      height: height,
      fit: fit,
      alignment: alignment,
      color: color,
      colorBlendMode: colorBlendMode,
      colorFilter: colorFilter,
      semanticLabel: semanticLabel,
      excludeFromSemantics: excludeFromSemantics,
      matchTextDirection: matchTextDirection,
      allowDrawingOutsideViewBox: allowDrawingOutsideViewBox,
      clipBehavior: clipBehavior,
      placeholderBuilder: placeholderBuilder,
      errorBuilder: errorBuilder,
    );
  }
}
