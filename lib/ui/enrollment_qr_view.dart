/// The minted code's QR (#52): the v1 envelope on the wire — code
/// + the endpoint it was minted against — and the bare code for
/// screen readers, since the JSON is for the scanner, not the ear.
///
/// A widget of our own (not [QrImageView] directly) so the payload
/// being rendered is a public field tests can read — qr_flutter
/// keeps its `data` private.
library;

import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../service/enrollment_qr.dart';

class EnrollmentQrView extends StatelessWidget {
  const EnrollmentQrView({super.key, required this.payload, this.size = 140});

  final EnrollmentQrPayload payload;
  final double size;

  @override
  Widget build(BuildContext context) => QrImageView(
    data: payload.encode(),
    semanticsLabel: payload.code,
    size: size,
  );
}
