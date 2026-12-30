"""Dense-edge template registration for the Task B face homography.

Prototype, run from ``training/``::

    uv run python -m experiments.task_b_template_refine gt
    uv run python -m experiments.task_b_template_refine basin
    uv run python -m experiments.task_b_template_refine real
    uv run python -m experiments.task_b_template_refine overlay

Algorithm: given H0 (photo -> face, rim = 1), the template is the five
circles 0.2 .. 1.0 in face space. Each circle is sampled densely and
pushed into the (downscaled) photo through inv(H0) @ G, where G is an
8-DoF face-space correction. The evidence at a sample is the colour
distance between the Gaussian-blurred photo a little outside and a
little inside the projected circle along its projected normal (no
colour palette, no thresholds). LM minimises sum (1 - tanh(E / E_ref))^2
plus a weak prior on G, coarse to fine over three blur scales.
H = inv(inv(H0) @ G).
"""

from __future__ import annotations

import argparse
import json
import math
import statistics
import sys
import time
from pathlib import Path

import torch
import torch.nn.functional as F
from PIL import Image, ImageDraw

sys.path.insert(0, ".")
from common.calibration_geometry import _dlt, ring_points  # noqa: E402
from experiments.task_b_conic_vs_production import (  # noqa: E402
    disagreement,
    gt_error,
    rim_tap_error,
)

torch.set_num_threads(4)

REPO = Path(__file__).resolve().parents[2]
SRC = REPO / "debug_out" / "taskb-compare"
OUT = REPO / "debug_out" / "task-b-template-refine"
RADII = (0.2, 0.4, 0.6, 0.8, 1.0)
SIGMAS = (0.05, 0.025, 0.0125)  # blur, as a fraction of the face radius in px
POINTS = 128
MAX_SIDE = 640
PRIOR = 0.5  # weight of the correction prior (residual = PRIOR * theta)
EPS = 1e-3
DTYPE = torch.float64


# --------------------------------------------------------------- imaging


class Photo:
    """A downscaled photo plus the pixel -> work-frame scale."""

    def __init__(self, path: str) -> None:
        image = Image.open(path).convert("RGB")  # no EXIF transpose
        self.size = image.size
        self.scale = min(1.0, MAX_SIDE / max(image.size))
        work = (
            round(image.width * self.scale),
            round(image.height * self.scale),
        )
        self.scale_xy = (work[0] / image.width, work[1] / image.height)
        small = image.resize(work, Image.LANCZOS)
        data = torch.frombuffer(bytearray(small.tobytes()), dtype=torch.uint8)
        self.tensor = (
            data.reshape(work[1], work[0], 3).permute(2, 0, 1).to(DTYPE) / 255.0
        )[None]
        self.work = work
        self._blur: dict[float, torch.Tensor] = {}

    def to_work(self) -> torch.Tensor:
        """3x3 photo px -> work px (pixel-centre aware)."""
        sx, sy = self.scale_xy
        return torch.tensor(
            [
                [sx, 0.0, 0.5 * sx - 0.5],
                [0.0, sy, 0.5 * sy - 0.5],
                [0.0, 0.0, 1.0],
            ],
            dtype=DTYPE,
        )

    def blurred(self, sigma: float) -> torch.Tensor:
        key = round(sigma, 3)
        if key not in self._blur:
            radius = max(1, int(math.ceil(3 * sigma)))
            x = torch.arange(-radius, radius + 1, dtype=DTYPE)
            kernel = torch.exp(-(x**2) / (2 * sigma**2))
            kernel /= kernel.sum()
            img = self.tensor
            img = F.pad(img, (radius, radius, 0, 0), mode="replicate")
            img = F.conv2d(
                img, kernel.reshape(1, 1, 1, -1).repeat(3, 1, 1, 1), groups=3
            )
            img = F.pad(img, (0, 0, radius, radius), mode="replicate")
            img = F.conv2d(
                img, kernel.reshape(1, 1, -1, 1).repeat(3, 1, 1, 1), groups=3
            )
            self._blur[key] = img
        return self._blur[key]


def sample(image: torch.Tensor, xy: torch.Tensor) -> torch.Tensor:
    """Bilinear colour at (N, 2) work-pixel points -> (N, 3)."""
    h, w = image.shape[-2:]
    grid = torch.stack([2 * xy[:, 0] / (w - 1) - 1, 2 * xy[:, 1] / (h - 1) - 1], dim=1)
    out = F.grid_sample(
        image,
        grid[None, None],
        mode="bilinear",
        padding_mode="border",
        align_corners=True,
    )
    return out[0, :, 0, :].T


def apply(h: torch.Tensor, pts: torch.Tensor) -> torch.Tensor:
    hom = torch.cat([pts, torch.ones(len(pts), 1, dtype=DTYPE)], 1) @ h.T
    return hom[:, :2] / hom[:, 2:3]


# ------------------------------------------------------------- the model


def correction(theta: torch.Tensor) -> torch.Tensor:
    g = torch.eye(3, dtype=DTYPE)
    flat = torch.cat([theta, torch.zeros(1, dtype=DTYPE)])
    return g + flat.reshape(3, 3)


def template_points() -> tuple[torch.Tensor, torch.Tensor, torch.Tensor]:
    """Face points of every ring, the same points nudged along the
    angle (for the tangent), and the ring index of each."""
    pts, nudged, index = [], [], []
    step = 2 * math.pi / POINTS
    for i, radius in enumerate(RADII):
        pts.append(ring_points(radius, POINTS, phase=0.11))
        nudged.append(ring_points(radius, POINTS, phase=0.11 + 0.02 * step))
        index.append(torch.full((POINTS,), i))
    return torch.cat(pts), torch.cat(nudged), torch.cat(index)


TEMPLATE = template_points()


def evidence(
    image: torch.Tensor, face_to_work: torch.Tensor, sigma: float
) -> torch.Tensor:
    """Colour distance across each projected ring sample, (N,)."""
    pts, nudged, _ = TEMPLATE
    p = apply(face_to_work, pts)
    tangent = apply(face_to_work, nudged) - p
    normal = torch.stack([-tangent[:, 1], tangent[:, 0]], dim=1)
    normal = normal / normal.norm(dim=1, keepdim=True).clamp_min(1e-9)
    delta = 1.5 * sigma
    a = sample(image, p + delta * normal)
    b = sample(image, p - delta * normal)
    return (a - b).norm(dim=1)


def face_radius_px(face_to_work: torch.Tensor) -> float:
    rim = apply(face_to_work, ring_points(1.0, 32))
    centre = apply(face_to_work, torch.zeros(1, 2, dtype=DTYPE))
    return float((rim - centre).norm(dim=1).mean())


def valid(face_to_work: torch.Tensor) -> bool:
    pts = ring_points(1.3, 48)
    w = torch.cat([pts, torch.ones(48, 1, dtype=DTYPE)], 1) @ face_to_work[2]
    return bool(w.min() > 0.2 * abs(float(face_to_work[2, 2])) and w.max() > 0)


def refine(
    photo: Photo, h0: torch.Tensor, iterations: int = 25
) -> tuple[torch.Tensor, dict]:
    """Refine H0 (photo -> face). Returns (H, info)."""
    to_work = photo.to_work()
    f0 = to_work @ torch.linalg.inv(h0)  # face -> work
    if not valid(f0):
        return h0, {"skipped": "invalid H0"}
    r_px = face_radius_px(f0)
    theta = torch.zeros(8, dtype=DTYPE)
    trace = []
    for fraction in SIGMAS:
        sigma = max(1.0, fraction * r_px)
        image = photo.blurred(sigma)
        # reference edge strength: upper percentile over the initial rings
        e0 = evidence(image, f0 @ correction(theta), sigma)
        ref = float(torch.quantile(e0, 0.9).clamp_min(0.04))

        def residuals(
            t: torch.Tensor, image=image, sigma=sigma, ref=ref
        ) -> torch.Tensor:
            e = evidence(image, f0 @ correction(t), sigma)
            r = (1.0 - torch.tanh(e / ref)) / math.sqrt(len(e))
            return torch.cat([r, PRIOR * t / math.sqrt(8)])

        lam = 1e-2
        cost = float(residuals(theta).square().sum())
        for _ in range(iterations):
            base = residuals(theta)
            jac = torch.zeros(len(base), 8, dtype=DTYPE)
            for k in range(8):
                step = torch.zeros(8, dtype=DTYPE)
                step[k] = EPS
                jac[:, k] = (residuals(theta + step) - residuals(theta - step)) / (
                    2 * EPS
                )
            grad = jac.T @ base
            hess = jac.T @ jac
            improved = False
            for _try in range(6):
                damped = hess + lam * torch.diag(torch.diag(hess).clamp_min(1e-6))
                delta = -torch.linalg.solve(damped, grad)
                cand = theta + delta
                f = f0 @ correction(cand)
                if valid(f):
                    new_cost = float(residuals(cand).square().sum())
                    if new_cost < cost:
                        theta, cost, improved = cand, new_cost, True
                        lam = max(lam / 3, 1e-6)
                        break
                lam *= 5
            if not improved or float(delta.norm()) < 1e-5:
                break
        trace.append({"sigma_frac": fraction, "cost": cost, "ref": ref})
    f_final = f0 @ correction(theta)
    h = torch.linalg.inv(torch.linalg.inv(to_work) @ f_final)
    h = h / h[2, 2]
    return h, {"theta": theta.tolist(), "trace": trace}


# ----------------------------------------------------------- perturbation


def boost(direction: float, eta: float) -> torch.Tensor:
    """A homography preserving the unit circle (rim exact, interior moved)."""
    ux, uy = math.cos(direction), math.sin(direction)
    c, s = math.cosh(eta) - 1.0, math.sinh(eta)
    return torch.tensor(
        [
            [1 + c * ux * ux, c * ux * uy, s * ux],
            [c * ux * uy, 1 + c * uy * uy, s * uy],
            [s * ux, s * uy, 1 + c],
        ],
        dtype=DTYPE,
    )


def general(seed_vec: torch.Tensor, amount: float) -> torch.Tensor:
    src = ring_points(0.8, 4)
    return _dlt(src, src + amount * seed_vec.reshape(4, 2))


def perturb_to(
    truth: list, kind: str, magnitude: float, gen: torch.Generator
) -> torch.Tensor:
    """H = C @ truth with gt_error(H) == magnitude."""
    h_true = torch.tensor(truth, dtype=DTYPE)
    if kind == "boost":
        direction = float(torch.rand(1, generator=gen)) * 2 * math.pi

        def make(a: float) -> torch.Tensor:
            return boost(direction, a)

    else:
        vec = torch.randn(8, dtype=DTYPE, generator=gen)
        vec = vec / vec.norm()

        def make(a: float) -> torch.Tensor:
            return general(vec, a)

    lo, hi = 0.0, 0.8
    for _ in range(40):
        mid = (lo + hi) / 2
        if gt_error(truth, make(mid) @ h_true) < magnitude:
            lo = mid
        else:
            hi = mid
    h = make((lo + hi) / 2) @ h_true
    return h / h[2, 2]


# ---------------------------------------------------------------- data


def load_data() -> tuple[list[dict], dict, dict]:
    jobs = json.loads((SRC / "jobs.json").read_text())
    production = {
        r["id"]: r for r in json.loads((SRC / "production.json").read_text())["rows"]
    }
    conic = json.loads((SRC / "conic.json").read_text())
    return jobs, production, conic


def mat(entry) -> torch.Tensor | None:
    if not entry or not entry.get("matrix"):
        return None
    h = torch.tensor(entry["matrix"], dtype=DTYPE).reshape(3, 3)
    return h / h[2, 2]


def candidates(prod: dict) -> dict[str, torch.Tensor]:
    out = {}
    for c in prod.get("candidates", []):
        h = mat(c)
        if h is not None:
            out[c["stage"]] = h
    return out


# -------------------------------------------------------------- commands


def run_gt() -> None:
    jobs, production, conic = load_data()
    rows = []
    for job in jobs:
        if "photo_to_spot" not in job:
            continue
        prod = production[job["id"]]
        photo = Photo(job["path"])
        truth = job["photo_to_spot"]
        row: dict = {"id": job["id"], "set": job["set"], "starts": {}}
        sources = dict(candidates(prod))
        winner = mat(prod.get("winner"))
        if winner is not None:
            sources["winner"] = winner
        c = mat(conic.get(job["id"]))
        if c is not None:
            sources["conic"] = c
        for name, h0 in sources.items():
            t0 = time.time()
            h1, info = refine(photo, h0)
            row["starts"][name] = {
                "before": gt_error(truth, h0),
                "after": gt_error(truth, h1),
                "cost": info["trace"][-1]["cost"],
                "secs": round(time.time() - t0, 2),
            }
        row["winner_stage"] = prod["winner"]["stage"] if prod.get("winner") else None
        rows.append(row)
        w = row["starts"].get("winner")
        print(job["id"], row["winner_stage"], w, flush=True)
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "gt.json").write_text(json.dumps(rows, indent=1))


def run_basin() -> None:
    jobs, _, _ = load_data()
    gen = torch.Generator().manual_seed(7)
    rows = []
    for job in jobs:
        if "photo_to_spot" not in job:
            continue
        photo = Photo(job["path"])
        for kind in ("boost", "general"):
            for magnitude in (0.05, 0.10, 0.15):
                for _ in range(3):
                    h0 = perturb_to(job["photo_to_spot"], kind, magnitude, gen)
                    h1, _info = refine(photo, h0)
                    rows.append(
                        {
                            "id": job["id"],
                            "kind": kind,
                            "magnitude": magnitude,
                            "before": gt_error(job["photo_to_spot"], h0),
                            "after": gt_error(job["photo_to_spot"], h1),
                        }
                    )
        print(job["id"], flush=True)
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "basin.json").write_text(json.dumps(rows, indent=1))
    for kind in ("boost", "general"):
        for magnitude in (0.05, 0.10, 0.15):
            sel = [r for r in rows if r["kind"] == kind and r["magnitude"] == magnitude]
            ok = sum(r["after"] < 0.01 for r in sel)
            med = statistics.median(r["after"] for r in sel)
            print(
                kind,
                magnitude,
                f"recover<0.01: {ok}/{len(sel)}",
                f"median after {med:.4f}",
            )


def run_real() -> None:
    jobs, production, conic = load_data()
    rows = []
    for job in jobs:
        if job["set"] not in ("fita", "fita-tilted", "taps"):
            continue
        prod = production[job["id"]]
        if "error" in prod:
            continue
        cands = candidates(prod)
        con = conic.get(job["id"])
        conic_h = mat(con) if con and con["status"] == "accept" else None
        photo = Photo(job["path"])
        row: dict = {"id": job["id"], "set": job["set"], "stages": {}}
        refined: dict[str, torch.Tensor] = {}
        for name, h0 in cands.items():
            h1, info = refine(photo, h0)
            refined[name] = h1
            entry = {
                "matrix_after": h1.reshape(-1).tolist(),
                "cost": info["trace"][-1]["cost"],
            }
            if conic_h is not None:
                entry["conic_before"] = disagreement(h0, conic_h)
                entry["conic_after"] = disagreement(h1, conic_h)
            if "rim_taps" in job:
                entry["tap_before"] = rim_tap_error(job["rim_taps"], h0)
                entry["tap_after"] = rim_tap_error(job["rim_taps"], h1)
            entry["move"] = disagreement(h0, h1)
            row["stages"][name] = entry
        names = sorted(cands)
        if len(names) >= 2:
            a, b = names[0], names[1]
            row["pair"] = [a, b]
            row["pair_before"] = disagreement(cands[a], cands[b])
            row["pair_after"] = disagreement(refined[a], refined[b])
        rows.append(row)
        print(job["id"], row.get("pair_before"), row.get("pair_after"), flush=True)
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "real.json").write_text(json.dumps(rows, indent=1))


def _draw(
    photo_path: str, hs: list[tuple[torch.Tensor, str]], cap: int = 640
) -> Image.Image:
    image = Image.open(photo_path).convert("RGB")
    scale = min(1.0, cap / max(image.size))
    image = image.resize(
        (round(image.width * scale), round(image.height * scale)), Image.LANCZOS
    )
    draw = ImageDraw.Draw(image)
    for h, colour in hs:
        face_to_photo = torch.linalg.inv(h)
        for radius in RADII:
            pts = apply(face_to_photo, ring_points(radius, 180)) * scale
            coords = [tuple(p) for p in pts.tolist()]
            draw.line(coords + [coords[0]], fill=colour, width=2)
    return image


def run_overlay() -> None:
    jobs, production, _ = load_data()
    paths = {j["id"]: j["path"] for j in jobs}
    rows = json.loads((OUT / "real.json").read_text())
    scored = [r for r in rows if "pair_before" in r]
    converged = [r for r in scored if r["pair_after"] < 0.05]
    converged.sort(key=lambda r: -r["pair_before"])
    worse = [r for r in scored if r["pair_after"] > 1.2 * r["pair_before"]]
    worse.sort(key=lambda r: -r["pair_after"])
    stuck = [
        r
        for r in scored
        if 0.1 < r["pair_after"] < 0.5 and r["pair_after"] <= r["pair_before"]
    ]
    picks = converged[:4] + worse[:3] + stuck[:3]
    (OUT / "overlays").mkdir(parents=True, exist_ok=True)
    for r in picks:
        a, b = r["pair"]
        cands = candidates(production[r["id"]])
        after = {
            n: torch.tensor(r["stages"][n]["matrix_after"], dtype=DTYPE).reshape(3, 3)
            for n in (a, b)
        }
        left = _draw(paths[r["id"]], [(cands[a], "red"), (cands[b], "orange")])
        right = _draw(paths[r["id"]], [(after[a], "lime"), (after[b], "cyan")])
        canvas = Image.new("RGB", (left.width * 2, left.height))
        canvas.paste(left, (0, 0))
        canvas.paste(right, (left.width, 0))
        stem = r["id"].replace("/", "_")
        canvas.save(OUT / "overlays" / f"{stem}.jpg", quality=85)
        print(
            stem,
            a,
            b,
            round(r["pair_before"], 3),
            round(r["pair_after"], 3),
            "conic" if any("conic_before" in e for e in r["stages"].values()) else "",
        )


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("command", choices=["gt", "basin", "real", "overlay"])
    args = parser.parse_args()
    {"gt": run_gt, "basin": run_basin, "real": run_real, "overlay": run_overlay}[
        args.command
    ]()


if __name__ == "__main__":
    main()
