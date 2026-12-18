# Release process

How a tagged commit becomes something an authorized person can
install. [release-on-tag.yml](../.github/workflows/release-on-tag.yml)
runs on every tag and does the whole job:

- the test suite runs first — a failure stops the release;
- a release **APK**, signed with the upload keystore, is attached
  to the tag's GitHub release (the sideloading channel);
- a release **AAB**, same signing, is pushed to the Play Store's
  **internal testing** track (the authorized-tester channel:
  invite by email, no review, updates reach testers in minutes;
  production can be promoted from it later).

The version name comes from the tag (`v1.2.0` → `1.2.0`); the
build number is the workflow run + 100 (`1.2.0+104` = run 4). The
offset is deliberate: Play requires strictly increasing version
codes, the one-time manual console upload below occupies build
number 1, and GitHub would restart this counter at 1 if the
workflow file were ever renamed. The About section in the app's
settings shows the same `version+build` string, so a tester's
report names the exact build — and the run-record envelope's
`appVersion` (M2) will carry the same string from
[lib/app_info.dart](../lib/app_info.dart).

## One-time setup

The developer account already exists; what's missing is the app,
the key, and the wiring.

### 1. The upload keystore

    keytool -genkeypair -v \
      -keystore upshot-upload.jks \
      -alias upshot \
      -keyalg RSA -keysize 2048 -validity 10950

Thirty years of validity — Play requires upload keys to stay
valid for decades. Keep the file out of the repo and backed up
somewhere durable: losing it eventually means a new upload key and
a Play Console support ticket. With Play App Signing (step 3) the
app's store identity survives even that.

### 2. GitHub secrets

| secret | value |
| --- | --- |
| `UPSHOT_KEYSTORE_BASE64` | `base64 -i upshot-upload.jks \| tr -d '\n'` |
| `UPSHOT_KEYSTORE_PASSWORD` | the keystore password |
| `UPSHOT_KEY_ALIAS` | `upshot` |
| `UPSHOT_KEY_PASSWORD` | the key password |
| `PLAY_SERVICE_ACCOUNT_JSON` | the service-account key from step 4 |

Until the keystore secrets exist, tagged builds degrade to the
previous behavior: a debug-signed APK on the GitHub release and no
Play upload. The Play step is likewise skipped until
`PLAY_SERVICE_ACCOUNT_JSON` exists, so the two halves can be set
up independently.

### 3. The Play Console app

- **All apps → Create app**: "Upshot",
  `com.github.stefano81.upshot`. Fill in the store listing
  details it asks for (the app icon from `tool/app_icon`).
- **App content → Privacy policy**: Play asks for a URL even on
  the internal track — point it at
  [docs/PRIVACY.md](PRIVACY.md)'s GitHub page
  (`https://github.com/stefano81/archery-scorer/blob/main/docs/PRIVACY.md`),
  after filling in the contact address in it.
- **The first AAB upload is manual, through the console** — the
  API cannot create the app, and the console is where the
  Play App Signing choice is made. Build it locally:

      UPSHOT_KEYSTORE_FILE=$PWD/upshot-upload.jks \
      UPSHOT_KEYSTORE_PASSWORD=… UPSHOT_KEY_ALIAS=upshot \
      UPSHOT_KEY_PASSWORD=… \
      flutter build appbundle --release \
        --build-name=1.0.0 --build-number=1

  and upload it to the internal testing track.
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

## Every release

    git tag vX.Y.Z
    git push origin vX.Y.Z

CI tests, signs, publishes both channels, and stamps the run
number into the build number. Nothing else to do.

## Notes

- **Debug-signed installs can't upgrade in place**: GitHub APKs
  from before the keystore was set up are signed with the debug
  key, and Android refuses an update signed differently.
  Uninstall first — local history (sessions, photos) is wiped with
  it.
- **Local release builds** with real signing: export the four
  `UPSHOT_*` variables before `flutter build apk --release`
  (gradle reads them at configuration time; without them it falls
  back to debug signing so `flutter run --release` keeps working).
- **Production later**: promote internal-track releases in the
  console when ready; moving the workflow itself to the
  production track means review for every release and, on
  personal accounts, the 20-testers-for-14-days requirement
  first. Internal testing was chosen precisely to keep sharing
  with authorized people review-free.
