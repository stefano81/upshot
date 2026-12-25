/// The session's display title, composed where the locale lives.
///
/// History tiles and scoring app bars share one label per session
/// (#114): the round's name for rounds, or the free-practice label
/// — distance *and* face — for free practice, so two sessions shot
/// at one distance on different faces never look identical. The
/// domain carries the pieces ([ScoringSession.roundName],
/// [FreePracticeSpec.distanceM]/`.face.name`); the words between
/// them are the locale's, so the composition happens here.
library;

import '../domain/scoring_session.dart';
import '../l10n/app_localizations.dart';
import 'units.dart';

/// The label for a session, from its pieces.
///
/// Free practice wins when its pieces exist; a round shows its
/// name; a session too broken to name either (unknown round id,
/// unknown face id) falls back to the bare word.
String sessionTitle(
  AppLocalizations l10n, {
  String? roundName,
  double? freeDistanceM,
  String? freeFaceName,
}) {
  if (freeDistanceM != null) {
    return l10n.freePracticeTitle(trimNum(freeDistanceM), freeFaceName!);
  }
  return roundName ?? 'Session';
}

/// The label for a live session.
String sessionTitleFor(AppLocalizations l10n, ScoringSession session) =>
    sessionTitle(
      l10n,
      roundName: session.roundName,
      freeDistanceM: session.freeSpec?.distanceM,
      freeFaceName: session.freeSpec?.face.name,
    );

/// The app-bar label for a live session.
///
/// Free practice drops the locale's "Free practice · " prefix: the
/// distance and face are the parts that distinguish two sessions, and
/// they are what has to survive a narrow app bar. History keeps the
/// full title. A locale whose freePracticeTitle does not start with
/// its freePractice label falls back to the full title.
String sessionAppBarTitleFor(AppLocalizations l10n, ScoringSession session) {
  final full = sessionTitleFor(l10n, session);
  if (session.freeSpec == null) return full;
  final prefix = '${l10n.freePractice} · ';
  return full.startsWith(prefix) ? full.substring(prefix.length) : full;
}
