# Upshot — privacy policy

Effective date: 2026-12-26.

Upshot is a personal archery scoring and training app, developed by
Stefano Braghin (the data controller for everything below). It is
open source: [github.com/stefano81/upshot](https://github.com/stefano81/upshot).

**How to reach the developer.** General questions: the
[repository's issue tracker](https://github.com/stefano81/upshot/issues)
(public — a GitHub account is needed, and GitHub processes what you
post under its own terms). Data requests (deletion, access,
anything privacy-related): **527806+stefano81@users.noreply.github.com** —
a private email route that reaches the developer without exposing a
personal address.

## In short

Everything you shoot and score stays **on your device**. Upshot
contains no analytics, no advertising, no trackers, and no crash
reporters. Exactly one feature can send data off the device — the
optional recognition-data program — and it is **off by default**,
behind its own consent screen. If you never switch it on, nothing
about you or your shooting leaves your phone. (Your device's own
Android backup may include your sessions, scores and settings —
never your photos; see "How the data is handled".)

## What stays on your device

- Your sessions, scores, and statistics.
- Your equipment details and app settings.
- Your photos of target faces — in memory while you use them, and
  written to your device's storage only if you volunteered to
  share them (see the program below) or turned on the developer
  photo-persistence switch. Without either, a photo is gone when
  the app closes. (Camera and photo access is used to take and
  score those photos — for nothing else.)
- If you opt in to the program below: a small record of each
  recognition run (what the engine proposed and what you
  corrected) and its photo, kept on your device as the pending
  upload batch. Each photo is deleted once everything it can
  contribute has been uploaded; revoking consent removes the
  pending records immediately and the photo once the current end
  no longer uses it.

Uninstalling removes the app's local data. Android backup may
restore sessions, scores, and settings on reinstall; photos and
the recognition program's key are excluded from that backup.

## The recognition-data program (optional, off by default)

If — and only if — you explicitly opt in, Upshot can contribute
recognition runs to improve arrow detection. The consent screen
names the full purpose before anything is sent: training and
evaluating the recognition engines. Contributed images and records
are not published or redistributed as a dataset.

A contributed run consists of:

- **Recognition data**: the arrow positions the engine proposed,
  your corrections (accepted / moved / dismissed), and the target
  calibration you used.
- **Context**: target face, discipline, distance, arrows per end,
  and a fingerprint (hash) of the photo — not the photo itself.
- **An image artifact**: a 1024-pixel re-encode of the photo,
  reduced from the original. Location and camera metadata (EXIF,
  GPS) are removed when the artifact is created, and stripped again
  on the server before storage.
- **A device identifier**: the fingerprint of a key generated on
  your device for this program. There is no account, no email
  address, and no name attached to it.

Before anything is sent, the app checks the exact 1024-pixel
artifact on your device for a target and for people. A blocked or
uncertain check does not upload. This analysis runs on the phone;
the image is not sent to a cloud analysis service.

Your device's app version and the recognition engine version are
sent along, so records can be interpreted correctly.

## How the data is handled

- The service storing contributions runs on Cloudflare and is
  operated solely by the developer. Processing of the corpus
  (training, evaluation) happens on the developer's own machines —
  your photos are never sent to a third-party training or
  inference service.
- Contributions travel over an encrypted connection: the app
  connects to the service over https only — plain unencrypted
  http is refused, except for development endpoints on your own
  machine.
- No raw IP addresses are stored; the service keeps only day-scoped
  HMAC pseudonyms, keyed by the operator secret, for abuse limiting.
- Your device's own Android backup may include your sessions,
  scores, and settings — it is encrypted by Android and stored by
  Google as part of the operating system's backup, the same as
  for every app. Your photos and the recognition program's
  cryptographic key are excluded from that backup. A direct
  device-to-device transfer (Android 12+) carries everything,
  photos included — you moving your own data between your own
  devices.
- Contributed images and recognition records are not published
  or redistributed as a dataset. Training and evaluation happen
  on the developer's own machines; the service is operator-
  controlled.

## Retention and deletion

- Raw image artifacts are kept for up to 30 days while awaiting
  operator review, then deleted automatically (a storage lifecycle
  rule). Approved corpus artifacts are kept for up to 90 days. The
  small recognition records are kept while the program runs,
  because their value is in the long tail of corrections.
- You can have everything your device contributed deleted at any
  time: the delete button in the recognition-data section of
  Settings sends a signed delete request that wipes the device's
  contributions from the service in one operation (the private
  email address above reaches the developer for anything else).
  Deletion is permanent
  — rejoining later uses a new service identity.
- Data on your device is yours: uninstalling removes it entirely.

## Third parties

- **Cloudflare** hosts the collection service (as a processor,
  only under the developer's instructions). Contributions are
  processed in Cloudflare's network — which locations handle them
  depends on the plan the account uses, so no specific country is
  promised here. Cloudflare's own commitments cover the rest of
  that chain: its [customer Data Processing Addendum](https://www.cloudflare.com/cloudflare-customer-dpa/)
  (security measures, breach notification, cross-border transfer
  mechanisms) and the [subprocessor list](https://www.cloudflare.com/gdpr/subprocessors/)
  it maintains for its own suppliers.
- **Google** stores your device's Android backup (see above) —
  which for this app means your sessions, scores, and settings.
- **GitHub** hosts the source code and this policy.

No one else receives your data. Upshot does not sell or share it,
and contains no advertising or tracking SDKs.

## Your rights

Depending on where you live, you have rights over your personal
data — access, a copy, correction, erasure, restriction, and
objection (GDPR arts. 15–21), plus the right to lodge a complaint
with a supervisory authority. Because contributions are keyed to a
device-generated identifier, most of these are satisfiable directly
by deletion (above). For anything else, write to the private email
address above; requests are answered by the developer personally —
please don't use the public issue tracker for them.

## Children

Upshot is a scoring tool for archers, not a service directed at
children, and the contributed photos are of target faces. Clubs
running an enrollment for the recognition-data program should
bring a parent or guardian into the loop *before* a junior's
device contributes — not only rely on deletion afterwards. If you
believe a minor's data was contributed without appropriate
consent, write to the private email address above and it will be
deleted.

## Changes to this policy

This policy lives in the repository
([docs/PRIVACY.md](https://github.com/stefano81/upshot/blob/main/docs/PRIVACY.md));
every change is tracked in its git history. Material changes to how
data is handled are also shown in the app before they take effect.
