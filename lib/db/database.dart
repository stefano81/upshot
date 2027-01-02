import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../domain/equipment.dart';
import '../domain/session.dart';
import '../domain/session_reflection.dart';
import 'tables.dart';

part 'database.g.dart';

/// The app database. Android/iOS get a file-backed SQLite database in
/// the app documents directory; tests construct one over an in-memory
/// connection ([AppDatabase.connect]).
@DriftDatabase(
  tables: [
    EquipmentProfiles,
    Sessions,
    Ends,
    Arrows,
    Photos,
    SessionReflections,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  AppDatabase.connect(super.connection);

  /// A file-backed database with the app's connection invariants
  /// applied before drift opens or migrates it.
  AppDatabase.file(File file) : super(_openFile(file));

  @override
  int get schemaVersion => 11;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        // v2: end photos (content-hash references into the
        // PhotoStore).
        await m.createTable(photos);
      }
      if (from < 3) {
        // v3: recognition engine id per arrow (recognizer accuracy
        // comparisons across providers).
        await m.addColumn(arrows, arrows.engine);
      }
      if (from < 4) {
        // v4: the line-breaker scoring rule, fixed at session
        // creation instead of a mid-session UI toggle (#12).
        await m.addColumn(sessions, sessions.lineBreaker);
      }
      if (from < 5) {
        // v5: structured equipment specs, one versioned-JSON
        // document per profile (#7).
        await m.addColumn(equipmentProfiles, equipmentProfiles.specs);
      }
      if (from < 6) {
        // v6: mid-session new-paper marker — fresh paper from this
        // scoring end on (hole tracking resets there).
        await m.addColumn(sessions, sessions.newFaceFromEnd);
      }
      if (from < 7) {
        // v7: the session's X-ring override. Nullable on purpose:
        // null keeps following the face's own ring, so pre-override
        // rows behave exactly as before — no backfill, no rewrite
        // (#17's "data is not rewritten" holds).
        await m.addColumn(sessions, sessions.xRing);
      }
      if (from < 8) {
        // v8: the auto-transition into scoring (#77) — the
        // faces-changed confirm firing by itself at the last
        // configured practice end. Defaults off: existing sessions
        // and habits keep today's explicit button.
        await m.addColumn(sessions, sessions.autoBeginScoring);
      }
      if (from < 9) {
        // v9: the explicit ended state (#164). Defaults false, so
        // every pre-#164 session keeps its current park/resume
        // behavior; only sessions ended from here on are final.
        await m.addColumn(sessions, sessions.ended);
      }
      if (from < 10) {
        // v10: subjective session reflections. Kept separate from
        // v9 because v9 already shipped with the ended state.
        await m.createTable(sessionReflections);
      }
      if (from < 11) {
        // v11: lookup indexes on the child tables' parent ids. Every
        // session load filters ends by session and arrows by end;
        // without them each lookup scanned the whole table and
        // loading the history grew quadratically.
        await m.createIndex(endsSessionId);
        await m.createIndex(arrowsEndId);
        await m.createIndex(photosEndId);
      }
    },
  );

  /// The database file in the app documents directory — the
  /// backup/restore seam (#40). One definition, shared with
  /// [_openConnection], so a restore replaces exactly what the app
  /// opens.
  static Future<File> defaultFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File(p.join(dir.path, 'archery_scorer.sqlite'));
  }

  static NativeDatabase _openFile(File file) {
    return NativeDatabase(
      file,
      // Foreign keys are opt-in per SQLite connection. Set before
      // drift opens the schema so migrations and every later write
      // see the same enforcement.
      setup: (database) => database.execute('PRAGMA foreign_keys = ON'),
    );
  }

  static LazyDatabase _openConnection() {
    return LazyDatabase(() async => _openFile(await defaultFile()));
  }
}
