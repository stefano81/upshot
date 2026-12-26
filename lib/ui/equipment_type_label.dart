import '../domain/equipment.dart';
import '../l10n/app_localizations.dart';

/// The localized display name of an [EquipmentType] — one helper for
/// the editor dropdown and the session quick-create picker so the
/// catalogue reads the same everywhere.
String equipmentTypeLabel(AppLocalizations l10n, EquipmentType type) =>
    switch (type) {
      EquipmentType.recurve => l10n.equipmentTypeRecurve,
      EquipmentType.compound => l10n.equipmentTypeCompound,
      EquipmentType.barebow => l10n.equipmentTypeBarebow,
      EquipmentType.traditional => l10n.equipmentTypeTraditional,
      EquipmentType.longbow => l10n.equipmentTypeLongbow,
      EquipmentType.historical => l10n.equipmentTypeHistorical,
      EquipmentType.horsebow => l10n.equipmentTypeHorsebow,
      EquipmentType.other => l10n.equipmentTypeOther,
    };
