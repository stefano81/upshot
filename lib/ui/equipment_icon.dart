import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/equipment.dart';

/// Glyph for an [EquipmentType]: recurve (recurve limbs + sight +
/// stabilizer), compound (cams), barebow (plain D-profile bow),
/// traditional (plain recurve-profile bow), longbow (tall shallow D),
/// historical (siyah recurve), other (bow and arrow).
///
/// The SVGs live in assets/icons/ and are derived from Tabler's
/// MIT-licensed `bow` icon; assets/icons/README.md records provenance
/// and license. Color follows the surrounding [IconTheme] like [Icon].
class EquipmentTypeIcon extends StatelessWidget {
  const EquipmentTypeIcon({super.key, required this.type, this.size = 24});

  final EquipmentType type;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = IconTheme.of(context).color;
    return SvgPicture.asset(
      'assets/icons/equipment_${type.name}.svg',
      width: size,
      height: size,
      colorFilter: color == null
          ? null
          : ColorFilter.mode(color, BlendMode.srcIn),
    );
  }
}
