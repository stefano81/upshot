"""The two-conic bootstrap over a mix of real photos, with vetting
overlays (#180's Decision-3 pipeline, first field run).

Ring evidence: radial color-transition scans — the WA zone
palette's adjacent color pairs ARE the printed rings (G→R at 0.2,
R→B at 0.4, B→K at 0.6, K→W at 0.8 of the face radius), so each
transition found along a ray is a point on a known ring. The two
rings with the best robust fits feed conic_pair_rectify; the
Decision-3 gates follow (incidence residual p95 and even/odd-angle
refit stability, with the app's looser 0.03/0.04 limits once at least
three rings contribute points; layout boundary displacement). Pack
photos carry recorded ground truth, so
those rows are scored against it; the FITA collection is
gate-only (no truth exists yet).

Outputs: a results table, and vetting overlays (ring points
color-coded by ring, the estimate's rim ellipse, and the rectified
face with expected boundaries) for the user's eyeballs — the
numbers are the harness's, the alignment verdict is the user's.

Usage (from training/): uv run python tools/bootstrap_vet.py
"""

import json
import math
import sys
from pathlib import Path

import numpy as np
import torch
from PIL import Image, ImageDraw

sys.path.insert(0, ".")
from common.calibration_geometry import (
    cardinal_from_points,
    conic_distance,
    conic_pair_rectify,
    fit_conic_robust,
    fit_incidence,
    geometric_incidence_residuals,
    ring_radial_error,
    zone_area_change,
)

# The WA zone palette (wa_ink's public values) and the printed
# boundary each adjacent pair marks, in face-radius units.
PALETTE = {
    "G": (255, 214, 10),
    "R": (227, 28, 35),
    "B": (0, 158, 224),
    "K": (24, 24, 24),
    "W": (248, 248, 242),
}
ORDER = ["G", "R", "B", "K", "W"]
BOUNDARY = {("G", "R"): 0.2, ("R", "B"): 0.4, ("B", "K"): 0.6, ("K", "W"): 0.8}
TOL = 80.0

# Mirror lib/recognition/conic_bootstrap.dart. Fits supported by at
# least three contributing rings get the doubled incidence/stability
# limits; thinner fits keep the original vetted limits.
WELL_SUPPORTED_RINGS = 3
MAX_INCIDENCE_P95 = 0.03
MAX_STABILITY = 0.04
MAX_INCIDENCE_P95_THIN = 0.015
MAX_STABILITY_THIN = 0.02
MAX_LAYOUT_MEDIAN = 0.015
MAX_INNER_P95 = 0.03


def conic_gate_limits(n_rings: int) -> tuple[float, float]:
    """The app's ``(inc_p95, stability)`` limits for ``n_rings``."""
    if n_rings >= WELL_SUPPORTED_RINGS:
        return MAX_INCIDENCE_P95, MAX_STABILITY
    return MAX_INCIDENCE_P95_THIN, MAX_STABILITY_THIN
_pal = np.array([PALETTE[k] for k in ORDER], dtype=np.float32)

REPO = Path(__file__).resolve().parents[2]


def classify(rgb):
    d = np.sqrt(((_pal - rgb) ** 2).sum(axis=-1))
    i = int(d.argmin())
    return ORDER[i] if d[i] <= TOL else None


def ink_center(arr):
    d = np.minimum.reduce(
        [((arr - np.array(PALETTE[k], dtype=np.float32)) ** 2).sum(axis=2) for k in "GRB"]
    )
    mask = d <= TOL * TOL
    if mask.sum() < 100:
        return None
    ys, xs = np.nonzero(mask)
    return float(xs.mean()), float(ys.mean())


def ring_points(arr, center, n_rays=48):
    """Transition points per printed ring, from radial scans."""
    h, w, _ = arr.shape
    cx, cy = center
    rings = {k: [] for k in BOUNDARY}
    for i in range(n_rays):
        ang = 2 * math.pi * i / n_rays
        dx, dy = math.cos(ang), math.sin(ang)
        samples = []
        for r in range(6, int(math.hypot(w, h))):
            x, y = cx + r * dx, cy + r * dy
            if x < 0 or y < 0 or x >= w or y >= h:
                break
            samples.append((r, classify(arr[int(y), int(x)])))
        j = 0
        while j < len(samples) - 3:
            r0, c0 = samples[j]
            if c0 is None:
                j += 1
                continue
            k = j + 1
            while k < len(samples) and samples[k][1] is None:
                k += 1
            if k >= len(samples) - 3:
                break
            r1, c1 = samples[k]
            if (c0, c1) in BOUNDARY:
                ok, m, held = True, k, 0
                while m < len(samples) and held < 3:
                    if samples[m][1] == c1:
                        held += 1
                    elif samples[m][1] is not None:
                        ok = False
                        break
                    m += 1
                if ok:
                    rt = (r0 + r1) / 2
                    rings[(c0, c1)].append((cx + rt * dx, cy + rt * dy))
            j = k
    return rings


def rectify(arr, h_est, size=512):
    face = torch.linspace(-1, 1, size, dtype=torch.float64)
    gy, gx = torch.meshgrid(face, face, indexing="ij")
    pixels = torch.stack([gx.reshape(-1), gy.reshape(-1)], dim=1)
    hom = torch.cat([pixels, torch.ones(len(pixels), 1)], 1) @ torch.linalg.inv(h_est).T
    src = hom[:, :2] / hom[:, 2:3]
    # src is in PHOTO PIXELS; grid_sample wants [-1, 1].
    grid = (
        src / torch.tensor([arr.shape[1] - 1, arr.shape[0] - 1], dtype=torch.float64) * 2 - 1
    ).reshape(1, size, size, 2)
    t = torch.from_numpy(arr).permute(2, 0, 1).unsqueeze(0).float()
    out = torch.nn.functional.grid_sample(
        t, grid.float(), mode="bilinear", padding_mode="zeros", align_corners=True
    )
    return out.squeeze(0).permute(1, 2, 0).numpy()


def layout_displacements(rect):
    cx, cy = rect.shape[1] / 2, rect.shape[0] / 2
    R = rect.shape[0] / 2
    rings = ring_points(rect, (cx, cy), n_rays=48)
    out = []
    for pair, expected in BOUNDARY.items():
        pts = rings[pair]
        if len(pts) < 8:
            continue
        for (x, y) in pts:
            out.append((math.hypot(x - cx, y - cy) / R - expected, pair))
    return out


def joint_fit(rings):
    """The sparse fallback (#183's route): when fewer than two
    rings support independent conic fits, pool every detected
    point — ring identity attached — into the incidence solver
    directly. Initialized from a Kasa circle fit on the most
    numerous ring (the affine approximation the production
    chain's own first stages make), then robustly trimmed: one
    joint fit, drop the worst-residual fifth, refit. Partial arcs
    are fine here — the constraint is per-point incidence, not
    per-ring completeness."""
    pts, radii = [], []
    for pair, lst in rings.items():
        if len(lst) >= 6:
            pts.extend(lst)
            radii.extend([BOUNDARY[pair]] * len(lst))
    distinct = sorted(set(radii))
    if len(distinct) < 2 or len(pts) < 16:
        return None, "insufficient joint evidence"
    photo = torch.tensor(pts, dtype=torch.float64)
    rr = torch.tensor(radii, dtype=torch.float64)
    best = max(
        (
            (pair, lst)
            for pair, lst in rings.items()
            if pair in BOUNDARY and len(lst) >= 6
        ),
        key=lambda item: len(item[1]),
    )[1]
    bp = torch.tensor(best, dtype=torch.float64)
    design = torch.stack(
        [2 * bp[:, 0], 2 * bp[:, 1], torch.ones(len(bp))], dim=1
    )
    rhs = (bp * bp).sum(dim=1)
    try:
        sol = torch.linalg.lstsq(design, rhs).solution
    except torch.linalg.LinAlgError:
        return None, "circle fit failed"
    cx, cy, c = (float(v) for v in sol)
    radius = math.sqrt(max(c + cx * cx + cy * cy, 1e-9))
    card = torch.tensor(
        [
            [cx, cy - radius],
            [cx + radius, cy],
            [cx, cy + radius],
            [cx - radius, cy],
        ],
        dtype=torch.float64,
    )
    init = cardinal_from_points(card)
    estimate, _ = fit_incidence(photo, rr, init, restarts=2, iterations=120, geometric=True)
    params = (estimate / estimate[2, 2]).flatten()[:8]
    residuals = geometric_incidence_residuals(params, photo, rr).abs()
    keep = residuals <= torch.quantile(residuals, 0.8)
    if int(keep.sum()) >= 16:
        estimate, _ = fit_incidence(
            photo[keep], rr[keep], estimate, restarts=1, iterations=80, geometric=True
        )
        photo, rr = photo[keep], rr[keep]
    # The gate policy depends on the rings that actually support the
    # final fit, not the ones present before the 80% trim.
    return (estimate, photo, rr, len(torch.unique(rr))), None


def bootstrap(arr):
    center = ink_center(arr)
    if center is None:
        return None, "no ink"
    rings = ring_points(arr, center)
    fitted = {}
    for pair, pts in rings.items():
        if len(pts) < 8:
            continue
        t = torch.tensor(pts, dtype=torch.float64)
        res = fit_conic_robust(t, seed=0)
        if res.conic is None or res.coverage < 0.8:
            continue
        fitted[BOUNDARY[pair]] = (pair, t, res)
    if len(fitted) < 2:
        # The sparse fallback: partial evidence, pooled.
        joint, jerr = joint_fit(rings)
        if joint is None:
            return None, f"rings with coverage: {len(fitted)} ({jerr})"
        estimate, photo, rr, n_rings = joint
        centroid = photo.mean(dim=0)
        pixel_radius = (photo - centroid).norm(dim=1).mean()
        params = (estimate / estimate[2, 2]).flatten()[:8]
        inc = geometric_incidence_residuals(params, photo, rr).abs() / pixel_radius
        angs = torch.atan2(
            photo[:, 1] - photo[:, 1].mean(), photo[:, 0] - photo[:, 0].mean()
        )
        order = torch.argsort(angs)
        sel = order[torch.arange(len(order)) % 2 == 0]
        refit, _ = fit_incidence(
            photo[sel], rr[sel], estimate, restarts=1, iterations=60, geometric=True
        )
        p2v = (refit / refit[2, 2]).flatten()[:8]
        stability = float(
            geometric_incidence_residuals(p2v, photo, rr).abs().max() / pixel_radius
        )
        rect = rectify(arr, estimate)
        disp = layout_displacements(rect)
        per_boundary = {}
        for d, pair in disp:
            per_boundary.setdefault(pair, []).append(abs(d))
        worst_median = max(
            (sorted(v)[len(v) // 2] for v in per_boundary.values()), default=math.inf
        )
        inner_p95 = max(
            (
                sorted(v)[int(0.95 * (len(v) - 1))]
                for pair, v in per_boundary.items()
                if BOUNDARY[pair] <= 0.4
            ),
            default=math.inf,
        )
        gates = {
            "inc_p95": float(torch.quantile(inc, 0.95)),
            "stability": stability,
            "layout_median": worst_median,
            "inner_p95": inner_p95,
            "n_rings": n_rings,
            "n_points": len(photo),
        }
        inc_limit, stability_limit = conic_gate_limits(n_rings)
        accepted = (
            gates["inc_p95"] <= inc_limit
            and gates["stability"] <= stability_limit
            and worst_median <= MAX_LAYOUT_MEDIAN
            and inner_p95 <= MAX_INNER_P95
        )
        # The overlay machinery expects the fitted-ring dict; the
        # joint route has none — pass the pooled points as one
        # pseudo-ring for drawing.
        pseudo = {
            min(BOUNDARY.values()): (
                None,
                photo,
                type("R", (), {"conic": None, "residual_scale": 1.0})(),
            )
        }
        return (estimate, pseudo, gates, accepted, rect, disp), None
    radii = sorted(fitted, reverse=True)[:2]
    (_, _, r1), (_, _, r2) = fitted[radii[0]], fitted[radii[1]]
    result = conic_pair_rectify(r1.conic, r2.conic, radii[0], radii[1])
    if result.homography is None:
        return None, (
            f"rectify refused (coax {result.coaxiality_error:.3f} "
            f"ratio {result.radius_ratio_error:.3f})"
        )
    estimate = result.homography

    all_pts, all_radii = [], []
    for radius, (pair, t, res) in fitted.items():
        band = max(3 * res.residual_scale, 1e-9)
        keep = conic_distance(res.conic, t) < band
        kept = t[keep]
        all_pts.append(kept)
        all_radii.append(torch.full((len(kept),), radius, dtype=torch.float64))
    photo = torch.cat(all_pts)
    rr = torch.cat(all_radii)
    if len(photo) == 0:
        return None, "no points inside the fitted rings"
    # The Sampson residuals are photo pixels; the gates are face
    # radii. Convert by the rings' mean pixel radius.
    centroid = photo.mean(dim=0)
    pixel_radius = (photo - centroid).norm(dim=1).mean()
    params = (estimate / estimate[2, 2]).flatten()[:8]
    inc = geometric_incidence_residuals(params, photo, rr).abs() / pixel_radius
    angs = torch.atan2(
        photo[:, 1] - photo[:, 1].mean(), photo[:, 0] - photo[:, 0].mean()
    )
    order = torch.argsort(angs)
    sel = order[torch.arange(len(order)) % 2 == 0]
    refit, _ = fit_incidence(
        photo[sel], rr[sel], estimate, restarts=1, iterations=60, geometric=True
    )
    p2v = (refit / refit[2, 2]).flatten()[:8]
    stability = float(
        geometric_incidence_residuals(p2v, photo, rr).abs().max() / pixel_radius
    )

    rect = rectify(arr, estimate)
    disp = layout_displacements(rect)
    # Gates v2 (vetting-tuned): the eye-verified finding is that
    # outlier rays on the outer boundaries are detector noise, not
    # misalignment — single bad rays blew the old max gate on
    # photos whose geometry was verified good. Gate robustly:
    # every boundary's MEDIAN tight (a shifted median is real
    # misalignment), the inner boundaries' p95 moderate (2-3 bad
    # yellow rays on dim photos must not reject), no max.
    per_boundary = {}
    for d, pair in disp:
        per_boundary.setdefault(pair, []).append(abs(d))
    worst_median = max(
        (sorted(v)[len(v) // 2] for v in per_boundary.values()), default=math.inf
    )
    inner_p95 = max(
        (
            sorted(v)[int(0.95 * (len(v) - 1))]
            for pair, v in per_boundary.items()
            if BOUNDARY[pair] <= 0.4
        ),
        default=math.inf,
    )
    n_rings = len(torch.unique(rr))
    gates = {
        "inc_p95": float(torch.quantile(inc, 0.95)),
        "stability": stability,
        "layout_median": worst_median,
        "inner_p95": inner_p95,
        "n_rings": n_rings,
        "n_points": len(photo),
    }
    inc_limit, stability_limit = conic_gate_limits(n_rings)
    accepted = (
        gates["inc_p95"] <= inc_limit
        and gates["stability"] <= stability_limit
        and worst_median <= MAX_LAYOUT_MEDIAN
        and inner_p95 <= MAX_INNER_P95
    )
    return (estimate, fitted, gates, accepted, rect, disp), None


def overlay(arr, outcome, dest):
    estimate, fitted, gates, accepted, rect, _ = outcome
    image = Image.fromarray(arr.astype(np.uint8)).convert("RGB")
    d = ImageDraw.Draw(image)
    colors = {0.2: (255, 200, 0), 0.4: (255, 60, 60), 0.6: (60, 160, 255), 0.8: (200, 200, 200)}
    for radius, (pair, t, res) in fitted.items():
        if res.conic is None:
            for (x, y) in t.tolist():
                d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=colors.get(radius, (255, 255, 255)))
            continue
        keep = conic_distance(res.conic, t) < 3 * res.residual_scale
        for (x, y) in t[keep].tolist():
            d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=colors[radius])
    ang = torch.linspace(0, 2 * math.pi, 97, dtype=torch.float64)
    circle = torch.stack([ang.cos(), ang.sin()], dim=1)
    hom = torch.cat([circle, torch.ones(97, 1)], 1) @ torch.linalg.inv(estimate).T
    pts = (hom[:, :2] / hom[:, 2:3]).tolist()
    d.line(pts, fill=(0, 255, 0), width=3)
    tag = "ACCEPT" if accepted else "REJECT"
    d.text(
        (8, 8),
        f"{tag} inc95 {gates['inc_p95']:.4f} stab {gates['stability']:.4f} "
        f"med {gates['layout_median']:.4f}",
        fill=(255, 255, 0),
    )
    image.save(dest)
    rp = Image.fromarray(np.clip(rect, 0, 255).astype(np.uint8)).convert("RGB")
    dr = ImageDraw.Draw(rp)
    for expected in (0.2, 0.4, 0.6, 0.8, 1.0):
        rr = expected * 256
        dr.ellipse([256 - rr, 256 - rr, 256 + rr, 256 + rr], outline=(0, 255, 0), width=2)
    dr.text((8, 8), "rectified (green = expected boundaries, outermost = rim)", fill=(255, 255, 0))
    rp.save(str(dest).replace(".png", "_rect.png"))


def load(path):
    return np.asarray(Image.open(path).convert("RGB"), dtype=np.float32)


def clean_fita_files():
    with open(REPO / "debug_out/fita-60cm-check/inventory.json") as handle:
        inv = json.load(handle)
    src = REPO / "debug_photos/archery-target-fita-60cm"
    clean = []
    for r in inv:
        arr = load(src / r["file"])
        d = np.minimum.reduce(
            [((arr - np.array(PALETTE[k], dtype=np.float32)) ** 2).sum(axis=2) for k in "GRB"]
        )
        mask = d <= TOL * TOL
        if mask.sum() < 200:
            continue
        m = mask.astype(np.float32)
        border = max(m[0, :].mean(), m[-1, :].mean(), m[:, 0].mean(), m[:, -1].mean())
        if border > 0.02:
            continue
        clean.append(r["file"])
    return src, clean


def main():
    out = REPO / "debug_out/bootstrap-vetting"
    out.mkdir(parents=True, exist_ok=True)
    jobs = []

    src, clean = clean_fita_files()
    for name in clean[::5][:32]:
        jobs.append(("fita", src / name, None))

    base = Path("data/generated/experiment-real-512")
    with open(base / "samples.jsonl") as handle:
        samples = [json.loads(line) for line in handle]
    singles = [s for s in samples if s["face_type"] == "single"]
    for s in singles[::20][:12]:
        jobs.append(
            ("pack", base / s["photo"], torch.tensor(s["photo_to_spot"], dtype=torch.float64))
        )

    for pilot in ("longitudinal-real-pilot-v4", "longitudinal-real-pilot-v3"):
        pdir = Path("data/generated") / pilot
        sj = pdir / "samples.jsonl"
        if not sj.exists():
            continue
        with open(sj) as handle:
            ps = [json.loads(line) for line in handle]
        ps = [s for s in ps if s.get("face_type") == "single"][:6]
        for s in ps:
            gt = (
                torch.tensor(s["photo_to_spot"], dtype=torch.float64)
                if "photo_to_spot" in s
                else None
            )
            jobs.append((pilot[:12], pdir / s["photo"], gt))
        break

    print(f"jobs: {len(jobs)}")
    results = {"accepted": 0, "rejected": 0}
    rows = []
    accepted_overlays = 0
    rejected_overlays = 0
    for label, path, gt in jobs:
        arr = load(path)
        outcome, err = bootstrap(arr)
        if outcome is None:
            rows.append((label, path.name, "no-solution", err, None, None))
            results["rejected"] += 1
            continue
        estimate, fitted, gates, accepted, rect, disp = outcome
        rerr = zone = None
        if gt is not None:
            face_to_photo = torch.linalg.inv(gt)
            rerr = max(
                float(ring_radial_error(face_to_photo, estimate, r).abs().max())
                for r in (0.4, 0.6, 0.8)
            )
            zone = zone_area_change(face_to_photo, estimate)
        rows.append((label, path.name, "ACCEPT" if accepted else "REJECT", gates, rerr, zone))
        results["accepted" if accepted else "rejected"] += 1
        want_overlay = (
            (accepted and accepted_overlays < 3)
            or (not accepted and rejected_overlays < 2)
            or gt is not None
        )
        if want_overlay:
            overlay(arr, outcome, out / f"{label}_{path.stem}.png")
            if accepted:
                accepted_overlays += 1
            else:
                rejected_overlays += 1

    print(f"\naccepted: {results['accepted']}  rejected: {results['rejected']}")
    print(f"\n{'src':<12} {'photo':<24} {'verdict':<9} {'gates':<46} {'ring err':>8} {'zone':>6}")
    for label, name, verdict, gates, rerr, zone in rows:
        if isinstance(gates, str):
            g = gates[:46]
        else:
            g = (
                f"inc{gates['inc_p95']:.3f} stab{gates['stability']:.3f} "
                f"med{gates['layout_median']:.3f} in95{gates['inner_p95']:.3f} "
                f"n{gates['n_points']}"
            )
        print(
            f"{label:<12} {name[:24]:<24} {verdict:<9} {g:<46} "
            f"{('' if rerr is None else f'{rerr:.4f}'):>8} {('' if zone is None else f'{zone:.3f}'):>6}"
        )
    scored = [r for r in rows if r[4] is not None and r[2] == "ACCEPT"]
    if scored:
        errs = sorted(r[4] for r in scored)
        print(
            f"\nrows with ground truth AND accepted: {len(scored)}, "
            f"ring err p50 {errs[len(errs) // 2]:.4f}"
        )
    print(f"\noverlays: {out}")


if __name__ == "__main__":
    main()
