/// Debug-only structured log line for the recognition pipeline.
///
/// One JSON object per line: `{"event": ..., ...fields}`. The body sits
/// in an `assert`, so release builds never run it. Fields are counts and
/// timings only — never photo bytes, paths or error messages.
library;

import 'dart:convert';

void debugEvent(String event, Map<String, Object?> fields) {
  assert(() {
    // ignore: avoid_print
    print(jsonEncode({'event': event, ...fields}));
    return true;
  }());
}
