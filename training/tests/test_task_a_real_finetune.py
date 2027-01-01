"""Task A real-photo experiment: split and production-NMS helpers."""

from __future__ import annotations

from types import SimpleNamespace

import pytest
import torch

from experiments.task_a_real_finetune import (
    item_group,
    metrics_with_nms,
    nms_radius,
    source_group,
    split_sources,
    summarize_counts,
)


def test_source_group_collapses_derived_rectifications():
    assert source_group("photo-main") == "photo"
    assert source_group("photo-single") == "photo"
    assert source_group("photo-auto") == "photo"
    assert source_group("photo-rim") == "photo"
    assert source_group("photo-3spot") == "photo"
    assert source_group("photo-tri") == "photo"
    assert source_group("sheet-sheet") == "sheet"
    assert source_group("photo-baseleft") == "photo"
    assert source_group("photo-baseright") == "photo"
    assert source_group("photo-topleft") == "photo"
    assert source_group("photo-top") == "photo"
    assert source_group("photo-bottom") == "photo"
    assert source_group("photo-spot2") == "photo"
    assert source_group("photo-normal-spot0") == "photo"


def test_item_group_prefers_the_original_photo_hash():
    assert item_group({"source_id": "photo-top", "photo_sha256": "abc"}) == (
        "photo:abc"
    )
    assert item_group({"source_id": "photo-top"}) == "source:photo"


def test_source_split_keeps_physical_groups_disjoint():
    samples = []
    for kind, prefix in (("single", "s"), ("spot", "p")):
        for index in range(5):
            for suffix in ("-auto", "-rim"):
                samples.append(
                    (
                        {
                            "source_id": f"{prefix}{index}{suffix}",
                            "face_type": kind,
                        },
                        [],
                    )
                )
    splits = split_sources(SimpleNamespace(samples=samples), seed=7)
    grouped = {
        name: {source_group(source) for source in sources}
        for name, sources in splits.items()
    }
    assert set().union(*grouped.values()) == {
        source_group(item["source_id"]) for item, _ in samples
    }
    assert not grouped["train"] & grouped["val"]
    assert not grouped["train"] & grouped["test"]
    assert not grouped["val"] & grouped["test"]


def test_nms_radius_matches_the_app_hybrid_physical_tolerance():
    assert nms_radius("real-single") == 5 * 511 / 400
    assert nms_radius("real-spot") == 5 * 511 / 200
    assert nms_radius("3spot-vertical") == 5 * 511 / 200


def test_metrics_with_nms_removes_duplicate_peaks():
    collected = (
        [[(10.0, 10.0, 0.9), (11.0, 10.0, 0.8)]],
        [torch.tensor([[10.0, 10.0]])],
        ["3spot-vertical"],
    )
    metrics = metrics_with_nms(collected, 0.2)
    assert metrics["tp"] == 1
    assert metrics["fp"] == 0
    assert metrics["fn"] == 0
    assert metrics["f1"] == 1.0


def test_summarize_counts():
    metrics = summarize_counts(8, 2, 2)
    assert metrics["precision"] == pytest.approx(0.8)
    assert metrics["recall"] == pytest.approx(0.8)
    assert metrics["f1"] == pytest.approx(0.8)

def test_source_split_warns_when_unlisted_variants_straddle_partitions():
    # "-sideview" is not in the suffix list, so "p3-sideview" is its
    # own group; if it lands apart from "p3" the same physical photo
    # sits in two partitions and the split must say so.
    samples = [
        (
            {"source_id": f"p{index}{suffix}", "face_type": "single"},
            [],
        )
        for index in range(6)
        for suffix in ("", "-sideview")
    ]

    with pytest.warns(UserWarning, match="may be one physical photo"):
        split_sources(SimpleNamespace(samples=samples), seed=7)


def test_source_split_is_quiet_when_variants_share_a_group(recwarn):
    samples = [
        (
            {"source_id": f"p{index}{suffix}", "face_type": "single"},
            [],
        )
        for index in range(6)
        for suffix in ("-auto", "-rim")
    ]

    split_sources(SimpleNamespace(samples=samples), seed=7)

    assert not [w for w in recwarn if issubclass(w.category, UserWarning)]
