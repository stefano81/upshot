import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/equipment.dart';

/// Types that share another type's glyph until their own SVG lands.
/// A type not listed here uses `equipment_<name>.svg`.
const _sharedGlyphs = {
  // The historical glyph is a siyah recurve — already
  // horsebow-adjacent.
  EquipmentType.horsebow: 'historical',
};

/// Glyph for an [EquipmentType]: recurve (recurve limbs + sight +
/// stabilizer), compound (cams), barebow (plain D-profile bow),
/// traditional (plain recurve-profile bow), longbow (tall shallow D),
/// historical (siyah recurve), other (bow and arrow). The Mongolian
/// horsebow shares the historical glyph until its own lands.
///
/// The SVGs live in assets/icons/; assets/icons/README.md records
/// per-glyph provenance and license. Color follows the surrounding
/// [IconTheme] like [Icon].
class EquipmentTypeIcon extends StatelessWidget {
  const EquipmentTypeIcon({super.key, required this.type, this.size = 24});

  final EquipmentType type;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = IconTheme.of(context).color;
    return SvgPicture.asset(
      'assets/icons/equipment_${_sharedGlyphs[type] ?? type.name}.svg',
      width: size,
      height: size,
      colorFilter: color == null
          ? null
          : ColorFilter.mode(color, BlendMode.srcIn),
    );
  }
}
