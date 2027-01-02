import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:upshot/domain/equipment.dart';
import 'package:upshot/domain/equipment_specs.dart';
import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/scoring_session.dart';
import 'package:upshot/l10n/delegates.dart';
import 'package:upshot/ui/equipment_screen.dart';
import 'package:upshot/ui/session_controller.dart';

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
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: EquipmentScreen(),
        ),
      ),
    );
  }

  bool isVisibleOnScreen(WidgetTester tester, Finder finder) {
    final screen =
        Offset.zero & (tester.view.physicalSize / tester.view.devicePixelRatio);
    return screen.overlaps(tester.getRect(finder));
  }

  testWidgets('the manager lists, archives and restores profiles', (
    tester,
  ) async {
    final repo = FakeSessionRepository();
    unawaited(
      repo.upsertEquipment(
        const EquipmentProfile(
          id: 'p1',
          name: 'Active bow',
          type: EquipmentType.recurve,
        ),
      ),
    );
    unawaited(
      repo.upsertEquipment(
        const EquipmentProfile(
          id: 'p2',
          name: 'Old bow',
          type: EquipmentType.longbow,
          archived: true,
        ),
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
    await tester.enterText(
      find.byKey(const ValueKey('equipment-editor-arrowDiameterMm')),
      '5.6',
    );
    await tester.tap(find.byKey(const ValueKey('equipment-editor-save')));
    await tester.pumpAndSettle();

    expect(find.text('My bow'), findsOneWidget);
    final saved = (await repo.watchAllEquipment().first).single;
    expect(saved.specs!.bow.drawWeightLb, 40);
    expect(saved.specs!.arrow.diameterMm, 5.6);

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
    expect(all.last.specs!.arrow.diameterMm, 5.6);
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

    // Mongolian horsebow: the traditional family, unsighted.
    await tester.tap(find.byKey(const ValueKey('equipment-editor-type')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mongolian horsebow'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('equipment-editor-construction')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('sight-mark-add')), findsNothing);
  });

  testWidgets('switching type keeps the other family\'s specs (#148)', (
    tester,
  ) async {
    final repo = FakeSessionRepository();
    unawaited(
      repo.upsertEquipment(
        const EquipmentProfile(
          id: 'p1',
          name: 'Two-family bow',
          type: EquipmentType.recurve,
          specs: EquipmentSpecs(
            recurve: RecurveSpecs(riser: 'Riser A', arrowRest: 'Rest A'),
            compound: CompoundSpecs(make: 'Bow B', arrowRest: 'Rest B'),
          ),
        ),
      ),
    );
    await pumpManager(tester, repo);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('equipment-menu-p1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // The compound fields show the compound section's own values, not
    // the recurve section's — the shared controller used to collide.
    await tester.tap(find.byKey(const ValueKey('equipment-editor-type')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Compound'));
    await tester.pumpAndSettle();
    String textOf(String key) => tester
        .widget<TextField>(
          find.descendant(
            of: find.byKey(ValueKey('equipment-editor-$key')),
            matching: find.byType(TextField),
          ),
        )
        .controller!
        .text;
    expect(textOf('compoundMake'), 'Bow B');
    expect(textOf('compoundArrowRest'), 'Rest B');

    await tester.tap(find.byKey(const ValueKey('equipment-editor-save')));
    await tester.pumpAndSettle();

    final saved = (await repo.watchAllEquipment().first).single;
    expect(saved.type, EquipmentType.compound);
    expect(saved.specs!.recurve!.riser, 'Riser A');
    expect(saved.specs!.recurve!.arrowRest, 'Rest A');
    expect(saved.specs!.compound!.make, 'Bow B');
    expect(saved.specs!.compound!.arrowRest, 'Rest B');
  });

  testWidgets('in-session edits in a hidden family survive save (#148)', (
    tester,
  ) async {
    final repo = FakeSessionRepository();
    unawaited(
      repo.upsertEquipment(
        const EquipmentProfile(
          id: 'p1',
          name: 'Switch bow',
          type: EquipmentType.recurve,
          specs: EquipmentSpecs(recurve: RecurveSpecs(riser: 'Riser A')),
        ),
      ),
    );
    await pumpManager(tester, repo);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('equipment-menu-p1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // Fill a compound-only field, then switch back to recurve.
    await tester.tap(find.byKey(const ValueKey('equipment-editor-type')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Compound'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('equipment-editor-camType')),
      'binary',
    );
    await tester.tap(find.byKey(const ValueKey('equipment-editor-type')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recurve'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('equipment-editor-save')));
    await tester.pumpAndSettle();

    final saved = (await repo.watchAllEquipment().first).single;
    expect(saved.type, EquipmentType.recurve);
    expect(saved.specs!.recurve!.riser, 'Riser A');
    expect(saved.specs!.compound!.camType, 'binary');
  });

  testWidgets('assisted fields suggest values from other profiles', (
    tester,
  ) async {
    final repo = FakeSessionRepository();
    unawaited(
      repo.upsertEquipment(
        const EquipmentProfile(
          id: 'p1',
          name: 'Bow one',
          type: EquipmentType.compound,
          specs: EquipmentSpecs(compound: CompoundSpecs(camType: 'Binary')),
        ),
      ),
    );
    unawaited(
      repo.upsertEquipment(
        const EquipmentProfile(
          id: 'p2',
          name: 'Bow two',
          type: EquipmentType.compound,
          specs: EquipmentSpecs(compound: CompoundSpecs(camType: 'Custom cam')),
        ),
      ),
    );
    await pumpManager(tester, repo);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('equipment-menu-p1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('equipment-editor-camType')),
      'cust',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Custom cam'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('equipment-editor-save')));
    await tester.pumpAndSettle();

    final saved = (await repo.watchAllEquipment().first).singleWhere(
      (profile) => profile.id == 'p1',
    );
    expect(saved.specs!.compound!.camType, 'Custom cam');
  });

  testWidgets('assisted fields keep a custom value', (tester) async {
    final repo = FakeSessionRepository();
    unawaited(
      repo.upsertEquipment(
        const EquipmentProfile(
          id: 'p1',
          name: 'Bow one',
          type: EquipmentType.compound,
        ),
      ),
    );
    await pumpManager(tester, repo);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('equipment-menu-p1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('equipment-editor-camType')),
      'My own cam',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('equipment-editor-save')));
    await tester.pumpAndSettle();

    final saved = (await repo.watchAllEquipment().first).single;
    expect(saved.specs!.compound!.camType, 'My own cam');
  });

  testWidgets('numeric fields reject malformed input', (tester) async {
    final repo = FakeSessionRepository();
    await pumpManager(tester, repo);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('add-equipment-fab')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('equipment-editor-name')),
      'Bow',
    );
    await tester.enterText(
      find.byKey(const ValueKey('equipment-editor-drawWeightLb')),
      '40,5',
    );
    await tester.tap(find.byKey(const ValueKey('equipment-editor-save')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a number'), findsOneWidget);
    expect(find.byKey(const ValueKey('equipment-editor-save')), findsOneWidget);

    // The dot is the decimal separator.
    await tester.enterText(
      find.byKey(const ValueKey('equipment-editor-drawWeightLb')),
      '40.5',
    );
    await tester.tap(find.byKey(const ValueKey('equipment-editor-save')));
    await tester.pumpAndSettle();
    final saved = (await repo.watchAllEquipment().first).single;
    expect(saved.specs!.bow.drawWeightLb, 40.5);
  });

  testWidgets('let-off must be a percentage', (tester) async {
    final repo = FakeSessionRepository();
    unawaited(
      repo.upsertEquipment(
        const EquipmentProfile(
          id: 'p1',
          name: 'Bow',
          type: EquipmentType.compound,
        ),
      ),
    );
    await pumpManager(tester, repo);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('equipment-menu-p1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('equipment-editor-letOffPct')),
      '120',
    );
    await tester.tap(find.byKey(const ValueKey('equipment-editor-save')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a value between 0 and 100'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('equipment-editor-letOffPct')),
      '75',
    );
    await tester.tap(find.byKey(const ValueKey('equipment-editor-save')));
    await tester.pumpAndSettle();
    final saved = (await repo.watchAllEquipment().first).single;
    expect(saved.specs!.compound!.letOffPct, 75);
  });

  testWidgets('strand count must be a whole number', (tester) async {
    final repo = FakeSessionRepository();
    unawaited(
      repo.upsertEquipment(
        const EquipmentProfile(
          id: 'p1',
          name: 'Bow',
          type: EquipmentType.recurve,
        ),
      ),
    );
    await pumpManager(tester, repo);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('equipment-menu-p1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const ValueKey('equipment-editor-stringStrands')),
    );
    await tester.enterText(
      find.byKey(const ValueKey('equipment-editor-stringStrands')),
      '12.5',
    );
    await tester.tap(find.byKey(const ValueKey('equipment-editor-save')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a whole number'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('equipment-editor-stringStrands')),
      '12',
    );
    await tester.tap(find.byKey(const ValueKey('equipment-editor-save')));
    await tester.pumpAndSettle();
    final saved = (await repo.watchAllEquipment().first).single;
    expect(saved.specs!.bow.stringStrands, 12);
  });

  testWidgets('rejects non-finite numbers', (tester) async {
    final repo = FakeSessionRepository();
    await pumpManager(tester, repo);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('add-equipment-fab')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('equipment-editor-name')),
      'Bow',
    );

    // double.tryParse accepts these spellings; they must not reach
    // the specs codec (jsonEncode rejects NaN/Infinity).
    for (final text in ['NaN', 'Infinity', '-Infinity']) {
      await tester.enterText(
        find.byKey(const ValueKey('equipment-editor-drawWeightLb')),
        text,
      );
      await tester.tap(find.byKey(const ValueKey('equipment-editor-save')));
      await tester.pumpAndSettle();
      expect(find.text('Enter a number'), findsOneWidget);
      expect(await repo.watchAllEquipment().first, isEmpty);
    }
  });

  testWidgets('handedness toggles and persists', (tester) async {
    final repo = FakeSessionRepository();
    await pumpManager(tester, repo);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('add-equipment-fab')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('equipment-editor-name')),
      'My bow',
    );
    // New profiles default to right-handed.
    await tester.tap(find.byKey(const ValueKey('equipment-editor-save')));
    await tester.pumpAndSettle();
    final created = (await repo.watchAllEquipment().first).single;
    expect(created.specs!.bow.handedness, BowHandedness.right);

    await tester.tap(find.byKey(ValueKey('equipment-menu-${created.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Left-handed'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('equipment-editor-save')));
    await tester.pumpAndSettle();
    final saved = (await repo.watchAllEquipment().first).single;
    expect(saved.specs!.bow.handedness, BowHandedness.left);

    // Reopening shows the saved choice selected.
    await tester.tap(find.byKey(ValueKey('equipment-menu-${saved.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    final toggle = tester.widget<SegmentedButton<BowHandedness>>(
      find.byKey(const ValueKey('equipment-editor-handedness')),
    );
    expect(toggle.selected, {BowHandedness.left});
  });

  testWidgets('the name is required', (tester) async {
    final repo = FakeSessionRepository();
    await pumpManager(tester, repo);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('add-equipment-fab')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('equipment-editor-save')));
    await tester.pumpAndSettle();

    expect(find.text('Enter a name'), findsOneWidget);
    expect(await repo.watchAllEquipment().first, isEmpty);
  });

  testWidgets('a failed save reveals an offscreen name error', (tester) async {
    final repo = FakeSessionRepository();
    await pumpManager(tester, repo);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('add-equipment-fab')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('equipment-editor-notes')),
    );
    await tester.pumpAndSettle();
    expect(
      isVisibleOnScreen(
        tester,
        find.byKey(const ValueKey('equipment-editor-name')),
      ),
      isFalse,
    );

    await tester.tap(find.byKey(const ValueKey('equipment-editor-save')));
    await tester.pumpAndSettle();

    expect(find.text('Enter a name'), findsOneWidget);
    expect(
      isVisibleOnScreen(
        tester,
        find.byKey(const ValueKey('equipment-editor-name')),
      ),
      isTrue,
    );
    expect(isVisibleOnScreen(tester, find.text('Enter a name')), isTrue);
  });

  testWidgets('a failed save reveals an offscreen numeric error', (
    tester,
  ) async {
    final repo = FakeSessionRepository();
    await pumpManager(tester, repo);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('add-equipment-fab')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('equipment-editor-name')),
      'Bow',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('equipment-editor-drawWeightLb')),
    );
    await tester.enterText(
      find.byKey(const ValueKey('equipment-editor-drawWeightLb')),
      '40,5',
    );
    // A focused editable defeats Scrollable.ensureVisible in tests.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.ensureVisible(
      find.byKey(const ValueKey('equipment-editor-notes')),
    );
    await tester.pumpAndSettle();
    expect(
      isVisibleOnScreen(
        tester,
        find.byKey(const ValueKey('equipment-editor-drawWeightLb')),
      ),
      isFalse,
    );

    await tester.tap(find.byKey(const ValueKey('equipment-editor-save')));
    await tester.pumpAndSettle();

    expect(find.text('Enter a number'), findsOneWidget);
    expect(
      isVisibleOnScreen(
        tester,
        find.byKey(const ValueKey('equipment-editor-drawWeightLb')),
      ),
      isTrue,
    );
    expect(isVisibleOnScreen(tester, find.text('Enter a number')), isTrue);
  });

  testWidgets('a failed save reveals an offscreen sight-mark error', (
    tester,
  ) async {
    final repo = FakeSessionRepository();
    await pumpManager(tester, repo);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('add-equipment-fab')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('equipment-editor-name')),
      'Target bow',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('sight-mark-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sight-mark-add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('sight-mark-0-distance')),
      '18',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.ensureVisible(
      find.byKey(const ValueKey('equipment-editor-notes')),
    );
    await tester.pumpAndSettle();
    expect(
      isVisibleOnScreen(
        tester,
        find.byKey(const ValueKey('sight-mark-0-elevation')),
      ),
      isFalse,
    );

    await tester.tap(find.byKey(const ValueKey('equipment-editor-save')));
    await tester.pumpAndSettle();

    expect(find.text('Enter the elevation'), findsOneWidget);
    expect(
      isVisibleOnScreen(
        tester,
        find.byKey(const ValueKey('sight-mark-0-elevation')),
      ),
      isTrue,
    );
    expect(isVisibleOnScreen(tester, find.text('Enter the elevation')), isTrue);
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
    // An incomplete second row blocks the save with an error.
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
    expect(find.text('Enter the elevation'), findsOneWidget);
    expect(find.byKey(const ValueKey('equipment-editor-save')), findsOneWidget);

    // Removing it lets the save through.
    await tester.tap(find.byKey(const ValueKey('sight-mark-1-remove')));
    await tester.pumpAndSettle();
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
        tester.widget<TextFormField>(find.byKey(key)).controller!.text;
    expect(textOf(const ValueKey('sight-mark-0-distance')), '18');
    expect(textOf(const ValueKey('sight-mark-0-elevation')), '2.35');
    expect(textOf(const ValueKey('sight-mark-0-windage')), '0.5');
  });

  testWidgets('delete asks, then removes the profile (#94)', (tester) async {
    final repo = FakeSessionRepository();
    unawaited(
      repo.upsertEquipment(
        const EquipmentProfile(
          id: 'p1',
          name: 'Doomed bow',
          type: EquipmentType.recurve,
        ),
      ),
    );
    await pumpManager(tester, repo);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('equipment-menu-p1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    // The unreferenced body; cancel keeps the profile.
    expect(find.text('Delete equipment?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('equipment-delete-cancel')));
    await tester.pumpAndSettle();
    expect(find.text('Doomed bow'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('equipment-menu-p1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('equipment-delete-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Doomed bow'), findsNothing);
    expect(await repo.watchAllEquipment().first, isEmpty);
  });

  testWidgets('deleting a referenced profile warns and unlinks (#94)', (
    tester,
  ) async {
    const profile = EquipmentProfile(
      id: 'p1',
      name: 'Used bow',
      type: EquipmentType.recurve,
    );
    final repo = FakeSessionRepository();
    unawaited(repo.upsertEquipment(profile));
    repo.sessions['s1'] = ScoringSession.forRound(
      wa18mRecurve,
      id: 's1',
      equipment: profile,
    );
    await pumpManager(tester, repo);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('equipment-menu-p1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    // The referenced body names the session count.
    expect(find.textContaining('was used by 1 session'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('equipment-delete-confirm')));
    await tester.pumpAndSettle();

    expect(find.text('Used bow'), findsNothing);
    // The session survives, untagged.
    expect((await repo.loadSession('s1'))!.equipment, isNull);
    expect(await repo.sessionCountForEquipment('p1'), 0);
  });
}
