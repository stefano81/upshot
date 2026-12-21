/// The operator surface (#36, app half): mint enrollment codes and
/// show them as QR, decide pending enrollment requests (the async
/// door), and promote devices to admin. docs/DATA_SERVICE.md
/// "Enrollment procedure" → "Admins" is the spec.
///
/// Reachability (#46, superseding #43's placement): the only entry
/// is the Recognition data section of the settings screen, which
/// appears only in developer mode — a regular user's panel stays
/// clean. Credentials (endpoint + admin token) are still required
/// before anything happens. The data program itself is a separate
/// consent (#43's screen); this screen administers the service, it
/// never uploads user data.
///
/// Errors always surface the technical reason (AdminApiException
/// carries the Worker's uniform error body) — operator tooling
/// explains itself the way developer mode does for the app.
library;

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../service/admin_api.dart';
import '../service/admin_credentials.dart';
import '../service/enrollment_qr.dart';
import '../service/transport.dart';
import 'enrollment_qr_view.dart';
import 'settings_group.dart';

class AdminScreen extends ConsumerStatefulWidget {
  const AdminScreen({super.key});

  @override
  ConsumerState<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends ConsumerState<AdminScreen> {
  final _endpointController = TextEditingController();
  final _tokenController = TextEditingController();

  /// The service's own version, from /v1/health — the reachability
  /// receipt.
  String? _serviceVersion;
  bool _working = false;
  int _mintCount = 1;

  /// Minted codes with the QR each renders — the v1 envelope
  /// composed at mint time (code + the endpoint it was minted
  /// against, #52).
  List<(MintedCode, EnrollmentQrPayload)> _minted = const [];
  List<EnrollmentInfo> _pending = const [];

  @override
  void initState() {
    super.initState();
    _loadCredentials();
  }

  @override
  void dispose() {
    _endpointController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  Future<void> _loadCredentials() async {
    final store = ref.read(adminCredentialStoreProvider);
    // Platform-channel reads (secure storage especially) can
    // outlive the screen — never touch disposed controllers.
    final stored = await store.readEndpoint();
    if (!mounted) return;
    // No built-in default (2026-12-21, superseding #53): the
    // operator types the service this device should talk to — or
    // an enrollment QR already delivered one. Empty means empty.
    _endpointController.text = (stored == null || stored.isEmpty) ? '' : stored;
    final token = await store.readToken();
    if (!mounted) return;
    if (token != null) {
      _tokenController.text = token;
    }
  }

  /// The endpoint + token every action needs, or null (with a
  /// snackbar) when either is missing or the endpoint fails
  /// [checkEndpoint] — an absolute http(s) URL, plain http only
  /// for loopback hosts (#57).
  ({Uri base, String token})? _configured() {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final endpoint = _endpointController.text.trim();
    final token = _tokenController.text.trim();
    if (endpoint.isEmpty || token.isEmpty) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.adminNotConfigured)));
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
    return (base: Uri.parse(endpoint), token: token);
  }

  Future<void> _persistCredentials() async {
    final store = ref.read(adminCredentialStoreProvider);
    await store.writeEndpoint(_endpointController.text.trim());
    final token = _tokenController.text.trim();
    await store.writeToken(token.isEmpty ? null : token);
  }

  /// Runs [action] with a working flag and uniform error surfacing.
  /// The house error pattern (`on Object catch`, resolved-before-
  /// await messenger) — operator tooling always shows the technical
  /// reason, which [AdminApiException.toString] carries.
  Future<void> _run(Future<void> Function() action) async {
    if (_working) return;
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _working = true);
    try {
      await action();
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.adminActionFailed('$error'))),
      );
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  AdminApi get _api => ref.read(adminApiProvider);

  Future<void> _checkConnection() => _run(() async {
    final config = _configured();
    if (config == null) return;
    await _persistCredentials();
    final version = await _api.serviceHealth(config.base);
    if (mounted) setState(() => _serviceVersion = version);
  });

  Future<void> _mint() => _run(() async {
    final config = _configured();
    if (config == null) return;
    await _persistCredentials();
    final codes = await _api.mintCodes(
      base: config.base,
      token: config.token,
      count: _mintCount,
    );
    if (mounted) {
      // The QR carries the v1 envelope — code + the endpoint this
      // mint ran against (#52). Composed at mint time, not render
      // time: a code minted on service A does not exist on service
      // B, so the QR must keep naming A even if the operator later
      // retargets the field.
      final endpoint = _endpointController.text.trim();
      setState(
        () => _minted = [
          for (final code in codes)
            (code, EnrollmentQrPayload(code: code.code, endpoint: endpoint)),
        ],
      );
    }
  });

  Future<void> _loadPending(Uri base, String token) async {
    final pending = await _api.listEnrollments(base: base, token: token);
    if (mounted) setState(() => _pending = pending);
  }

  Future<void> _refreshPending() => _run(() async {
    final config = _configured();
    if (config == null) return;
    await _loadPending(config.base, config.token);
  });

  Future<void> _decide(EnrollmentInfo enrollment, bool approve) =>
      _run(() async {
        final config = _configured();
        if (config == null) return;
        await _api.decideEnrollment(
          base: config.base,
          token: config.token,
          deviceId: enrollment.deviceId,
          approve: approve,
        );
        await _loadPending(config.base, config.token);
      });

  Future<void> _promoteDialog() async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final deviceId = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _PromoteDeviceDialog(l10n: l10n),
    );
    if (deviceId == null || deviceId.isEmpty) return;
    if (!mounted) return;

    await _run(() async {
      final config = _configured();
      if (config == null) return;
      final promoted = await _api.promoteDevice(
        base: config.base,
        token: config.token,
        deviceId: deviceId,
      );
      // The minted promotion secret (when the service sends one)
      // gets its hand-off display with the signature door below.
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.adminPromoted(promoted.adminId))),
      );
    });
  }

  void _copyCode(String code) {
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context)!.adminCodeCopied)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.adminTitle)),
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
                            key: const ValueKey('admin-endpoint'),
                            controller: _endpointController,
                            decoration: InputDecoration(
                              labelText: l10n.adminEndpointLabel,
                              hintText: 'http://10.0.2.2:8787',
                            ),
                            keyboardType: TextInputType.url,
                            autocorrect: false,
                          ),
                          TextField(
                            key: const ValueKey('admin-token'),
                            controller: _tokenController,
                            decoration: InputDecoration(
                              labelText: l10n.adminTokenLabel,
                            ),
                            obscureText: true,
                            autocorrect: false,
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              OutlinedButton(
                                key: const ValueKey('admin-check'),
                                onPressed: _working ? null : _checkConnection,
                                child: Text(l10n.adminCheckConnection),
                              ),
                              if (_serviceVersion != null) ...[
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    l10n.adminServiceVersion(_serviceVersion!),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                // ---- enrollment codes ----
                SettingsSection(
                  label: l10n.adminCodesTitle,
                  children: [
                    Padding(
                      padding: SettingsSection.blockPadding,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SegmentedButton<int>(
                            key: const ValueKey('admin-mint-count'),
                            segments: [
                              for (final count in const [1, 5, 10, 25])
                                ButtonSegment(
                                  value: count,
                                  label: Text('$count'),
                                ),
                            ],
                            selected: {_mintCount},
                            onSelectionChanged: (selection) =>
                                setState(() => _mintCount = selection.first),
                          ),
                          const SizedBox(height: 8),
                          FilledButton(
                            key: const ValueKey('admin-mint'),
                            onPressed: _working ? null : _mint,
                            child: Text(l10n.adminMintCodes),
                          ),
                        ],
                      ),
                    ),
                    for (final (minted, qrPayload) in _minted) ...[
                      const SettingsDivider(),
                      Padding(
                        key: ValueKey('admin-code-${minted.code}'),
                        padding: SettingsSection.blockPadding,
                        child: Row(
                          children: [
                            EnrollmentQrView(payload: qrPayload),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SelectableText(
                                    minted.code,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    l10n.adminCodeExpires(
                                      _formatDate(minted.expiresAt),
                                    ),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                  const SizedBox(height: 8),
                                  OutlinedButton.icon(
                                    key: ValueKey('admin-copy-${minted.code}'),
                                    onPressed: () => _copyCode(minted.code),
                                    icon: const Icon(Icons.content_copy),
                                    label: Text(l10n.adminCopyCode),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                // ---- pending enrollments ----
                SettingsSection(
                  label: l10n.adminPendingTitle,
                  children: [
                    if (_pending.isEmpty)
                      Padding(
                        padding: SettingsSection.blockPadding,
                        child: Text(
                          l10n.adminPendingEmpty,
                          style: theme.textTheme.bodySmall,
                        ),
                      )
                    else
                      for (final (i, enrollment) in _pending.indexed) ...[
                        if (i > 0) const SettingsDivider(),
                        ListTile(
                          key: ValueKey(
                            'admin-enrollment-${enrollment.deviceId}',
                          ),
                          title: Text(
                            '${enrollment.platform ?? '?'} · ${enrollment.deviceId.substring(0, 8)}',
                          ),
                          subtitle: Text(
                            l10n.adminPendingSince(
                              _formatDate(enrollment.createdAt),
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                key: ValueKey(
                                  'admin-approve-${enrollment.deviceId}',
                                ),
                                tooltip: l10n.adminApprove,
                                icon: const Icon(Icons.check),
                                onPressed: _working
                                    ? null
                                    : () => _decide(enrollment, true),
                              ),
                              IconButton(
                                key: ValueKey(
                                  'admin-reject-${enrollment.deviceId}',
                                ),
                                tooltip: l10n.adminReject,
                                icon: const Icon(Icons.close),
                                onPressed: _working
                                    ? null
                                    : () => _decide(enrollment, false),
                              ),
                            ],
                          ),
                        ),
                      ],
                    const SettingsDivider(),
                    Padding(
                      padding: SettingsSection.blockPadding,
                      child: OutlinedButton(
                        key: const ValueKey('admin-refresh'),
                        onPressed: _working ? null : _refreshPending,
                        child: Text(l10n.adminRefresh),
                      ),
                    ),
                  ],
                ),
                // ---- promote a device ----
                SettingsSection(
                  children: [
                    ListTile(
                      key: const ValueKey('admin-promote'),
                      leading: const Icon(Icons.admin_panel_settings_outlined),
                      title: Text(l10n.adminPromoteTitle),
                      subtitle: Text(l10n.adminPromoteDescription),
                      onTap: _working ? null : _promoteDialog,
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

  /// Operator tooling shows absolute times; the run record and the
  /// service both speak UTC.
  static String _formatDate(DateTime utc) =>
      utc.toIso8601String().substring(0, 10);
}

/// The promote-by-deviceId dialog. A stateful dialog on purpose:
/// its [TextEditingController] must die with the dialog widget —
/// unmounted only after the pop animation finishes — not at the
/// moment `showDialog`'s future resolves, while the animating-out
/// TextField still builds against it.
class _PromoteDeviceDialog extends StatefulWidget {
  const _PromoteDeviceDialog({required this.l10n});

  final AppLocalizations l10n;

  @override
  State<_PromoteDeviceDialog> createState() => _PromoteDeviceDialogState();
}

class _PromoteDeviceDialogState extends State<_PromoteDeviceDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.l10n.adminPromoteTitle),
    content: TextField(
      key: const ValueKey('admin-promote-device-id'),
      controller: _controller,
      decoration: InputDecoration(
        hintText: widget.l10n.adminPromoteDeviceIdLabel,
      ),
      autofocus: true,
    ),
    actions: [
      TextButton(
        key: const ValueKey('admin-promote-cancel'),
        onPressed: () => Navigator.of(context).pop(),
        child: Text(widget.l10n.cancel),
      ),
      FilledButton(
        key: const ValueKey('admin-promote-confirm'),
        onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
        child: Text(widget.l10n.adminPromoteAction),
      ),
    ],
  );
}
