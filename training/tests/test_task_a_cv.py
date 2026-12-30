"""Task A cross-validation harness: fold assignment and statistics."""

from __future__ import annotations

import torch

from experiments.task_a_cv import (
    SPARSE_MAX,
    STRATA,
    assign_folds,
    image_counts,
    summarize_stratum,
)


def _entries():
    entries = []
    for index, holes in enumerate((180, 120, 110, 30, 20, 12, 8, 7, 2)):
        entries.append((f"single{index}", "single", holes))
    for index, holes in enumerate((150, 110, 36, 29, 25, 21, 12, 11, 7, 1)):
        entries.append((f"spot{index}", "spot", holes))
    return entries


def test_assign_folds_covers_every_group_once_and_is_deterministic():
    entries = _entries()
    first = assign_folds(entries, k=5, seed=3)
    assert set(first) == {group for group, _, _ in entries}
    assert set(first.values()) == set(range(5))
    assert first == assign_folds(entries, k=5, seed=3)


def test_assign_folds_spreads_the_dense_faces():
    entries = _entries()
    folds = assign_folds(entries, k=5, seed=3)
    load = [0] * 5
    for group, _, holes in entries:
        load[folds[group]] += holes
    total = sum(holes for _, _, holes in entries)
    # No fold carries more than twice its fair share although three
    # faces alone hold a third of all holes.
    assert max(load) <= 2 * total / 5
    dense = [g for g, _, holes in entries if holes >= 110]
    assert len({folds[group] for group in dense}) >= 4


def test_image_counts_apply_the_duplicate_suppression():
    truth = torch.tensor([[100.0, 100.0], [300.0, 300.0], [-1.0, -1.0]])
    # Two detections one pixel apart collapse to one under the 5 mm
    # radius; the far prediction is a false positive.
    prediction = [
        (100.0, 100.0, 0.9),
        (101.0, 100.0, 0.8),
        (450.0, 50.0, 0.7),
    ]
    counts = image_counts(prediction, truth, "real-single", 0.25)
    assert counts == {"tp": 1, "fp": 1, "fn": 1}


def _row(group, kind, n_truth, tuned, baseline):
    return {
        "id": f"{group}-{n_truth}",
        "group": group,
        "kind": kind,
        "n_truth": n_truth,
        "tuned": dict(zip(("tp", "fp", "fn"), tuned, strict=True)),
        "baseline": dict(zip(("tp", "fp", "fn"), baseline, strict=True)),
    }


def test_strata_split_sparse_and_dense_at_the_declared_boundary():
    rows = [
        _row("a", "single", SPARSE_MAX, (1, 0, 0), (1, 0, 0)),
        _row("b", "spot", SPARSE_MAX + 1, (1, 0, 0), (1, 0, 0)),
    ]
    assert [STRATA["sparse"](r) for r in rows] == [True, False]
    assert [STRATA["dense"](r) for r in rows] == [False, True]
    assert [STRATA["single"](r) for r in rows] == [True, False]


def test_summary_reports_a_positive_paired_gain_with_an_interval():
    rows = [_row(f"g{i}", "single", 10, (8, 2, 2), (4, 6, 6)) for i in range(8)]
    summary = summarize_stratum(rows, n_boot=200, seed=1)
    assert summary["n_groups"] == 8
    assert summary["n_truth"] == 80
    assert summary["tuned"]["f1"]["value"] == 2 * 64 / (2 * 64 + 16 + 16)
    delta = summary["delta"]["f1"]
    assert delta["value"] > 0
    # Identical groups: every resample gives the same statistic.
    assert delta["ci95"][0] == delta["ci95"][1] == delta["value"]
    assert summary == summarize_stratum(rows, n_boot=200, seed=1)


def test_summary_interval_widens_when_groups_disagree():
    rows = [
        _row("good", "single", 10, (10, 0, 0), (5, 5, 5)),
        _row("bad", "single", 10, (2, 8, 8), (5, 5, 5)),
        _row("mid", "single", 10, (6, 4, 4), (5, 5, 5)),
    ]
    summary = summarize_stratum(rows, n_boot=300, seed=2)
    low, high = summary["delta"]["f1"]["ci95"]
    assert low < summary["delta"]["f1"]["value"] < high
