import 'package:flutter/widgets.dart';

/// Adds the platform's bottom system inset to [padding].
///
/// Scrollable surfaces use this instead of wrapping their whole body in a
/// [SafeArea]: the viewport can still extend to the screen edge, while the
/// final item scrolls clear of Android's navigation bar (#201).
EdgeInsets withSystemBottomInset(BuildContext context, EdgeInsets padding) {
  return padding.copyWith(
    bottom: padding.bottom + MediaQuery.paddingOf(context).bottom,
  );
}
