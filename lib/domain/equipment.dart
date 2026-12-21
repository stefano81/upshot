/// Equipment profiles: the bows/setups a session can be tagged with.
library;

import 'equipment_specs.dart';

/// Bow division of a profile: World Archery's bowstyles (recurve,
/// compound, barebow) plus IFAA's (traditional, longbow, historical),
/// with `other` as the fallback.
enum EquipmentType {
  recurve,
  compound,
  barebow,
  traditional,
  longbow,
  historical,
  other,
}

/// A persistent equipment setup (one bow, one configuration).
///
/// User data per docs/DESIGN.md: sessions reference a profile so score
/// shifts can be correlated with setup changes. The structured specs
/// (bow and arrow configuration) ride along since #7 — stored as one
/// versioned JSON document, see [EquipmentSpecs].
///
/// Equality is id-based: the repository re-creates instances on every
/// stream emission, so widgets matching a selected profile against the
/// list (e.g. DropdownButton) need value semantics, not identity.
class EquipmentProfile {
  const EquipmentProfile({
    required this.id,
    required this.name,
    required this.type,
    this.specs,
    this.archived = false,
  });

  final String id;
  final String name;
  final EquipmentType type;

  /// The setup this profile describes; null until #8's editor
  /// exists to fill it.
  final EquipmentSpecs? specs;

  /// Library-management flag: archived profiles leave the
  /// session-creation dropdown but stay listed in the manager.
  /// Archiving is the soft removal — sessions keep resolving the
  /// profile; deleting (#94) is the hard one, unlinking them.
  final bool archived;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is EquipmentProfile && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
