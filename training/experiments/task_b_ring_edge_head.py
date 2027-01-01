"""Feasibility prototype: a learned ring-edge head for Task B.

A small fully-convolutional net predicts, for a photo of an archery
face, five soft edge maps (the printed colour boundaries at face
radii 0.2, 0.4, 0.6, 0.8 and the rim at 1.0). It is trained on real
rectified faces re-rendered into photos with KNOWN homographies
(experiment-real-512), so the targets are exact: the circles of those
radii projected through inv(photo_to_spot). No new labels.

To narrow the synthetic-to-real gap the loader re-composes each face
onto procedural backgrounds with paper, thin ring lines, arrows,
holes, and applies photometric degradation (gamma, colour, blur,
noise, resolution loss, JPEG). All geometric changes are applied to
the image and the ring targets through one shared matrix.

The learned evidence is plugged into the EXISTING two-conic bootstrap
(tools/bootstrap_vet.py) by replacing only its two evidence
functions (ink_center, ring_points) in-process; bootstrap() and its
Decision-3 gates run unmodified.

Usage (from training/):
  uv run python experiments/task_b_ring_edge_head.py bench
  uv run python experiments/task_b_ring_edge_head.py train --minutes 25
  uv run python experiments/task_b_ring_edge_head.py eval
  uv run python experiments/task_b_ring_edge_head.py real
"""

import argparse
import io
import json
import math
import sys
import time
from itertools import combinations
from pathlib import Path

import numpy as np
import torch
import torch.nn.functional as F
from PIL import Image, ImageDraw
from scipy import ndimage
from torch import nn

torch.set_num_threads(4)

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO / "training"))

DATA = REPO / "training/data/generated/experiment-real-512"
OUT = REPO / "debug_out/task-b-ring-edge-head"
CKPT = OUT / "ring_edge_net.pt"
RADII = (0.2, 0.4, 0.6, 0.8, 1.0)
IN = 384  # training canvas
OR = IN // 2  # output resolution (stride 2)
SS = 4  # target supersampling
RIDGE_PEAK = 0.383  # peak of a 1 px line blurred with sigma 1


# ---------------------------------------------------------------------------
# Geometry helpers
# ---------------------------------------------------------------------------


def project(mat, xy):
    p = np.c_[xy, np.ones(len(xy))] @ mat.T
    return p[:, :2] / p[:, 2:3]


def circle_xy(r, n=240):
    t = np.linspace(0, 2 * np.pi, n)
    return np.stack([r * np.cos(t), r * np.sin(t)], axis=1)


def translate(tx, ty):
    return np.array([[1, 0, tx], [0, 1, ty], [0, 0, 1]], dtype=np.float64)


def scale_mat(s):
    return np.array([[s, 0, 0], [0, s, 0], [0, 0, 1]], dtype=np.float64)


def rot_mat(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]], dtype=np.float64)


def tilt_mat(tau, phi, focal):
    """Plane tilted by tau about an in-plane axis through its centre
    (the centre stays fixed), seen from distance `focal` (pixels)."""
    axis = np.array([math.cos(phi), math.sin(phi), 0.0])
    k = np.array(
        [[0, -axis[2], axis[1]], [axis[2], 0, -axis[0]], [-axis[1], axis[0], 0]]
    )
    rot = np.eye(3) + math.sin(tau) * k + (1 - math.cos(tau)) * (k @ k)
    return np.array(
        [
            [rot[0, 0], rot[0, 1], 0],
            [rot[1, 0], rot[1, 1], 0],
            [rot[2, 0] / focal, rot[2, 1] / focal, 1.0],
        ]
    )


def pil_perspective_coeffs(mat_src_to_dst):
    """PIL wants the dst -> src map in continuous (index + 0.5)
    coordinates; our matrices are in pixel-index coordinates."""
    sh = translate(0.5, 0.5)
    inv = sh @ np.linalg.inv(mat_src_to_dst) @ np.linalg.inv(sh)
    inv = inv / inv[2, 2]
    return tuple(inv.flatten()[:8])


def warp(img, mat, size, mode="RGB"):
    return img.transform(
        (size, size),
        Image.Transform.PERSPECTIVE,
        pil_perspective_coeffs(mat),
        resample=Image.Resampling.BILINEAR,
    )


def rim_area_diameter(photo_rim):
    x, y = photo_rim[:, 0], photo_rim[:, 1]
    area = 0.5 * abs(np.dot(x, np.roll(y, -1)) - np.dot(y, np.roll(x, -1)))
    return 2 * math.sqrt(area / math.pi)


# ---------------------------------------------------------------------------
# Targets
# ---------------------------------------------------------------------------


def ring_targets(face_to_canvas):
    """Soft ridge maps (5, OR, OR) and 1 px binary lines, at the
    network's output resolution, from face -> canvas-pixel mat."""
    soft = np.zeros((len(RADII), OR, OR), np.float32)
    thin = np.zeros((len(RADII), OR, OR), bool)
    for i, r in enumerate(RADII):
        pts = project(face_to_canvas, circle_xy(r, 360))
        pts = np.clip((pts - 0.5) / 2, -2000, 2000)  # output idx coords
        big = Image.new("L", (OR * SS, OR * SS), 0)
        ImageDraw.Draw(big).line(
            [tuple(p) for p in ((pts + 0.5) * SS - 0.5)], fill=255, width=SS
        )
        small = np.asarray(big.resize((OR, OR), Image.Resampling.BOX), np.float32) / 255
        soft[i] = np.clip(ndimage.gaussian_filter(small, 1.0) / RIDGE_PEAK, 0, 1)
        t = Image.new("L", (OR, OR), 0)
        ImageDraw.Draw(t).line([tuple(p) for p in pts], fill=255, width=1)
        thin[i] = np.asarray(t) > 0
    return soft, thin


# ---------------------------------------------------------------------------
# Procedural scene
# ---------------------------------------------------------------------------


def smooth(rng, scale, h=IN, w=IN, gh=None, gw=None):
    gh = gh or max(2, h // scale)
    gw = gw or max(2, w // scale)
    a = rng.standard_normal((gh, gw)).astype(np.float32)
    return np.asarray(
        Image.fromarray(a, mode="F").resize((w, h), Image.Resampling.BICUBIC)
    )


def background(rng):
    kind = rng.choice(6, p=[0.3, 0.25, 0.1, 0.1, 0.15, 0.1])
    tint = np.array([1.0, rng.uniform(0.8, 1), rng.uniform(0.65, 1)], np.float32)
    if kind == 0:  # dark streaky wood
        base = rng.uniform(30, 90) * tint
        streak = smooth(rng, 1, gh=2, gw=IN // 5)
        blot = smooth(rng, 10) + 0.6 * streak
        img = base * (1 + 0.5 * streak[..., None])
        img = img * np.where(blot > 1.0, 0.3, 1.0)[..., None]
    elif kind == 1:  # white wall / planks
        base = rng.uniform(150, 235) * tint[::-1]
        img = base * (1 + 0.08 * smooth(rng, 48)[..., None])
        for x in range(int(rng.integers(0, 60)), IN, int(rng.integers(40, 100))):
            img[:, x : x + 2] *= 0.8
    elif kind == 2:  # grass
        base = np.array([40, rng.uniform(70, 120), 30], np.float32)
        img = base * (
            1 + 0.3 * smooth(rng, 3)[..., None] + 0.2 * smooth(rng, 30)[..., None]
        )
    elif kind == 3:  # grey / brick
        base = rng.uniform(90, 170) * np.array([1.0, 0.95, 0.9], np.float32)
        img = base * (1 + 0.15 * smooth(rng, 6)[..., None])
        for y in range(int(rng.integers(0, 30)), IN, int(rng.integers(14, 40))):
            img[y : y + 1] *= 0.6
    elif kind == 4:  # smooth saturated gradient (like the pack)
        img = np.stack([128 + 60 * smooth(rng, 120) for _ in range(3)], axis=-1)
    else:  # fine grey-brown noise
        base = rng.uniform(60, 170) * tint
        img = base * (1 + 0.15 * smooth(rng, 3)[..., None])
    return np.clip(img, 0, 255).astype(np.float32)


def draw_lines(img, mat, radii, colour, width, alpha):
    layer = Image.fromarray(img.astype(np.uint8))
    d = ImageDraw.Draw(layer)
    for r in radii:
        pts = np.clip(project(mat, circle_xy(r, 180)), -3000, 3000)
        d.line([tuple(p) for p in pts], fill=colour, width=width)
    return (1 - alpha) * img + alpha * np.asarray(layer, np.float32)


def add_clutter(img, face_to_canvas, rng, diameter):
    """Arrows (shaft + fletching) and dark holes drawn over the face."""
    layer = Image.fromarray(img.astype(np.uint8))
    d = ImageDraw.Draw(layer)
    colours = [
        (15, 15, 15),
        (60, 60, 60),
        (240, 240, 240),
        (230, 110, 20),
        (230, 60, 120),
        (150, 220, 40),
    ]
    for _ in range(int(rng.integers(0, 40))):
        c = project(face_to_canvas, rng.uniform(-0.95, 0.95, (1, 2)) * [[1, 1]])[0]
        rad = rng.uniform(0.01, 0.03) * diameter
        v = int(rng.integers(5, 50))
        d.ellipse([c[0] - rad, c[1] - rad, c[0] + rad, c[1] + rad], fill=(v, v, v))
    for _ in range(int(rng.integers(0, 5))):
        ang = rng.uniform(-0.8, 0.8)
        tip = project(face_to_canvas, rng.uniform(-0.4, 0.4, (1, 2)))[0]
        length = rng.uniform(0.5, 1.3) * diameter
        tail = tip + length * np.array([math.sin(ang), math.cos(ang)])
        w = max(2, int(rng.uniform(0.01, 0.025) * diameter))
        d.line(
            [tuple(tip), tuple(tail)], fill=colours[int(rng.integers(0, 3))], width=w
        )
        mid = tip + 0.9 * (tail - tip)
        d.line(
            [tuple(mid), tuple(tail)],
            fill=colours[int(rng.integers(2, 6))],
            width=3 * w,
        )
    return np.asarray(layer, np.float32)


def photometric(img, rng):
    if rng.random() < 0.5:  # resolution loss
        f = rng.uniform(1.2, 2.6)
        small = Image.fromarray(img.astype(np.uint8)).resize(
            (int(IN / f), int(IN / f)), Image.Resampling.BILINEAR
        )
        img = np.asarray(small.resize((IN, IN), Image.Resampling.BICUBIC), np.float32)
    if rng.random() < 0.6:
        img = ndimage.gaussian_filter(img, (rng.uniform(0.3, 2.2),) * 2 + (0,))
    elif rng.random() < 0.15:
        img = ndimage.uniform_filter1d(
            img, int(rng.integers(3, 8)), axis=int(rng.integers(0, 2))
        )
    gray = img.mean(axis=2, keepdims=True)
    img = gray + (img - gray) * rng.uniform(0.45, 1.1)
    img = img * rng.uniform(0.8, 1.2, 3).astype(np.float32)
    img = 255 * (np.clip(img, 0, 255) / 255) ** np.exp(
        rng.uniform(math.log(0.6), math.log(2.2))
    )
    img = img * rng.uniform(0.4, 1.15)
    m = img.mean()
    img = (img - m) * rng.uniform(0.55, 1.2) + m
    yy, xx = np.mgrid[0:IN, 0:IN] / IN - 0.5
    phi = rng.uniform(0, 2 * math.pi)
    shade = 1 + rng.uniform(0, 0.6) * (xx * math.cos(phi) + yy * math.sin(phi))
    if rng.random() < 0.4:
        shade = shade * (1 - rng.uniform(0.1, 0.5) * (xx**2 + yy**2) * 2)
    img = img * np.clip(shade, 0.25, None)[..., None]
    img = img + rng.normal(0, rng.uniform(0, 10), img.shape)
    img = np.clip(img, 0, 255).astype(np.uint8)
    if rng.random() < 0.8:
        buf = io.BytesIO()
        Image.fromarray(img).save(buf, "JPEG", quality=int(rng.integers(25, 90)))
        img = np.asarray(Image.open(buf).convert("RGB"))
    return img.astype(np.float32)


def make_sample(img, h_photo_to_face, rng, mode):
    """mode: 'plain' (whole 512 photo resized), 'clean' (recomposed,
    no photometric/clutter), 'aug' (everything)."""
    hinv = np.linalg.inv(h_photo_to_face)
    if mode == "plain":
        s = IN / img.shape[1]
        mat = scale_mat(s) @ translate(0.5, 0.5)
        mat = translate(-0.5, -0.5) @ mat  # index convention
        x = np.asarray(
            Image.fromarray(img).resize((IN, IN), Image.Resampling.BILINEAR), np.float32
        )
        soft, thin = ring_targets(mat @ hinv)
        return x, soft, thin

    size = img.shape[1]
    rim = project(hinv, circle_xy(1.0))
    centre = project(hinv, np.zeros((1, 2)))[0]
    d0 = rim_area_diameter(rim)
    diameter = math.exp(rng.uniform(math.log(90), math.log(380)))
    s = diameter / d0
    theta = (
        rng.uniform(-math.pi, math.pi)
        if rng.random() < 0.1
        else float(np.clip(rng.normal(0, 0.35), -0.9, 0.9))
    )
    if rng.random() < 0.8:
        focal = rng.uniform(1.5, 3.0) * IN
        tilt = tilt_mat(
            rng.uniform(0, math.radians(50)), rng.uniform(0, 2 * math.pi), focal
        )
    else:
        tilt = np.eye(3)
    half = max(IN - diameter, 0) / 2 + 0.05 * IN
    place = translate(
        IN / 2 + rng.uniform(-1, 1) * half, IN / 2 + rng.uniform(-1, 1) * half
    )
    mat = (
        place @ tilt @ rot_mat(theta) @ scale_mat(s) @ translate(-centre[0], -centre[1])
    )
    face_to_canvas = mat @ hinv

    # Source pre-shrunk to avoid aliasing; matrices account for it.
    q = min(1.0, s * 1.2)
    n = max(8, round(size * q))
    q = n / size
    src = Image.fromarray(img).resize((n, n), Image.Resampling.LANCZOS)
    sq = np.array([[q, 0, 0.5 * q - 0.5], [0, q, 0.5 * q - 0.5], [0, 0, 1]])
    mat_src = mat @ np.linalg.inv(sq)
    face = np.asarray(warp(src, mat_src, IN), np.float32)
    disc = Image.new("L", (size * 2, size * 2), 0)
    pts = project(hinv, circle_xy(1.03, 360)) * 2 + 0.5
    ImageDraw.Draw(disc).polygon([tuple(p) for p in pts], fill=255)
    disc = disc.resize((size, size), Image.Resampling.BOX).resize(
        (n, n), Image.Resampling.BILINEAR
    )
    mask = np.asarray(warp(disc, mat_src, IN), np.float32) / 255
    mask = ndimage.gaussian_filter(mask, 0.7)[..., None]

    canvas = background(rng)
    if rng.random() < 0.8:  # paper sheet around the face
        a, b = rng.uniform(1.12, 1.7), rng.uniform(1.12, 1.9)
        ox, oy = rng.uniform(-0.1, 0.1, 2)
        quad = np.array(
            [[ox - a, oy - b], [ox + a, oy - b], [ox + a, oy + b], [ox - a, oy + b]]
        )
        pq = project(face_to_canvas, quad)
        if np.all(np.abs(pq) < 4000):
            sheet = Image.new("L", (IN, IN), 0)
            ImageDraw.Draw(sheet).polygon([tuple(p) for p in pq], fill=255)
            sheet = np.asarray(sheet, np.float32)[..., None] / 255
            paper = rng.uniform(222, 252) * np.array(
                [1, rng.uniform(0.96, 1), rng.uniform(0.9, 1)]
            )
            paper = paper * (1 + 0.02 * smooth(rng, 24)[..., None])
            canvas = canvas * (1 - sheet) + paper * sheet
    img_c = canvas * (1 - mask) + face * mask
    dark = (0.1, 0.3, 0.5, 0.9, 1.0) if rng.random() < 0.8 else ()
    img_c = draw_lines(
        img_c,
        face_to_canvas,
        dark,
        (25, 25, 25),
        1 + int(diameter > 250),
        rng.uniform(0.3, 0.8),
    )
    if rng.random() < 0.6:
        img_c = draw_lines(
            img_c, face_to_canvas, (0.7,), (215, 215, 215), 1, rng.uniform(0.3, 0.8)
        )
    if mode == "aug":
        img_c = add_clutter(img_c, face_to_canvas, rng, diameter)
        img_c = photometric(img_c, rng)
    soft, thin = ring_targets(face_to_canvas)
    return np.clip(img_c, 0, 255).astype(np.float32), soft, thin


class RingEdgeData(torch.utils.data.Dataset):
    def __init__(self, rows, mode, length=None, draws=1, seed=None):
        self.rows, self.mode, self.draws, self.seed = rows, mode, draws, seed
        self.length = length or len(rows) * draws
        self.imgs = [
            np.asarray(Image.open(DATA / r["photo"]).convert("RGB")) for r in rows
        ]
        self.h = [np.array(r["photo_to_spot"], np.float64) for r in rows]

    def __len__(self):
        return self.length

    def __getitem__(self, idx):
        rng = (
            np.random.default_rng()
            if self.seed is None
            else np.random.default_rng([self.seed, idx])
        )
        i = (
            int(rng.integers(0, len(self.rows)))
            if self.seed is None
            else idx % len(self.rows)
        )
        x, soft, thin = make_sample(self.imgs[i], self.h[i], rng, self.mode)
        x = torch.from_numpy(x).permute(2, 0, 1) / 255 - 0.5
        return x, torch.from_numpy(soft), torch.from_numpy(thin)


def load_rows(split):
    rows = [json.loads(line) for line in open(DATA / "samples.jsonl")]
    return [r for r in rows if r["face_type"] == "single" and r["split"] == split]


# ---------------------------------------------------------------------------
# Model: small encoder-decoder, plain convs + bilinear resize (LiteRT-friendly)
# ---------------------------------------------------------------------------


def cbr(i, o, stride=1, dil=1):
    return nn.Sequential(
        nn.Conv2d(i, o, 3, stride, padding=dil, dilation=dil, bias=False),
        nn.BatchNorm2d(o),
        nn.ReLU(inplace=True),
    )


class RingEdgeNet(nn.Module):
    def __init__(self):
        super().__init__()
        self.e0 = nn.Sequential(cbr(3, 16, 2), cbr(16, 16))  # /2
        self.e1 = nn.Sequential(cbr(16, 32, 2), cbr(32, 32))  # /4
        self.e2 = nn.Sequential(cbr(32, 48, 2), cbr(48, 48))  # /8
        self.e3 = nn.Sequential(cbr(48, 64, 2), cbr(64, 64))  # /16
        self.e4 = nn.Sequential(
            cbr(64, 96, 2), cbr(96, 96, dil=2), cbr(96, 96, dil=4), cbr(96, 96, dil=2)
        )  # /32
        self.d3 = cbr(96 + 64, 64)
        self.d2 = cbr(64 + 48, 48)
        self.d1 = cbr(48 + 32, 32)
        self.d0 = cbr(32 + 16, 24)
        self.head = nn.Conv2d(24, len(RADII), 1)

    @staticmethod
    def _up(x, ref):
        return F.interpolate(
            x, size=ref.shape[-2:], mode="bilinear", align_corners=False
        )

    def forward(self, x):
        s0 = self.e0(x)
        s1 = self.e1(s0)
        s2 = self.e2(s1)
        s3 = self.e3(s2)
        s4 = self.e4(s3)
        y = self.d3(torch.cat([self._up(s4, s3), s3], 1))
        y = self.d2(torch.cat([self._up(y, s2), s2], 1))
        y = self.d1(torch.cat([self._up(y, s1), s1], 1))
        y = self.d0(torch.cat([self._up(y, s0), s0], 1))
        return self.head(y)


def loss_fn(logit, y):
    bce = F.binary_cross_entropy_with_logits(logit, y, weight=1 + 15 * y)
    p = torch.sigmoid(logit)
    inter = (p * y).sum((2, 3))
    dice = 1 - (2 * inter + 1) / (p.sum((2, 3)) + y.sum((2, 3)) + 1)
    return bce + 0.5 * dice.mean()


# ---------------------------------------------------------------------------
# Edge metrics (output resolution; tolerance in output pixels = 2 input px each)
# ---------------------------------------------------------------------------


def nms_peaks(prob, thr):
    return (prob > thr) & (prob >= ndimage.maximum_filter(prob, size=(1, 3, 3)))


def edge_counts(prob, thin, thr, tols=(1, 2)):
    """Per tolerance: [pred_ok, pred_n, gt_ok, gt_n] ringwise (5,), plus
    ring-agnostic (union of channels)."""
    pk = nms_peaks(prob, thr)
    out = {}
    for t in tols:
        rw = np.zeros((len(RADII), 4))
        for c in range(len(RADII)):
            dgt = (
                ndimage.distance_transform_edt(~thin[c])
                if thin[c].any()
                else np.full(thin[c].shape, 1e9)
            )
            dpk = (
                ndimage.distance_transform_edt(~pk[c])
                if pk[c].any()
                else np.full(pk[c].shape, 1e9)
            )
            rw[c] = [
                (pk[c] & (dgt <= t)).sum(),
                pk[c].sum(),
                (thin[c] & (dpk <= t)).sum(),
                thin[c].sum(),
            ]
        ua, ug = pk.any(0), thin.any(0)
        dgt = (
            ndimage.distance_transform_edt(~ug) if ug.any() else np.full(ug.shape, 1e9)
        )
        dpk = (
            ndimage.distance_transform_edt(~ua) if ua.any() else np.full(ua.shape, 1e9)
        )
        ag = np.array(
            [(ua & (dgt <= t)).sum(), ua.sum(), (ug & (dpk <= t)).sum(), ug.sum()]
        )
        out[t] = (rw, ag)
    return out


def f1(c):
    p = c[0] / max(c[1], 1)
    r = c[2] / max(c[3], 1)
    return 2 * p * r / max(p + r, 1e-9), p, r


@torch.no_grad()
def evaluate(net, ds, device, thrs=(0.3, 0.4, 0.5, 0.6, 0.7), bs=8):
    net.eval()
    dl = torch.utils.data.DataLoader(ds, batch_size=bs, shuffle=False, num_workers=0)
    acc = {
        thr: {t: [np.zeros((len(RADII), 4)), np.zeros(4)] for t in (1, 2)}
        for thr in thrs
    }
    total, n = 0.0, 0
    for x, y, thin in dl:
        logit = net(x.to(device))
        total += float(loss_fn(logit, y.to(device))) * len(x)
        n += len(x)
        prob = torch.sigmoid(logit).cpu().numpy()
        for b in range(len(x)):
            for thr in thrs:
                res = edge_counts(prob[b], thin[b].numpy(), thr)
                for t, (rw, ag) in res.items():
                    acc[thr][t][0] += rw
                    acc[thr][t][1] += ag
    summary = {"loss": total / n, "n": n, "by_thr": {}}
    for thr in thrs:
        d = {}
        for t in (1, 2):
            rw, ag = acc[thr][t]
            d[f"tol{t}"] = {
                "ringwise_f1": f1(rw.sum(0))[0],
                "ringwise_p": f1(rw.sum(0))[1],
                "ringwise_r": f1(rw.sum(0))[2],
                "per_ring_f1": [f1(rw[c])[0] for c in range(len(RADII))],
                "any_ring_f1": f1(ag)[0],
            }
        summary["by_thr"][str(thr)] = d
    return summary


def pick_device(name):
    if name == "auto":
        return torch.device("mps" if torch.backends.mps.is_available() else "cpu")
    return torch.device(name)


# ---------------------------------------------------------------------------
# Train / bench / eval
# ---------------------------------------------------------------------------


def worker_init(_):
    torch.set_num_threads(1)


def cmd_bench(args):
    net = RingEdgeNet()
    print("params", sum(p.numel() for p in net.parameters()))
    for name in ("cpu", "mps"):
        dev = torch.device(name)
        m = RingEdgeNet().to(dev)
        opt = torch.optim.AdamW(m.parameters(), 1e-3)
        x = torch.randn(8, 3, IN, IN, device=dev)
        y = torch.rand(8, 5, OR, OR, device=dev)
        for i in range(5):
            if i == 2:
                t = time.time()
            opt.zero_grad()
            loss_fn(m(x), y).backward()
            opt.step()
        if name == "mps":
            torch.mps.synchronize()
        print(name, "s/step(bs8)", (time.time() - t) / 3)


def cmd_train(args):
    OUT.mkdir(parents=True, exist_ok=True)
    dev = pick_device(args.device)
    torch.manual_seed(0)
    train = RingEdgeData(load_rows("train"), "aug", length=10**7, seed=0)
    val = RingEdgeData(load_rows("val"), "aug", draws=4, seed=11)
    print(
        "train rows",
        len(train.rows),
        "val rows",
        len(val.rows),
        "device",
        dev,
        flush=True,
    )
    dl = torch.utils.data.DataLoader(
        train,
        batch_size=args.bs,
        num_workers=args.workers,
        worker_init_fn=worker_init,
        persistent_workers=True,
    )
    net = RingEdgeNet().to(dev)
    print("params", sum(p.numel() for p in net.parameters()), flush=True)
    opt = torch.optim.AdamW(net.parameters(), lr=args.lr, weight_decay=1e-4)
    budget = args.minutes * 60
    t0 = time.time()
    log = open(OUT / "train_log.txt", "a")
    step, run, last_val = 0, 0.0, t0
    best_f1 = -1.0
    net.train()
    for x, y, _ in dl:
        el = time.time() - t0
        if el > budget:
            break
        lr = (
            args.lr
            * min(1, (step + 1) / 100)
            * 0.5
            * (1 + math.cos(math.pi * el / budget))
        )
        for g in opt.param_groups:
            g["lr"] = lr
        opt.zero_grad()
        loss = loss_fn(net(x.to(dev)), y.to(dev))
        loss.backward()
        opt.step()
        step += 1
        run = 0.98 * run + 0.02 * float(loss) if step > 1 else float(loss)
        if step % 25 == 0:
            msg = f"step {step} t {el:.0f}s lr {lr:.5f} loss {run:.4f}"
            print(msg, flush=True)
            log.write(msg + "\n")
        if time.time() - last_val > 240:
            s = evaluate(net, val, dev, thrs=(0.5,))
            f1 = s["by_thr"]["0.5"]["tol2"]["ringwise_f1"]
            msg = f"VAL step {step} loss {s['loss']:.4f} f1@2 {f1:.3f}"
            print(msg, flush=True)
            log.write(msg + "\n")
            net.train()
            last_val = time.time()
            if f1 > best_f1:
                best_f1 = f1
                torch.save({"state": net.state_dict(), "thr": 0.5}, CKPT)
                log.write(f"saved best checkpoint at step {step}\n")
    if best_f1 < 0.0:
        # No validation ran (short budget): keep the final state so the
        # training run still leaves a usable checkpoint.
        torch.save({"state": net.state_dict(), "thr": 0.5}, CKPT)
    msg = f"done steps {step} images {step * args.bs} seconds {time.time() - t0:.0f} device {dev} best_f1@2 {best_f1:.3f}"
    print(msg)
    log.write(msg + "\n")


def load_net(device):
    ck = torch.load(CKPT, map_location="cpu")
    net = RingEdgeNet()
    net.load_state_dict(ck["state"])
    return net.to(device).eval(), ck.get("thr", 0.5)


def cmd_eval(args):
    dev = pick_device(args.device)
    net, _ = load_net(dev)
    res = {}
    for split in ("val", "test"):
        rows = load_rows(split)
        for mode in ("plain", "clean", "aug"):
            ds = RingEdgeData(rows, mode, draws=1 if mode == "plain" else 8, seed=2024)
            res[f"{split}/{mode}"] = evaluate(net, ds, dev)
            b = res[f"{split}/{mode}"]["by_thr"]["0.5"]
            print(
                split,
                mode,
                "n",
                res[f"{split}/{mode}"]["n"],
                "F1@2px",
                round(b["tol2"]["ringwise_f1"], 3),
                "F1@1px",
                round(b["tol1"]["ringwise_f1"], 3),
                "anyring@2",
                round(b["tol2"]["any_ring_f1"], 3),
                "per-ring@2",
                [round(v, 2) for v in b["tol2"]["per_ring_f1"]],
                flush=True,
            )
    json.dump(res, open(OUT / "synthetic_heldout_metrics.json", "w"), indent=1)


# ---------------------------------------------------------------------------
# Learned ring evidence, plugged into the EXISTING bootstrap
# ---------------------------------------------------------------------------

CHANNEL_PAIRS = [("G", "R"), ("R", "B"), ("B", "K"), ("K", "W")]  # radii 0.2-0.8


class Evidence:
    """Edge-map evidence exposing the call shapes of bootstrap_vet's
    palette functions (ink_center, ring_points); swapping those two
    leaves bootstrap() and every gate untouched."""

    def __init__(self, net, device, thr, long_side=640):
        self.net, self.device, self.thr, self.long_side = net, device, thr, long_side
        self.photo = None
        self.prob = None
        self.scale = (1.0, 1.0)

    @torch.no_grad()
    def predict(self, arr, long_side):
        h, w = arr.shape[:2]
        s = long_side / max(h, w)
        nw, nh = max(32, round(w * s)), max(32, round(h * s))
        im = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).resize(
            (nw, nh), Image.Resampling.BILINEAR
        )
        pw, ph = -(-nw // 32) * 32, -(-nh // 32) * 32
        x = np.pad(
            np.asarray(im, np.float32),
            ((0, ph - nh), (0, pw - nw), (0, 0)),
            mode="edge",
        )
        t = torch.from_numpy(x).permute(2, 0, 1)[None] / 255 - 0.5
        prob = torch.sigmoid(self.net(t.to(self.device)))[0].cpu().numpy()
        return prob, (nw / w, nh / h)

    @staticmethod
    def to_out(p, sc):
        return ((p[0] + 0.5) * sc[0] - 0.5 - 0.5) / 2, (
            (p[1] + 0.5) * sc[1] - 0.5 - 0.5
        ) / 2

    @staticmethod
    def to_photo(p, sc):
        return (2 * p[0] + 0.5 + 0.5) / sc[0] - 0.5, (2 * p[1] + 0.5 + 0.5) / sc[
            1
        ] - 0.5

    @staticmethod
    def vote_centre(prob):
        """Hough-style vote of ridge normals (Hessian of the summed
        inner-ring maps) for the common ring centre."""
        h, w = prob.shape[1:]
        s = prob[:4].sum(0)
        g = lambda o: ndimage.gaussian_filter(s, 1.5, order=o)  # noqa: E731
        hxx, hyy, hxy = g((0, 2)), g((2, 0)), g((1, 1))
        alpha = 0.5 * np.arctan2(2 * hxy, hxx - hyy)
        lam = (hxx + hyy) / 2 - np.sqrt(((hxx - hyy) / 2) ** 2 + hxy**2)
        ys, xs = np.nonzero((s > 0.3) & (lam < -0.03))
        if len(xs) < 40:
            return None
        order = np.argsort(-s[ys, xs])[:8000]
        ys, xs = ys[order].astype(np.float64), xs[order].astype(np.float64)
        wt = s[ys.astype(int), xs.astype(int)]
        nx, ny = (
            -np.sin(alpha[ys.astype(int), xs.astype(int)]),
            np.cos(alpha[ys.astype(int), xs.astype(int)]),
        )
        acc = np.zeros(h * w)
        for r in range(6, int(min(110, 0.5 * max(h, w)))):
            for sign in (-1, 1):
                xi = np.rint(xs + sign * r * nx).astype(int)
                yi = np.rint(ys + sign * r * ny).astype(int)
                ok = (xi >= 0) & (xi < w) & (yi >= 0) & (yi < h)
                acc += np.bincount(yi[ok] * w + xi[ok], weights=wt[ok], minlength=h * w)
        acc = ndimage.gaussian_filter(acc.reshape(h, w), 2.0)
        y0, x0 = np.unravel_index(np.argmax(acc), acc.shape)
        return float(x0), float(y0)

    def ray_peaks(self, prob, cx, cy, n_rays):
        h, w = prob.shape[1:]
        rs = np.arange(2, int(math.hypot(h, w)), 0.5)
        ang = 2 * math.pi * np.arange(n_rays) / n_rays
        xs = cx + rs[None] * np.cos(ang)[:, None]
        ys = cy + rs[None] * np.sin(ang)[:, None]
        prof = np.stack(
            [
                ndimage.map_coordinates(prob[c], [ys, xs], order=1, mode="constant")
                for c in range(len(RADII))
            ]
        )
        out = [[] for _ in range(4)]
        for i in range(n_rays):
            cands = []
            for c in range(len(RADII)):
                p = prof[c, i]
                j = int(np.argmax(p))
                if p[j] < self.thr:
                    continue
                d = 0.0
                if 0 < j < len(p) - 1:
                    den = p[j - 1] - 2 * p[j] + p[j + 1]
                    d = 0.0 if den == 0 else 0.5 * (p[j - 1] - p[j + 1]) / den
                cands.append((c, rs[j] + 0.5 * d, float(p[j])))
            best, best_v = (), -1.0
            for k in range(1, len(cands) + 1):
                for sub in combinations(cands, k):
                    if all(
                        b[1] - a[1] >= 2.0 for a, b in zip(sub, sub[1:], strict=False)
                    ):
                        v = sum(c[2] for c in sub)
                        if v > best_v:
                            best, best_v = sub, v
            for c, r, _ in best:
                if c < 4:
                    out[c].append(
                        (cx + r * math.cos(ang[i]), cy + r * math.sin(ang[i]))
                    )
        return out

    # -- the two replaced bootstrap_vet functions ---------------------------
    def ink_center(self, arr):
        self.photo = arr
        self.prob, self.scale = self.predict(arr, self.long_side)
        c = self.vote_centre(self.prob)
        return None if c is None else self.to_photo(c, self.scale)

    def ring_points(self, arr, center, n_rays=48):
        if arr is self.photo:
            prob, sc, refine = self.prob, self.scale, True
        else:  # a rectified face: rays stay about the given centre
            prob, sc = self.predict(arr, 384)
            refine = False
        cx, cy = self.to_out(center, sc)
        for _ in range(2 if refine else 0):
            pts = self.ray_peaks(prob, cx, cy, n_rays)
            inner = pts[0] + pts[1]
            if len(inner) >= 12:
                cx, cy = (
                    float(np.mean([p[0] for p in inner])),
                    float(np.mean([p[1] for p in inner])),
                )
        pts = self.ray_peaks(prob, cx, cy, n_rays)
        return {
            pair: [self.to_photo(p, sc) for p in pts[c]]
            for c, pair in enumerate(CHANNEL_PAIRS)
        }


def run_variant(arr, evidence=None):
    import tools.bootstrap_vet as bv

    saved = bv.ink_center, bv.ring_points
    if evidence is not None:
        bv.ink_center, bv.ring_points = evidence.ink_center, evidence.ring_points
    try:
        return bv.bootstrap(arr)
    except Exception as exc:  # a fit that blows up counts as a reject
        return None, f"exception {type(exc).__name__}: {exc}"
    finally:
        bv.ink_center, bv.ring_points = saved


def summarize(result, truth=None):
    outcome, err = result
    if outcome is None:
        return {"accepted": False, "reason": str(err)}
    estimate, _, gates, accepted, _, disp = outcome
    rec = {
        "accepted": bool(accepted),
        "gates": {k: float(v) for k, v in gates.items()},
        "boundaries_checked": len({pair for _, pair in disp}),
        "matrix": [float(v) for v in estimate.reshape(-1)],
    }
    if truth is not None:
        hinv, errs = np.linalg.inv(truth), []
        est = estimate.numpy()
        for r in RADII[:4]:
            f = project(est, project(hinv, circle_xy(r, 120)))
            errs.append(float(np.abs(np.hypot(f[:, 0], f[:, 1]) - r).mean()))
        rec["truth_radial_err"] = float(np.mean(errs))
    return rec


RING_COLOURS = np.array(
    [[255, 220, 0], [255, 40, 40], [0, 200, 255], [255, 0, 255], [0, 255, 0]],
    np.float32,
)


def overlay_image(arr, ev, result):
    prob, sc = ev.prob, ev.scale
    h, w = arr.shape[:2]
    nw, nh = round(w * sc[0]), round(h * sc[1])
    im = np.asarray(
        Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).resize((nw, nh)),
        np.float32,
    )
    up = np.stack(
        [
            np.asarray(
                Image.fromarray(prob[c]).resize(
                    (prob.shape[2] * 2, prob.shape[1] * 2), Image.Resampling.BILINEAR
                )
            )
            for c in range(len(RADII))
        ]
    )[:, :nh, :nw]
    col = (up[..., None] * RING_COLOURS[:, None, None, :]).max(0)
    a = np.clip(up.max(0) * 1.5, 0, 1)[..., None]
    img = Image.fromarray((im * (1 - a) + col * a).clip(0, 255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    outcome, err = result
    if outcome is not None:
        est = outcome[0].numpy()
        pts = project(np.linalg.inv(est), circle_xy(1.0, 97))
        pts = [(p[0] * sc[0], p[1] * sc[1]) for p in pts if np.all(np.abs(p) < 1e5)]
        d.line(pts, fill=(255, 255, 255), width=2)
        g = outcome[2]
        tag = (
            ("ACCEPT" if outcome[3] else "REJECT")
            + f" inc {g['inc_p95']:.3f} stab {g['stability']:.3f} med {g['layout_median']:.3f}"
        )
    else:
        tag = f"NO ESTIMATE: {str(err)[:60]}"
    d.text((6, 6), tag, fill=(255, 255, 0))
    return img


def contact_sheet(paths, dest, cols=4, tile=(300, 400)):
    sheet = Image.new(
        "RGB", (cols * tile[0], ((len(paths) + cols - 1) // cols) * tile[1])
    )
    for k, p in enumerate(paths):
        im = Image.open(p).convert("RGB")
        im.thumbnail(tile)
        sheet.paste(im, ((k % cols) * tile[0], (k // cols) * tile[1]))
    sheet.save(dest, quality=82)


def cmd_real(args):
    import tools.bootstrap_vet as bv

    jobs = json.load(open(REPO / "debug_out/taskb-compare/jobs.json"))
    dev = pick_device(args.device)
    net, thr = load_net(dev)
    thr = args.thr or thr
    tag = f"thr{thr:g}"
    ov = OUT / "overlays"
    ov.mkdir(parents=True, exist_ok=True)
    groups = {
        "fita153": [j for j in jobs if j["set"] in ("fita", "fita-tilted")],
        "taps": [j for j in jobs if j["set"] == "taps"],
        "synthetic18": [j for j in jobs if j["set"] in ("pack", "pilot")],
    }
    base_file = OUT / "gates_palette.json"
    baseline = json.load(open(base_file)) if base_file.exists() else {}
    ev = Evidence(net, dev, thr)
    learned, bright = {}, {}
    for gname, items in groups.items():
        for j in items:
            arr = bv.load(j["path"])
            bright[j["id"]] = float(arr.mean())
            truth = (
                np.array(j["photo_to_spot"], np.float64)
                if "photo_to_spot" in j
                else None
            )
            if j["id"] not in baseline:
                baseline[j["id"]] = summarize(run_variant(arr), truth)
            t = time.time()
            res = run_variant(arr, ev)
            rec = summarize(res, truth)
            rec["seconds"] = time.time() - t
            learned[j["id"]] = rec
            if rec["accepted"]:
                print(
                    "ACCEPT",
                    j["id"],
                    rec["gates"],
                    rec.get("truth_radial_err"),
                    flush=True,
                )
        print(
            gname,
            "learned accepted",
            sum(learned[j["id"]]["accepted"] for j in items),
            "/",
            len(items),
            "| palette accepted",
            sum(baseline[j["id"]]["accepted"] for j in items),
            flush=True,
        )
    json.dump(baseline, open(base_file, "w"), indent=1)
    json.dump(learned, open(OUT / f"gates_learned_{tag}.json", "w"), indent=1)
    # overlays: 20 FITA (8 dimmest + 12 spread over the rest) and 10 taps
    fita = sorted(groups["fita153"], key=lambda j: bright[j["id"]])
    pick = fita[:8] + fita[8:][:: max(1, len(fita[8:]) // 12)][:12]
    taps = groups["taps"][:: max(1, len(groups["taps"]) // 10)][:10]
    made = {"fita": [], "taps": []}
    for kind, sel in (("fita", pick), ("taps", taps)):
        for j in sel:
            arr = bv.load(j["path"])
            res = run_variant(arr, ev)  # re-run so ev.prob belongs to this photo
            ev.photo = arr
            ev.prob, ev.scale = ev.predict(arr, ev.long_side)
            dest = ov / f"{kind}_{j['id'].replace('/', '_')}_{tag}.png"
            overlay_image(arr, ev, res).save(dest)
            made[kind].append(dest)
        for n in range(0, len(made[kind]), 8):
            contact_sheet(
                made[kind][n : n + 8], OUT / f"sheet_{kind}_{n // 8}_{tag}.jpg"
            )
    for gname, items in groups.items():
        recs = [learned[j["id"]] for j in items]
        acc = [r for r in recs if r["accepted"]]
        print(
            gname,
            tag,
            "accepted",
            len(acc),
            "/",
            len(items),
            "boundaries_checked",
            sorted(r["boundaries_checked"] for r in acc),
            "truth_err",
            [round(r["truth_radial_err"], 4) for r in acc if "truth_radial_err" in r],
        )


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["bench", "train", "eval", "real"])
    ap.add_argument("--minutes", type=float, default=25)
    ap.add_argument("--device", default="auto")
    ap.add_argument("--bs", type=int, default=16)
    ap.add_argument("--workers", type=int, default=4)
    ap.add_argument("--lr", type=float, default=2e-3)
    ap.add_argument("--thr", type=float, default=None)
    args = ap.parse_args()
    {
        "bench": cmd_bench,
        "train": cmd_train,
        "eval": cmd_eval,
        "real": lambda a: cmd_real(a),
    }[args.cmd](args)


if __name__ == "__main__":
    main()
