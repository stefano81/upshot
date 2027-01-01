"""Arrows left standing in a face, for synthetic training images.

In use the photo is usually taken with the arrows still in the face:
a shaft runs from the point where it enters the paper out toward the
camera, with fletching and a nock at its far end. The hole itself is
hidden, so the label is the entry point.

:func:`paint_arrows` draws shafts from given entry points over an
image and reports which *other* holes they now cover; those lose their
label, because a person reviewing the same photo could not mark them.
Every arrow in one image leans roughly the same way, as they do in a
real photo (the camera sits on the shooting line).
"""

from __future__ import annotations

import math

import torch

_SHAFTS = (
    (0.16, 0.16, 0.18),  # carbon
    (0.30, 0.30, 0.33),  # dark grey
    (0.65, 0.65, 0.68),  # aluminium
    (0.90, 0.90, 0.90),  # white
    (0.18, 0.22, 0.45),  # blue
)
_VANES = (
    (0.95, 0.45, 0.10),  # orange
    (0.55, 0.85, 0.15),  # lime
    (0.95, 0.25, 0.60),  # pink
    (0.95, 0.85, 0.15),  # yellow
    (0.95, 0.95, 0.95),  # white
    (0.20, 0.70, 0.85),  # cyan
)
_FLETCH_START = 0.62
"""Where, as a share of the shaft length, the fletching begins."""


def _rand(generator: torch.Generator, low: float, high: float) -> float:
    return low + (high - low) * float(torch.rand(1, generator=generator))


def _pick(generator: torch.Generator, colors: tuple) -> torch.Tensor:
    index = int(torch.randint(len(colors), (1,), generator=generator))
    return torch.tensor(colors[index])


def _half_width(
    t: torch.Tensor, root: float, far_width: float, vane: float
) -> torch.Tensor:
    """Half-width of shaft plus fletching at parameter ``t`` in [0, 1]."""
    shaft = root + (far_width - root) * t
    ramp = ((t - _FLETCH_START) / (1 - _FLETCH_START)).clamp(0, 1)
    ramp = ramp * ramp * (3 - 2 * ramp)
    return shaft + (vane - shaft).clamp(min=0) * ramp


def _covered_by_arrow(
    points: torch.Tensor,
    entry_x: float,
    entry_y: float,
    dx: float,
    dy: float,
    length: float,
    root: float,
    far_width: float,
    vane: float,
) -> torch.Tensor:
    """Which points fall under one arrow's shaft or fletching."""
    rel = points - torch.tensor([entry_x, entry_y])
    t = ((rel[:, 0] * dx + rel[:, 1] * dy) / length).clamp(0, 1)
    gap = torch.sqrt(
        (rel[:, 0] - dx * length * t) ** 2
        + (rel[:, 1] - dy * length * t) ** 2
    )
    half = _half_width(t, root, far_width, vane)
    return gap <= 0.9 * half


def paint_arrows(
    image: torch.Tensor,
    entries_px: torch.Tensor,
    others_px: torch.Tensor,
    hole_diameter_px: float,
    generator: torch.Generator,
) -> tuple[torch.Tensor, torch.Tensor, torch.Tensor]:
    """Draw one arrow per entry point.

    Returns ``(image, kept_others, kept_entries)``. ``kept_others`` is
    ``others_px`` without the holes an arrow covers. ``kept_entries``
    is ``entries_px`` without entry points covered by a *different*
    arrow; an arrow hiding its own entry point is the intended
    convention, but a later shaft lying over an earlier entry makes
    that label unreadable and must remove it.
    """
    height, width = image.shape[-2:]
    lean = _rand(generator, 0.0, 2 * math.pi)
    covered = torch.zeros(len(others_px), dtype=torch.bool)
    entry_covered = torch.zeros(len(entries_px), dtype=torch.bool)
    for index, (entry_x, entry_y) in enumerate(entries_px.tolist()):
        angle = lean + _rand(generator, -0.3, 0.3)
        length = hole_diameter_px * _rand(generator, 10.0, 35.0)
        root = hole_diameter_px * _rand(generator, 0.30, 0.55)
        far_width = root * _rand(generator, 1.0, 1.6)
        vane = hole_diameter_px * _rand(generator, 1.1, 2.0)
        shaft_color = _pick(generator, _SHAFTS)
        vane_color = _pick(generator, _VANES)
        dx, dy = math.cos(angle), math.sin(angle)
        far_x, far_y = entry_x + dx * length, entry_y + dy * length
        reach = vane + hole_diameter_px
        x0 = max(int(min(entry_x, far_x) - reach), 0)
        x1 = min(int(max(entry_x, far_x) + reach) + 1, width)
        y0 = max(int(min(entry_y, far_y) - reach), 0)
        y1 = min(int(max(entry_y, far_y) + reach) + 1, height)
        if x1 <= x0 or y1 <= y0:
            continue
        ys, xs = torch.meshgrid(
            torch.arange(y0, y1, dtype=torch.float32),
            torch.arange(x0, x1, dtype=torch.float32),
            indexing="ij",
        )
        rel_x, rel_y = xs - entry_x, ys - entry_y
        t = ((rel_x * dx + rel_y * dy) / length).clamp(0, 1)
        dist = torch.sqrt(
            (rel_x - dx * length * t) ** 2 + (rel_y - dy * length * t) ** 2
        )
        shaft_half = root + (far_width - root) * t
        full_half = _half_width(t, root, far_width, vane)

        # Fletching first, then the shaft over it.
        fletch = ((dist <= full_half) & (t >= _FLETCH_START)).float()
        fletch_alpha = (full_half - dist + 0.5).clamp(0, 1) * fletch * 0.95
        edge = (dist / full_half.clamp(min=1e-3)).clamp(0, 1)
        vane_shade = (1 - 0.35 * edge**2).unsqueeze(0)
        region = image[:, y0:y1, x0:x1]
        region = (
            fletch_alpha * vane_color.reshape(3, 1, 1) * vane_shade
            + (1 - fletch_alpha) * region
        )
        across = (dist / shaft_half.clamp(min=1e-3)).clamp(0, 1)
        shade = 1 - 0.45 * across**2 + 0.25 * (1 - across) ** 3
        shaft_alpha = (shaft_half - dist + 0.5).clamp(0, 1)
        shaft_pixels = (shaft_color.reshape(3, 1, 1) * shade).clamp(0, 1)
        region = shaft_alpha * shaft_pixels + (1 - shaft_alpha) * region
        # The nock: a dark cap on the far end.
        nock = ((xs - far_x) ** 2 + (ys - far_y) ** 2) <= (1.15 * far_width) ** 2
        region = torch.where(nock.unsqueeze(0), torch.full_like(region, 0.08), region)
        image[:, y0:y1, x0:x1] = region

        if len(others_px):
            covered |= _covered_by_arrow(
                others_px,
                entry_x,
                entry_y,
                dx,
                dy,
                length,
                root,
                far_width,
                vane,
            )
        if len(entries_px) > 1:
            hits = _covered_by_arrow(
                entries_px,
                entry_x,
                entry_y,
                dx,
                dy,
                length,
                root,
                far_width,
                vane,
            )
            hits[index] = False  # an arrow may hide its own entry
            entry_covered |= hits
    return image.clamp(0, 1), others_px[~covered], entries_px[~entry_covered]
