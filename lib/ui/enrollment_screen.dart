/// The enrollment screen (#42): the archer's half of the enrollment
/// procedure — both doors of POST /v1/register and the request
/// door's status polling, over the device identity minted on entry.
/// docs/DATA_SERVICE.md "Enrollment procedure" is the spec.
///
/// Reachable only from the Recognition data section (developer-mode
/// gated per #46) and only when consent is granted — no network
/// call happens before the user has opted in. On entry, once
/// configured, the screen silently refreshes the enrollment status
/// from the service: the state is the service's, not the screen's —
/// a device that enrolled on an earlier visit must not see the
/// doors again. The connection needs
/// the service endpoint — delivered by the enrollment QR (#52) or
/// a stored override; there is no built-in default (2026-12-21,
/// superseding #53) — and the app bearer token — baked into
/// release builds (#54), a
/// manual developer field otherwise. The scan is the full
/// bootstrap: endpoint + code from one gesture, the domain
/// confirmed once when it is not the official one.
///
/// A dead identity (the service's 403 `forbidden`, sticky deletion)
/// is explained and recoverable in-app: the fresh start forgets the
/// keypair and mints a new one — the only way back in by design.
/// Register's other 403 (`invalid_enrollment_code`) is a normal
/// failure, not deletion, and must never read as dead — the fresh
/// start would needlessly destroy a live keypair.
///
/// Every action captures its refs before the first await and
/// guards `mounted` before setState: the 15 s transport window is
/// plenty of time to back out of the screen. The doors resolve
/// their identity from the service at action time — ensure()
/// retries a failed mint and always returns the device's current
/// identity, where a screen snapshot can go stale (enrollment
/// screens stack on a double-tapped tile); the device-id tile is
/// display-only.
library;

import 'dart:async' show unawaited;

import 'package:flutter/foundation.dart' show debugPrint, defaultTargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_info.dart';
import '../l10n/app_localizations.dart';
import '../service/admin_credentials.dart';
import '../service/collection_client.dart';
import '../service/device_identity.dart';
import '../service/enrollment_qr.dart';
import '../service/transport.dart';
import 'qr_scan_screen.dart';
import 'session_controller.dart';
import 'settings_controller.dart';
import 'settings_group.dart';

class EnrollmentScreen extends ConsumerStatefulWidget {
  const EnrollmentScreen({super.key});

  @override
  ConsumerState<EnrollmentScreen> createState() => _EnrollmentScreenState();
}

enum _EnrollmentState { unknown, enrolled, pending, rejected, expired, dead }

class _EnrollmentScreenState extends ConsumerState<EnrollmentScreen> {
  final _codeController = TextEditingController();
  final _appTokenController = TextEditingController();
  final _endpointController = TextEditingController();

  DeviceIdentity? _identity;
  _EnrollmentState _state = _EnrollmentState.unknown;
  bool _working = false;

  /// The operator's contact URL (GET /v1/operator) — loaded once a
  /// request sits pending, the codeless door's missing half: a
  /// random installer needs a path to the human who approves. Null
  /// (unset, offline, or an older service) hides the section.
  String? _contactUrl;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _codeController.dispose();
    _appTokenController.dispose();
    _endpointController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    // Captured before the first await: a back-out mid-load must not
    // touch ref on the defunct State.
    final store = ref.read(adminCredentialStoreProvider);
    final identities = ref.read(deviceIdentityProvider);
    try {
      // No built-in default (2026-12-21, superseding #53): the
      // service URL reaches a device through the enrollment QR or
      // a stored override — the QR is the invitation. An endpoint
      // that arrived nowhere is left empty for the doors to
      // explain, never silently dialed.
      final stored = await store.readEndpoint();
      final appToken = await store.readAppToken();
      if (!mounted) return;
      if (appToken != null) _appTokenController.text = appToken;
      _endpointController.text = (stored == null || stored.isEmpty)
          ? ''
          : stored;
      // The identity is minted here — nothing to sign before this
      // screen, so nothing exists before it. Display-only: the
      // doors resolve their identity from the service at action
      // time.
      final identity = await identities.ensure();
      if (!mounted) return;
      setState(() => _identity = identity);
      // The state is not screen-local: a device that enrolled on an
      // earlier visit must not see "not enrolled yet" and the doors
      // again. The service is the identity's source of truth —
      // ask it, silently, on entry.
      unawaited(_refreshStatus(identity));
    } catch (error) {
      // Secure storage does fail (keychain/keystore errors after
      // restores or OS migrations). The doors keep working — they
      // retry the mint themselves and surface its reason. The
      // console line rides the developer-mode gate (#72):
      // debugPrint is not stripped from release builds.
      if (ref.read(settingsProvider).value?.developerMode ?? false) {
        debugPrint('enrollment state unavailable: $error');
      }
    }
  }

  ({Uri base, String appToken})? _configured() {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final endpoint = _endpointController.text.trim();
    final appToken = _appTokenController.text.trim();
    if (endpoint.isEmpty || appToken.isEmpty) {
      // Name the piece that is actually missing — the old combined
      // message sent a QR-scanning developer hunting their endpoint
      // when only the app token (no bake, nothing stored) was gone.
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            endpoint.isEmpty
                ? l10n.enrollmentNotConfiguredEndpoint
                : l10n.enrollmentNotConfiguredAppToken,
          ),
        ),
      );
      return null;
    }
    final problem = checkEndpoint(endpoint);
    if (problem != null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            problem == EndpointProblem.insecure
                ? l10n.endpointInsecure
                : l10n.adminBadEndpoint,
          ),
        ),
      );
      return null;
    }
    // checkEndpoint already parsed this exact string — the second
    // parse cannot throw.
    return (base: Uri.parse(endpoint), appToken: appToken);
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_working) return;
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _working = true);
    try {
      await action();
    } on Object catch (error) {
      // The admin screen's house pattern: everything the doors can
      // throw — the transport's ApiException, but also secure-
      // storage and package-info failures — surfaces as words, not
      // an unhandled async error with a silently re-enabled button.
      if (!mounted) return;
      // 403 `forbidden` is sticky deletion. Register's other 403 —
      // an invalid enrollment code — is an ordinary failure and
      // must not read as dead: the fresh start would destroy a
      // live keypair over a typo'd code.
      if (error is ApiException &&
          error.status == 403 &&
          error.code == 'forbidden') {
        setState(() => _state = _EnrollmentState.dead);
      } else if (error is ApiException && error.status == 401) {
        // The bearer was refused at the gate (#54): a dead token
        // generation — this build is older than the rotation — or,
        // on a dev build, a mistyped token. Named as such instead
        // of a generic failure: the fix is an update, not a retry.
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.enrollmentAppTokenRefused)),
        );
      } else {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.adminActionFailed('$error'))),
        );
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  CollectionClient get _client => ref.read(collectionClientProvider);

  String get _platform => switch (defaultTargetPlatform) {
    TargetPlatform.android => 'android',
    TargetPlatform.iOS => 'ios',
    TargetPlatform.macOS => 'macos',
    TargetPlatform.windows => 'windows',
    TargetPlatform.linux => 'linux',
    _ => 'unknown',
  };

  Future<String?> _appVersion() async {
    final info = await ref.read(packageInfoProvider.future);
    return appVersionString(info);
  }

  Future<void> _enroll({String? code}) => _run(() async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    // The code door needs a code: the Worker validates the body
    // only after consuming one of the day's 20 per-IP register
    // attempts, so an empty field must fail here, not there.
    if (code != null && code.isEmpty) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.enrollmentCodeRequired)),
      );
      return;
    }
    final config = _configured();
    if (config == null) return;
    // Everything ref/context-shaped is captured before the first
    // await; past this point only the guarded setState below runs.
    final identities = ref.read(deviceIdentityProvider);
    final client = _client;
    final persisting = _persistAppToken();
    final version = _appVersion();
    await persisting;
    // The service is the identity's source of truth: ensure()
    // retries a failed mint (making "try again" real) and returns
    // the device's current identity where this screen's snapshot
    // could be stale.
    final identity = await identities.ensure();
    final outcome = await client.register(
      base: config.base,
      identity: identity,
      appToken: config.appToken,
      enrollmentCode: code,
      platform: _platform,
      appVersion: await version,
    );
    if (!mounted) return;
    setState(() {
      _identity = identity;
      _state = outcome == EnrollmentOutcome.approved
          ? _EnrollmentState.enrolled
          : _EnrollmentState.pending;
    });
    if (outcome == EnrollmentOutcome.pending) {
      unawaited(_loadContact(config.base));
    }
  });

  _EnrollmentState _stateFor(EnrollmentStatus status) => switch (status) {
    EnrollmentStatus.approved => _EnrollmentState.enrolled,
    EnrollmentStatus.rejected => _EnrollmentState.rejected,
    EnrollmentStatus.expired => _EnrollmentState.expired,
    EnrollmentStatus.pending => _EnrollmentState.pending,
  };

  /// The entry-time status refresh. Silent by design: an
  /// unconfigured start, an offline service, or a never-enrolled
  /// identity's 404 all leave the unknown state standing (the
  /// doors stay; the explicit actions surface their own errors).
  /// Applies only while still unknown — any action that resolved
  /// the state wins over a late answer.
  Future<void> _refreshStatus(DeviceIdentity identity) async {
    final endpoint = _endpointController.text.trim();
    final appToken = _appTokenController.text.trim();
    if (endpoint.isEmpty || appToken.isEmpty) return;
    final base = Uri.parse(endpoint);
    final client = _client;
    try {
      final status = await client.enrollmentStatus(
        base: base,
        identity: identity,
        appToken: appToken,
      );
      if (!mounted || _state != _EnrollmentState.unknown) return;
      setState(() {
        _identity = identity;
        _state = _stateFor(status);
      });
      if (status == EnrollmentStatus.pending && _contactUrl == null) {
        unawaited(_loadContact(base));
      }
    } on Object {
      // Unknown is the honest interim, not an error.
    }
  }

  Future<void> _checkStatus() => _run(() async {
    final config = _configured();
    if (config == null) return;
    final identities = ref.read(deviceIdentityProvider);
    final client = _client;
    final identity = await identities.ensure();
    final status = await client.enrollmentStatus(
      base: config.base,
      identity: identity,
      appToken: config.appToken,
    );
    if (!mounted) return;
    setState(() {
      _identity = identity;
      _state = _stateFor(status);
    });
    if (status == EnrollmentStatus.pending && _contactUrl == null) {
      unawaited(_loadContact(config.base));
    }
  });

  /// Fetches the operator's contact URL — a nicety, never a flow
  /// step: any failure (offline, an older service without the
  /// endpoint) simply leaves the section hidden, exactly as an
  /// unset URL does.
  Future<void> _loadContact(Uri base) async {
    try {
      final url = await _client.operatorContact(base: base);
      if (!mounted) return;
      setState(() => _contactUrl = url);
    } on Object {
      // Hidden is the designed fallback; nothing to surface.
    }
  }

  /// Only http(s) rides the launcher — the URL is operator-set
  /// config, but a malformed or exotic scheme is refused rather
  /// than handed to the OS.
  void _launchContact() {
    final uri = Uri.tryParse(_contactUrl ?? '');
    if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) return;
    unawaited(launchUrl(uri));
  }

  Future<void> _scanCode() async {
    final scanned = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (_) => const QrScanScreen()),
    );
    if (scanned == null || scanned.isEmpty) return;
    if (!mounted) return;
    switch (scanEnrollmentCode(scanned)) {
      // The pre-#52 shape and typed codes: the code lands in the
      // field and the doors use the resolved endpoint.
      case BareEnrollmentCode(:final code):
        _codeController.text = code;
        await _enroll(code: code);
      case EnvelopeEnrollmentCode(:final payload):
        await _enrollFromPayload(payload);
      case FutureEnrollmentCode():
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.enrollmentQrUnsupported,
            ),
          ),
        );
    }
  }

  /// The v1 envelope (#52): the scan is the full bootstrap —
  /// endpoint + code, zero typing. The QR's endpoint is validated
  /// (#57's policy) and, when its domain is not the official one,
  /// confirmed once before anything is consumed; on confirm it
  /// becomes this device's stored endpoint, so the status polling
  /// and the later upload queue talk to the service the code
  /// actually lives on.
  Future<void> _enrollFromPayload(EnrollmentQrPayload payload) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final endpoint = payload.endpoint;
    if (endpoint == null) {
      // A code-only envelope: behaves as the bare code — endpoint
      // resolution (stored override → official default) stands.
      _codeController.text = payload.code;
      await _enroll(code: payload.code);
      return;
    }
    final problem = checkEndpoint(endpoint);
    if (problem != null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            problem == EndpointProblem.insecure
                ? l10n.endpointInsecure
                : l10n.adminBadEndpoint,
          ),
        ),
      );
      return;
    }
    // The trust call (#52; every endpoint confirmed since the #53
    // default fell, 2026-12-21): a swapped QR would point this
    // device's contributions at someone else's endpoint — one
    // explicit confirmation, the domain named, before anything is
    // consumed. With no blessed default there is no domain that
    // skips it.
    final host = Uri.parse(endpoint).host;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.enrollmentConfirmTitle(host)),
        content: Text(l10n.enrollmentConfirmBody(host)),
        actions: [
          TextButton(
            key: const ValueKey('enrollment-confirm-cancel'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const ValueKey('enrollment-confirm-connect'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.enrollmentConfirmAction),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (!mounted) return;
    _endpointController.text = endpoint;
    _codeController.text = payload.code;
    await ref.read(adminCredentialStoreProvider).writeEndpoint(endpoint);
    await _enroll(code: payload.code);
  }

  Future<void> _startFresh() => _run(() async {
    final service = ref.read(deviceIdentityProvider);
    final queue = ref.read(uploadQueueProvider);
    // #143: the reset is a local backlog boundary. The queue holds
    // its pass gate across forget()+ensure(), strips the old
    // identity's pending records on both sides, and only then lets
    // the replacement identity upload.
    final identity = await queue.resetBacklog(() async {
      await service.forget();
      return service.ensure();
    });
    if (!mounted) return;
    setState(() {
      _identity = identity;
      _state = _EnrollmentState.unknown;
    });
  });

  /// The GDPR right, in-app (#44 riding #41): signed
  /// DELETE /v1/data wipes this device's run records and images on
  /// the service. The right outlives revocation — a dead identity
  /// may still delete — and touches nothing stored locally. The
  /// confirm dialog sits *outside* [_run]: deliberation is not
  /// work, and the working indicator must not animate while the
  /// user thinks.
  Future<void> _deleteMyData() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.enrollmentDeleteConfirmTitle),
        content: Text(l10n.enrollmentDeleteConfirmBody),
        actions: [
          TextButton(
            key: const ValueKey('delete-data-cancel'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const ValueKey('delete-data-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.enrollmentDeleteConfirmAction),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _run(() async {
      final messenger = ScaffoldMessenger.of(context);
      final config = _configured();
      if (config == null) return;
      final identities = ref.read(deviceIdentityProvider);
      final identity = await identities.ensure();
      final deleted = await _client.deleteMyData(
        base: config.base,
        identity: identity,
        appToken: config.appToken,
      );
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.enrollmentDeleted(deleted))),
      );
    });
  }

  Future<void> _persistAppToken() async {
    final store = ref.read(adminCredentialStoreProvider);
    final token = _appTokenController.text.trim();
    await store.writeAppToken(token.isEmpty ? null : token);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.enrollmentTitle)),
      body: Column(
        children: [
          if (_working) const LinearProgressIndicator(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                // ---- connection ----
                SettingsSection(
                  label: l10n.adminConnectionTitle,
                  children: [
                    Padding(
                      padding: SettingsSection.blockPadding,
                      child: Column(
                        children: [
                          TextField(
                            key: const ValueKey('enrollment-endpoint'),
                            controller: _endpointController,
                            readOnly: true,
                            decoration: InputDecoration(
                              labelText: l10n.adminEndpointLabel,
                            ),
                          ),
                          TextField(
                            key: const ValueKey('enrollment-app-token'),
                            controller: _appTokenController,
                            // Release builds carry the token baked
                            // (#54) — read-only like the endpoint
                            // field, so nothing breaks it; dev builds
                            // (no define) keep the manual field.
                            readOnly: bakedAppToken.isNotEmpty,
                            decoration: InputDecoration(
                              labelText: l10n.enrollmentAppTokenLabel,
                            ),
                            obscureText: true,
                            autocorrect: false,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                // ---- this device ----
                SettingsSection(
                  label: l10n.enrollmentTitle,
                  children: [
                    ListTile(
                      key: const ValueKey('enrollment-device-id'),
                      title: Text(l10n.adminPromoteDeviceIdLabel),
                      subtitle: SelectableText(
                        _identity?.deviceId ?? '…',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    const SettingsDivider(),
                    ListTile(
                      key: const ValueKey('enrollment-status'),
                      title: Text(l10n.enrollmentStatusTitle),
                      subtitle: Text(_statusText(l10n)),
                    ),
                  ],
                ),
                // ---- the doors ----
                if (_state != _EnrollmentState.enrolled &&
                    _state != _EnrollmentState.dead)
                  SettingsSection(
                    children: [
                      if (_state != _EnrollmentState.pending)
                        Padding(
                          padding: SettingsSection.blockPadding,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextField(
                                key: const ValueKey('enrollment-code'),
                                controller: _codeController,
                                decoration: InputDecoration(
                                  labelText: l10n.enrollmentCodeLabel,
                                ),
                                autocorrect: false,
                              ),
                              const SizedBox(height: 8),
                              FilledButton(
                                key: const ValueKey('enrollment-submit'),
                                onPressed: _working
                                    ? null
                                    : () => _enroll(
                                        code: _codeController.text.trim(),
                                      ),
                                child: Text(l10n.enrollmentEnroll),
                              ),
                              const SizedBox(height: 8),
                              OutlinedButton.icon(
                                key: const ValueKey('enrollment-scan'),
                                onPressed: _working ? null : _scanCode,
                                icon: const Icon(Icons.qr_code_scanner),
                                label: Text(l10n.enrollmentScan),
                              ),
                              const SizedBox(height: 8),
                              OutlinedButton(
                                key: const ValueKey('enrollment-request'),
                                onPressed: _working ? null : _enroll,
                                child: Text(l10n.enrollmentRequest),
                              ),
                            ],
                          ),
                        )
                      else
                        Padding(
                          padding: SettingsSection.blockPadding,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              OutlinedButton(
                                key: const ValueKey('enrollment-check'),
                                onPressed: _working ? null : _checkStatus,
                                child: Text(l10n.enrollmentCheck),
                              ),
                              // The codeless door's honest half: an
                              // expectation, not a channel. The
                              // consent promises no identity ever
                              // leaves the phone, so the waiting
                              // contributor is told how the process
                              // works — reviewed by hand, nothing
                              // personal needed — and only a
                              // self-hoster's configured URL adds a
                              // contact button (see /v1/operator).
                              const SizedBox(height: 8),
                              Text(
                                l10n.enrollmentPendingHint,
                                style: theme.textTheme.bodySmall,
                                textAlign: TextAlign.center,
                              ),
                              if (_contactUrl != null) ...[
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  key: const ValueKey('enrollment-contact'),
                                  onPressed: _launchContact,
                                  icon: const Icon(Icons.open_in_new),
                                  label: Text(l10n.enrollmentContact),
                                ),
                              ],
                            ],
                          ),
                        ),
                    ],
                  ),
                // ---- the fresh start ----
                if (_state == _EnrollmentState.dead)
                  SettingsSection(
                    children: [
                      Padding(
                        padding: SettingsSection.blockPadding,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              l10n.enrollmentDead,
                              style: theme.textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 8),
                            FilledButton(
                              key: const ValueKey('enrollment-fresh'),
                              onPressed: _working ? null : _startFresh,
                              child: Text(l10n.enrollmentStartFresh),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                // ---- the data right ----
                // The erasure path for what already left the device
                // (#44 riding #41); anything not yet uploaded never
                // will after revocation, but uploaded data needs
                // this button.
                if (_identity != null)
                  SettingsSection(
                    children: [
                      ListTile(
                        key: const ValueKey('delete-my-data'),
                        leading: const Icon(Icons.delete_outline),
                        title: Text(l10n.enrollmentDeleteData),
                        subtitle: Text(l10n.enrollmentDeleteDataDescription),
                        onTap: _working ? null : _deleteMyData,
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _statusText(AppLocalizations l10n) => switch (_state) {
    _EnrollmentState.enrolled => l10n.enrollmentEnrolled,
    _EnrollmentState.pending => l10n.enrollmentPending,
    _EnrollmentState.rejected => l10n.enrollmentRejected,
    _EnrollmentState.expired => l10n.enrollmentExpired,
    _EnrollmentState.dead => l10n.enrollmentDead,
    _EnrollmentState.unknown => l10n.enrollmentUnknown,
  };
}
