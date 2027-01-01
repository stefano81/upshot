"""How far ahead is the Task A teacher on reviewed real faces?

The DINOv2-S + AnyUp + heatmap-head teacher is trained on synthetic
scenes only. This script runs it (and the student checkpoints) on the
reviewed real eval pack, scores every model with the same matching and
5 mm duplicate suppression as ``task_a_real_finetune.metrics_with_nms``
(12 px match radius, as in ``tool/hybrid_eval_test.dart``), and reports a
paired F1 difference against the final student with a 95% bootstrap
interval that resamples physical source groups.

Everything is local: the pretrained DINOv2 weights come from the
Hugging Face cache and the AnyUp weights from the torch hub cache;
network access is disabled.

Usage (from training/):
  uv run python -m experiments.task_a_teacher_headroom
"""

from __future__ import annotations

import argparse
import json
import os
from pathlib import Path

os.environ.setdefault("HF_HUB_OFFLINE", "1")
os.environ.setdefault("TRANSFORMERS_OFFLINE", "1")

import numpy as np  # noqa: E402
import torch  # noqa: E402

from data.synthetic import load_image  # noqa: E402
from experiments.task_a_comparison import (  # noqa: E402
    DEFAULT_ANYUP,
    FoundationExtractor,
    FoundationHeatmapNet,
    PCAProjector,
    decode_peaks,
)
from experiments.task_a_real_finetune import (  # noqa: E402
    THRESHOLDS,
    item_group,
    load_model,
    metrics_with_nms,
    subset_collected,
)
from tools.photo_disjoint import assert_disjoint  # noqa: E402

REPO = Path(__file__).resolve().parents[2]
BASES = REPO / "debug_out" / "annotation" / "bases"
PACK = REPO / "debug_out" / "annotation" / "eval-a4-photo-disjoint"
OUT = REPO / "debug_out" / "task-a-teacher-headroom"
MEDIUM = REPO / "debug_out" / "task-a-sota-medium"
PROJECTOR = (
    MEDIUM / "features" / "synthetic-scale-256-64-64" / "dino-anyup" / "projector.pt"
)
DISTILLED = REPO / "debug_out" / "task-a-distillation" / "distilled"
INCOMPLETE = "eval-013"
STUDENT_THRESHOLD = 0.25
TEACHER_FIXED_THRESHOLD = 0.3  # selected on synthetic validation
BOOTSTRAPS = 5000


def load_pack(pack: Path) -> list[dict]:
    manifest = json.loads((pack / "manifest.json").read_text())["items"]
    reviewed = json.loads((pack / "annotations.json").read_text())["items"]
    faces = []
    for item in manifest:
        annotation = reviewed.get(item["id"])
        if annotation is None or annotation.get("status") != "ok":
            continue
        faces.append(
            {
                "id": item["id"],
                "path": item["path"],
                "group": item_group(item),
                "holes": [(float(x), float(y)) for _, x, y in annotation["holes"]],
            }
        )
    return faces


def faces_tensor(face: dict) -> torch.Tensor:
    image = load_image(face["path"])
    if image.shape[-2:] != (512, 512):
        raise ValueError(f"{face['id']}: expected a 512x512 face")
    return image


@torch.no_grad()
def student_candidates(model, images) -> list[list[tuple[float, float, float]]]:
    model.eval()
    out = []
    for image in images:
        heat, offset = model(image.unsqueeze(0))
        out.append(decode_peaks(heat[0, 0], offset[0], threshold=0.05))
    return out


@torch.no_grad()
def teacher_candidates(head_path: Path, images):
    extractor = FoundationExtractor(DEFAULT_ANYUP)
    projector = PCAProjector.load(PROJECTOR)
    head = FoundationHeatmapNet()
    state = torch.load(head_path, map_location="cpu", weights_only=True)
    head.load_state_dict(state["model"] if "model" in state else state)
    head.eval()
    out = []
    for index, image in enumerate(images):
        raw = extractor.raw(image, "dino-anyup")
        features = projector.transform(raw).unsqueeze(0)
        heat, offset = head(features)
        out.append(decode_peaks(heat[0, 0], offset[0], threshold=0.05))
        print(
            f"  teacher {head_path.parent.name}: {index + 1}/{len(images)}", flush=True
        )
    return out


def per_face_counts(candidates, faces) -> np.ndarray:
    """(thresholds, faces, 3) array of tp/fp/fn."""
    truths = [torch.tensor(f["holes"], dtype=torch.float32) for f in faces]
    provenances = ["real-single"] * len(faces)
    collected = (candidates, truths, provenances)
    table = np.zeros((len(THRESHOLDS), len(faces), 3), dtype=np.int64)
    for ti, threshold in enumerate(THRESHOLDS):
        for fi in range(len(faces)):
            m = metrics_with_nms(subset_collected(collected, [fi]), threshold)
            table[ti, fi] = (m["tp"], m["fp"], m["fn"])
    return table


def prf(tp: float, fp: float, fn: float) -> tuple[float, float, float]:
    precision = tp / max(tp + fp, 1)
    recall = tp / max(tp + fn, 1)
    f1 = 2 * precision * recall / max(precision + recall, 1e-8)
    return precision, recall, f1


def summarize(table: np.ndarray, ti: int, mask: np.ndarray) -> dict:
    tp, fp, fn = (int(v) for v in table[ti][mask].sum(axis=0))
    precision, recall, f1 = prf(tp, fp, fn)
    return {
        "threshold": THRESHOLDS[ti],
        "tp": tp,
        "fp": fp,
        "fn": fn,
        "precision": precision,
        "recall": recall,
        "f1": f1,
    }


def best_threshold_index(table: np.ndarray, mask: np.ndarray) -> int:
    scored = [
        (
            prf(*(int(v) for v in table[ti][mask].sum(axis=0)))[2],
            ti,
        )
        for ti in range(len(THRESHOLDS))
    ]
    return max(scored)[1]


def group_sums(table: np.ndarray, ti: int, mask: np.ndarray, groups) -> np.ndarray:
    """(n_groups, 3) tp/fp/fn summed per source group."""
    names = sorted({g for g, keep in zip(groups, mask) if keep})
    sums = np.zeros((len(names), 3), dtype=np.int64)
    for fi, (g, keep) in enumerate(zip(groups, mask)):
        if keep:
            sums[names.index(g)] += table[ti, fi]
    return sums


def paired_bootstrap(a: np.ndarray, b: np.ndarray, seed: int) -> dict:
    """Resample source groups; F1(a) - F1(b) with a 95% percentile CI."""
    rng = np.random.default_rng(seed)
    n = len(a)
    diffs = np.empty(BOOTSTRAPS)
    f1_a = np.empty(BOOTSTRAPS)
    f1_b = np.empty(BOOTSTRAPS)
    for i in range(BOOTSTRAPS):
        pick = rng.integers(0, n, n)
        f1_a[i] = prf(*a[pick].sum(axis=0))[2]
        f1_b[i] = prf(*b[pick].sum(axis=0))[2]
    diffs = f1_a - f1_b
    point = prf(*a.sum(axis=0))[2] - prf(*b.sum(axis=0))[2]
    lo, hi = np.percentile(diffs, [2.5, 97.5])
    ci_a = np.percentile(f1_a, [2.5, 97.5])
    ci_b = np.percentile(f1_b, [2.5, 97.5])
    return {
        "diff": float(point),
        "ci95": [float(lo), float(hi)],
        "f1_a_ci95": [float(v) for v in ci_a],
        "f1_b_ci95": [float(v) for v in ci_b],
        "p_diff_le_0": float((diffs <= 0).mean()),
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pack", type=Path, default=PACK)
    parser.add_argument("--bases", type=Path, default=BASES)
    parser.add_argument(
        "--allow-shared-photos",
        action="store_true",
        help="score on a pack that shares original photos with the bases",
    )
    parser.add_argument("--out", type=Path, default=OUT)
    parser.add_argument("--threads", type=int, default=4)
    args = parser.parse_args()
    if not args.allow_shared_photos:
        assert_disjoint(args.bases / "manifest.json", args.pack / "manifest.json")
    torch.set_num_threads(args.threads)
    args.out.mkdir(parents=True, exist_ok=True)

    faces = load_pack(args.pack)
    groups = [f["group"] for f in faces]
    images = [faces_tensor(f) for f in faces]
    complete = np.array([f["id"] != INCOMPLETE for f in faces])
    everything = np.ones(len(faces), dtype=bool)
    print(f"{len(faces)} faces, {len(set(groups))} groups")

    cache = args.out / "candidates.json"
    cached = json.loads(cache.read_text()) if cache.exists() else {}

    def candidates_for(name: str, build):
        if name not in cached:
            cached[name] = [[list(p) for p in face] for face in build()]
            cache.write_text(json.dumps(cached))
        return [[tuple(p) for p in face] for face in cached[name]]

    models = {
        "student_final": lambda: student_candidates(
            load_model(REPO / "debug_out/task-a-final/model.pt", torch.device("cpu")),
            images,
        ),
        "student_start_best": lambda: student_candidates(
            load_model(DISTILLED / "seed-20261224/best.pt", torch.device("cpu")),
            images,
        ),
        "student_start_last": lambda: student_candidates(
            load_model(DISTILLED / "seed-20261224/last.pt", torch.device("cpu")),
            images,
        ),
    }
    for seed in (20261224, 20261225):
        head = MEDIUM / "dino-anyup" / f"seed-{seed}" / "best.pt"
        models[f"teacher_{seed}"] = lambda head=head: teacher_candidates(head, images)

    tables = {
        name: per_face_counts(candidates_for(name, build), faces)
        for name, build in models.items()
    }

    fixed_ti = {
        "student": THRESHOLDS.index(STUDENT_THRESHOLD),
        "teacher": THRESHOLDS.index(TEACHER_FIXED_THRESHOLD),
    }
    report: dict = {"thresholds": list(THRESHOLDS), "subsets": {}}
    for subset, mask in (
        (f"complete{int(complete.sum())}", complete),
        (f"all{len(faces)}", everything),
    ):
        n_groups = len({g for g, k in zip(groups, mask) if k})
        n_holes = sum(len(f["holes"]) for f, k in zip(faces, mask) if k)
        entry: dict = {
            "faces": int(mask.sum()),
            "groups": n_groups,
            "holes": n_holes,
            "sweeps": {},
            "fixed": {},
            "oracle": {},
            "paired_vs_student_final": {},
            "paired_vs_student_start": {},
        }
        for name, table in tables.items():
            entry["sweeps"][name] = [
                summarize(table, ti, mask) for ti in range(len(THRESHOLDS))
            ]
            role = "teacher" if name.startswith("teacher") else "student"
            entry["fixed"][name] = summarize(table, fixed_ti[role], mask)
            entry["oracle"][name] = summarize(
                table, best_threshold_index(table, mask), mask
            )
        final = tables["student_final"]
        start = tables["student_start_best"]
        for name in tables:
            if not name.startswith("teacher"):
                continue
            table = tables[name]
            for label, ti in (
                ("fixed", fixed_ti["teacher"]),
                ("oracle", best_threshold_index(table, mask)),
            ):
                a = group_sums(table, ti, mask, groups)
                for ref_name, ref_table, key in (
                    ("final", final, "paired_vs_student_final"),
                    ("start", start, "paired_vs_student_start"),
                ):
                    if label == "oracle":
                        ref_ti = best_threshold_index(ref_table, mask)
                    else:
                        ref_ti = fixed_ti["student"]
                    b = group_sums(ref_table, ref_ti, mask, groups)
                    entry[key][f"{name}/{label}"] = {
                        "teacher_threshold": THRESHOLDS[ti],
                        "student_threshold": THRESHOLDS[ref_ti],
                        **paired_bootstrap(a, b, seed=7),
                    }
        report["subsets"][subset] = entry

    (args.out / "results.json").write_text(json.dumps(report, indent=2) + "\n")
    for subset, entry in report["subsets"].items():
        print(f"== {subset}: {entry['faces']} faces, {entry['holes']} holes")
        for kind in ("fixed", "oracle"):
            for name, m in entry[kind].items():
                print(
                    f"{kind:6s} {name:20s} thr={m['threshold']:.2f} "
                    f"TP={m['tp']} FP={m['fp']} FN={m['fn']} "
                    f"P={m['precision']:.3f} R={m['recall']:.3f} F1={m['f1']:.3f}"
                )
        for key in ("paired_vs_student_final", "paired_vs_student_start"):
            for name, p in entry[key].items():
                print(
                    f"{key} {name}: dF1={p['diff']:+.3f} "
                    f"CI [{p['ci95'][0]:+.3f}, {p['ci95'][1]:+.3f}]"
                )


if __name__ == "__main__":
    main()
