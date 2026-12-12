import 'package:flutter/material.dart';

/// Klan Logistics brand images, from the company's own logo.
class KlanBrand {
  const KlanBrand._();

  static const _tile = 'assets/brand/klan_tile.png';
  static const _markWhite = 'assets/brand/klan_mark_white.png';
  static const _logo = 'assets/brand/klan_logo.png';

  /// The purple tile with the white K mark (as on the launcher).
  static Widget tile({double size = 64}) => ExcludeSemantics(
    child: Image.asset(
      _tile,
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
    ),
  );

  /// The white K mark alone, for purple backgrounds.
  static Widget markWhite({double height = 40}) => ExcludeSemantics(
    child: Image.asset(
      _markWhite,
      height: height,
      width: height * 133 / 151, // the mark's own proportions
      filterQuality: FilterQuality.medium,
    ),
  );

  /// Tile plus "Klan Logistics" wordmark.
  static Widget logo({double height = 48}) => Semantics(
    label: 'Klan Logistics',
    image: true,
    child: Image.asset(
      _logo,
      height: height,
      filterQuality: FilterQuality.medium,
    ),
  );
}
