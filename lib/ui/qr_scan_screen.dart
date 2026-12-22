/// The enrollment-code QR scanner (#35): a full-screen camera view
/// that pops with the decoded string. The QR payload is the bare
/// code — no URL, nothing about the endpoint (docs/DATA_SERVICE.md
/// "Enrollment codes") — so whatever text the code carries IS the
/// code.
///
/// Not pumped by the widget tests (the camera platform channel has
/// no test implementation); the enrollment screen's tests push and
/// pop this route without building it, covering the popped-string
/// handling the camera feeds.
library;

import 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../l10n/app_localizations.dart';

class QrScanScreen extends StatefulWidget {
  const QrScanScreen({super.key});

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  final _controller = MobileScannerController();
  bool _popped = false;

  @override
  void dispose() {
    // The controller's dispose is async but Flutter's must not be —
    // the camera teardown runs to completion on its own.
    unawaited(_controller.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.qrScanTitle)),
      body: MobileScanner(
        controller: _controller,
        onDetect: (capture) {
          // One pop per screen: the camera keeps firing detections
          // while the pop animation runs. A system back during that
          // exit animation leaves this route no longer current — a
          // late detection must not pop again, because Navigator.pop
          // targets the last *present* route, which by then is the
          // enrollment screen below (silently dismissing it).
          if (_popped || !mounted) return;
          final route = ModalRoute.of(context);
          if (route == null || !route.isCurrent) return;
          for (final barcode in capture.barcodes) {
            final value = barcode.rawValue;
            if (value != null && value.isNotEmpty) {
              _popped = true;
              unawaited(_controller.stop());
              Navigator.of(context).pop(value);
              return;
            }
          }
        },
      ),
    );
  }
}
