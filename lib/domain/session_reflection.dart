/// Subjective session reflection data model and enums.
library;

/// Feeling during the session.
enum ReflectionFeeling { great, good, okay, bad }

/// Fitness / energy level during the session.
enum ReflectionFitness { high, good, low, exhausted }

/// Main focus area during the session.
enum ReflectionFocus {
  technique,
  consistency,
  mentalFocus,
  scoringPerformance,
  physicalTraining,
  other,
}

/// Perceived progress during the session.
enum ReflectionProgress { yes, some, no }

/// Subjective reflection recorded for a completed shooting session.
class SessionReflection {
  const SessionReflection({
    required this.sessionId,
    this.feeling,
    this.fitness,
    this.mainFocus,
    this.focusDetails,
    this.progress,
    this.whatWentWell,
    this.whatCouldBeImproved,
    this.notes,
    required this.createdAt,
    required this.modifiedAt,
  });

  final String sessionId;
  final ReflectionFeeling? feeling;
  final ReflectionFitness? fitness;
  final ReflectionFocus? mainFocus;
  final String? focusDetails;
  final ReflectionProgress? progress;
  final String? whatWentWell;
  final String? whatCouldBeImproved;
  final String? notes;
  final DateTime createdAt;
  final DateTime modifiedAt;

  /// Whether any reflection fields contain recorded data.
  bool get hasData =>
      feeling != null ||
      fitness != null ||
      mainFocus != null ||
      (focusDetails != null && focusDetails!.trim().isNotEmpty) ||
      progress != null ||
      (whatWentWell != null && whatWentWell!.trim().isNotEmpty) ||
      (whatCouldBeImproved != null && whatCouldBeImproved!.trim().isNotEmpty) ||
      (notes != null && notes!.trim().isNotEmpty);

  SessionReflection copyWith({
    String? sessionId,
    ReflectionFeeling? feeling,
    bool clearFeeling = false,
    ReflectionFitness? fitness,
    bool clearFitness = false,
    ReflectionFocus? mainFocus,
    bool clearMainFocus = false,
    String? focusDetails,
    bool clearFocusDetails = false,
    ReflectionProgress? progress,
    bool clearProgress = false,
    String? whatWentWell,
    bool clearWhatWentWell = false,
    String? whatCouldBeImproved,
    bool clearWhatCouldBeImproved = false,
    String? notes,
    bool clearNotes = false,
    DateTime? createdAt,
    DateTime? modifiedAt,
  }) {
    return SessionReflection(
      sessionId: sessionId ?? this.sessionId,
      feeling: clearFeeling ? null : (feeling ?? this.feeling),
      fitness: clearFitness ? null : (fitness ?? this.fitness),
      mainFocus: clearMainFocus ? null : (mainFocus ?? this.mainFocus),
      focusDetails: clearFocusDetails
          ? null
          : (focusDetails ?? this.focusDetails),
      progress: clearProgress ? null : (progress ?? this.progress),
      whatWentWell: clearWhatWentWell
          ? null
          : (whatWentWell ?? this.whatWentWell),
      whatCouldBeImproved: clearWhatCouldBeImproved
          ? null
          : (whatCouldBeImproved ?? this.whatCouldBeImproved),
      notes: clearNotes ? null : (notes ?? this.notes),
      createdAt: createdAt ?? this.createdAt,
      modifiedAt: modifiedAt ?? this.modifiedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SessionReflection &&
          other.sessionId == sessionId &&
          other.feeling == feeling &&
          other.fitness == fitness &&
          other.mainFocus == mainFocus &&
          other.focusDetails == focusDetails &&
          other.progress == progress &&
          other.whatWentWell == whatWentWell &&
          other.whatCouldBeImproved == whatCouldBeImproved &&
          other.notes == notes;

  @override
  int get hashCode => Object.hash(
    sessionId,
    feeling,
    fitness,
    mainFocus,
    focusDetails,
    progress,
    whatWentWell,
    whatCouldBeImproved,
    notes,
  );
}
