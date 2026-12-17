import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:upshot/domain/equipment.dart';
import 'package:upshot/ui/equipment_screen.dart';
import 'package:upshot/ui/session_controller.dart';
import 'package:upshot/l10n/app_localizations.dart';

import 'fake_repository.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpManager(WidgetTester tester, FakeSessionRepository repo) {
    return tester.pumpWidget(
      ProviderScope(
        overrides: [repositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: EquipmentScreen(),
        ),
      ),
    );
  }

  testWidgets('the manager lists, archives and restores profiles', (
    tester,
  ) async {
    final repo = FakeSessionRepository()
      ..upsertEquipment(
        const EquipmentProfile(
          id: 'p1',
          name: 'Active bow',
          type: EquipmentType.recurve,
        ),
      )
      ..upsertEquipment(
        const EquipmentProfile(
          id: 'p2',
          name: 'Old bow',
          type: EquipmentType.longbow,
          archived: true,
        ),
      );
    await pumpManager(tester, repo);
    await tester.pumpAndSettle();

    expect(find.text('Active bow'), findsOneWidget);
    // Archived profiles hide behind the filter.
    expect(find.text('Old bow (archived)'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('show-archived-filter')));
    await tester.pumpAndSettle();
    expect(find.text('Old bow (archived)'), findsOneWidget);

    // Restore from the row menu.
    await tester.tap(find.byKey(const ValueKey('equipment-menu-p2')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unarchive'));
    await tester.pumpAndSettle();
    expect(find.text('Old bow'), findsOneWidget);

    // Archiving again hides it once the filter is off.
    await tester.tap(find.byKey(const ValueKey('equipment-menu-p2')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('show-archived-filter')));
    await tester.pumpAndSettle();
    expect(find.text('Old bow'), findsNothing);
    expect(find.text('Active bow'), findsOneWidget);
  });

  testWidgets('create, edit and duplicate through the editor', (tester) async {
    final repo = FakeSessionRepository();
    await pumpManager(tester, repo);
    await tester.pumpAndSettle();

    // Create: name plus one spec number.
    await tester.tap(find.byKey(const ValueKey('add-equipment-fab')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('equipment-editor-name')),
      'My bow',
    );
    await tester.enterText(
      find.byKey(const ValueKey('equipment-editor-drawWeightLb')),
      '40',
    );
    await tester.tap(find.byKey(const ValueKey('equipment-editor-save')));
    await tester.pumpAndSettle();

    expect(find.text('My bow'), findsOneWidget);
    final saved = (await repo.watchAllEquipment().first).single;
    expect(saved.specs!.bow.drawWeightLb, 40);

    // Edit: rename through the row menu.
    await tester.tap(find.byKey(ValueKey('equipment-menu-${saved.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('equipment-editor-name')),
      'My renamed bow',
    );
    await tester.tap(find.byKey(const ValueKey('equipment-editor-save')));
    await tester.pumpAndSettle();
    expect(find.text('My renamed bow'), findsOneWidget);
    expect(find.text('My bow'), findsNothing);

    // Duplicate carries the specs under a copied name.
    await tester.tap(find.byKey(ValueKey('equipment-menu-${saved.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Duplicate'));
    await tester.pumpAndSettle();
    expect(find.text('My renamed bow (copy)'), findsOneWidget);
    final all = await repo.watchAllEquipment().first;
    expect(all, hasLength(2));
    expect(all.last.specs!.bow.drawWeightLb, 40);
  });

  testWidgets('the editor shows type-appropriate fields', (tester) async {
    final repo = FakeSessionRepository();
    await pumpManager(tester, repo);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('add-equipment-fab')));
    await tester.pumpAndSettle();

    // Recurve (default): the full sighted setup plus sight marks.
    expect(
      find.byKey(const ValueKey('equipment-editor-riser')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('equipment-editor-sight')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('equipment-editor-stabilizers')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('equipment-editor-clicker')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('sight-mark-add')), findsOneWidget);

    // Barebow: sighted gear hidden (WA rules), takedown core stays.
    await tester.tap(find.byKey(const ValueKey('equipment-editor-type')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Barebow'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('equipment-editor-riser')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('equipment-editor-plunger')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('equipment-editor-sight')), findsNothing);
    expect(
      find.byKey(const ValueKey('equipment-editor-clicker')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('equipment-editor-stabilizers')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('sight-mark-add')), findsNothing);

    // Compound: its own gear, sighted again.
    await tester.tap(find.byKey(const ValueKey('equipment-editor-type')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Compound'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('equipment-editor-camType')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('equipment-editor-scope')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('equipment-editor-riser')), findsNothing);
    expect(find.byKey(const ValueKey('sight-mark-add')), findsOneWidget);

    // Longbow: a plain bow, no sight marks.
    await tester.tap(find.byKey(const ValueKey('equipment-editor-type')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Longbow'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('equipment-editor-construction')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('sight-mark-add')), findsNothing);
  });

  testWidgets('sight marks edit, persist and reload', (tester) async {
    final repo = FakeSessionRepository();
    await pumpManager(tester, repo);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('add-equipment-fab')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('equipment-editor-name')),
      'Target bow',
    );
    // A focused editable defeats Scrollable.ensureVisible in
    // tests — unfocus before scrolling.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('sight-mark-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sight-mark-add')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('sight-mark-0-distance')),
      '18',
    );
    await tester.enterText(
      find.byKey(const ValueKey('sight-mark-0-elevation')),
      '2.35',
    );
    await tester.enterText(
      find.byKey(const ValueKey('sight-mark-0-windage')),
      '0.5',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    // An incomplete second row is dropped on save.
    await tester.ensureVisible(find.byKey(const ValueKey('sight-mark-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sight-mark-add')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('sight-mark-1-distance')),
      '50',
    );
    await tester.tap(find.byKey(const ValueKey('equipment-editor-save')));
    await tester.pumpAndSettle();

    final saved = (await repo.watchAllEquipment().first).single;
    expect(saved.name, 'Target bow');
    expect(saved.specs!.sightMarks, hasLength(1));
    expect(saved.specs!.sightMarks.single.distanceM, 18);
    expect(saved.specs!.sightMarks.single.elevation, 2.35);
    expect(saved.specs!.sightMarks.single.windage, 0.5);

    // Reopening the editor shows the saved row with its values.
    await tester.tap(find.byKey(ValueKey('equipment-menu-${saved.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    String textOf(Key key) =>
        tester.widget<TextField>(find.byKey(key)).controller!.text;
    expect(textOf(const ValueKey('sight-mark-0-distance')), '18');
    expect(textOf(const ValueKey('sight-mark-0-elevation')), '2.35');
    expect(textOf(const ValueKey('sight-mark-0-windage')), '0.5');
  });
}
