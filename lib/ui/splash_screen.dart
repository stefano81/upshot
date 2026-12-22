/// The startup splash — the brand mark on obsidian black with a
/// gold loading bar, held for a deliberate floor
/// ([splashMinimumDurationProvider]).
///
/// The launcher icon and the splash share one composition — the
/// logo coin on `brandBlack` — so the app opens without a visual
/// jump. The floor is the whole show by design: the persisted
/// settings (theme, locale) resolve well inside it on a real
/// device, so the first real screen appears with them already
/// applied — and because the splash never *waits* on them, a slow
/// or failed prefs load degrades to exactly the pre-splash
/// behavior (defaults) instead of stranding the start. (The
/// alternative — awaiting `settingsProvider.future` — was tried
/// and reverted: under flutter_test's fake-async clock an
/// unmocked prefs future never completes, which is precisely the
/// hang class test/ui avoids.)
///
/// No text, on purpose: nothing to translate, nothing to fall
/// back, no locale flash either.
library;

import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

/// The splash's floor — the "decent timing": long enough to read
/// as a deliberate moment, short enough not to tax every start.
/// Widget tests override this to [Duration.zero] when they need
/// the app underneath.
final splashMinimumDurationProvider = Provider<Duration>(
  (ref) => const Duration(milliseconds: 1200),
);

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key, this.onFinished});

  /// Fires once the floor elapsed — the app swaps in its first
  /// real screen.
  final VoidCallback? onFinished;

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress;

  @override
  void initState() {
    super.initState();
    final minimum = ref.read(splashMinimumDurationProvider);
    _progress = AnimationController(vsync: this, duration: minimum)..forward();
    unawaited(_hold(minimum));
  }

  Future<void> _hold(Duration minimum) async {
    if (minimum > Duration.zero) {
      await Future<void>.delayed(minimum);
    }
    if (!mounted) return;
    widget.onFinished?.call();
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: brandBlack,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/icons/logo.png', width: 200, height: 200),
            const SizedBox(height: 48),
            AnimatedBuilder(
              animation: _progress,
              builder: (context, _) => SizedBox(
                width: 180,
                child: LinearProgressIndicator(
                  value: _progress.value,
                  minHeight: 5,
                  borderRadius: BorderRadius.circular(3),
                  color: brandGold,
                  backgroundColor: brandWhite.withValues(alpha: 0.14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
