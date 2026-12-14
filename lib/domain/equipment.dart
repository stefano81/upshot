/// Equipment profiles: the bows/setups a session can be tagged with.
library;

/// Bow division of a profile.
enum EquipmentType { recurve, compound, barebow, other }

/// A persistent equipment setup (one bow, one configuration).
///
/// User data per docs/DESIGN.md: sessions reference a profile so score
/// shifts can be correlated with setup changes. Free-form attributes
/// (draw weight, arrow spine, ...) come with the persistence layer;
/// the domain keeps identity, name and type for now.
class EquipmentProfile {
  const EquipmentProfile({
    required this.id,
    required this.name,
    required this.type,
  });

  final String id;
  final String name;
  final EquipmentType type;
}
