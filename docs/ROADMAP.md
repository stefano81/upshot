# Roadmap

The narrative of what is next and why. The board of open work
lives in [the issues](https://github.com/stefano81/upshot/issues);
the `track/*` labels name the workstreams:

| label | workstream |
| --- | --- |
| `track/flywheel` | the data flywheel — corpus, uploads, labeling, publication (the active track) |
| `track/photo-quality` | recognition and calibration quality on real photos |
| `track/scoring-ux` | the scoring experience — failure recovery, overlays, calibration pointers, session flow |
| `track/convergence` | seasonal and convergence work — field faces, round features, continuity, platforms |
| `track/remote` | the remote fallback (Phase 4) — photo backup, remote recognition |

When an item lands, its issue closes with the evidence; the
reasoning lives in the issue, the commits, and the design docs —
nothing is duplicated here. Design context:
[DESIGN.md](DESIGN.md), the data service in
[DATA_SERVICE.md](DATA_SERVICE.md), the training contingency in
[TRAINING.md](TRAINING.md), the release process in
[RELEASE.md](RELEASE.md).

## What orders the work

Ranked 2026-12-18; re-ordered 2026-12-22. The correctness track is
all landed, the upload path is shipped, and the service is
deployed — so the flywheel's weak links have moved: **the app must
be worth using** (adoption: the `track/scoring-ux` batch, plus the
release itself — people cannot contribute from an app they abandon
or cannot install), and **the backend must return the collected
data** (#108, the export — without it, contributions accumulate
unusable). The corpus-dependent work (task B's cold start, #65)
waits on those two legs, not the other way around; photo quality
beyond them is paced by photo availability, convergence items by
season.

Deliberately unfiled as issues: the train → eval half of M4, the
LearnedLocalEngine → M5 chain (the export half is #108),
`RemoteRecognitionEngine`, face-type detection, and the store
listing — trigger-gated contingencies whose designs live in
TRAINING.md and DATA_SERVICE.md, not scheduled work. Also parked,
on request (2026-12-21, with #78 phase 3): the impact-patterns
centroid-drift sparkline — a per-session group-center line under
the aggregate faces; build it if someone asks, not before.

## Open decisions

- **#28 cross-session face continuity** — hole tracking resets
  per session; spanning sessions needs physical-face identity,
  plugging into the new-paper seam.
- **Sync backend design** — the schema is already sync-friendly;
  #31 rides the Worker.
- Service open decisions (consent wording, dataset license, image
  retention, self-hosted endpoints, labeling tooling) live in
  DATA_SERVICE.md; training open questions in TRAINING.md.
