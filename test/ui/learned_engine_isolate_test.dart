import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:upshot/ui/settings_controller.dart';

void main() {
  // The photo flow runs every recognition in `Isolate.run`, so the engine
  // the provider builds must cross the isolate port. An inline closure
  // built in the provider drags its enclosing scope (Riverpod's `ref`)
  // along and the send fails; only method tear-offs and plain objects are
  // safe.
  for (final choice in ['ai', 'hybrid']) {
    test(
      'the $choice engine from the provider crosses the isolate port',
      () async {
        SharedPreferences.setMockInitialValues({'recognition.engine': choice});
        final container = ProviderContainer(
          overrides: [
            learnedModelBytesProvider.overrideWith((ref) => Uint8List(8)),
            learnedSpotModelBytesProvider.overrideWith((ref) => Uint8List(8)),
          ],
        );
        addTearDown(container.dispose);
        await container.read(settingsProvider.future);
        await container.read(learnedModelBytesProvider.future);
        await container.read(learnedSpotModelBytesProvider.future);

        final engine = container.read(recognitionEngineProvider);

        expect(
          await Isolate.run(() => engine.id.name),
          choice == 'ai' ? 'learned' : 'hybrid',
        );
      },
    );
  }
}
