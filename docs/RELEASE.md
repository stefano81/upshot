# Release process

How a tagged commit becomes something an authorized person can
install. [release-on-tag.yml](../.github/workflows/release-on-tag.yml)
runs on every tag and does the whole job:

- the test suite runs first — a failure stops the release;
- an unsigned **iOS IPA** is attached to the tag's GitHub release
  (the sideloading channel: sign it with your own Apple ID via
  AltStore/Sideloadly, or with a development certificate, before
  installing).

There is no Play upload: the Android artifacts and the Play step
were retired on 2026-12-24. The keystore and Play Console setup
below remains for manual store uploads; CI no longer uses it.

The version name and build number come from the tag and the commit
graph ([tool/version.sh](../tool/version.sh)). With no argument the
selected ref is HEAD: the build name is the nearest tag (`v0.0.2` →
`0.0.2`, the `v` stripped for the stores) plus its distance to HEAD
— `0.0.2` on the tag itself, or `0.0.2+27` twenty-seven commits
later — and the build number is `git rev-list --count HEAD`. An
explicit tag names that release exactly, with the tag's own commit
count as its build number, so `tool/release.sh v0.0.2` builds the
same identity from any checkout. A release built on its tag therefore
reads `0.0.2+494` in About (name `0.0.2`, build `494`), while a
build twenty-seven commits later reads `0.0.2+27 (521)` — a
monotonic integer both stores accept as versionCode and
CFBundleVersion, already above the one-time manual console upload
(build number 1), so no offset is needed. pubspec.yaml's `version`
is stamped at release time by
[tool/set_version.sh](../tool/set_version.sh); CI builds override
it. The release guard rejects malformed tags (anything other than
`vX.Y.Z`) and fails when either the version name or build number
disagrees with the tag/commit graph. The About section in the
app's settings shows the same string, so
a tester's report names the exact build — and the run-record
envelope's `appVersion` (M2) will carry the same string from
[lib/app_info.dart](../lib/app_info.dart).

## One-time setup

This section is for **manual Play uploads** — CI's GitHub release
is iOS-only and needs none of it. The developer account already
exists; what's missing is the app, the key, and the wiring.

### 1. The upload keystore

    keytool -genkeypair -v \
      -keystore upshot-upload.jks \
      -alias upshot \
      -keyalg RSA -keysize 2048 -validity 10950

Thirty years of validity — Play requires upload keys to stay
valid for decades. Keep the file out of version control (`*.jks`
is gitignored) and backed up somewhere durable: losing it
eventually means a new upload key and a Play Console support
ticket. `tool/release.sh` defaults to `upshot-upload.jks` at the
repository root, but `UPSHOT_KEYSTORE_FILE` can point at a copy
outside the checkout. With Play App Signing (step 3) the app's
store identity survives even that.

### 2. GitHub secrets

The current iOS-only workflow needs one repository secret:

| secret | value |
| --- | --- |
| `UPSHOT_APP_TOKEN` | the Worker's `APP_TOKEN` — the collection service's bearer (#54), baked into release builds via `--dart-define` |

A tagged build without it fails the workflow on purpose (#54) — a
release that cannot talk to the service is worse than no release.

The Android signing and Play secrets belong to the retired upload
path and are only needed if that path is restored:

| secret | value |
| --- | --- |
| `UPSHOT_KEYSTORE_BASE64` | `base64 -i upshot-upload.jks \| tr -d '\n'` |
| `UPSHOT_KEYSTORE_PASSWORD` | the keystore password |
| `UPSHOT_KEY_ALIAS` | `upshot` |
| `UPSHOT_KEY_PASSWORD` | the key password |
| `PLAY_SERVICE_ACCOUNT_JSON` | the service-account key from step 4 |

### 3. The Play Console app

- **All apps → Create app**: "Upshot",
  `com.github.stefano81.upshot`. Fill in the store listing
  details it asks for (the app icon from `tool/app_icon`).
- **App content → Privacy policy**: Play asks for a URL even on
  the internal track — point it at
  [docs/PRIVACY.md](PRIVACY.md)'s GitHub page
  (`https://github.com/stefano81/upshot/blob/main/docs/PRIVACY.md`),
  after filling in the contact address in it.
- **App content → Data safety**: fill the form per
  [section 5](#5-the-data-safety-declaration-55) — the
  recognition-data program is collected data, declared optional.
- **The first AAB upload is manual, through the console** — the
  API cannot create the app, and the console is where the
  Play App Signing choice is made. Build it locally from the
  release tag:

      tool/release.sh vX.Y.Z

  The script reads `KEYSTORE_PASSWORD`, `KEY_PASSWORD`, and
  `APP_TOKEN` from the environment or the gitignored `.env`, and
  uses `upshot-upload.jks` at the repository root by default; set
  `UPSHOT_KEYSTORE_FILE` to use a keystore elsewhere. Upload the
  resulting AAB to the internal testing track.
- When Play asks about the app signing key, choose **"Export and
  upload a key from a Java keystore"** and export from the upload
  keystore. Play-installed and sideloaded builds then share a
  signature, so a tester can switch between the GitHub APK and
  the Play install without uninstalling. (Accepting Google's
  generated key instead is also fine — the two channels just
  won't share a signature.)
- **Internal testing → testers**: add the authorized emails (or a
  Google Group), share the opt-in link. Up to 100 testers, no
  review, no listing requirements beyond the basics.

### 4. The Play API service account

- Play Console → **Users and permissions → API access**: link the
  Cloud project, create a service account, and grant it the least
  privilege that can upload — release access to testing tracks.
- Download its JSON key and store it as the
  `PLAY_SERVICE_ACCOUNT_JSON` repo secret.

### 5. The Data Safety declaration (#55)

Play's **App content → Data safety** form, filled once — the
recognition-data program is real collection, so the app's answer
to the form's opening question is **yes**, and everything below
records how each answer is reached. The source of truth is
[PRIVACY.md](PRIVACY.md); this section is its transcription into
the form's shape, next to the keystore and listing entries so a
release-prep pass finds them together.

The form's top-level questions:

| Play asks | the answer |
| --- | --- |
| Collects or shares any required user data types? | **Yes** — collects; shares nothing |
| All collected user data encrypted in transit? | **Yes** — https only, plain http refused (#57) |
| Users can request that their data be deleted? | **Yes** — the signed delete in Settings wipes the device's contributions |

The declared types — all **collected, not shared, optional** (the
program is off by default behind its own consent screen), for the
purpose **App functionality** (improving the app's own recognition
engines — the closest mapping of PRIVACY.md's stated purpose; the
form has no "ML training" option):

| Play's data type | what it is here |
| --- | --- |
| Photos and videos | the 1024-px, EXIF-stripped artifact of a scored target face |
| App interactions | the recognition run records: proposed arrows, corrections, calibration, context |
| Device or other IDs | the fingerprint of a device-generated key — no account, email, or name |

Notes for whoever transcribes:

- **Ephemeral = no** for all three: contributed artifacts are
  stored (30-day quarantine / 90-day approved-corpus lifecycle
  for images; records kept while the program runs), not processed
  transiently. Photos of users who
  never opt in never leave the device, so they are not
  "collected" in Play's sense and are not declared.
- Cloudflare hosting is processing under instruction, not
  "sharing" — the form's definition excludes processors acting on
  the developer's behalf.
- The Android-OS backup of sessions, scores, and settings
  (PRIVACY.md, "How the data is handled") is Google's own
  processing at the operating-system level, not app collection —
  not declared.

## Every release

    tool/set_version.sh vX.Y.Z
    git commit -am "chore(release): vX.Y.Z"
    git tag vX.Y.Z
    git push origin main vX.Y.Z

The stamp must ride in the tagged commit — that is what makes the
build number the commit count at the tag — so commit, then tag,
and push both. CI tests, builds the unsigned iOS IPA, and attaches
it to the GitHub release. Nothing else to do — sign the IPA with
your own Apple ID (or a development certificate) before
installing. For a signed Android App Bundle built locally from the
same tag, run `tool/release.sh vX.Y.Z`.

## The collection Worker

The service half ([service/worker](../service/worker), specified
in [DATA_SERVICE.md](DATA_SERVICE.md)) releases to Cloudflare
rather than a store — same discipline, different channel. It
deploys on merge, not on tags: every push to main touching
`service/**` runs the test job and, green, continues into the
deploy job ([worker-ci.yml](../.github/workflows/worker-ci.yml))
— D1 migrations first, then `wrangler deploy`, then the R2
lifecycle re-assert and a health check, under the scoped
`CLOUDFLARE_API_TOKEN` secret on the `CloudFlare` environment
(superseding #38's tag-trigger plan). Landed 2026-12-21; the
first green deploys ran the same afternoon, and the run-record
schema's `layoutChecks` addition rode it on 2026-12-22. Local dev
and tests never touch the account (local D1/R2), so everything
below happens only when the cloud instance changes — the "Every
deploy" sequence is the manual equivalent of what CI now runs.

### One-time setup

1. **Account and D1** — `npx wrangler login` binds the CLI to
   the account. The database already exists and its id is
   checked into
   [wrangler.toml](../service/worker/wrangler.toml); a
   self-hoster instead runs `npx wrangler d1 create
   archery-scorer-collect` and pastes the printed id in its
   place — the Worker being in-repo is what makes that possible.
2. **The R2 bucket** — `npx wrangler r2 bucket create
   archery-scorer-collect`. Activating R2 asks for billing
   details even though club-scale usage bills $0; the budget
   fuse exists precisely to keep that promise.
3. **Secrets** — mint two bearer tokens on the operator's
   machine, `openssl rand -base64 32` each: `APP_TOKEN` (the
   coarse app gate) and `OPERATOR_TOKEN` (stats, first-admin
   bootstrap). Store each with `npx wrangler secret put <name>`,
   which prompts with hidden input — prefer that to echo or
   command-line flags, which leave the value in shell history.
   The values live only as wrangler secrets and in the
   operator's password manager: never in the repo, docs,
   issues, PRs, chat, or a QR (#52 puts the endpoint on the
   enrollment QR, never the token). Local `wrangler dev` reads
   throwaway values from `.dev.vars` (gitignored;
   `.dev.vars.example` shows the shape).

   **Rotating `APP_TOKEN` (#54).** The token is baked into
   release builds (the `UPSHOT_APP_TOKEN` repo secret feeds the
   same value to the workflow), so a rotation is a coordinated
   window, not a single `secret put`:

       # 1. Open the window: old builds keep passing.
       APP_TOKEN_PREVIOUS=$(old value)  npx wrangler secret put APP_TOKEN_PREVIOUS
       # 2. The new generation, on the Worker…
       npx wrangler secret put APP_TOKEN
       npx wrangler deploy
       # 3. …and in the release workflow's secret, then tag a release.
       #    (gh secret set UPSHOT_APP_TOKEN)

   The next rotation replaces `APP_TOKEN_PREVIOUS`, so at most
   two generations are ever valid. An urgent leak rotation skips
   step 1 entirely (the window would keep the leaked token
   alive); the quota fuses bound the damage meanwhile. Builds
   two generations behind surface "this app version is too old —
   update it" instead of a mystery 401.

### Every deploy

    npm run format:check && npm run check && npm test
    npx wrangler d1 migrations apply archery-scorer-collect --remote
    npx wrangler deploy
    npx wrangler r2 bucket lifecycle set archery-scorer-collect \
      --file lifecycle.json --force

- **Migrations before code**: `--remote` brings the account's
  D1 to the schema the new code expects, before that code goes
  live.
- **`deploy` does not apply the lifecycle rule** — rules live on
  the bucket, not the Worker. The last command asserts the
  checked-in desired state
  ([lifecycle.json](../service/worker/lifecycle.json):
  `quarantine/` expires at 30 days, `corpus/` and legacy `imgs/`
  at 90). `set` REPLACES every rule on the bucket, and these
  rules are ours — exactly the assert semantics wanted; the
  footgun a contract test pins is that `maxAge` is SECONDS, not
  days.
- **Smoke test**: `wrangler deploy` prints the URL
  (`https://archery-scorer-collect.<subdomain>.workers.dev` —
  TLS by default, the assumption #57's plain-http refusal
  makes); `curl` it at `/v1/health`, unauthenticated — it
  returns `{"version":"…"}`.
- **CI/CD credential scoping (#119)**: the release workflow keeps
  signing/app secrets on the build steps that need them, not the
  whole job; `contents: write` stays only where the GitHub release
  needs it, and checkout does not persist the GitHub token. The
  Worker/CI/training workflows run with `contents: read`. Enable
  required reviewers and main-only deployments on the `CloudFlare`
  environment, and scope its API token to the specific Worker, D1
  database, and bucket.
- **Logging and the kill switches**: observability is on —
  `npx wrangler tail` streams live logs. `npx wrangler secret
  put DISABLED` set to `true` (or `1`) disables everything but
  `/v1/health` without a redeploy; `npx wrangler secret delete
  DISABLED` re-arms. For an image-abuse incident, `npx wrangler
  secret put IMAGE_UPLOADS_DISABLED` set to `true` pauses only
  image PUTs (records, review, export, deletion, and health stay
  up); `npx wrangler secret delete IMAGE_UPLOADS_DISABLED`
  resumes them. The operator runbook is DATA_SERVICE.md "Corpus
  admission & incident response".

## Notes

- **iOS sideloading**: the release IPA is unsigned. Sign it with
  your own Apple ID (AltStore, Sideloadly) or a development
  certificate before installing; updates must be signed with the
  same identity.
- **Local Android release builds**: use `tool/release.sh [vX.Y.Z]`
  for a signed AAB. It derives the build name/number with
  `tool/version.sh`, reads `KEYSTORE_PASSWORD`, `KEY_PASSWORD`, and
  `APP_TOKEN` from the environment or the gitignored `.env`, and
  sets the four `UPSHOT_*` variables Gradle expects.
  `UPSHOT_KEYSTORE_FILE` defaults to `upshot-upload.jks` at the
  repository root; set it to use a keystore elsewhere. With no
  argument it builds the current source with HEAD's development
  identity (`0.0.2+27 (521)` in the example above); pass a tag to
  build with that release's identity instead. For direct
  `flutter build apk --release` or `flutter build appbundle
  --release` invocations, export those four variables yourself;
  without them Gradle falls back to debug signing so
  `flutter run --release` keeps working. To reproduce CI's version
  identity in a direct build, capture first, then source via stdin:

      version_env=$(tool/version.sh)
      source /dev/stdin <<<"$version_env"

  On a checkout between tags that is the `0.0.2+27 (521)` dev
  identity. Pass a tag (`tool/version.sh v0.0.2`) to select that
  release exactly — its own name and build number, independent of
  the checkout.
- **Play later**: CI no longer uploads to Play. If the Android
  channel resumes, the keystore and Play setup above is the path,
  and the upload step returns to the workflow then.
- **Upload screening (#121)**: blocked or uncertain photos are
  silently excluded from contribution; no user-facing notice or
  retake prompt is shown. The former #125 recovery-UI release gate
  is not planned — contributors should not be interrupted by false
  positives.
