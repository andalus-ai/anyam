import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Presentation metadata for built-in block assets.
///
/// Unknown IDs intentionally return null so third-party extensions can render
/// without depending on this package's built-in icon catalog.
class BlockAssetCatalog {
  BlockAssetCatalog._();

  static const String _root = 'packages/anyam_design_system/assets/blocks';

  static const Map<String, String> icons = {
    'move': '$_root/icons/move.svg',
    'turn': '$_root/icons/turn.svg',
    'square': '$_root/icons/square.svg',
    'repeat': '$_root/icons/repeat.svg',
    'if': '$_root/icons/if.svg',
    'say': '$_root/icons/say.svg',
    'compare': '$_root/icons/compare.svg',
    'math': '$_root/icons/math.svg',
    'set': '$_root/icons/set.svg',
    'change': '$_root/icons/change.svg',
    'penup': '$_root/icons/penup.svg',
    'pendown': '$_root/icons/pendown.svg',
  };

  static const Map<String, String> shapes = {
    'stack': '$_root/shapes/stack.svg',
    'cavity': '$_root/shapes/cavity.svg',
    'reporter': '$_root/shapes/reporter.svg',
    'boolean': '$_root/shapes/boolean.svg',
  };

  static String? iconFor(String blockType) => icons[blockType];
  static String? shapeFor(String shape) => shapes[shape];
}

/// Renders a built-in block glyph from the shared SVG asset library.
class BlockIcon extends StatelessWidget {
  const BlockIcon({
    super.key,
    required this.blockType,
    this.color = Colors.white,
    this.size = 18,
    this.placeholder,
  });

  final String blockType;
  final Color color;
  final double size;
  final Widget? placeholder;

  @override
  Widget build(BuildContext context) {
    final asset = BlockAssetCatalog.iconFor(blockType);
    if (asset == null) return placeholder ?? const SizedBox.shrink();

    return SvgPicture.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      semanticsLabel: '$blockType block icon',
    );
  }
}
