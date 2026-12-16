/// Equipment profiles: the bows/setups a session can be tagged with.
library;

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
/// shifts can be correlated with setup changes. Free-form attributes
/// (draw weight, arrow spine, ...) come with the persistence layer;
/// the domain keeps identity, name and type for now.
///
/// Equality is id-based: the repository re-creates instances on every
/// stream emission, so widgets matching a selected profile against the
/// list (e.g. DropdownButton) need value semantics, not identity.
class EquipmentProfile {
  const EquipmentProfile({
    required this.id,
    required this.name,
    required this.type,
  });

  final String id;
  final String name;
  final EquipmentType type;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is EquipmentProfile && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
