/// The verified-admin gate (#49): whether the settings screen may
/// show its admin entry. The service decides — developer mode is a
/// local, user-flippable setting that says nothing about admin
/// rights, and a released app advertising operator tooling to every
/// curious user is reachability, not a security boundary (the
/// Worker's `requireAdmin` refuses uncredentialed calls regardless;
/// this hides the surface, it does not enforce).
///
/// Credentials, in the Worker's own precedence order: the stored
/// admin bearer token first (operator or token admin), else the
/// #42 keypair's signature plus the stored promotion secret (a
/// promoted device — two factors since 2026-12-21; a secreted row
/// refuses the signature alone, which reads as the ordinary 401
/// here). A device with no credentials at all is never admin and
/// never issues a request — a regular user's device does not touch
/// the service for this.
///
/// The state is [AdminGateStatus]: the verified flag plus the
/// pending-enrollment count the service reports alongside it.
///
/// Last-known state persists in the credential store: an offline
/// cold start keeps the entry while the check runs; a 401 — the
/// only authoritative no — re-hides it and clears the flag.
/// Network failures leave the last-known standing; revocation lags
/// at most until the next successful check. The count is only as
/// fresh as the last successful check — a number, not a live feed.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'admin_api.dart';
import 'admin_credentials.dart';
import 'collection_client.dart';
import 'device_identity.dart';
import 'transport.dart';

/// The gate's answer: whether the service recognizes this device
/// as an admin, and — when it does — how many enrollment requests
/// wait on an operator decision. The count is the thin app's whole
/// admin workload (the list and the decision live in the operator
/// CLI): a number on the settings tile, nothing more.
typedef AdminGateStatus = ({bool isAdmin, int pendingEnrollments});

/// Auto-dispose: the check runs when the settings screen opens (the
/// screen watches), not at app start.
final adminGateProvider =
    AsyncNotifierProvider.autoDispose<AdminGateNotifier, AdminGateStatus>(
      AdminGateNotifier.new,
    );

class AdminGateNotifier extends AsyncNotifier<AdminGateStatus> {
  @override
  Future<AdminGateStatus> build() async {
    final store = ref.read(adminCredentialStoreProvider);
    final token = await store.readToken();
    final secret = await store.readAdminSecret();
    final identity = await ref.read(deviceIdentityProvider).load();
    final persisted = await store.readAdminVerified();

    // No credentials: never admin, and never a network call. A
    // stale flag from since-removed credentials resets here.
    if (token == null && identity == null) {
      if (persisted) await store.writeAdminVerified(false);
      return (isAdmin: false, pendingEnrollments: 0);
    }

    // Nothing to check against (endpoint unset): last-known stands.
    final endpoint = await store.readEndpoint();
    if (endpoint == null || endpoint.isEmpty) {
      return (isAdmin: persisted, pendingEnrollments: 0);
    }

    // Last-known shows while the check runs — an offline cold start
    // keeps the entry instead of flashing it away for a timeout.
    unawaited(
      _check(
        store: store,
        endpoint: endpoint,
        token: token,
        secret: secret,
        identity: identity,
      ),
    );
    return (isAdmin: persisted, pendingEnrollments: 0);
  }

  /// The `GET /v1/admin/me` round-trip. Success verifies and
  /// persists, carrying the pending count; a 401 re-hides and
  /// clears; anything else (offline, wrong endpoint, malformed
  /// answer) leaves the last-known state standing until a
  /// successful check says otherwise.
  Future<void> _check({
    required AdminCredentialStore store,
    required String endpoint,
    required String? token,
    required String? secret,
    required DeviceIdentity? identity,
  }) async {
    final base = Uri.parse(endpoint);
    try {
      final echo = token != null
          ? await ref.read(adminApiProvider).me(base: base, token: token)
          : await ref
                .read(collectionClientProvider)
                .adminMe(base: base, identity: identity!, secret: secret);
      await store.writeAdminVerified(true);
      if (ref.mounted) {
        state = AsyncValue.data((
          isAdmin: true,
          pendingEnrollments: echo.pendingEnrollments,
        ));
      }
    } on ApiException catch (error) {
      if (error.status == 401) {
        await store.writeAdminVerified(false);
        if (ref.mounted) {
          state = const AsyncValue.data((
            isAdmin: false,
            pendingEnrollments: 0,
          ));
        }
      }
    }
  }
}
