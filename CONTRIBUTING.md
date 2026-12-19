# Contributing to Upshot

Thanks for your interest in contributing! This document covers the
practical bits: how to set up a dev environment, what the house rules
are, and how to get a change merged.

Start here for context:

- [README.md](README.md) — what the app does, tech stack, project layout
- [docs/DESIGN.md](docs/DESIGN.md) — requirements, data model,
  architecture decisions (and why they were made)
- [docs/ROADMAP.md](docs/ROADMAP.md) — the working list of open items

By participating in this project you agree to uphold its
[Code of Conduct](CODE_OF_CONDUCT.md).

## Asking questions, reporting bugs, proposing features

Everything goes through [GitHub issues](../../issues) — there are no
other channels to watch.

- **Bugs:** include the app version, platform (Android/iOS), and a
  minimal reproduction — the exact taps, round type, and what you
  expected vs. got. For recognition bugs on real photos, say so; we'll
  tell you how to share samples (never post photos of people in a
  public issue).
- **Features:** check the [roadmap](docs/ROADMAP.md) first — it may
  already be planned or deliberately rejected (the design doc records
  why). Open an issue and get a thumbs-up before investing in a large
  PR; small improvements can go straight to a PR.
- **Questions:** open an issue too, prefixed `question:`.

## Translations

The app ships thirteen locales; all but English still need a
native speaker's eye — the consent and enrollment wording
especially must read naturally and precisely before a locale sees
consented traffic. If you speak one (or want to add a locale), see
[#58](https://github.com/stefano81/archery-scorer/issues/58) —
the strings live in [lib/l10n/](lib/l10n/) `.arb` files, keyed by
locale with English as the template.

## Development setup

You need the [Flutter SDK](https://docs.flutter.dev/get-started/install);
Android Studio as well when running on a device or emulator.

```sh
git clone <repo-url> && cd upshot   # or your fork
flutter pub get                     # install dependencies
flutter test                        # run the suite (no device needed)
flutter run                         # run on a connected device or emulator
```

Enable the git hooks once per clone — they mirror the CI gates
(staged Dart files must be `dart format`-clean; staging `service/`
files runs the Worker's format and type checks), and the commit-msg
hook enforces the DCO sign-off:

```sh
git config core.hooksPath .githooks
```

Platform notes (macOS without full Xcode, `ninja` for Android builds,
physical-device setup) are in the
[README's Development section](README.md#development) — same caveats
apply to contributors.

### Collection Worker (optional)

Only needed when touching [service/worker/](service/worker/). Requires
Node.js; then, from `service/worker/`:

```sh
npm ci            # install dependencies
npm test          # vitest
npm run check     # tsc --noEmit
npm run format    # biome (format:check is what CI runs)
```

## House rules

**Commits.** [Conventional Commits](https://www.conventionalcommits.org):
`type(scope): summary`, types `feat` / `fix` / `docs` / `refactor` /
`test` / `build` / `chore`, scope = the layer touched (`app`, `ui`,
`domain`, `db`, `photos`, `recognition`, `service`, `worker`, `tool`,
`settings`, `stats`, `release`). Keep commits small and self-contained:
each one should build and pass tests on its own, so any single commit
can be read and reverted in isolation. Split work across several
commits rather than one big drop.

**Sign-off (DCO).** Every commit carries a `Signed-off-by:` trailer
matching your committer identity — `git commit -s` writes it for you.
It certifies you authored the change or otherwise have the right to
submit it under the project's license (the
[Developer Certificate of Origin](https://developercertificate.org/)).
The commit-msg hook enforces the trailer locally. Fixing a forgotten
sign-off is `git commit --amend -s` — or `git rebase --signoff <base>`
for a whole chain, `git merge --signoff` for merges.

**Code.**

- `dart format` everything; `flutter analyze` must be clean (CI
  enforces both, the hook enforces format at commit time).
- The domain layer ([lib/domain/](lib/domain/)) stays pure Dart — no
  Flutter imports; it unit-tests on the host VM. Keep it that way.
- Tests go next to the code they test, mirroring the `lib/` tree.
  Widget tests run on the host VM too — no device or emulator needed.
- If you change the drift schema, regenerate the database code and
  commit the result:
  ```sh
  dart run build_runner build --delete-conflicting-outputs
  ```
- New user-facing strings go in [lib/l10n/](lib/l10n/) `.arb` files
  (generated via `l10n.yaml`), not hardcoded.
- Secrets never go in the repo — CI injects them from GitHub's secret
  store, and the workflows fail loudly when one is missing.

**Docs.** The `docs/` tree is the reasoning log, not an afterthought:
behavior decisions land in [docs/DESIGN.md](docs/DESIGN.md) ("Decided"),
work tracking in [docs/ROADMAP.md](docs/ROADMAP.md), service state in
[docs/DATA_SERVICE.md](docs/DATA_SERVICE.md). A PR that changes behavior
without the matching doc update will be asked for it.

**Privacy.** Photos are consent-gated, EXIF-stripped, and
content-addressed by design; the app collects nothing by default.
Anything that weakens that posture — new permissions, telemetry,
network calls outside the opt-in collection service — needs an issue
discussion first, not just code.

## Pull requests

1. Branch from `main` (`feat/…`, `fix/…` — the name's yours).
2. Commit per the rules above; push to your fork or a branch here.
3. Open a PR against `main`. Describe *what* and *why* — the diff
   shows the how. Reference the issue it closes, if any.
4. CI must pass: app checks (format, analyze, test, Android debug
   build) on every PR, Worker checks when `service/` changes.
5. Expect review feedback; trivia may be fixed directly on your
   branch, larger points go back to you.

Keep PRs scoped — one concern per PR reviews faster and reverts
cleaner than a mega-diff.

## Licensing

By contributing, you agree your contributions are licensed under the
[GNU GPL v3](LICENSE), the same as the rest of this project — the
`Signed-off-by:` trailer is the per-commit certification of that
agreement (see "Sign-off (DCO)" above). If that's a problem for
something you want to contribute, raise it in an issue before
sending the PR.
